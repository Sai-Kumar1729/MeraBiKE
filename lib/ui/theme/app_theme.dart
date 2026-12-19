import 'package:material_ui/material_ui.dart';

import '../../engine/engine.dart' show Confidence;
import 'tokens.dart';

/// How sure a result is, as a colour for graphite surfaces (the cluster
/// panel and dark mode): amber, mint, lime. Light surfaces use ink.
Color accuracyColor(Confidence confidence) => switch (confidence) {
  Confidence.low => Palette.accuracyRough,
  Confidence.medium => Palette.accuracyGood,
  Confidence.high => Palette.accuracyVeryGood,
};

/// The brand face for figures and headings. It has no ₹ sign, so Roboto
/// fills that one in.
const brandFont = 'Barlow';
const _fallback = ['Roboto'];

/// Colours the Material scheme has no role for: the cluster panel, the lime
/// accent, and the two attention levels. `Brand.of(context)`.
@immutable
class Brand extends ThemeExtension<Brand> {
  const Brand({
    required this.isDark,
    required this.lime,
    required this.onLime,
    required this.accent,
    required this.page,
    required this.card,
    required this.hairline,
    required this.muted,
    required this.limeTint,
    required this.onLimeTint,
    required this.attention,
    required this.attentionTint,
    required this.caution,
    required this.cautionTint,
    required this.cardShadow,
    required this.heroShadow,
  });

  final bool isDark;

  /// Lime fill, and the text that sits on it.
  final Color lime;
  final Color onLime;

  /// Accent text and icons on the theme's surfaces: racing green on light,
  /// lime on dark.
  final Color accent;

  final Color page;
  final Color card;
  final Color hairline;

  /// Secondary text.
  final Color muted;

  /// A soft lime wash for selected states, and the text on it.
  final Color limeTint;
  final Color onLimeTint;

  /// Unusual results and overdue items: text/icon colour and a tint.
  final Color attention;
  final Color attentionTint;

  /// Due soon: text/icon colour and a tint.
  final Color caution;
  final Color cautionTint;

  final List<BoxShadow> cardShadow;
  final List<BoxShadow> heroShadow;

  static Brand of(BuildContext context) =>
      Theme.of(context).extension<Brand>()!;

  static const light = Brand(
    isDark: false,
    lime: Palette.lime,
    onLime: Palette.onLime,
    accent: Palette.racingGreen,
    page: Palette.lightPage,
    card: Palette.lightCard,
    hairline: Palette.lightHairline,
    muted: Palette.lightTextMuted,
    limeTint: Color(0xFFE9F8C2),
    onLimeTint: Color(0xFF233D05),
    attention: Color(0xFFA9431D),
    attentionTint: Color(0xFFFBE6DC),
    caution: Color(0xFF8A5A00),
    cautionTint: Color(0xFFFBF0D6),
    cardShadow: [
      BoxShadow(color: Color(0x0A14171A), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0F14171A), blurRadius: 24, offset: Offset(0, 8)),
    ],
    heroShadow: [
      BoxShadow(
        color: Color(0x2914171A),
        blurRadius: 30,
        offset: Offset(0, 14),
      ),
    ],
  );

  static const dark = Brand(
    isDark: true,
    lime: Palette.lime,
    onLime: Palette.onLime,
    accent: Palette.lime,
    page: Palette.darkPage,
    card: Palette.darkCard,
    hairline: Palette.darkHairline,
    muted: Palette.darkTextMuted,
    limeTint: Color(0xFF2C3B10),
    onLimeTint: Color(0xFFDDF59A),
    attention: Color(0xFFF4A27E),
    attentionTint: Color(0xFF3D2418),
    caution: Color(0xFFF5C46A),
    cautionTint: Color(0xFF33290F),
    cardShadow: [],
    heroShadow: [],
  );

  @override
  Brand copyWith() => this;

  @override
  Brand lerp(Brand? other, double t) => t < 0.5 || other == null ? this : other;
}

/// Figures: Barlow, with Roboto for ₹. Tabular only where digits must not
/// shift (columns, axes, a counting number).
TextStyle figureStyle(
  double size, {
  FontWeight weight = FontWeight.w700,
  Color? color,
  bool tabular = false,
  double height = 1.0,
  double letterSpacing = -0.5,
}) => TextStyle(
  fontFamily: brandFont,
  fontFamilyFallback: _fallback,
  fontSize: size,
  fontWeight: weight,
  height: height,
  letterSpacing: letterSpacing,
  color: color,
  fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
);

