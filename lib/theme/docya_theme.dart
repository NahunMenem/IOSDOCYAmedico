import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─── Tokens de color compartidos entre pantallas ──────────────────────────────
class DocYaColors {
  final bool dark;
  const DocYaColors(this.dark);

  Color get bg      => dark ? const Color(0xFF03151B) : const Color(0xFFF1F5F8);
  Color get surface => dark ? const Color(0xFF0D2732) : Colors.white;
  Color get input   => dark ? const Color(0xFF041A22) : const Color(0xFFEEF4F7);
  Color get border  => dark ? const Color(0x1AFFFFFF) : const Color(0xFFE2EBF0);
  Color get textMain  => dark ? Colors.white : const Color(0xFF0A2030);
  Color get textMuted => dark ? const Color(0xFF7BA8B8) : const Color(0xFF5A7A8A);
  Color get teal   => dark ? const Color(0xFF00D4A8) : const Color(0xFF00B89A);
  Color get blue   => dark ? const Color(0xFF60A5FA) : const Color(0xFF3B82F6);
  Color get green  => dark ? const Color(0xFF34D399) : const Color(0xFF059669);
  Color get red    => dark ? const Color(0xFFEF4444) : const Color(0xFFDC2626);
  Color get amber  => dark ? const Color(0xFFF59E0B) : const Color(0xFFD97706);
  Color get purple => dark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);
}

// ─── Notifier global de modo claro/oscuro ─────────────────────────────────────
class DocYaThemeNotifier extends ValueNotifier<bool> {
  DocYaThemeNotifier._() : super(true);

  static final instance = DocYaThemeNotifier._();

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    value = prefs.getBool('docya_dark_mode') ?? true;
  }

  void toggle() => setValue(!value);

  void setValue(bool isDark) {
    value = isDark;
    SharedPreferences.getInstance()
        .then((p) => p.setBool('docya_dark_mode', isDark));
  }
}

class DocYaTheme {
  // 🎨 Colores principales
  static const Color primary = Color(0xFF14B8A6);
  static const Color primaryDark = Color(0xFF0F2027);
  static const Color gradientStart = Color(0xFF203A43);
  static const Color gradientEnd = Color(0xFF2C5364);
  static const Color accent = Colors.tealAccent;
  static const Color danger = Colors.redAccent;

  // 🌈 Gradientes globales
  static const LinearGradient mainGradient = LinearGradient(
    colors: [primaryDark, gradientStart, gradientEnd],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // 🌞 Tema claro
  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      primaryColor: primary,
      scaffoldBackgroundColor: Colors.white,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.light,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: primary,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.manrope(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      textTheme: GoogleFonts.manropeTextTheme(),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          textStyle: GoogleFonts.manrope(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
        labelStyle: const TextStyle(color: primaryDark),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: primaryDark,
        contentTextStyle: GoogleFonts.manrope(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // 🌙 Tema oscuro (DocYa Pro)
  static ThemeData get dark {
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,

      scaffoldBackgroundColor: primaryDark,
      canvasColor: const Color(0xFF203A43), // 👈 ARREGLA EL DROPDOWN

      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: const TextStyle(color: Colors.white),
        menuStyle: const MenuStyle(
          backgroundColor: MaterialStatePropertyAll(Color(0xFF203A43)),
        ),
      ),

      popupMenuTheme: const PopupMenuThemeData(
        color: Color(0xFF203A43),
        textStyle: TextStyle(color: Colors.white),
      ),

      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.dark,
      ),

      textTheme: GoogleFonts.manropeTextTheme().apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.manrope(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          textStyle: GoogleFonts.manrope(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: primary,
        contentTextStyle: GoogleFonts.manrope(color: Colors.white),
      ),
    );
  }
}
