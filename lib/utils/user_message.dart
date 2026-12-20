/// Ham istisna metnini (ör. "Invalid argument(s)") kullanıcıya gösterilebilir
/// Türkçe bir mesaja çevirir. Beklenmeyen hatalarda ayrıntı gösterilmez.
String userMessage(Object error) {
  if (error is ArgumentError) {
    return '${error.message ?? 'Girilen bilgiyi kontrol et.'}';
  }
  if (error is StateError) return error.message;
  if (error is FormatException) return error.message;
  return 'Beklenmeyen bir hata oluştu. Tekrar dene.';
}