/// Small capitals over a value: "YOUR MILEAGE".
TextStyle eyebrowStyle(Color color) => TextStyle(
  fontSize: 11.5,
  fontWeight: FontWeight.w700,
  letterSpacing: 1.2,
  height: 1.3,
  color: color,
);

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final brand = dark ? Brand.dark : Brand.light;
  final text = dark ? Palette.darkText : Palette.lightText;
  final muted = brand.muted;

  final scheme =
      ColorScheme.fromSeed(
        seedColor: Palette.lime,
        brightness: brightness,
      ).copyWith(
        primary: brand.accent,
        onPrimary: dark ? Palette.onLime : Colors.white,
        primaryContainer: brand.limeTint,
        onPrimaryContainer: brand.onLimeTint,
        secondary: dark ? const Color(0xFFC5CBC6) : const Color(0xFF2B3034),
        onSecondary: dark ? Palette.onLime : Colors.white,
        secondaryContainer: dark
            ? Palette.darkContainerHigh
            : Palette.lightContainer,
        onSecondaryContainer: text,
        tertiary: brand.attention,
        tertiaryContainer: brand.attentionTint,
        onTertiaryContainer: dark
            ? const Color(0xFFFFDCCB)
            : const Color(0xFF5A1E07),
        surface: brand.card,
        onSurface: text,
        onSurfaceVariant: muted,
        surfaceContainerLowest: dark ? Palette.darkPage : Colors.white,
        surfaceContainerLow: brand.card,
        surfaceContainer: dark ? Palette.darkContainer : Palette.lightContainer,
        surfaceContainerHigh: dark
            ? Palette.darkContainerHigh
            : Palette.lightContainerHigh,
        surfaceContainerHighest: dark
            ? Palette.darkContainerHighest
            : Palette.lightContainerHighest,
        outline: dark ? Palette.darkOutline : Palette.lightOutline,
        outlineVariant: brand.hairline,
        surfaceTint: Colors.transparent,
        inverseSurface: dark ? Palette.darkText : const Color(0xFF1C2023),
        onInverseSurface: dark ? Palette.onLime : Palette.darkText,
        inversePrimary: dark ? Palette.racingGreen : Palette.lime,
      );

  final base = ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    useMaterial3: true,
  );
  TextStyle? head(TextStyle? style, double size, [FontWeight? weight]) =>
      style?.copyWith(
        fontFamily: brandFont,
        fontFamilyFallback: _fallback,
        fontSize: size,
        fontWeight: weight ?? FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.15,
      );
  final t = base.textTheme;
  final textTheme = t
      .copyWith(
        displayLarge: head(t.displayLarge, 64, FontWeight.w700),
        displayMedium: head(t.displayMedium, 52, FontWeight.w700),
        displaySmall: head(t.displaySmall, 44, FontWeight.w700),
        headlineLarge: head(t.headlineLarge, 32),
        headlineMedium: head(t.headlineMedium, 28),
        headlineSmall: head(t.headlineSmall, 24),
        titleLarge: head(t.titleLarge, 22),
        titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        bodySmall: t.bodySmall?.copyWith(fontSize: 12.5, height: 1.4),
        bodyMedium: t.bodyMedium?.copyWith(height: 1.45),
        bodyLarge: t.bodyLarge?.copyWith(height: 1.45),
        labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        labelMedium: t.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      )
      .apply(bodyColor: text, displayColor: text);

  final roundedButton = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.button),
  );
  // Component text derives from the typography, so it keeps one family.
  final label = textTheme.labelLarge ?? const TextStyle();
  final buttonText = label.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );

  return base.copyWith(
    scaffoldBackgroundColor: brand.page,
    canvasColor: brand.page,
    textTheme: textTheme,
    extensions: [brand],
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: brand.page,
      foregroundColor: text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: brand.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: dark ? BorderSide(color: brand.hairline) : BorderSide.none,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: dark ? const Color(0xFF121517) : brand.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: brand.limeTint,
      indicatorShape: const StadiumBorder(),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => label.copyWith(
          fontSize: 12,
          letterSpacing: 0.2,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? text : muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? brand.onLimeTint
              : muted,
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Palette.lime,
      foregroundColor: Palette.onLime,
      elevation: dark ? 0 : 3,
      highlightElevation: dark ? 0 : 6,
      extendedTextStyle: buttonText.copyWith(fontWeight: FontWeight.w700),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: roundedButton,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: roundedButton,
        foregroundColor: text,
        side: BorderSide(color: scheme.outline),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: brand.accent,
        shape: roundedButton,
        textStyle: buttonText,
        minimumSize: const Size(48, 44),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: text),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: brand.card,
      selectedColor: brand.limeTint,
      checkmarkColor: brand.onLimeTint,
      side: BorderSide(color: scheme.outline.withValues(alpha: 0.6)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.chip),
      ),
      labelStyle: label.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Palette.darkContainer : const Color(0xFFF7F6F2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.input),
        borderSide: BorderSide(color: brand.hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.input),
        borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.input),
        borderSide: BorderSide(color: brand.accent, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.input),
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.input),
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.error)
              ? scheme.error
              : states.contains(WidgetState.focused)
              ? brand.accent
              : muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF1F2427),
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: Palette.clusterText,
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
      ),
      actionTextColor: Palette.lime,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: brand.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: scheme.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.hero)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: brand.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.hero),
      ),
      titleTextStyle: textTheme.headlineSmall,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: muted,
      titleTextStyle: textTheme.titleMedium,
      subtitleTextStyle: textTheme.bodyMedium?.copyWith(color: muted),
    ),
    dividerTheme: DividerThemeData(color: brand.hairline, thickness: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: brand.accent,
      linearTrackColor: scheme.surfaceContainerHigh,
      circularTrackColor: scheme.surfaceContainerHigh,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? Palette.onLime : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? Palette.lime : null,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: brand.limeTint,
        selectedForegroundColor: brand.onLimeTint,
        side: BorderSide(color: scheme.outline.withValues(alpha: 0.6)),
        textStyle: label.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: const Color(0xFF1F2427),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: textTheme.bodySmall?.copyWith(
        color: Palette.clusterText,
        fontSize: 12,
      ),
    ),
  );
}
