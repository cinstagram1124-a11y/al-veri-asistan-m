import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() { WidgetsFlutterBinding.ensureInitialized(); runApp(const EvAsistanimApp()); }

class EvAsistanimApp extends StatelessWidget {
  const EvAsistanimApp({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    title: 'Ev Asistanım', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF476B59)), useMaterial3: true, scaffoldBackgroundColor: const Color(0xFFF7F8F6)),
    darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8CB69C), brightness: Brightness.dark), useMaterial3: true),
    home: const HomeScreen(),
  );
}
