
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  // =====================================================
  // PURE BLACK DARK MODE COLOR PALETTE
  // =====================================================

  static const Color darkBackground = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF101010);
  static const Color darkSurfaceLow = Color(0xFF0A0A0A);
  static const Color darkSurfaceMedium = Color(0xFF181818);
  static const Color darkSurfaceHigh = Color(0xFF202020);

  static const Color darkPrimary = Color(0xFF80CBC4);
  static const Color darkOnPrimary = Color(0xFF00332F);

  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFBDBDBD);

  static const Color darkBorder = Color(0xFF333333);
  static const Color darkOutline = Color(0xFF444444);

  static const Color darkError = Color(0xFFFF6B6B);

  // =====================================================
  // FONT
  // =====================================================

  static TextTheme get _textTheme =>
      GoogleFonts.openSansTextTheme();

  static TextTheme get _darkTextTheme =>
      GoogleFonts.openSansTextTheme(
        ThemeData.dark().textTheme,
      ).apply(
        bodyColor: darkTextPrimary,
        displayColor: darkTextPrimary,
      );

  // =====================================================
  // LIGHT THEME
  // =====================================================

  static ThemeData get lightTheme {
    const lightPrimary = Color(0xFF00796B);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      primaryColor: lightPrimary,
      scaffoldBackgroundColor: Colors.white,
      textTheme: _textTheme,

      colorScheme: ColorScheme.fromSeed(
        seedColor: lightPrimary,
        brightness: Brightness.light,
        surface: Colors.white,
        onSurface: const Color(0xFF1F2937),
        onSurfaceVariant: const Color(0xFF6B7280),
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: lightPrimary,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.openSans(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),

      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        margin: const EdgeInsets.symmetric(
          vertical: 8,
          horizontal: 4,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Colors.grey.shade300,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Colors.grey.shade300,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: lightPrimary,
            width: 2,
          ),
        ),
        labelStyle: GoogleFonts.openSans(),
        hintStyle: GoogleFonts.openSans(),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          textStyle: GoogleFonts.openSans(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: GoogleFonts.openSans(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          textStyle: GoogleFonts.openSans(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          textStyle: GoogleFonts.openSans(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // =====================================================
  // PURE BLACK DARK THEME
  // =====================================================

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: darkPrimary,
      brightness: Brightness.dark,
    ).copyWith(
      // Primary
      primary: darkPrimary,
      onPrimary: darkOnPrimary,
      primaryContainer: const Color(0xFF174D47),
      onPrimaryContainer: const Color(0xFFB2DFDB),

      // Secondary
      secondary: darkPrimary,
      onSecondary: darkOnPrimary,
      secondaryContainer: const Color(0xFF1A3432),
      onSecondaryContainer: const Color(0xFFB2DFDB),

      // Background dan surface
      surface: darkBackground,
      onSurface: darkTextPrimary,
      onSurfaceVariant: darkTextSecondary,

      surfaceDim: darkBackground,
      surfaceBright: const Color(0xFF242424),
      surfaceContainerLowest: darkBackground,
      surfaceContainerLow: darkSurfaceLow,
      surfaceContainer: darkSurface,
      surfaceContainerHigh: darkSurfaceMedium,
      surfaceContainerHighest: darkSurfaceHigh,

      // Border
      outline: darkOutline,
      outlineVariant: darkBorder,

      // Error
      error: darkError,
      onError: const Color(0xFF300000),
      errorContainer: const Color(0xFF5A1B1B),
      onErrorContainer: const Color(0xFFFFDAD6),

      // Inverse
      inverseSurface: const Color(0xFFF5F5F5),
      onInverseSurface: const Color(0xFF1A1A1A),
      inversePrimary: const Color(0xFF006A60),

      // Surface tint
      surfaceTint: Colors.transparent,
      shadow: Colors.black,
      scrim: Colors.black,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,

      // Warna dasar aplikasi
      primaryColor: darkPrimary,
      scaffoldBackgroundColor: darkBackground,
      canvasColor: darkBackground,

      colorScheme: colorScheme,
      textTheme: _darkTextTheme,

      // Default icon
      iconTheme: const IconThemeData(
        color: darkTextSecondary,
      ),

      // AppBar
      appBarTheme: AppBarTheme(
        backgroundColor: darkBackground,
        foregroundColor: darkTextPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.openSans(
          color: darkTextPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),

      // Card
      cardTheme: CardThemeData(
        color: darkSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.symmetric(
          vertical: 8,
          horizontal: 4,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(
            color: darkBorder,
            width: 0.7,
          ),
        ),
      ),

      // Input
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),

        hintStyle: GoogleFonts.openSans(
          color: darkTextSecondary,
        ),

        labelStyle: GoogleFonts.openSans(
          color: darkTextSecondary,
        ),

        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: darkBorder,
          ),
        ),

        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: darkBorder,
          ),
        ),

        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: darkPrimary,
            width: 2,
          ),
        ),

        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: darkError,
          ),
        ),
      ),

      // Elevated Button
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: darkPrimary,
          foregroundColor: darkOnPrimary,
          elevation: 0,
          textStyle: GoogleFonts.openSans(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Text Button
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: darkPrimary,
          textStyle: GoogleFonts.openSans(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Filled Button
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: darkPrimary,
          foregroundColor: darkOnPrimary,
          textStyle: GoogleFonts.openSans(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Outlined Button
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkPrimary,
          side: const BorderSide(
            color: darkBorder,
          ),
          textStyle: GoogleFonts.openSans(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // Divider
      dividerTheme: const DividerThemeData(
        color: darkBorder,
        thickness: 1,
      ),

      // Bottom Navigation
      bottomNavigationBarTheme:
          const BottomNavigationBarThemeData(
        backgroundColor: darkBackground,
        selectedItemColor: darkPrimary,
        unselectedItemColor: darkTextSecondary,
        elevation: 0,
      ),

      // Drawer
      drawerTheme: const DrawerThemeData(
        backgroundColor: darkBackground,
        surfaceTintColor: Colors.transparent,
      ),

      // Dialog
      dialogTheme: DialogThemeData(
        backgroundColor: darkSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.openSans(
          color: darkTextPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: GoogleFonts.openSans(
          color: darkTextSecondary,
          fontSize: 14,
        ),
      ),

      // Bottom Sheet
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkSurface,
        surfaceTintColor: Colors.transparent,
      ),

      // Popup Menu
      popupMenuTheme: const PopupMenuThemeData(
        color: darkSurface,
        surfaceTintColor: Colors.transparent,
      ),

      // Progress Indicator
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(
        color: darkPrimary,
        linearTrackColor: darkSurfaceHigh,
      ),

      // Snackbar
      snackBarTheme: SnackBarThemeData(
        backgroundColor: darkSurfaceHigh,
        contentTextStyle: GoogleFonts.openSans(
          color: darkTextPrimary,
        ),
      ),

      // Floating Action Button
      floatingActionButtonTheme:
          const FloatingActionButtonThemeData(
        backgroundColor: darkPrimary,
        foregroundColor: darkOnPrimary,
      ),

      // Text Selection
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: darkPrimary,
        selectionColor: Color(0x6680CBC4),
        selectionHandleColor: darkPrimary,
      ),
    );
  }
}
