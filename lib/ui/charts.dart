import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import 'format.dart';
import 'theme/tokens.dart';

/// Chart colours from the validated reference palette (dataviz skill),
/// checked against this app's card surfaces (#ffffff light, #16191b dark).
/// Text never uses these: labels use the theme's text colours. The brand
/// lime is not a data colour: it failed colour-blind separation against the
/// status coral, so data stays blue.
class ChartColors {
  const ChartColors._({
    required this.series,
    required this.flagged,
    required this.muted,
    required this.grid,
    required this.axis,
    required this.track,
  });

  /// Single series (categorical slot 1, blue).
  final Color series;

  /// Status "serious": flagged results. Always paired with a hollow shape
  /// and a label, never colour alone.
  final Color flagged;

  /// De-emphasis grey: discarded results.
  final Color muted;
  final Color grid;
  final Color axis;

  /// Meter track: a lighter step of the series ramp.
  final Color track;

  Color get wash => series.withValues(alpha: 0.10);

  static ChartColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;

  static const _light = ChartColors._(
    series: Color(0xFF2A78D6),
    flagged: Color(0xFFF18A59),
    muted: Color(0xFF898781),
    grid: Color(0xFFECEBE5),
    axis: Color(0xFFC9C8BF),
    track: Color(0xFFCDE2FB),
  );

  static const _dark = ChartColors._(
    series: Color(0xFF3987E5),
    flagged: Color(0xFFF18A59),
    muted: Color(0xFF898781),
    grid: Color(0xFF23282B),
    axis: Color(0xFF3A4045),
    track: Color(0xFF104281),
  );
}

/// How a chain result is drawn: filled (counts), hollow (flagged), grey
/// (discarded). Shape plus the key carry the state, not colour alone.
enum _Mark { counts, flagged, discarded }

_Mark _markOf(Chain chain) => switch (chain.status) {
  ChainStatus.flagged => _Mark.flagged,
  ChainStatus.discarded => _Mark.discarded,
  _ => _Mark.counts,
};

/// Clean axis bounds and step for [min]..[max] (about four steps).
({double low, double high, double step}) niceScale(double min, double max) {
  if (max - min < 2) {
    min -= 1;
    max += 1;
  }
  final raw = (max - min) / 4;
  final magnitude = math
      .pow(10, (math.log(raw) / math.ln10).floorToDouble())
      .toDouble();
  final normal = raw / magnitude;
  final step =
      (normal <= 1
          ? 1
          : normal <= 2
          ? 2
          : normal <= 5
          ? 5
          : 10) *
      magnitude;
  return (
    low: (min / step).floorToDouble() * step,
    high: (max / step).ceilToDouble() * step,
    step: step,
  );
}

/// km/L per chain, each with its range, on one axis; the current range as a
/// wash; services as dividers. Tap a point to read it below the chart.
class TrendChart extends StatefulWidget {
  const TrendChart({super.key, required this.series, required this.current});

  final TrendSeries series;
  final OverallEstimate? current;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final points = widget.series.points;
    final selected = (_selected ?? points.length - 1).clamp(
      0,
      points.length - 1,
    );
    final colors = ChartColors.of(context);
    final theme = Theme.of(context);
    final marks = {for (final p in points) _markOf(p)};
    final chain = points[selected];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final layout = _TrendLayout(
              points: points,
              current: widget.current,
              width: constraints.maxWidth,
            );
            return Semantics(
              label:
                  'Mileage trend: ${points.length} results. '
                  'Tap a point to read it.',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => setState(
                  () => _selected = layout.indexAt(details.localPosition.dx),
                ),
                child: CustomPaint(
                  size: Size(constraints.maxWidth, _TrendLayout.height),
                  painter: _TrendPainter(
                    layout: layout,
                    servicesBefore: widget.series.servicesBefore,
                    selected: selected,
                    colors: colors,
                    surface: theme.colorScheme.surfaceContainerLow,
                    text: theme.textTheme.labelSmall!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textDirection: Directionality.of(context),
                    dateLabel: (d) => date(context, d),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          '${date(context, chain.end!.date)} · ${chainMileage(chain)}'
          '${isSingleFigure(chain.confidence) ? ' (range ${bandText(chain.band!)})' : ''}'
          ' · ${litres(chain.litres)} · ${statusLabel(chain)}',
          style: theme.textTheme.bodyMedium,
        ),
        if (marks.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              for (final mark in _Mark.values)
                if (marks.contains(mark)) _Key(mark: mark, colors: colors),
            ],
          ),
        ],
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.mark, required this.colors});

  final _Mark mark;
  final ChartColors colors;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surfaceContainerLow;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: const Size(14, 14),
          painter: _KeyPainter(mark, colors, surface),
        ),
        const SizedBox(width: 6),
        Text(switch (mark) {
          _Mark.counts => 'Counts toward your mileage',
          _Mark.flagged => 'Unusual',
          _Mark.discarded => 'Ignored',
        }, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _KeyPainter extends CustomPainter {
  _KeyPainter(this.mark, this.colors, this.surface);

  final _Mark mark;
  final ChartColors colors;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) =>
      _paintDot(canvas, size.center(Offset.zero), mark, colors, surface);

  @override
  bool shouldRepaint(_KeyPainter old) =>
      old.mark != mark || old.colors != colors || old.surface != surface;
}

