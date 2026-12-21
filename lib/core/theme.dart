import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../services/expiry_service.dart';

/// Brand + status colours.
class AppColors {
  AppColors._();

  static const brand = Color(0xFFE5BC68);
  static const goldLight = Color(0xFFFFE9B0);
  static const goldDark = Color(0xFF9F6B28);
  static const ink = Color(0xFF0D0C0B);
  static const surface = Color(0xFF1D1915);
  static const line = Color(0xFF4D3A24);
  static const ivory = Color(0xFFF8EBDD);
  static const muted = Color(0xFFCCC0B1);
  static const valid = Color(0xFF76D49A);
  static const expiringSoon = Color(0xFFF8CD76);
  static const urgent = Color(0xFFFF9C7C);
  static const expired = Color(0xFFFF929E);

  static const backdrop = RadialGradient(
    center: Alignment.topRight,
    radius: 1.35,
    colors: [Color(0xFF392910), Color(0xFF1C1610), ink],
    stops: [0, .5, 1],
  );

  static const panel = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF4B351B), Color(0xFF262018), Color(0xFF14110E)],
  );

  static Color of(ExpiryStatus s) => switch (s) {
    ExpiryStatus.valid => valid,
    ExpiryStatus.expiringSoon => expiringSoon,
    ExpiryStatus.urgent => urgent,
    ExpiryStatus.expired => expired,
  };

  static String label(ExpiryStatus s) => switch (s) {
    ExpiryStatus.valid => S.statusValid,
    ExpiryStatus.expiringSoon => S.statusExpiringSoon,
    ExpiryStatus.urgent => S.statusUrgent,
    ExpiryStatus.expired => S.statusExpired,
  };

  static IconData icon(ExpiryStatus s) => switch (s) {
    ExpiryStatus.valid => Icons.check_circle_outline,
    ExpiryStatus.expiringSoon => Icons.hourglass_bottom,
    ExpiryStatus.urgent => Icons.warning_amber_rounded,
    ExpiryStatus.expired => Icons.block,
  };
}

ThemeData buildTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.brand,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.brand,
        onPrimary: AppColors.ink,
        surface: AppColors.surface,
        onSurface: AppColors.ivory,
        onSurfaceVariant: AppColors.muted,
        outlineVariant: AppColors.line,
      );

  final radius = BorderRadius.circular(14);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Tajawal',
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.ivory,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'Tajawal',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.ivory,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.ink,
      prefixIconColor: AppColors.brand,
      border: OutlineInputBorder(borderRadius: radius),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: AppColors.brand, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: const BorderSide(color: AppColors.line),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 74,
      elevation: 0,
      backgroundColor: AppColors.surface,
      indicatorColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: states.contains(WidgetState.selected)
              ? AppColors.goldLight
              : AppColors.muted,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}
