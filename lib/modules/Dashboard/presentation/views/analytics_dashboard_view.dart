import 'package:flutter/material.dart';

import '../../../../core/utils/services_locator.dart';
import '../../data/models/dashboard_model.dart';
import '../../data/repos/dashboard_repo.dart';
import 'dashboard_page.dart';
import 'widgets/dashboard_bottom_widgets.dart';
import 'widgets/dashboard_comparisons.dart';
import 'widgets/examination_types_chart.dart';
import 'widgets/examinations_trend_chart.dart';

/// The highest five by count.
List<ExaminationTypeDistribution> _top(List<ExaminationTypeDistribution> items) =>
    (List.of(items)..sort((a, b) => (b.count ?? 0).compareTo(a.count ?? 0)))
        .take(5)
        .toList();

/// Trends over a chosen period (cycle 7 item 12). Money has its own screen.
class AnalyticsDashboardView extends StatelessWidget {
  const AnalyticsDashboardView({super.key});

  @override
  Widget build(BuildContext context) {
    return DashboardPage<DashboardModel>(
      title: 'Dashboard',
      withRange: true,
      load: (branch, range) => sl<DashboardRepo>()
          .analytics(start: range?.start, end: range?.end, branch: branch),
      builder: (context, data, branch) {
        final analytics = data.analytics;
        final unsourced = analytics?.examinationsWithoutSource ?? 0;
        final showBranches =
            branch == null && (data.scope == 'system' || data.scope == 'clinic');
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardBottomWidgets(analytics: analytics),
              const SizedBox(height: 32),
              ExaminationTypesChart(
                  distribution: _top(analytics?.examinationTypeDistribution ?? [])),
              const SizedBox(height: 32),
              ExaminationTypesChart(
                title: 'Examination Sources',
                subtitle: unsourced > 0
                    ? 'Where appointments come from. $unsourced without a source are not counted.'
                    : 'Where appointments come from',
                distribution: _top(analytics?.examinationSourceDistribution ?? []),
              ),
              const SizedBox(height: 32),
              ExaminationsTrendChart(trends: analytics?.examinationsTrend),
              if (showBranches) ...[
                const SizedBox(height: 32),
                DashboardComparisons(comparisons: data.comparisons),
              ],
            ],
          ),
        );
      },
    );
  }
}
