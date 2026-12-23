import 'package:flutter/material.dart';

@immutable
class BunlyTones extends ThemeExtension<BunlyTones> {
  const BunlyTones({
    required this.primaryFixed,
    required this.onPrimaryFixed,
    required this.primaryFixedDim,
    required this.subtleBorder,
    required this.skeletonBase,
    required this.skeletonHighlight,
    required this.statusFreshBg,
    required this.statusFreshFg,
    required this.statusLearningBg,
    required this.statusLearningFg,
    required this.statusReviewBg,
    required this.statusReviewFg,
    required this.statusMasteredBg,
    required this.statusMasteredFg,
  });

  final Color primaryFixed;
  final Color onPrimaryFixed;
  final Color primaryFixedDim;
  final Color subtleBorder;
  final Color skeletonBase;
  final Color skeletonHighlight;
  final Color statusFreshBg;
  final Color statusFreshFg;
  final Color statusLearningBg;
  final Color statusLearningFg;
  final Color statusReviewBg;
  final Color statusReviewFg;
  final Color statusMasteredBg;
  final Color statusMasteredFg;

  static const light = BunlyTones(
    primaryFixed: Color(0xFFA9F3C0),
    onPrimaryFixed: Color(0xFF00210F),
    primaryFixedDim: Color(0xFFA1E3C4),
    subtleBorder: Color(0xFFBFC9BF),
    skeletonBase: Color(0xFFE0E7E1),
    skeletonHighlight: Color(0xFFD5E4D9),
    statusFreshBg: Color(0xFFE8EFE8),
    statusFreshFg: Color(0xFF4F6355),
    statusLearningBg: Color(0xFFCFE5D3),
    statusLearningFg: Color(0xFF095743),
    statusReviewBg: Color(0xFFFFDAD6),
    statusReviewFg: Color(0xFF93000A),
    statusMasteredBg: Color(0xFFA9F3C0),
    statusMasteredFg: Color(0xFF00210F),
  );

  static const dark = BunlyTones(
    primaryFixed: Color(0xFF215236),
    onPrimaryFixed: Color(0xFFC5F8D3),
    primaryFixedDim: Color(0xFF5DA97A),
    subtleBorder: Color(0xFF394C3F),
    skeletonBase: Color(0xFF233529),
    skeletonHighlight: Color(0xFF304A3E),
    statusFreshBg: Color(0xFF223328),
    statusFreshFg: Color(0xFFAEC1B3),
    statusLearningBg: Color(0xFF1F4B32),
    statusLearningFg: Color(0xFFA9F3C0),
    statusReviewBg: Color(0xFF5E1B18),
    statusReviewFg: Color(0xFFFFDAD6),
    statusMasteredBg: Color(0xFF156352),
    statusMasteredFg: Color(0xFFCFFFE0),
  );

  static BunlyTones of(BuildContext context) =>
      Theme.of(context).extension<BunlyTones>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  @override
  BunlyTones copyWith({
    Color? primaryFixed,
    Color? onPrimaryFixed,
    Color? primaryFixedDim,
    Color? subtleBorder,
    Color? skeletonBase,
    Color? skeletonHighlight,
    Color? statusFreshBg,
    Color? statusFreshFg,
    Color? statusLearningBg,
    Color? statusLearningFg,
    Color? statusReviewBg,
    Color? statusReviewFg,
    Color? statusMasteredBg,
    Color? statusMasteredFg,
  }) => BunlyTones(
    primaryFixed: primaryFixed ?? this.primaryFixed,
    onPrimaryFixed: onPrimaryFixed ?? this.onPrimaryFixed,
    primaryFixedDim: primaryFixedDim ?? this.primaryFixedDim,
    subtleBorder: subtleBorder ?? this.subtleBorder,
    skeletonBase: skeletonBase ?? this.skeletonBase,
    skeletonHighlight: skeletonHighlight ?? this.skeletonHighlight,
    statusFreshBg: statusFreshBg ?? this.statusFreshBg,
    statusFreshFg: statusFreshFg ?? this.statusFreshFg,
    statusLearningBg: statusLearningBg ?? this.statusLearningBg,
    statusLearningFg: statusLearningFg ?? this.statusLearningFg,
    statusReviewBg: statusReviewBg ?? this.statusReviewBg,
    statusReviewFg: statusReviewFg ?? this.statusReviewFg,
    statusMasteredBg: statusMasteredBg ?? this.statusMasteredBg,
    statusMasteredFg: statusMasteredFg ?? this.statusMasteredFg,
  );

