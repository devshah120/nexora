import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/cards.dart';
import '../../features/dashboard/data/dashboard_models.dart';

/// Renders a server chart definition (bar / groupedBar / line / donut / hbar).
/// Values are only used for geometry; axis labels are abbreviated counts.
class DashChartView extends StatelessWidget {
  const DashChartView({super.key, required this.chart, this.onPointTap});
  final DashChart chart;
  final void Function(ChartPoint point)? onPointTap;

  /// Series take the app's chart palette in order (the legend names them),
  /// so every chart in the app shares one colour language.
  Color _color(int i, String hex) => AppColors.chart[i % AppColors.chart.length];

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md + 2, AppSpace.lg, AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(chart.title, style: AppText.bodyStrong)),
        if (chart.series.length > 1) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.md, runSpacing: 4, children: [
            for (var i = 0; i < chart.series.length; i++)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: _color(i, chart.series[i].color), borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 6),
                Text(chart.series[i].name, style: AppText.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
              ]),
          ]),
        ],
        const SizedBox(height: AppSpace.md),
        if (chart.isEmpty)
          SizedBox(
            height: 120,
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(AppIcons.barChart, size: AppIconSize.lg, color: AppColors.borderStrong),
                const SizedBox(height: AppSpace.sm),
                Text(chart.emptyMessage ?? 'Nothing to show for this period.', style: AppText.secondary, textAlign: TextAlign.center),
              ]),
            ),
          )
        else
          // Horizontal bars size to their rows; plotted charts get a fixed canvas.
          chart.type == 'hbar' ? _body(context) : SizedBox(height: 190, child: _body(context)),
      ]),
    );
  }

  Widget _body(BuildContext context) {
    final d = AppMotion.of(context, AppMotion.chart);
    return Semantics(
      label: _summary(),
      child: RepaintBoundary(
        child: switch (chart.type) {
          'line' => _line(d),
          'donut' => _donut(d),
          'hbar' => _hbar(d),
          _ => _bars(d),
        },
      ),
    );
  }

  /// Screen-reader summary: each series' points as label and value.
  String _summary() {
    final b = StringBuffer(chart.title);
    for (final s in chart.series) {
      b.write('. ${s.name}: ');
      b.write(s.points.map((p) => '${p.label} ${_abbr(p.value)}').join(', '));
    }
    return b.toString();
  }

  static String _abbr(double v) {
    final a = v.abs();
    if (a >= 1e7) return '${(v / 1e7).toStringAsFixed(1)}Cr';
    if (a >= 1e5) return '${(v / 1e5).toStringAsFixed(1)}L';
    if (a >= 1e3) return '${(v / 1e3).toStringAsFixed(0)}K';
    return v.toStringAsFixed(0);
  }

  double get _max {
    var m = 0.0;
    for (final s in chart.series) {
      for (final p in s.points) {
        m = math.max(m, p.value);
      }
    }
    return m <= 0 ? 1 : m * 1.15;
  }

  List<String> get _labels => chart.series.isEmpty ? const [] : chart.series.first.points.map((p) => p.label).toList();

  FlTitlesData _titles({bool left = true}) => FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: left,
            reservedSize: 40,
            interval: _max / 4,
            getTitlesWidget: (v, meta) => v == 0 || v >= _max * 0.99 ? const SizedBox.shrink() : SideTitleWidget(meta: meta, child: Text(_abbr(v), style: AppText.caption.copyWith(fontSize: 10.5))),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 26,
            getTitlesWidget: (v, meta) {
              final i = v.round();
              final labels = _labels;
              if (i < 0 || i >= labels.length || v != i.toDouble()) return const SizedBox.shrink();
              // Thin out crowded axes.
              final step = (labels.length / 6).ceil();
              if (i % step != 0) return const SizedBox.shrink();
              return SideTitleWidget(meta: meta, child: Text(labels[i], style: AppText.caption.copyWith(fontSize: 10.5), maxLines: 1));
            },
          ),
        ),
      );

  FlGridData get _grid => FlGridData(drawVerticalLine: false, horizontalInterval: _max / 4, getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.divider, strokeWidth: 1, dashArray: [3, 4]));

  Widget _bars(Duration d) {
    final n = _labels.length;
    final seriesCount = chart.series.length;
    final width = math.max(4.0, math.min(18.0, 220 / math.max(1, n * seriesCount)));
    return BarChart(duration: d, curve: AppMotion.emphasized, BarChartData(
      maxY: _max,
      gridData: _grid,
      borderData: FlBorderData(show: false),
      titlesData: _titles(),
      barTouchData: BarTouchData(
        touchCallback: (event, res) {
          if (onPointTap == null || !event.isInterestedForInteractions || event is! FlTapUpEvent) return;
          final spot = res?.spot;
          if (spot == null) return;
          onPointTap!(chart.series[spot.touchedRodDataIndex].points[spot.touchedBarGroupIndex]);
        },
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (_) => AppColors.navy,
          tooltipBorderRadius: AppRadius.control,
          tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          getTooltipItem: (group, gi, rod, ri) => BarTooltipItem('${chart.series[ri].name}\n${_abbr(rod.toY)}', AppText.caption.copyWith(color: Colors.white)),
        ),
      ),
      barGroups: [
        for (var i = 0; i < n; i++)
          BarChartGroupData(x: i, barsSpace: 3, barRods: [
            for (var s = 0; s < seriesCount; s++)
              BarChartRodData(
                toY: i < chart.series[s].points.length ? chart.series[s].points[i].value : 0,
                color: _color(s, chart.series[s].color),
                width: width,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                backDrawRodData: BackgroundBarChartRodData(show: seriesCount == 1, toY: _max, color: AppColors.surfaceSunken.withValues(alpha: 0.6)),
              ),
          ]),
      ],
    ));
  }

  Widget _line(Duration d) {
    return LineChart(duration: d, curve: AppMotion.emphasized, LineChartData(
      maxY: _max,
      minY: 0,
      gridData: _grid,
      borderData: FlBorderData(show: false),
      titlesData: _titles(),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => AppColors.navy,
          tooltipBorderRadius: AppRadius.control,
          getTooltipItems: (spots) => [for (final s in spots) LineTooltipItem('${chart.series[s.barIndex].name}\n${_abbr(s.y)}', AppText.caption.copyWith(color: Colors.white))],
        ),
      ),
      lineBarsData: [
        for (var s = 0; s < chart.series.length; s++)
          LineChartBarData(
            spots: [for (var i = 0; i < chart.series[s].points.length; i++) FlSpot(i.toDouble(), chart.series[s].points[i].value)],
            isCurved: true,
            curveSmoothness: 0.25,
            preventCurveOverShooting: true,
            color: _color(s, chart.series[s].color),
            barWidth: 2.2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: s == 0,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_color(s, chart.series[s].color).withValues(alpha: 0.16), _color(s, chart.series[s].color).withValues(alpha: 0)],
              ),
            ),
          ),
      ],
    ));
  }

  Widget _donut(Duration d) {
    final points = chart.series.isEmpty ? const <ChartPoint>[] : chart.series.first.points;
    final total = points.fold<double>(0, (a, p) => a + p.value);
    return Row(children: [
      SizedBox(
        width: 150,
        child: PieChart(duration: d, curve: AppMotion.emphasized, PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: 42,
          sections: [
            for (var i = 0; i < points.length; i++)
              if (points[i].value > 0) PieChartSectionData(value: points[i].value, color: AppColors.chart[i % AppColors.chart.length], radius: 22, showTitle: false),
          ],
        )),
      ),
      const SizedBox(width: AppSpace.lg),
      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < points.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: AppColors.chart[i % AppColors.chart.length], borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 6),
                Expanded(child: Text(points[i].label, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(total == 0 ? '0%' : '${(points[i].value / total * 100).round()}%', style: AppText.caption.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
              ]),
            ),
        ]),
      ),
    ]);
  }

  Widget _hbar(Duration d) {
    final points = chart.series.isEmpty ? const <ChartPoint>[] : chart.series.first.points;
    final max = points.fold<double>(0, (a, p) => math.max(a, p.value));
    final color = _color(0, chart.series.isEmpty ? '' : chart.series.first.color);
    return Column(children: [
      for (final p in points)
        InkWell(
          onTap: onPointTap == null || p.href == null ? null : () => onPointTap!(p),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(width: 110, child: Text(p.label, style: AppText.caption.copyWith(color: AppColors.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, c) => Align(
                    alignment: Alignment.centerLeft,
                    child: Stack(children: [
                      Container(height: 12, decoration: BoxDecoration(color: AppColors.surfaceSunken, borderRadius: BorderRadius.circular(6))),
                      TweenAnimationBuilder<double>(
                        duration: d,
                        curve: AppMotion.emphasized,
                        tween: Tween(begin: 0, end: max <= 0 ? 0 : math.max(4, c.maxWidth * (p.value / max))),
                        builder: (_, w, _) => Container(height: 12, width: w, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6))),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              SizedBox(width: 48, child: Text(_abbr(p.value), textAlign: TextAlign.right, style: AppText.caption.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary))),
            ]),
          ),
        ),
    ]);
  }
}
