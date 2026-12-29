import 'package:flutter/material.dart';

/// Static palette kept for call sites that have no [BuildContext]. Values follow
/// the Figma light theme; prefer `context.tokens` so dark mode is respected.
class AppColors {
  AppColors._();

  static const primary = Color(0xFF4338CA);
  static const primaryFill = Color(0xFF4F46E5);
  static const primaryDark = Color(0xFF3730A3);
  static const backgroundLight = Color(0xFFF4F5FA);
  static const backgroundDark = Color(0xFF101422);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceDark = Color(0xFF1B2133);
  static const borderLight = Color(0xFFE2E5EE);
  static const borderDark = Color(0xFF30394F);
  static const textPrimary = Color(0xFF192137);
  static const textSecondary = Color(0xFF687187);
  static const textOnDark = Color(0xFFF0F2FA);
  static const success = Color(0xFF176644);
  static const warning = Color(0xFF8A4B0A);
  static const danger = Color(0xFFB3263A);
  static const neutral = textSecondary;
  static const accent = Color(0xFF0D9488);
  static const surfaceTint = backgroundLight;

  /// Deep green NETT marker, the same in both themes as it also sits on pictures.
  static const nettFill = Color(0xFF3F7A0E);
  static const onNettFill = Color(0xFFFFFFFF);

  /// Promotion tag, the same in both themes as it also sits on pictures.
  static const promoFill = Color(0xFFD9480F);

  /// Behind the signed-in user in the menu and in settings.
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, Color(0xFF7C3AED)],
  );
}

class AppSpacing {
  AppSpacing._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
}

class AppRadii {
  AppRadii._();
  static const card = 14.0;
  static const control = 12.0;
  static const small = 7.0;
  static const pill = 100.0;
}

/// Semantic colours for one brightness. Every redesigned widget reads these so
/// the light and dark Figma variants stay in sync.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.bg,
    required this.surface,
    required this.border,
    required this.text,
    required this.muted,
    required this.primary,
    required this.fill,
    required this.tint,
    required this.successBg,
    required this.successFg,
    required this.warningBg,
    required this.warningFg,
    required this.dangerBg,
    required this.dangerFg,
    required this.nettBg,
    required this.nettFg,
    required this.skeleton,
  });

  final Color bg;
  final Color surface;
  final Color border;
  final Color text;
  final Color muted;

  /// Accent for text and icons on [surface] / [tint].
  final Color primary;

  /// Filled primary button colour.
  final Color fill;

  /// Soft accent background (quick actions, info banners, selected chips).
  final Color tint;
  final Color successBg;
  final Color successFg;
  final Color warningBg;
  final Color warningFg;
  final Color dangerBg;
  final Color dangerFg;

  /// Marks products sold at a nett price.
  final Color nettBg;
  final Color nettFg;
  final Color skeleton;

  static const light = AppTokens(
    bg: Color(0xFFF4F5FA),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE2E5EE),
    text: Color(0xFF192137),
    muted: Color(0xFF687187),
    primary: Color(0xFF4338CA),
    fill: Color(0xFF4F46E5),
    tint: Color(0xFFEEEDFF),
    successBg: Color(0xFFE6F4ED),
    successFg: Color(0xFF176644),
    warningBg: Color(0xFFFFF0D4),
    warningFg: Color(0xFF8A4B0A),
    dangerBg: Color(0xFFFDECEC),
    dangerFg: Color(0xFFB3263A),
    nettBg: Color(0xFFEAF6D6),
    nettFg: Color(0xFF2F6B0A),
    skeleton: Color(0xFFE2E5EE),
  );

  static const dark = AppTokens(
    bg: Color(0xFF101422),
    surface: Color(0xFF1B2133),
    border: Color(0xFF30394F),
    text: Color(0xFFF0F2FA),
    muted: Color(0xFFADB5CB),
    primary: Color(0xFFABAFFF),
    fill: Color(0xFF4F46E5),
    tint: Color(0xFF2C2C53),
    successBg: Color(0xFF193B31),
    successFg: Color(0xFF91DEB4),
    warningBg: Color(0xFF3F3015),
    warningFg: Color(0xFFF4C46A),
    dangerBg: Color(0xFF3F1F29),
    dangerFg: Color(0xFFFFA3AE),
    nettBg: Color(0xFF24361A),
    nettFg: Color(0xFFB7E68A),
    skeleton: Color(0xFF30394F),
  );

  @override
  AppTokens copyWith() => this;

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) =>
      t < 0.5 ? this : (other as AppTokens? ?? this);
}

