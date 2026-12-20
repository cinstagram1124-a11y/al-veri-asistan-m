import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:sqflite/sqflite.dart';

import '../data/app_database.dart';

/// Parola tabanlı, kimlik doğrulamalı ve şifreli yerel SQLite yedeği.
/// Parola veya türetilmiş anahtar hiçbir yere kaydedilmez.
class BackupService {
  BackupService._();
  static final BackupService instance = BackupService._();

  static const _magic = [0x45, 0x56, 0x41, 0x53, 0x42, 0x4b, 0x50, 0x01]; // EVASBKP + v1
  static const _saltLength = 16;
  static const _nonceLength = 12;
  static const _macLength = 16;
  static const _iterations = 600000;
  static const _aad = 'EvAsistanim encrypted backup v1';

  final _cipher = AesGcm.with256bits();
  final _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: 256,
  );

  Future<String> createBackup(String password) async {
    _validatePassword(password);
    final database = await AppDatabase.instance.db;
    final checkpoint = await database.rawQuery('PRAGMA wal_checkpoint(FULL)');
    if (checkpoint.isNotEmpty && (checkpoint.first['busy'] as num?)?.toInt() != 0) {
      throw StateError('Veri tabanı yedekleme için güvenli biçimde hazırlanamadı.');
    }
    final databasePath = database.path;
    final source = File(databasePath);
    if (!await source.exists()) throw StateError('Uygulama veri tabanı bulunamadı.');
    final plaintext = await source.readAsBytes();
    if (plaintext.isEmpty) throw StateError('Veri tabanı boş veya okunamadı.');

    final secureRandom = Random.secure();
    final salt = List<int>.generate(_saltLength, (_) => secureRandom.nextInt(256));
    final nonce = _cipher.newNonce();
    final key = await _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    final box = await _cipher.encrypt(
      plaintext,
      secretKey: key,
      nonce: nonce,
      aad: utf8.encode(_aad),
    );
    final bytes = Uint8List.fromList([
      ..._magic, ...salt, ...nonce, ...box.mac.bytes, ...box.cipherText,
    ]);

    final outputPath = await FilePicker.platform.saveFile(
      dialogTitle: 'Ev Asistanım şifreli yedeğini kaydet',
      fileName: 'ev_asistanim_${DateTime.now().toIso8601String().substring(0, 10)}.evasb',
      type: FileType.custom,
      allowedExtensions: ['evasb'],
      bytes: bytes,
    );
    if (outputPath == null) throw StateError('Yedek kaydetme iptal edildi.');
    return outputPath;
  }

  Future<String> restoreBackup(String password) async {
    _validatePassword(password);
    final selection = await FilePicker.platform.pickFiles(
      dialogTitle: 'Ev Asistanım yedeğini seç',
      type: FileType.custom,
      allowedExtensions: ['evasb'],
      withData: true,
      allowMultiple: false,
    );
    if (selection == null || selection.files.isEmpty) {
      throw StateError('Yedek seçimi iptal edildi.');
    }
    final file = selection.files.single;
    final bytes = file.bytes ?? (file.path == null ? null : await File(file.path!).readAsBytes());
    if (bytes == null) throw StateError('Yedek dosyası okunamadı.');
    if (bytes.length > 256 * 1024 * 1024) {
      throw const FormatException('Yedek dosyası izin verilen 256 MB sınırını aşıyor.');
    }

    final headerLength = _magic.length + _saltLength + _nonceLength + _macLength;
    if (bytes.length <= headerLength) throw const FormatException('Yedek dosyası eksik veya geçersiz.');
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) throw const FormatException('Bu dosya Ev Asistanım yedeği değil veya biçimi desteklenmiyor.');
    }

    var offset = _magic.length;
    final salt = bytes.sublist(offset, offset += _saltLength);
    final nonce = bytes.sublist(offset, offset += _nonceLength);
    final mac = Mac(bytes.sublist(offset, offset += _macLength));
    final cipherText = bytes.sublist(offset);
    final key = await _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );

    late List<int> plaintext;
    try {
      plaintext = await _cipher.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: key,
        aad: utf8.encode(_aad),
      );
    } on SecretBoxAuthenticationError {
      throw const FormatException('Parola yanlış veya yedek dosyası değiştirilmiş/bozulmuş.');
    }

    final database = await AppDatabase.instance.db;
    final targetPath = database.path;
    final temporaryPath = '$targetPath.restore_tmp';
    final temporary = File(temporaryPath);
    if (await temporary.exists()) await temporary.delete();
    await temporary.writeAsBytes(plaintext, flush: true);

    // Değiştirmeden önce yedek SQLite dosyasının bütünlüğünü kontrol et.
    Database? checkDb;
    try {
      checkDb = await openDatabase(temporaryPath, readOnly: true, singleInstance: false);
      final integrity = await checkDb.rawQuery('PRAGMA integrity_check');
      if (integrity.isEmpty || integrity.first.values.first != 'ok') {
        throw const FormatException('Yedek veri tabanı bütünlük kontrolünden geçemedi.');
      }
      final version = Sqflite.firstIntValue(await checkDb.rawQuery('PRAGMA user_version')) ?? 0;
      if (version < 1) throw const FormatException('Yedek veri tabanı sürümü tanınmıyor.');
      if (version > AppDatabase.schemaVersion) {
        throw FormatException('Yedek daha yeni bir uygulama şemasına ait (v$version). Uygulamayı güncelle.');
      }
      final tables = await checkDb.rawQuery("SELECT name FROM sqlite_master WHERE type='table'");
      final names = tables.map((row) => row['name'] as String).toSet();
      const required = {'products', 'lists', 'list_items', 'stock_batches', 'stock_movements', 'price_observations'};
      if (!names.containsAll(required)) {
        throw const FormatException('Yedek dosyasında gerekli uygulama tabloları eksik.');
      }
    } catch (_) {
      if (await temporary.exists()) await temporary.delete();
      rethrow;
    } finally {
      await checkDb?.close();
    }

    await database.close();
    AppDatabase.instance.invalidateHandle();
    final current = File(targetPath);
    final rollback = File('$targetPath.before_restore');
    final wal = File('$targetPath-wal');
    final shm = File('$targetPath-shm');
    try {
      if (await rollback.exists()) await rollback.delete();
      if (await current.exists()) await current.copy(rollback.path);
      if (await wal.exists()) await wal.delete();
      if (await shm.exists()) await shm.delete();
      await temporary.copy(targetPath);
      if (await rollback.exists()) await rollback.delete();
    } catch (_) {
      if (await rollback.exists()) {
        if (await current.exists()) await current.delete();
        await rollback.copy(targetPath);
        await rollback.delete();
      }
      rethrow;
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
    return file.name;
  }

  void _validatePassword(String password) {
    if (password.length < 12) {
      throw ArgumentError('Yedek parolası en az 12 karakter olmalıdır.');
    }
  }
}