  @override
  BunlyTones lerp(covariant ThemeExtension<BunlyTones>? other, double t) {
    if (other is! BunlyTones) return this;
    return BunlyTones(
      primaryFixed: Color.lerp(primaryFixed, other.primaryFixed, t)!,
      onPrimaryFixed: Color.lerp(onPrimaryFixed, other.onPrimaryFixed, t)!,
      primaryFixedDim: Color.lerp(primaryFixedDim, other.primaryFixedDim, t)!,
      subtleBorder: Color.lerp(subtleBorder, other.subtleBorder, t)!,
      skeletonBase: Color.lerp(skeletonBase, other.skeletonBase, t)!,
      skeletonHighlight: Color.lerp(
        skeletonHighlight,
        other.skeletonHighlight,
        t,
      )!,
      statusFreshBg: Color.lerp(statusFreshBg, other.statusFreshBg, t)!,
      statusFreshFg: Color.lerp(statusFreshFg, other.statusFreshFg, t)!,
      statusLearningBg: Color.lerp(
        statusLearningBg,
        other.statusLearningBg,
        t,
      )!,
      statusLearningFg: Color.lerp(
        statusLearningFg,
        other.statusLearningFg,
        t,
      )!,
      statusReviewBg: Color.lerp(statusReviewBg, other.statusReviewBg, t)!,
      statusReviewFg: Color.lerp(statusReviewFg, other.statusReviewFg, t)!,
      statusMasteredBg: Color.lerp(
        statusMasteredBg,
        other.statusMasteredBg,
        t,
      )!,
      statusMasteredFg: Color.lerp(
        statusMasteredFg,
        other.statusMasteredFg,
        t,
      )!,
    );
  }
}