/// The dot for one result: an 8px mark inside a 2px ring of the surface.
void _paintDot(
  Canvas canvas,
  Offset at,
  _Mark mark,
  ChartColors colors,
  Color surface,
) {
  canvas.drawCircle(at, 6, Paint()..color = surface);
  switch (mark) {
    case _Mark.counts:
      canvas.drawCircle(at, 4, Paint()..color = colors.series);
    case _Mark.flagged:
      canvas.drawCircle(
        at,
        3.5,
        Paint()
          ..color = colors.flagged
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    case _Mark.discarded:
      canvas.drawCircle(at, 4, Paint()..color = colors.muted);
  }
}

class _TrendLayout {
  _TrendLayout({
    required this.points,
    required this.current,
    required double width,
  }) : plot = Rect.fromLTRB(40, 20, width - 8, height - 26) {
    final values = <double>[
      for (final p in points) ...[p.band!.low, p.band!.high ?? p.kmpl! * 1.2],
      if (current case final c?) ...[c.band.low, c.band.high ?? c.kmpl * 1.2],
    ];
    scale = niceScale(values.reduce(math.min), values.reduce(math.max));
  }

  /// Plot plus the x-axis label band, so nothing is clipped.
  static const height = 240.0;

  final List<Chain> points;
  final OverallEstimate? current;
  final Rect plot;
  late final ({double low, double high, double step}) scale;

  double get slot => plot.width / points.length;
  double xOf(int i) => plot.left + slot * (i + 0.5);
  double yOf(double kmpl) =>
      plot.bottom - (kmpl - scale.low) / (scale.high - scale.low) * plot.height;

  /// The whole slot is the hit target (always wider than 24px here).
  int indexAt(double x) =>
      ((x - plot.left) / slot).floor().clamp(0, points.length - 1);
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.layout,
    required this.servicesBefore,
    required this.selected,
    required this.colors,
    required this.surface,
    required this.text,
    required this.textDirection,
    required this.dateLabel,
  });

  final _TrendLayout layout;
  final List<int> servicesBefore;
  final int selected;
  final ChartColors colors;
  final Color surface;
  final TextStyle text;
  final TextDirection textDirection;
  final String Function(DateTime) dateLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = layout.plot;
    final hairline = Paint()
      ..color = colors.grid
      ..strokeWidth = 1;

    // Gridlines and y ticks (km/L).
    final scale = layout.scale;
    for (var v = scale.low; v <= scale.high + 1e-9; v += scale.step) {
      final y = layout.yOf(v);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), hairline);
      _label(canvas, v.toStringAsFixed(0), Offset(plot.left - 6, y), 1, 0.5);
    }
    _label(canvas, 'km/L', Offset(plot.left - 6, plot.top - 18), 1, 0);

    // The current range: a wash, a 2px line, and a direct label.
    final current = layout.current;
    if (current != null) {
      final top = layout.yOf(current.band.high ?? scale.high);
      final bottom = layout.yOf(current.band.low);
      canvas.drawRect(
        Rect.fromLTRB(plot.left, top, plot.right, bottom),
        Paint()..color = colors.wash,
      );
      final y = layout.yOf(current.kmpl);
      canvas.drawLine(
        Offset(plot.left, y),
        Offset(plot.right, y),
        Paint()
          ..color = colors.series
          ..strokeWidth = 2,
      );
      _label(
        canvas,
        'Now ${mileageFigure(current.kmpl, current.band, current.confidence)}',
        Offset(plot.right, top - 2),
        1,
        1,
      );
    }

    // Services: a divider between the results before and after.
    final divider = Paint()
      ..color = colors.axis
      ..strokeWidth = 1;
    for (final index in servicesBefore) {
      final x = plot.left + layout.slot * index;
      canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), divider);
      _label(canvas, 'Service', Offset(x + 3, plot.top), 0, 0);
    }

    // Results: the range as a soft rounded bar, the estimate as a dot.
    final half = math.min(5.0, layout.slot * 0.25);
    for (var i = 0; i < layout.points.length; i++) {
      final chain = layout.points[i];
      final mark = _markOf(chain);
      final x = layout.xOf(i);
      final band = chain.band!;
      final color = switch (mark) {
        _Mark.counts => colors.series,
        _Mark.flagged => colors.flagged,
        _Mark.discarded => colors.muted,
      };
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            x - half,
            layout.yOf(band.high ?? scale.high),
            x + half,
            layout.yOf(band.low),
          ),
          Radius.circular(half),
        ),
        Paint()..color = color.withValues(alpha: 0.4),
      );
      final at = Offset(x, layout.yOf(chain.kmpl!));
      if (i == selected) {
        canvas.drawCircle(
          at,
          9,
          Paint()
            ..color = text.color!
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
      _paintDot(canvas, at, mark, colors, surface);
    }

    // Baseline and dates: first, last and the selected one.
    canvas.drawLine(
      Offset(plot.left, plot.bottom),
      Offset(plot.right, plot.bottom),
      Paint()
        ..color = colors.axis
        ..strokeWidth = 1,
    );
    final n = layout.points.length;
    final shown = n <= 4
        ? {for (var i = 0; i < n; i++) i}
        : {0, n - 1, selected};
    for (final i in shown) {
      final x = layout.xOf(i);
      final anchor = n == 1
          ? 0.5
          : i == 0
          ? 0.0
          : i == n - 1
          ? 1.0
          : 0.5;
      _label(
        canvas,
        dateLabel(layout.points[i].end!.date),
        Offset(x, plot.bottom + 6),
        anchor,
        0,
      );
    }
  }

  /// Draws [value] with its anchor point (ax, ay in 0..1 of the text box)
  /// at [at].
  void _label(Canvas canvas, String value, Offset at, double ax, double ay) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: text),
      textDirection: textDirection,
    )..layout();
    painter.paint(canvas, at - Offset(painter.width * ax, painter.height * ay));
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.layout != layout ||
      old.selected != selected ||
      old.colors != colors ||
      old.surface != surface ||
      old.text != text;
}

