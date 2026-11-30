import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _themeKey = 'hospital_theme_mode';

  static final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  static ThemeMode get themeMode => themeModeNotifier.value;

  static Future<void> initialize() async {
    try {
      final saved = await _storage.read(key: _themeKey);

      switch (saved) {
        case 'light':
          themeModeNotifier.value = ThemeMode.light;
          break;
        case 'dark':
          themeModeNotifier.value = ThemeMode.dark;
          break;
        default:
          themeModeNotifier.value = ThemeMode.system;
      }
    } catch (e) {
      debugPrint('Could not restore theme preference: $e');
    }
  }

  static Future<void> setThemeMode(ThemeMode mode) async {
    themeModeNotifier.value = mode;

    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };

    try {
      await _storage.write(key: _themeKey, value: value);
    } catch (e) {
      debugPrint('Could not save theme preference: $e');
    }
  }

  // Existing colours retained for compatibility with other screens.
  static const Color primary = Color(0xFF244B70);
  static const Color background = Color(0xFFF3F5F8);
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF243447);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color border = Color(0xFFE5E7EB);

  static const Color darkPrimary = Color(0xFF79A9D8);
  static const Color darkBackground = Color(0xFF111820);
  static const Color darkSurface = Color(0xFF1B2632);
  static const Color darkTextPrimary = Color(0xFFE7EDF4);
  static const Color darkTextSecondary = Color(0xFFA5B1BE);
  static const Color darkBorder = Color(0xFF344252);

  static ThemeData get light {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: primary,
      onPrimary: Colors.white,
      secondary: Color(0xFF547A9C),
      onSecondary: Colors.white,
      error: Color(0xFFBA1A1A),
      onError: Colors.white,
      surface: surface,
      onSurface: textPrimary,
    );

    return _buildTheme(
      scheme: scheme,
      scaffoldBackground: background,
      cardColor: surface,
      primaryColor: primary,
      textColor: textPrimary,
      secondaryTextColor: textSecondary,
      borderColor: border,
      appBarColor: primary,
      appBarForeground: Colors.white,
    );
  }

  static ThemeData get dark {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: darkPrimary,
      onPrimary: Color(0xFF10263C),
      secondary: Color(0xFF9ABBD9),
      onSecondary: Color(0xFF172B3D),
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
      surface: darkSurface,
      onSurface: darkTextPrimary,
    );

    return _buildTheme(
      scheme: scheme,
      scaffoldBackground: darkBackground,
      cardColor: darkSurface,
      primaryColor: darkPrimary,
      textColor: darkTextPrimary,
      secondaryTextColor: darkTextSecondary,
      borderColor: darkBorder,
      appBarColor: darkSurface,
      appBarForeground: darkTextPrimary,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required Color scaffoldBackground,
    required Color cardColor,
    required Color primaryColor,
    required Color textColor,
    required Color secondaryTextColor,
    required Color borderColor,
    required Color appBarColor,
    required Color appBarForeground,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: GoogleFonts.inter().fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBackground,
    );

    final textTheme = base.textTheme.apply(
      bodyColor: textColor,
      displayColor: textColor,
    );

    return base.copyWith(
      textTheme: textTheme,
      primaryColor: primaryColor,
      dividerColor: borderColor,
      appBarTheme: AppBarTheme(
        backgroundColor: appBarColor,
        foregroundColor: appBarForeground,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: appBarForeground,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 0.7,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primaryColor, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardColor,
        indicatorColor: primaryColor.withValues(alpha: 0.15),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
      ),
    );
  }
}
