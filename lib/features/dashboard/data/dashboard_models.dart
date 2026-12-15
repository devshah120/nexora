import '../../../core/utils/json.dart';

/// `src/lib/analytics/types.ts`. A KPI's value is already formatted by the
/// server (money as a plain decimal string); `kind` says how to show it.
class Kpi {
  const Kpi({required this.key, required this.label, required this.value, required this.kind, this.href, this.tone, this.hint});
  final String key;
  final String label;
  final String value;

  /// money | count | quantity | percent
  final String kind;
  final String? href;

  /// neutral | good | warn | bad
  final String? tone;
  final String? hint;

  factory Kpi.fromJson(Json j) => Kpi(
        key: j.str('key'),
        label: j.str('label'),
        value: j.str('value', '0'),
        kind: j.str('kind', 'count'),
        href: j.strOrNull('href'),
        tone: j.strOrNull('tone'),
        hint: j.strOrNull('hint'),
      );
}

class ChartPoint {
  const ChartPoint(this.label, this.value, this.href);
  final String label;

  /// Plot position only. Figures shown as text always come from strings.
  final double value;
  final String? href;
}

class ChartSeries {
  const ChartSeries(this.name, this.color, this.points);
  final String name;
  final String color;
  final List<ChartPoint> points;
}

class DashChart {
  const DashChart({required this.key, required this.title, required this.type, required this.series, required this.valueKind, this.emptyMessage});
  final String key;
  final String title;

  /// bar | groupedBar | line | donut | hbar
  final String type;
  final List<ChartSeries> series;
  final String valueKind;
  final String? emptyMessage;

  bool get isEmpty => series.every((s) => s.points.every((p) => p.value == 0));

  factory DashChart.fromJson(Json j) => DashChart(
        key: j.str('key'),
        title: j.str('title'),
        type: j.str('type', 'bar'),
        valueKind: j.str('valueKind', 'money'),
        emptyMessage: j.strOrNull('emptyMessage'),
        series: j
            .list('series')
            .map((s) => ChartSeries(
                  s.str('name'),
                  s.str('color'),
                  s.list('points').map((p) => ChartPoint(p.str('label'), p.number('value').toDouble(), p.strOrNull('href'))).toList(),
                ))
            .toList(),
      );
}

class Insight {
  const Insight({required this.key, required this.headline, required this.detail, required this.tone, this.actionLabel, this.actionHref});
  final String key;
  final String headline;
  final String detail;
  final String tone;
  final String? actionLabel;
  final String? actionHref;

  factory Insight.fromJson(Json j) {
    final action = j.objOrNull('action');
    return Insight(key: j.str('key'), headline: j.str('headline'), detail: j.str('detail'), tone: j.str('tone', 'neutral'), actionLabel: action?.str('label'), actionHref: action?.str('href'));
  }
}

class DashboardData {
  const DashboardData({required this.periodLabel, required this.kpis, required this.charts, required this.insights, required this.caveats, required this.generatedAt});
  final String periodLabel;
  final Map<String, Kpi> kpis;
  final List<DashChart> charts;
  final List<Insight> insights;
  final List<String> caveats;
  final DateTime? generatedAt;

  Kpi? operator [](String key) => kpis[key];

  factory DashboardData.fromJson(Json j) => DashboardData(
        periodLabel: j.obj('period').str('label'),
        kpis: {for (final k in j.list('kpis').map(Kpi.fromJson)) k.key: k},
        charts: j.list('charts').map(DashChart.fromJson).toList(),
        insights: j.list('insights').map(Insight.fromJson).toList(),
        caveats: j.strings('caveats'),
        generatedAt: j.date('generatedAt'),
      );
}

/// `analyticsQuerySchema.period`.
enum DashPeriod {
  today('today', 'Today'),
  week('week', 'This week'),
  month('month', 'This month'),
  quarter('quarter', 'Quarter'),
  year('year', 'This year');

  const DashPeriod(this.key, this.label);
  final String key;
  final String label;
}
