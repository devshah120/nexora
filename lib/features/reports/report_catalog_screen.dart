import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/states.dart';
import 'report_repository.dart';
import '../../core/theme/app_icons.dart';
import '../../core/widgets/bars.dart';

/// Reports this user may open (the server filters the catalogue by permission).
class ReportCatalogScreen extends ConsumerStatefulWidget {
  const ReportCatalogScreen({super.key});

  @override
  ConsumerState<ReportCatalogScreen> createState() => _ReportCatalogScreenState();
}

class _ReportCatalogScreenState extends ConsumerState<ReportCatalogScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(reportCatalogProvider);
    return Scaffold(
      appBar: const AppTopBar(title: Text('Reports')),
      body: AsyncView<List<ReportInfo>>(
        value: async,
        onRetry: () => ref.invalidate(reportCatalogProvider),
        builder: (reports) {
          final q = _q.toLowerCase();
          final filtered = reports.where((r) => q.isEmpty || '${r.title} ${r.module} ${r.description}'.toLowerCase().contains(q)).toList();
          final modules = <String, List<ReportInfo>>{};
          for (final r in filtered) {
            modules.putIfAbsent(r.module, () => []).add(r);
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.xxl),
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.xs, AppSpace.gutter, 0), child: SearchField(hint: 'Find a report', onChanged: (v) => setState(() => _q = v))),
              if (filtered.isEmpty) const EmptyState(icon: AppIcons.report, title: 'No reports', message: 'No reports match, or none are enabled for your role.'),
              for (final m in modules.entries) ...[
                SectionHeader(m.key, subtitle: '${m.value.length} report${m.value.length == 1 ? '' : 's'}'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (var i = 0; i < m.value.length; i++) ...[
                        if (i > 0) const Divider(indent: AppSpace.lg + 34 + AppSpace.md),
                        InkWell(
                          onTap: () => context.push('/reports/${m.value[i].key}'),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
                            child: Row(children: [
                              const IconTile.neutral(AppIcons.barChart, size: 34),
                              const SizedBox(width: AppSpace.md),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(m.value[i].title, style: AppText.bodyStrong),
                                  if (m.value[i].description.isNotEmpty) Text(m.value[i].description, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                                ]),
                              ),
                              const Icon(AppIcons.chevronRight, color: AppColors.textTertiary, size: AppIconSize.md),
                            ]),
                          ),
                        ),
                      ],
                    ]),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