ThemeData bunlyTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final base = ColorScheme.fromSeed(
    seedColor: const Color(0xFF156352),
    brightness: brightness,
  );
  final colors = isDark
      ? base.copyWith(
          primary: const Color(0xFFA1E3C4),
          onPrimary: const Color(0xFF16342C),
          primaryContainer: const Color(0xFF156352),
          onPrimaryContainer: const Color(0xFFC5F8D3),
          secondary: const Color(0xFFB6CCBB),
          onSecondary: const Color(0xFF1E3225),
          secondaryContainer: const Color(0xFF273D2F),
          onSecondaryContainer: const Color(0xFFCFE5D3),
          tertiary: const Color(0xFFB4CCBA),
          tertiaryContainer: const Color(0xFF34493C),
          onTertiaryContainer: const Color(0xFFD0E9D6),
          surface: const Color(0xFF14221D),
          surfaceContainerLowest: const Color(0xFF192C24),
          surfaceContainerLow: const Color(0xFF1C2F27),
          surfaceContainer: const Color(0xFF21362C),
          surfaceContainerHigh: const Color(0xFF253B31),
          surfaceContainerHighest: const Color(0xFF304A3E),
          onSurface: const Color(0xFFEBF6E9),
          onSurfaceVariant: const Color(0xFFAEC1B3),
          outline: const Color(0xFF798B7E),
          outlineVariant: const Color(0xFF394C3F),
          error: const Color(0xFFFFB49A),
          onError: const Color(0xFF690005),
          errorContainer: const Color(0xFF5E1B18),
          onErrorContainer: const Color(0xFFFFDAD6),
        )
      : base.copyWith(
          primary: const Color(0xFF185631),
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFF156352),
          onPrimaryContainer: const Color(0xFF9BE4B2),
          secondary: const Color(0xFF4F6355),
          onSecondary: Colors.white,
          secondaryContainer: const Color(0xFFE6F4D2),
          onSecondaryContainer: const Color(0xFF1D4023),
          tertiary: const Color(0xFF34493C),
          tertiaryContainer: const Color(0xFFF3E7C8),
          onTertiaryContainer: const Color(0xFF3E2E08),
          surface: const Color(0xFFFFFCF6),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFF7F7EF),
          surfaceContainer: const Color(0xFFEEF3E6),
          surfaceContainerHigh: const Color(0xFFD9F2BA),
          surfaceContainerHighest: const Color(0xFFD5E4D9),
          onSurface: const Color(0xFF18381F),
          onSurfaceVariant: const Color(0xFF404941),
          outline: const Color(0xFF707A71),
          outlineVariant: const Color(0xFFBFC9BF),
          error: const Color(0xFF973819),
          onError: Colors.white,
          errorContainer: const Color(0xFFFFDAD6),
          onErrorContainer: const Color(0xFF93000A),
        );
  final tones = isDark ? BunlyTones.dark : BunlyTones.light;

  // Shared reading scale. Keep the Japanese fallback at the theme level.
  final baseTheme = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'Montserrat',
    fontFamilyFallback: const ['Noto Sans JP', 'Noto Sans'],
  );
  final type = baseTheme.textTheme;
  return baseTheme.copyWith(
    textTheme: type.copyWith(
      headlineMedium: type.headlineMedium?.copyWith(
        fontSize: 29,
        height: 1.23,
        letterSpacing: -0.65,
        fontWeight: FontWeight.w800,
      ),
      headlineSmall: type.headlineSmall?.copyWith(
        fontSize: 24,
        height: 1.25,
        letterSpacing: -0.45,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: type.titleLarge?.copyWith(
        fontSize: 20,
        height: 1.3,
        letterSpacing: -0.25,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: type.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        height: 1.4,
      ),
      bodyLarge: type.bodyLarge?.copyWith(height: 1.5, letterSpacing: 0),
      bodyMedium: type.bodyMedium?.copyWith(height: 1.5, letterSpacing: 0),
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant.withValues(alpha: 0.56),
      thickness: 1,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: colors.primary,
      minLeadingWidth: 24,
      horizontalTitleGap: 12,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.primary,
      linearTrackColor: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(6),
    ),
    extensions: [tones],
    scaffoldBackgroundColor: colors.surface,
    appBarTheme: AppBarThemeData(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      titleTextStyle: type.titleLarge?.copyWith(
        color: colors.onSurface,
        fontSize: 20,
        letterSpacing: -0.35,
        fontWeight: FontWeight.w700,
      ),
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: colors.surfaceContainerLowest,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: const StadiumBorder(),
        textStyle: type.labelLarge?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: const StadiumBorder(),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.7)),
        textStyle: type.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: type.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: colors.surfaceContainerLowest,
      indicatorColor: colors.surfaceContainerHigh,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.onSurfaceVariant,
          size: 24,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.onSurfaceVariant,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide.none,
      backgroundColor: colors.surfaceContainer,
      selectedColor: colors.primary,
      checkmarkColor: colors.onPrimary,
      secondarySelectedColor: colors.primary,
      labelStyle: type.labelLarge?.copyWith(
        color: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.onSurface.withValues(alpha: 0.38);
          }
          return states.contains(WidgetState.selected)
              ? colors.onPrimary
              : colors.onSurface;
        }),
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: type.labelLarge?.copyWith(
        fontSize: 13,
        color: colors.onPrimary,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: colors.outlineVariant.withValues(alpha: 0.65),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: colors.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: colors.primary, width: 1.8),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}
