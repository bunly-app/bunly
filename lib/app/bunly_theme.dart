import 'package:flutter/material.dart';

const _cream = Color(0xFFFFF7DD);
const _mint = Color(0xFFB4DEBD);
const _teal = Color(0xFF91C4C3);
const _blue = Color(0xFF80A1BA);
const _filledButtonBackground = Color(0xFFE4EEEA);
const _ink = Color(0xFF111E16);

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
    primaryFixed: _mint,
    onPrimaryFixed: _ink,
    primaryFixedDim: Color(0xFF487F80),
    subtleBorder: Color(0xFFD5DCD6),
    skeletonBase: Color(0xFFE5EAE6),
    skeletonHighlight: Color(0xFFF5F7F4),
    statusFreshBg: Color(0xFFEDF2EF),
    statusFreshFg: Color(0xFF41504A),
    statusLearningBg: _teal,
    statusLearningFg: _ink,
    statusReviewBg: Color(0xFFFFDAD6),
    statusReviewFg: Color(0xFF93000A),
    statusMasteredBg: _mint,
    statusMasteredFg: _ink,
  );

  static const dark = BunlyTones(
    // Highlight backgrounds are also used at 35–45% opacity over dark cards.
    primaryFixed: Color(0xFF234632),
    onPrimaryFixed: _mint,
    primaryFixedDim: _blue,
    subtleBorder: Color(0xFF394C3F),
    skeletonBase: Color(0xFF233529),
    skeletonHighlight: Color(0xFF2F4437),
    statusFreshBg: Color(0xFF223328),
    statusFreshFg: Color(0xFFAEC1B3),
    statusLearningBg: Color(0xFF1B393A),
    statusLearningFg: _teal,
    statusReviewBg: Color(0xFF5E1B18),
    statusReviewFg: Color(0xFFFFDAD6),
    statusMasteredBg: Color(0xFF234632),
    statusMasteredFg: _mint,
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
  final base = ColorScheme.fromSeed(seedColor: _teal, brightness: brightness);
  final colors = isDark
      ? base.copyWith(
          primary: _mint,
          onPrimary: _ink,
          // Progress also uses primaryContainer as the learning label color.
          primaryContainer: _teal,
          onPrimaryContainer: _ink,
          secondary: const Color(0xFFBBD0DE),
          onSecondary: const Color(0xFF1E3225),
          secondaryContainer: const Color(0xFF1B393A),
          onSecondaryContainer: _teal,
          tertiary: _cream,
          tertiaryContainer: const Color(0xFFBF9F60),
          onTertiaryContainer: _ink,
          surface: const Color(0xFF0E1711),
          surfaceContainerLowest: const Color(0xFF132018),
          surfaceContainerLow: const Color(0xFF18261D),
          surfaceContainer: const Color(0xFF1D2D23),
          surfaceContainerHigh: const Color(0xFF25382C),
          surfaceContainerHighest: const Color(0xFF2F4437),
          onSurface: const Color(0xFFE3F1E6),
          onSurfaceVariant: const Color(0xFFCDDCD3),
          outline: const Color(0xFF90A69B),
          outlineVariant: const Color(0xFF394C3F),
          error: const Color(0xFFFFB4AB),
          onError: const Color(0xFF690005),
          errorContainer: const Color(0xFF5E1B18),
          onErrorContainer: const Color(0xFFFFDAD6),
        )
      : base.copyWith(
          primary: const Color(0xFF164E39),
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFF23595A),
          onPrimaryContainer: _cream,
          secondary: const Color(0xFF394F5C),
          onSecondary: Colors.white,
          secondaryContainer: _teal,
          onSecondaryContainer: _ink,
          tertiary: const Color(0xFF5B411A),
          tertiaryContainer: const Color(0xFF866423),
          onTertiaryContainer: _cream,
          surface: _cream,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFF5F7F4),
          surfaceContainer: const Color(0xFFEDF2EF),
          surfaceContainerHigh: const Color(0xFFE3EBE8),
          surfaceContainerHighest: const Color(0xFFD6E2DF),
          onSurface: _ink,
          onSurfaceVariant: const Color(0xFF404941),
          outline: const Color(0xFF61716B),
          outlineVariant: const Color(0xFFD5DCD6),
          error: const Color(0xFFBA1A1A),
          onError: Colors.white,
          errorContainer: const Color(0xFFFFDAD6),
          onErrorContainer: const Color(0xFF93000A),
        );
  final tones = isDark ? BunlyTones.dark : BunlyTones.light;
  const buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );

  return ThemeData(
    colorScheme: colors,
    extensions: [tones],
    useMaterial3: true,
    fontFamilyFallback: const ['Noto Sans JP', 'Noto Sans'],
    textTheme: const TextTheme(
      headlineMedium: TextStyle(fontSize: 28, height: 1.5),
      headlineSmall: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
      titleLarge: TextStyle(fontSize: 20, height: 1.4),
      titleMedium: TextStyle(fontSize: 18, height: 1.5),
      bodyLarge: TextStyle(fontSize: 16, height: 1.5),
      bodyMedium: TextStyle(fontSize: 16, height: 1.5),
      // Keep Material's bodySmall until the quota loading row can wrap.
      labelMedium: TextStyle(fontSize: 14),
    ),
    scaffoldBackgroundColor: colors.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      titleTextStyle: TextStyle(
        color: colors.onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: colors.surfaceContainerLowest,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            backgroundColor: _filledButtonBackground,
            foregroundColor: _ink,
            disabledBackgroundColor: colors.surfaceContainerHighest,
            disabledForegroundColor: colors.onSurfaceVariant,
            minimumSize: const Size(48, 52),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: buttonShape,
            textStyle: buttonText,
          ).copyWith(
            side: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.disabled)) return BorderSide.none;
              final focused = states.contains(WidgetState.focused);
              return BorderSide(
                color: focused && isDark ? _cream : _ink,
                width: focused ? 3 : 1,
              );
            }),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: buttonShape,
        side: BorderSide(color: colors.outline),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      backgroundColor: colors.surface,
      indicatorColor: _mint,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? _ink
              : colors.onSurfaceVariant,
          size: 24,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 14,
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
      side: BorderSide(color: colors.outline),
      backgroundColor: colors.surfaceContainer,
      selectedColor: colors.secondaryContainer,
      checkmarkColor: colors.onSecondaryContainer,
      labelStyle: TextStyle(
        color: colors.onSurface,
        fontWeight: FontWeight.w500,
      ),
      secondaryLabelStyle: TextStyle(
        color: colors.onSecondaryContainer,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