/// Fuel spend per calendar month, oldest to newest, as columns from a zero
/// baseline. The selected month (the latest, until another is tapped) is
/// labelled with its figure; every figure is also in the list below the
/// chart.
class MonthColumns extends StatefulWidget {
  const MonthColumns({
    super.key,
    required this.months,
    this.onTap,
    this.description = 'Fuel spend by month',
    this.hint = 'Tap a month to read it.',
  });

  /// (label, rupees), oldest first. Empty months have 0. Also weeks or
  /// days when drilling down.
  final List<(String, double)> months;

  /// Called with the column tapped (to drill down).
  final ValueChanged<int>? onTap;

  /// What the chart shows, and what a tap does, for screen readers.
  final String description;
  final String hint;

  @override
  State<MonthColumns> createState() => _MonthColumnsState();
}

class _MonthColumnsState extends State<MonthColumns> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final months = widget.months;
    final selected = (_selected ?? months.length - 1).clamp(
      0,
      months.length - 1,
    );
    final theme = Theme.of(context);
    final colors = ChartColors.of(context);
    final most = months.fold(0.0, (m, e) => math.max(m, e.$2));
    final scale = niceScale(0, most <= 0 ? 100 : most);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const left = 44.0;
        final slot = (width - left) / months.length;
        return Semantics(
          label:
              '${widget.description}, ${months.length} columns. '
              '${widget.hint}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              final index = ((d.localPosition.dx - left) / slot).floor().clamp(
                0,
                months.length - 1,
              );
              setState(() => _selected = index);
              widget.onTap?.call(index);
            },
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: Motion.enabled(context) ? 0 : 1, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) => CustomPaint(
                size: Size(width, 200),
                painter: _ColumnsPainter(
                  months: months,
                  selected: selected,
                  scale: (low: 0, high: scale.high, step: scale.step),
                  grow: t,
                  colors: colors,
                  text: theme.textTheme.labelSmall!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  strong: theme.textTheme.labelMedium!.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                  left: left,
                  textDirection: Directionality.of(context),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ColumnsPainter extends CustomPainter {
  _ColumnsPainter({
    required this.months,
    required this.selected,
    required this.scale,
    required this.grow,
    required this.colors,
    required this.text,
    required this.strong,
    required this.left,
    required this.textDirection,
  });

  final List<(String, double)> months;
  final int selected;
  final ({double low, double high, double step}) scale;
  final double grow;
  final ChartColors colors;
  final TextStyle text;
  final TextStyle strong;
  final double left;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(left, 22, size.width, size.height - 22);
    double yOf(double v) => plot.bottom - v / scale.high * plot.height;
    final grid = Paint()
      ..color = colors.grid
      ..strokeWidth = 1;
    for (var v = scale.step; v <= scale.high + 1e-9; v += scale.step) {
      final y = yOf(v);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      _label(
        canvas,
        '₹${groupedInt(v.round())}',
        Offset(left - 6, y),
        1,
        0.5,
        text,
      );
    }
    final slot = plot.width / months.length;
    final barWidth = math.min(24.0, slot * 0.55);
    for (final (i, (label, rupees)) in months.indexed) {
      final cx = plot.left + slot * (i + 0.5);
      final top = yOf(rupees * grow);
      if (rupees > 0) {
        final rect = Rect.fromLTRB(
          cx - barWidth / 2,
          math.min(top, plot.bottom - 4),
          cx + barWidth / 2,
          plot.bottom,
        );
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rect,
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          Paint()
            ..color = i == selected
                ? colors.series
                : colors.series.withValues(alpha: 0.45),
        );
      }
      _label(
        canvas,
        label,
        Offset(cx, plot.bottom + 6),
        0.5,
        0,
        i == selected ? strong : text,
      );
      if (i == selected) {
        _label(
          canvas,
          '₹${groupedInt(rupees.round())}',
          Offset(cx, top - 4),
          0.5,
          1,
          strong,
        );
      }
    }
    canvas.drawLine(
      Offset(plot.left, plot.bottom),
      Offset(plot.right, plot.bottom),
      Paint()
        ..color = colors.axis
        ..strokeWidth = 1,
    );
  }

  void _label(
    Canvas canvas,
    String value,
    Offset at,
    double ax,
    double ay,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: textDirection,
    )..layout();
    painter.paint(canvas, at - Offset(painter.width * ax, painter.height * ay));
  }

  @override
  bool shouldRepaint(_ColumnsPainter old) =>
      old.selected != selected ||
      old.grow != grow ||
      old.colors != colors ||
      old.months != months;
}

