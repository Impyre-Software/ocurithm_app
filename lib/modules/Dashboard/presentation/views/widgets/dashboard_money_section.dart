import 'package:flutter/material.dart';

import '../../../../../core/Network/shared.dart';
import '../../../../Finance/presentation/clinic_scoped.dart';
import '../../../../Finance/presentation/finance_widgets.dart';
import '../../../data/dashboard_extras.dart';

String _egp(num value) => '${value.toStringAsFixed(value % 1 == 0 ? 0 : 2)} EGP';

/// Money cards, today's in/out, a daily bars chart and breakdowns (cycle 6 item 1).
class DashboardMoneySection extends StatefulWidget {
  const DashboardMoneySection({
    super.key,
    this.start,
    this.end,
    this.branch,
    this.compare = false,
  });

  final DateTime? start;
  final DateTime? end;
  final String? branch;
  final bool compare;

  @override
  State<DashboardMoneySection> createState() => _DashboardMoneySectionState();
}

class _DashboardMoneySectionState extends State<DashboardMoneySection> {
  late String? _clinic = CacheHelper.getUser("user")?.clinic?.id;

  @override
  Widget build(BuildContext context) {
    if (!isCrossClinicUser) return _figures(null);

    // The figures belong to one clinic: the chosen branch's, else the picked one.
    return FutureBuilder(
      future: BranchOptions.load(),
      builder: (context, snapshot) {
        final branchClinic = snapshot.data
            ?.where((b) => b.id == widget.branch)
            .firstOrNull
            ?.subtitle;
        final clinic = branchClinic ?? _clinic;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClinicField(
              value: clinic,
              enabled: branchClinic == null,
              onChanged: (value) => setState(() => _clinic = value),
            ),
            const SizedBox(height: 12),
            if (clinic == null)
              const Text('Choose a clinic to see its money.')
            else
              _figures(clinic),
          ],
        );
      },
    );
  }

  Widget _figures(String? clinic) {
    final start = widget.start;
    final end = widget.end;
    final branch = widget.branch;
    final compare = widget.compare;
    return FutureBuilder<DashboardMoney>(
      key: ValueKey('$start-$end-$branch-$compare-$clinic'),
      future: DashboardExtrasRepo().money(
          start: start, end: end, branch: branch, compare: compare, clinic: clinic),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Text(snapshot.error.toString().replaceFirst('Exception: ', ''),
              style: const TextStyle(color: Colors.red));
        }
        return _Body(money: snapshot.data!, compare: compare && branch == null);
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.money, required this.compare});

  final DashboardMoney money;
  final bool compare;

  Widget _card(BuildContext context, String title, num value, {Color? color}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: (MediaQuery.of(context).size.width - 24 * 2 - 12) / 2,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(),
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 4),
          Text(_egp(value),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _breakdown(String title, List<({String name, num amount, num? count})> rows) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          if (rows.isEmpty)
            const Text('No data in this period.', style: TextStyle(color: Colors.grey, fontSize: 12))
          else
            ...rows.take(8).map((row) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                          child: Text(row.count == null ? row.name : '${row.name} · ${row.count}',
                              overflow: TextOverflow.ellipsis)),
                      Text(_egp(row.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  /// Daily bars: collected (green) beside expenses (red), scaled to the busiest day.
  Widget _dailyChart(BuildContext context) {
    final days = money.daily;
    if (days.isEmpty) {
      return const Text('No data in this period.', style: TextStyle(color: Colors.grey, fontSize: 12));
    }
    num peak = 1;
    for (final day in days) {
      if (day.collected > peak) peak = day.collected;
      if (day.expenses > peak) peak = day.expenses;
    }
    return SizedBox(
      height: 140,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final day in days)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Tooltip(
                        message: 'Collected ${_egp(day.collected)}',
                        child: Container(
                            width: 8,
                            height: 100 * (day.collected / peak).toDouble(),
                            color: Colors.green),
                      ),
                      const SizedBox(width: 2),
                      Tooltip(
                        message: 'Expenses ${_egp(day.expenses)}',
                        child: Container(
                            width: 8,
                            height: 100 * (day.expenses / peak).toDouble(),
                            color: Colors.red.shade400),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(day.date.length >= 10 ? day.date.substring(5).replaceFirst('-', '/') : day.date,
                      style: const TextStyle(fontSize: 9)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Accounting', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, children: [
          _card(context, 'Today collected', money.todayCollected, color: Colors.green),
          _card(context, 'Today expenses', money.todayExpenses, color: Colors.red),
          _card(context, 'Today net', money.todayNet),
          _card(context, 'Collected', money.collected, color: Colors.green),
          _card(context, 'Expenses', money.expenses, color: Colors.red),
          _card(context, "Doctors' commission", money.doctorsCommission),
          _card(context, 'Clinic earnings', money.earnings),
          _card(context, 'Net', money.net),
          _card(context, 'Owed to sources', money.owedToSources),
          _card(context, 'Due from sources', money.dueFromSources),
        ]),
        const SizedBox(height: 16),
        const Text('Collected and expenses per day', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        _dailyChart(context),
        if (compare && money.branches.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('Branches side by side', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          for (final branch in money.branches)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '${branch['branchName']}: collected ${_egp((branch['collected'] ?? 0) as num)} · '
                'expenses ${_egp((branch['expenses'] ?? 0) as num)} · net ${_egp((branch['net'] ?? 0) as num)}',
                style: const TextStyle(fontSize: 13),
              ),
            ),
        ],
        _breakdown('By payment method', money.breakdown('byPaymentMethod')),
        _breakdown('Expenses by category', money.breakdown('expensesByCategory')),
        _breakdown('By examination type', money.breakdown('byExaminationType')),
        _breakdown('By source', money.breakdown('bySource')),
        _breakdown('By save reason', money.breakdown('bySaveReason')),
      ],
    );
  }
}