/// How much room list rows take. Compact shows more of them on a screen.
enum RowSize { compact, comfortable }

@immutable
class AppRows extends ThemeExtension<AppRows> {
  const AppRows(this.size);

  final RowSize size;

  /// Above and below the content of a list row.
  double get gap => size == RowSize.compact ? 8 : 14;

  @override
  AppRows copyWith({RowSize? size}) => AppRows(size ?? this.size);

  @override
  AppRows lerp(ThemeExtension<AppRows>? other, double t) => t < 0.5 ? this : (other as AppRows? ?? this);
}

extension AppRowsTheme on ThemeData {
  ThemeData withRows(RowSize size) => copyWith(extensions: [...extensions.values, AppRows(size)]);
}

extension AppTokensContext on BuildContext {
  double get rowGap => (Theme.of(this).extension<AppRows>() ?? const AppRows(RowSize.compact)).gap;


  AppTokens get tokens =>
      Theme.of(this).extension<AppTokens>() ?? AppTokens.light;
}

const _fontFamily = 'Inter';

ThemeData _buildTheme({required Brightness brightness}) {
  final dark = brightness == Brightness.dark;
  final t = dark ? AppTokens.dark : AppTokens.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primaryFill,
    brightness: brightness,
  ).copyWith(
    surface: t.surface,
    onSurface: t.text,
    primary: dark ? t.primary : AppColors.primaryFill,
    onPrimary: Colors.white,
    primaryContainer: t.tint,
    onPrimaryContainer: t.primary,
    secondaryContainer: t.tint,
    onSecondaryContainer: t.primary,
    outline: t.border,
    outlineVariant: t.border,
    error: t.dangerFg,
    errorContainer: t.dangerBg,
    onErrorContainer: t.dangerFg,
    surfaceContainerHighest: t.skeleton,
  );
  final base = ThemeData(brightness: brightness).textTheme;
  final radius = BorderRadius.circular(AppRadii.control);
  OutlineInputBorder outline(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: c, width: w),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [t],
    scaffoldBackgroundColor: t.bg,
    canvasColor: t.surface,
    fontFamily: _fontFamily,
    textTheme: base
        .apply(bodyColor: t.text, displayColor: t.text, fontFamily: _fontFamily)
        .copyWith(
          headlineSmall: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: t.text,
          ),
          titleLarge: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: t.text,
          ),
          titleMedium: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: t.text,
          ),
          titleSmall: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: t.text,
          ),
          bodyLarge: TextStyle(fontSize: 15, color: t.text),
          bodyMedium: TextStyle(fontSize: 14, color: t.text),
          bodySmall: TextStyle(fontSize: 12, color: t.muted),
          labelLarge: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: t.text,
          ),
          labelMedium: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: t.muted,
          ),
          labelSmall: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: t.muted,
          ),
        ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: t.surface,
      foregroundColor: t.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: _fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: t.text,
      ),
    ),
    cardTheme: CardThemeData(
      color: t.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(color: t.border),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: t.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      border: outline(t.border),
      enabledBorder: outline(t.border),
      focusedBorder: outline(AppColors.primaryFill, 2),
      errorBorder: outline(t.dangerFg),
      focusedErrorBorder: outline(t.dangerFg, 2),
      labelStyle: TextStyle(color: t.muted, fontSize: 13),
      floatingLabelStyle: TextStyle(
        color: t.muted,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: TextStyle(color: t.muted),
      errorStyle: TextStyle(color: t.dangerFg, fontSize: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primaryFill,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
        textStyle: const TextStyle(fontFamily: _fontFamily, fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: t.primary,
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: t.border),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: t.primary,
        textStyle: const TextStyle(fontFamily: _fontFamily, fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.primaryFill : null,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AppColors.primaryFill
            : t.skeleton,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: t.text,
      contentTextStyle: TextStyle(fontFamily: _fontFamily, color: t.bg),
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    dividerTheme: DividerThemeData(color: t.border, space: 1, thickness: 1),
  );
}

final ThemeData appThemeLight = _buildTheme(brightness: Brightness.light);
final ThemeData appThemeDark = _buildTheme(brightness: Brightness.dark);
