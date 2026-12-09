import 'package:material_ui/material_ui.dart';

/// MeraBiKE's design tokens: see docs/design-direction.md. Screens use these
/// (through [Brand] and the theme) instead of raw values.
abstract final class Palette {
  /// The brand accent: progress, the main action, the rider's own numbers.
  static const lime = Color(0xFFC8F03C);
  static const onLime = Color(0xFF11140A);

  /// The accent for text and controls on light surfaces, where lime would
  /// be unreadable.
  static const racingGreen = Color(0xFF3B6A0F);

  // Light neutrals: warm, never pure grey.
  static const lightPage = Color(0xFFF4F3EE);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightContainer = Color(0xFFEDECE6);
  static const lightContainerHigh = Color(0xFFE5E4DD);
  static const lightContainerHighest = Color(0xFFDCDBD3);
  static const lightText = Color(0xFF14171A);
  static const lightTextMuted = Color(0xFF5B605C);
  static const lightHairline = Color(0xFFE2E1DA);
  static const lightOutline = Color(0xFFC9C8BF);

  // Dark neutrals: graphite.
  static const darkPage = Color(0xFF0E1011);
  static const darkCard = Color(0xFF16191B);
  static const darkContainer = Color(0xFF1C2023);
  static const darkContainerHigh = Color(0xFF23282B);
  static const darkContainerHighest = Color(0xFF2B3034);
  static const darkText = Color(0xFFECEDEA);
  static const darkTextMuted = Color(0xFFA5ABA6);
  static const darkHairline = Color(0xFF262A2D);
  static const darkOutline = Color(0xFF3A4045);

  // The instrument-cluster panel: graphite in both themes.
  static const clusterTop = Color(0xFF1A1F21);
  static const clusterBottom = Color(0xFF101315);
  static const clusterText = Color(0xFFF2F3EF);
  static const clusterMuted = Color(0xFFA3AAA4);
  static const clusterTrack = Color(0xFF2C3236);

  // How sure a result is, on graphite (the cluster panel, dark mode):
  // amber while rough, mint when good, lime when very good: the result
  // "lights up" as more fuel is measured. Always shown with the accuracy
  // name and the meter's filled segments, never colour alone. Checked with
  // the dataviz validator on #1A1F21 (all pairs: CVD ΔE 10.2, normal 19.9).
  // Light surfaces keep text in ink: on white no three hues stay apart.
  static const accuracyRough = Color(0xFFF7A440);
  static const accuracyGood = Color(0xFF62C29A);
  static const accuracyVeryGood = lime;
}

/// Spacing on a 4-point grid.
abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
  static const huge = 40.0;

  /// The screen's side margin.
  static const screen = 20.0;
}

/// Corner radii.
abstract final class Radii {
  static const chip = 10.0;
  static const input = 14.0;
  static const button = 16.0;
  static const card = 22.0;
  static const hero = 28.0;
}

/// Durations. Everything collapses to zero when the rider has turned
/// animations off in Android's accessibility settings (see [Motion.of]).
abstract final class Motion {
  static const press = Duration(milliseconds: 150);
  static const state = Duration(milliseconds: 250);
  static const enter = Duration(milliseconds: 400);
  static const reveal = Duration(milliseconds: 1400);

  static const enterCurve = Curves.easeOutCubic;
  static const stateCurve = Curves.easeInOutCubic;

  /// False when Android's "Remove animations" is on.
  static bool enabled(BuildContext context) =>
      !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  /// [duration], or zero when animations are off.
  static Duration of(BuildContext context, Duration duration) =>
      enabled(context) ? duration : Duration.zero;
}
