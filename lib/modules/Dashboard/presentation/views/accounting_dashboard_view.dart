import 'package:flutter/material.dart';

import '../../../../core/utils/services_locator.dart';
import '../../../Billing/data/models/billing_models.dart';
import '../../../Billing/presentation/widgets/money_tiles.dart';
import '../../../Finance/presentation/clinic_scoped.dart';
import '../../data/repos/dashboard_repo.dart';
import 'dashboard_page.dart';

/// Money in and money out over a period (cycle 7 item 13); this month by default.
class AccountingDashboardView extends StatelessWidget {
  const AccountingDashboardView({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return ClinicScoped(
      title: 'Accounting Dashboard',
      child: DashboardPage<AccountingDashboard>(
        title: 'Accounting Dashboard',
        withRange: true,
        initialRange:
            DateTimeRange(start: DateTime(now.year, now.month), end: today),
        load: (branch, range) => sl<DashboardRepo>()
            .accounting(from: range!.start, to: range.end, branch: branch),
        builder: (context, data, _) {
          final heading = Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700);
          Widget expense(String key, String label, Color color) {
            final totals = data.expenses[key];
            return MoneyTile(
              label: label,
              value: formatMoney(totals?.amount ?? 0),
              hint: '${totals?.count ?? 0} expenses',
              color: color,
            );
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Income', style: heading),
                const SizedBox(height: 8),
                IncomeTiles(totals: data.income),
                const SizedBox(height: 16),
                Text('Expenses', style: heading),
                const SizedBox(height: 8),
                TileGrid(children: [
                  expense('approved', 'Approved', Colors.green.shade600),
                  expense('pending', 'Pending', Colors.orange.shade800),
                  expense('rejected', 'Rejected', Colors.red.shade600),
                ]),
              ],
            ),
          );
        },
      ),
    );
  }
}
