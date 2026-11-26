import 'package:flutter/material.dart';

import '../../../core/widgets/scaffold_style.dart';
import '../../Billing/data/models/billing_models.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';

/// Period and branch on top of both reports.
class _ReportToolbar extends StatelessWidget {
  const _ReportToolbar({
    required this.period,
    required this.onPeriod,
    required this.branch,
    required this.onBranch,
  });

  final DateTimeRange period;
  final ValueChanged<DateTimeRange> onPeriod;
  final String? branch;
  final ValueChanged<String?> onBranch;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(alignment: Alignment.centerLeft, child: PeriodButton(value: period, onChanged: onPeriod)),
        const SizedBox(height: 8),
        BranchFilterField(value: branch, onChanged: onBranch),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Cash by branch (item 5)
// ---------------------------------------------------------------------------

/// Accounting → Cash by branch: each payment-method account's money split by
/// branch for a period (opening, in, out, closing).
class BranchCashView extends StatefulWidget {
  const BranchCashView({super.key});

  @override
  State<BranchCashView> createState() => _BranchCashViewState();
}

class _BranchCashViewState extends State<BranchCashView> {
  DateTimeRange _period = thisMonth();
  String? _branch;
  late Future<BranchCashReport> _future = _load();

  Future<BranchCashReport> _load() =>
      FinanceRepo().branchCash(from: _period.start, to: _period.end, branch: _branch);

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScaffold(
      title: 'Cash by Branch',
      body: RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future.catchError((_) => BranchCashReport(rows: const [], totals: const []));
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ReportToolbar(
            period: _period,
            onPeriod: (value) {
              _period = value;
              _reload();
            },
            branch: _branch,
            onBranch: (value) {
              _branch = value;
              _reload();
            },
          ),
          const SizedBox(height: 12),
          FutureBuilder<BranchCashReport>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                    padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
              }
              if (snapshot.hasError) return ListMessage(errorText(snapshot.error!));
              final report = snapshot.data!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StatGrid(children: [
                    StatTile(label: 'Closing, all methods', value: formatMoney(report.closing), strong: true),
                    ...report.totals.map((cell) =>
                        StatTile(label: cell.name, value: formatMoney(cell.closing))),
                  ]),
                  const SizedBox(height: 12),
                  ...report.rows.map((row) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(row.branchName ?? 'Unassigned',
                                        style: const TextStyle(fontWeight: FontWeight.w700)),
                                  ),
                                  Text(formatMoney(row.totals.closing),
                                      style: const TextStyle(fontWeight: FontWeight.w700)),
                                ],
                              ),
                              if (row.branchName == null)
                                Text('No branch, and opening balances',
                                    style: theme.textTheme.bodySmall
                                        ?.copyWith(color: theme.hintColor)),
                              const Divider(),
                              ...row.methods.map((cell) => Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 3),
                                    child: Row(
                                      children: [
                                        Expanded(child: Text(cell.name)),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(formatMoney(cell.closing),
                                                style: const TextStyle(fontWeight: FontWeight.w600)),
                                            Text(
                                                '+${formatMoney(cell.moneyIn)} / −${formatMoney(cell.moneyOut)}',
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(color: theme.hintColor)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  )),
                              const SizedBox(height: 4),
                              Text('Opening ${formatMoney(row.totals.opening)}',
                                  style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
                            ],
                          ),
                        ),
                      )),
                  const SizedBox(height: 8),
                  Text(
                    'Closing at the end of the period: opening (everything before it) + money in − money out.',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Branch summary (item 6)
// ---------------------------------------------------------------------------

final Map<String, String> _earningLabels = {
  ...transactionKindLabels,
  'branchShare': 'Examinations (branch share)',
  'addOnCredit': 'Add-ons',
  'cancellationFee': 'Cancellation fees',
};

/// Accounting → Branch summary: collected, earnings, expenses and net per branch.
class BranchSummaryView extends StatefulWidget {
  const BranchSummaryView({super.key});

  @override
  State<BranchSummaryView> createState() => _BranchSummaryViewState();
}

class _BranchSummaryViewState extends State<BranchSummaryView> {
  DateTimeRange _period = thisMonth();
  String? _branch;
  late Future<BranchSummaryReport> _future = _load();

  Future<BranchSummaryReport> _load() =>
      FinanceRepo().branchSummary(from: _period.start, to: _period.end, branch: _branch);

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return CustomScaffold(
      title: 'Branch Summary',
      body: RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future.catchError((_) => BranchSummaryReport(branches: const [], totals: const {}));
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ReportToolbar(
            period: _period,
            onPeriod: (value) {
              _period = value;
              _reload();
            },
            branch: _branch,
            onBranch: (value) {
              _branch = value;
              _reload();
            },
          ),
          const SizedBox(height: 12),
          FutureBuilder<BranchSummaryReport>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                    padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
              }
              if (snapshot.hasError) return ListMessage(errorText(snapshot.error!));
              final report = snapshot.data!;
              if (report.branches.isEmpty) return const ListMessage('No branches.');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (report.branches.length > 1) ...[
                    Text('All branches', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    StatGrid(children: [
                      StatTile(label: 'Collected', value: formatMoney(report.totals['collected'])),
                      StatTile(label: 'Earnings', value: formatMoney(report.totals['earnings'])),
                      StatTile(label: 'Expenses', value: formatMoney(report.totals['expenses'])),
                      StatTile(label: 'Net', value: formatMoney(report.totals['net']), strong: true),
                    ]),
                    const SizedBox(height: 12),
                  ],
                  ...report.branches.map((summary) => _SummaryCard(summary: summary)),
                ],
              );
            },
          ),
        ],
      ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final BranchSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
        );
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(summary.branchName, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            StatGrid(children: [
              StatTile(label: 'Collected', value: formatMoney(summary.collected), hint: 'Payments − refunds'),
              StatTile(label: 'Earnings', value: formatMoney(summary.earnings), hint: "The branch's own account"),
              StatTile(label: 'Expenses', value: formatMoney(summary.expenses), hint: 'Approved'),
              StatTile(label: 'Net', value: formatMoney(summary.net), hint: 'Earnings − expenses', strong: true),
            ]),
            heading('Collected by method'),
            if (summary.collectedByMethod.isEmpty)
              const AmountRow('Nothing collected.', '', muted: true)
            else
              ...summary.collectedByMethod.map((row) => AmountRow(row.name, formatMoney(row.amount))),
            heading('Earnings'),
            ...summary.earningsByKind.entries
                .map((entry) => AmountRow(_earningLabels[entry.key] ?? entry.key, formatMoney(entry.value))),
            AmountRow("Doctors' commission (context)", formatMoney(summary.doctorsCommission), muted: true),
            if (summary.assistantsCommission > 0)
              AmountRow('  of which assistants', formatMoney(summary.assistantsCommission), muted: true),
            if (summary.owedToSources > 0 || summary.dueFromSources > 0) ...[
              AmountRow('Owed to sources', formatMoney(summary.owedToSources), muted: true),
              AmountRow('Due from sources', formatMoney(summary.dueFromSources), muted: true),
            ],
            heading('Expenses by category'),
            if (summary.expensesByCategory.isEmpty)
              const AmountRow('No approved expenses.', '', muted: true)
            else
              ...summary.expensesByCategory.map((row) => AmountRow(row.name, formatMoney(row.amount))),
          ],
        ),
      ),
    );
  }
}