/// One row of a meter list: name, an aligned bar, and the figure.
class MeterRow extends StatelessWidget {
  const MeterRow({
    super.key,
    required this.label,
    required this.fraction,
    required this.value,
  });

  final String label;
  final double fraction;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = ChartColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 76, child: Text(label, style: textTheme.bodyMedium)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 8,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: colors.track),
                    FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: fraction.clamp(0.0, 1.0),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.series,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 84,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: textTheme.bodyMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ranges on one shared axis, one row each, so overlap is visible.
class RangeRows extends StatelessWidget {
  const RangeRows({super.key, required this.rows});

  /// (label, estimate)
  final List<(String, OverallEstimate)> rows;

  @override
  Widget build(BuildContext context) {
    final values = [
      for (final (_, e) in rows) ...[e.band.low, e.band.high ?? e.kmpl * 1.2],
    ];
    final scale = niceScale(values.reduce(math.min), values.reduce(math.max));
    final theme = Theme.of(context);
    final colors = ChartColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, estimate) in rows) ...[
          Text(
            '$label: ${estimateMileage(estimate)}'
            '${isSingleFigure(estimate.confidence) ? ' (range ${bandText(estimate.band)})' : ''}'
            ' · accuracy: ${accuracyLabel(estimate.confidence).toLowerCase()} · '
            '${litres(estimate.litres)}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          CustomPaint(
            size: const Size(double.infinity, 16),
            painter: _RangePainter(
              estimate: estimate,
              scale: scale,
              colors: colors,
              surface: theme.colorScheme.surfaceContainerLow,
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${scale.low.toStringAsFixed(0)} km/L',
              style: theme.textTheme.labelSmall,
            ),
            Text(
              '${scale.high.toStringAsFixed(0)} km/L',
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
      ],
    );
  }
}

class _RangePainter extends CustomPainter {
  _RangePainter({
    required this.estimate,
    required this.scale,
    required this.colors,
    required this.surface,
  });

  final OverallEstimate estimate;
  final ({double low, double high, double step}) scale;
  final ChartColors colors;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    double xOf(double v) =>
        (v - scale.low) / (scale.high - scale.low) * (size.width - 12) + 6;
    final y = size.height / 2;
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..color = colors.grid
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      Offset(xOf(estimate.band.low), y),
      Offset(xOf(estimate.band.high ?? scale.high), y),
      Paint()
        ..color = colors.series
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    _paintDot(
      canvas,
      Offset(xOf(estimate.kmpl), y),
      _Mark.counts,
      colors,
      surface,
    );
  }

  @override
  bool shouldRepaint(_RangePainter old) =>
      old.estimate != estimate || old.colors != colors || old.scale != scale;
}
