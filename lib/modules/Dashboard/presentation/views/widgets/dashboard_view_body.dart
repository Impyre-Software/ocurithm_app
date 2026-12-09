import 'package:flutter/material.dart';
import '../../../../../core/Network/shared.dart';
import '../../../../../core/utils/capability_keys.dart';
import '../../../../Finance/data/finance_models.dart';
import '../../../../Finance/data/finance_repo.dart';
import 'dashboard_money_section.dart';
import 'today_status_sheet.dart';
import '../../../data/models/dashboard_model.dart';
import '../../manager/dashboard_cubit.dart';
import 'dashboard_stats_cards.dart';
import 'today_appointments_widget.dart';
import 'examination_types_chart.dart';
import 'examinations_trend_chart.dart';
import 'dashboard_comparisons.dart';
import 'dashboard_bottom_widgets.dart';

import 'dashboard_shimmer.dart';

class DashboardViewBody extends StatelessWidget {
  final DashboardModel? dashboardData;
  final bool isLoading;
  final DashboardCubit cubit;

  const DashboardViewBody({
    super.key,
    this.dashboardData,
    this.isLoading = false,
    required this.cubit,
  });

  bool get _canPickBranch {
    final capabilities = CacheHelper.getStringList(key: "capabilities");
    return capabilities.contains(CapabilityKeys.manageCapability) ||
        capabilities.contains(CapabilityKeys.viewAllBranchesAccounting);
  }

  /// Branch dropdown and the compare toggle (cycle 6 item 4).
  Widget _filters(BuildContext context) {
    if (!_canPickBranch) return const SizedBox.shrink();
    final state = cubit.state;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: FutureBuilder<List<Option>>(
        future: FinanceRepo().branches().catchError((Object _) => <Option>[]),
        builder: (context, snapshot) {
          final branches = snapshot.data ?? const <Option>[];
          return Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: branches.any((b) => b.id == state.branch) ? state.branch : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Branch', border: OutlineInputBorder(), isDense: true),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('All branches')),
                    ...branches.map((b) => DropdownMenuItem<String?>(value: b.id, child: Text(b.name))),
                  ],
                  onChanged: (id) => cubit.add(id == null
                      ? GetDashboardEvent(clearBranch: true, compare: state.compare)
                      : GetDashboardEvent(branch: id, compare: false)),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  const Text('Compare', style: TextStyle(fontSize: 11)),
                  Switch(
                    value: state.compare && state.branch == null,
                    onChanged: state.branch != null
                        ? null
                        : (value) => cubit.add(GetDashboardEvent(compare: value)),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _branchComparison() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Branch comparison',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        for (final b in dashboardData!.branchSeries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '${b.branchName}: today ${b.todayTotal} · examined ${b.examined} · cancelled ${b.cancelled} · examinations ${b.examinations}',
              style: const TextStyle(fontSize: 13),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const DashboardShimmer();
    }

    if (dashboardData == null) {
      return RefreshIndicator(
        onRefresh: () async {
          cubit.add(GetDashboardEvent());
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.analytics_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text("No Data Available", style: TextStyle(color: Colors.grey, fontSize: 18)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        cubit.add(GetDashboardEvent());
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _filters(context),
            DashboardStatsCards(operational: dashboardData!.operational),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 32),
                  TodayAppointmentsWidget(
                    today: dashboardData!.operational?.today,
                    onStatusTap: (status, label) => showTodayStatusSheet(
                      context,
                      status: status,
                      label: label,
                      branch: cubit.state.branch,
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (dashboardData!.canSeeMoney) ...[
                    DashboardMoneySection(
                      start: cubit.state.startDate,
                      end: cubit.state.endDate,
                      branch: cubit.state.branch,
                      compare: cubit.state.compare,
                    ),
                    const SizedBox(height: 32),
                  ],
                  if (dashboardData!.branchSeries.isNotEmpty) ...[
                    _branchComparison(),
                    const SizedBox(height: 32),
                  ],
                  ExaminationTypesChart(
                      distribution: dashboardData!
                          .analytics?.examinationTypeDistribution),
                  const SizedBox(height: 32),
                  ExaminationsTrendChart(
                      trends: dashboardData!.analytics?.examinationsTrend),
                  const SizedBox(height: 32),
                  DashboardComparisons(comparisons: dashboardData!.comparisons),
                  const SizedBox(height: 32),
                  DashboardBottomWidgets(analytics: dashboardData!.analytics),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
