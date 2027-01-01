import 'package:flutter/material.dart';

/// Shared dimensions for the core tabs, cards and input sheets.
abstract final class AppLayout {
  static const screen = EdgeInsets.fromLTRB(20, 16, 20, 28);
  static const cardPadding = EdgeInsets.all(16);
  static const sectionGap = SizedBox(height: 20);
  static const labelGap = SizedBox(height: 8);
  static const cardRadius = BorderRadius.all(Radius.circular(20));
  static const controlRadius = BorderRadius.all(Radius.circular(14));
  static const sheetRadius = BorderRadius.vertical(top: Radius.circular(24));

  static EdgeInsets sheetPadding(BuildContext context) => EdgeInsets.fromLTRB(
    20,
    20,
    20,
    MediaQuery.viewInsetsOf(context).bottom + 24,
  );

  static BoxDecoration card(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BoxDecoration(
      color: scheme.surface,
      borderRadius: cardRadius,
      border: Border.all(color: scheme.outlineVariant),
    );
  }
}

/// Status text needs to remain legible on both plain and tinted surfaces.
extension HydroStatusColors on ColorScheme {
  Color get success => brightness == Brightness.dark
      ? const Color(0xFF62E1B4)
      : const Color(0xFF00694B);
  Color get warning => brightness == Brightness.dark
      ? const Color(0xFFFFC66D)
      : const Color(0xFF874600);
}

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    const blue = Color(0xFF0A58F6);
    final colors = ColorScheme.fromSeed(
      seedColor: blue,
      brightness: brightness,
      primary: dark ? const Color(0xFF91B5FF) : blue,
      onPrimary: dark ? const Color(0xFF062555) : Colors.white,
      primaryContainer: dark
          ? const Color(0xFF1C345E)
          : const Color(0xFFE6EFFF),
      onPrimaryContainer: dark
          ? const Color(0xFFC8DCFF)
          : const Color(0xFF063EA7),
      secondaryContainer: dark
          ? const Color(0xFF22385F)
          : const Color(0xFFE6EFFF),
      onSecondaryContainer: dark
          ? const Color(0xFFC8DCFF)
          : const Color(0xFF063EA7),
      surface: dark ? const Color(0xFF151A24) : Colors.white,
      surfaceContainer: dark
          ? const Color(0xFF222B3B)
          : const Color(0xFFEEF2F9),
      onSurface: dark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
      onSurfaceVariant: dark
          ? const Color(0xFFAFBDD3)
          : const Color(0xFF52637B),
      outlineVariant: dark ? const Color(0xFF344156) : const Color(0xFFDCE4F0),
      error: dark ? const Color(0xFFFFB4AB) : const Color(0xFFB42318),
    );

    final base = ThemeData(useMaterial3: true, colorScheme: colors);
    final type = base.textTheme.copyWith(
      headlineSmall: base.textTheme.headlineSmall!.copyWith(
        fontSize: 26,
        height: 1.2,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
      titleLarge: base.textTheme.titleLarge!.copyWith(
        fontSize: 20,
        height: 1.25,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: base.textTheme.titleMedium!.copyWith(
        fontSize: 16,
        height: 1.3,
        fontWeight: FontWeight.w700,
      ),
      bodyMedium: base.textTheme.bodyMedium!.copyWith(
        fontSize: 14,
        height: 1.4,
      ),
      bodySmall: base.textTheme.bodySmall!.copyWith(
        fontSize: 13,
        height: 1.4,
        color: colors.onSurfaceVariant,
      ),
      labelLarge: base.textTheme.labelLarge!.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      labelMedium: base.textTheme.labelMedium!.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );

    const shape = RoundedRectangleBorder(borderRadius: AppLayout.controlRadius);
    return base.copyWith(
      scaffoldBackgroundColor: dark
          ? const Color(0xFF0C0F16)
          : const Color(0xFFF5F7FB),
      cardColor: colors.surface,
      dividerColor: colors.outlineVariant,
      textTheme: type,
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        modalBackgroundColor: colors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: AppLayout.sheetRadius,
        ),
      ),
      inputDecorationTheme: const InputDecorationThemeData(
        border: OutlineInputBorder(borderRadius: AppLayout.controlRadius),
        errorMaxLines: 3,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: type.labelLarge,
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: type.labelLarge,
          shape: shape,
        ),
      ),
    );
  }
}
