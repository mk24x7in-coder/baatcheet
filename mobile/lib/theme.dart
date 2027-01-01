import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFFFF5722); // Vibrant Indian Saffron-Coral
  static const Color primaryDark = Color(0xFFE64A19);
  static const Color secondary = Color(0xFF7C3AED); // Royal Violet
  static const Color accentGold = Color(0xFFFBBF24);
  static const Color bgLight = Color(0xFFFAF7F5);
  static const Color surfaceLight = Colors.white;
  static const Color stageDark = Color(0xFF120E26);
  static const Color stageMid = Color(0xFF1E1740);
  static const Color liveGreen = Color(0xFF10B981);
  static const Color liveRed = Color(0xFFEF4444);
  static const Color textDark = Color(0xFF1F2937);
  static const Color textMuted = Color(0xFF6B7280);

  static const List<Map<String, String>> languages = [
    {'code': 'all', 'name': 'All', 'native': 'सभी'},
    {'code': 'hi', 'name': 'Hindi', 'native': 'हिन्दी'},
    {'code': 'mr', 'name': 'Marathi', 'native': 'मराठी'},
    {'code': 'pa', 'name': 'Punjabi', 'native': 'ਪੰਜਾਬੀ'},
    {'code': 'ta', 'name': 'Tamil', 'native': 'தமிழ்'},
    {'code': 'te', 'name': 'Telugu', 'native': 'తెలుగు'},
    {'code': 'bn', 'name': 'Bengali', 'native': 'বাংলা'},
    {'code': 'en', 'name': 'English', 'native': 'English'},
  ];

  static const List<String> topics = [
    'All',
    'Shayari',
    'Bhakti',
    'Dosti',
    'Comedy',
    'Motivation',
    'Cricket',
    'Music',
    'Kahaniyan',
  ];

  static String languageLabel(String code) {
    final found = languages.firstWhere(
      (l) => l['code'] == code,
      orElse: () => {'code': code, 'name': code.toUpperCase(), 'native': code.toUpperCase()},
    );
    return found['native'] ?? found['name']!;
  }

  static Color hexToColor(String hex, [Color fallback = primary]) {
    try {
      final clean = hex.replaceAll('#', '');
      if (clean.length == 6) {
        return Color(int.parse('FF$clean', radix: 16));
      }
    } catch (_) {}
    return fallback;
  }

  static LinearGradient postGradient(String key) {
    switch (key) {
      case 'saffron':
        return const LinearGradient(
          colors: [Color(0xFFFF6B35), Color(0xFFD81B60)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'gold':
        return const LinearGradient(
          colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'violet':
        return const LinearGradient(
          colors: [Color(0xFF7C3AED), Color(0xFFEC4899)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'rose':
        return const LinearGradient(
          colors: [Color(0xFFBE185D), Color(0xFF4C1D95)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'teal':
        return const LinearGradient(
          colors: [Color(0xFF0D9488), Color(0xFF0284C7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'indigo':
        return const LinearGradient(
          colors: [Color(0xFF312E81), Color(0xFF7C3AED)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'emerald':
        return const LinearGradient(
          colors: [Color(0xFF047857), Color(0xFF0D9488)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case 'sunset':
      default:
        return const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFFDB2777)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
    }
  }

  static LinearGradient roomGradient(String key) {
    switch (key) {
      case 'saffron':
        return const LinearGradient(
          colors: [Color(0xFF3F1D14), Color(0xFF7C2D12), Color(0xFF1A0F1A)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        );
      case 'violet':
        return const LinearGradient(
          colors: [Color(0xFF2E1065), Color(0xFF4C1D95), Color(0xFF110C24)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        );
      case 'ocean':
        return const LinearGradient(
          colors: [Color(0xFF0C2D48), Color(0xFF145DA0), Color(0xFF091828)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        );
      case 'midnight':
      default:
        return const LinearGradient(
          colors: [Color(0xFF1B153A), Color(0xFF2A194E), Color(0xFF0D0B1D)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        );
    }
  }

  static ThemeData lightTheme() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        secondary: secondary,
        surface: surfaceLight,
      ),
      scaffoldBackgroundColor: bgLight,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: textDark,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primary, width: 1.8),
        ),
      ),
    );
  }
}
