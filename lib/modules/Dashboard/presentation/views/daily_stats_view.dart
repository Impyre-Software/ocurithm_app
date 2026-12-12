import 'package:flutter/material.dart';

import '../../../../core/utils/services_locator.dart';
import '../../data/models/dashboard_model.dart';
import '../../data/repos/dashboard_repo.dart';
import 'dashboard_page.dart';
import 'widgets/dashboard_stats_cards.dart';
import 'widgets/today_appointments_widget.dart';
import 'widgets/today_status_sheet.dart';

/// What is happening today (cycle 7 item 11): no dates, comparisons or money.
class DailyStatsView extends StatelessWidget {
  const DailyStatsView({super.key});

  @override
  Widget build(BuildContext context) {
    return DashboardPage<DashboardModel>(
      title: 'Daily Stats',
      refreshEvery: const Duration(minutes: 1),
      load: (branch, _) => sl<DashboardRepo>().daily(branch: branch),
      builder: (context, data, branch) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardStatsCards(operational: data.operational),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
              child: TodayAppointmentsWidget(
                today: data.operational?.today,
                onStatusTap: (status, label) => showTodayStatusSheet(
                  context,
                  status: status,
                  label: label,
                  branch: branch,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
