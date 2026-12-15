import 'package:flutter/material.dart';

import '../reports/report_screen.dart';

/// Stock on Hand = the server's stock-summary report (on-hand, available,
/// valuation per item and warehouse), with Low / Out / Negative filters —
/// the same report the web dashboard's "Low Stock Items" figure drills into.
class StockScreen extends StatelessWidget {
  const StockScreen({super.key, this.initialFilter});
  final String? initialFilter;

  @override
  Widget build(BuildContext context) => ReportScreen(
        reportKey: 'stock-summary',
        title: initialFilter == 'LOW' ? 'Low stock' : 'Stock on hand',
        initialQuery: {'stockFilter': ?initialFilter},
      );
}
