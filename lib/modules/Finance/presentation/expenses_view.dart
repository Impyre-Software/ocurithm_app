import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/capability_keys.dart';
import '../../../core/utils/capability_services.dart';
import '../../../core/utils/snackbar_service.dart';
import '../../../core/widgets/fullscreen_image_viewer.dart';
import '../../../core/widgets/scaffold_style.dart';
import '../../Billing/data/models/billing_models.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'expense_form.dart';
import 'finance_widgets.dart';

bool get _canRecord =>
    CapabilityServices.hasCapability(CapabilityKeys.manageExpenses) ||
    CapabilityServices.hasCapability(CapabilityKeys.approveExpenses);
bool get _canApprove => CapabilityServices.hasCapability(CapabilityKeys.approveExpenses);

Color expenseStatusColor(String status) => switch (status) {
      'approved' => Colors.green.shade600,
      'rejected' => Colors.red.shade600,
      _ => Colors.orange.shade700,
    };

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.status);

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = expenseStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(expenseStatusLabels[status] ?? status,
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

/// Accounting → Expenses (cycle 4 item 10): totals by status and category, a
/// *Pending approval* tab with Approve / Reject for approvers, filters by period,
/// branch and category, and the form to record one (receipts from the camera).
class ExpensesView extends StatefulWidget {
  const ExpensesView({super.key});

  @override
  State<ExpensesView> createState() => _ExpensesViewState();
}

class _ExpensesViewState extends State<ExpensesView> {
  final _repo = FinanceRepo();
  final _scroll = ScrollController();
  String? _status;
  String? _branch;
  String? _category;
  DateTimeRange _period = thisMonth();
  late final Future<List<ExpenseCategory>> _categories = _repo.expenseCategories();

  ExpensesPage? _data;
  final List<Expense> _items = [];
  int _page = 1;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _loadMore();
    });
    _reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<ExpensesPage> _fetch(int page) => _repo.expenses(
        page: page,
        status: _status,
        branch: _branch,
        category: _category,
        from: _period.start,
        to: _period.end,
      );

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
    });
    try {
      _data = await _fetch(1);
      _items
        ..clear()
        ..addAll(_data!.expenses);
    } catch (e) {
      _error = errorText(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _data == null || _page >= _data!.totalPages) return;
    setState(() => _loadingMore = true);
    try {
      final next = await _fetch(_page + 1);
      _page += 1;
      _items.addAll(next.expenses);
    } catch (_) {}
    if (mounted) setState(() => _loadingMore = false);
  }

  Future<void> _create() async {
    final saved = await showExpenseForm(context);
    if (saved != null) _reload();
  }

  Future<void> _open(Expense expense) async {
    final changed = await Get.to<bool>(() => ExpenseDetailsPage(expenseId: expense.id));
    if (changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byStatus = _data?.byStatus ?? const {};
    ExpenseStatusTotal total(String status) => byStatus[status] ?? const ExpenseStatusTotal(0, 0);

    return CustomScaffold(
      title: 'Expenses',
      actions: [
        if (_canRecord)
          IconButton(tooltip: 'Record an expense', icon: const Icon(Icons.add), onPressed: _create),
      ],
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in const {
                    null: 'All',
                    'pending': 'Pending approval',
                    'approved': 'Approved',
                    'rejected': 'Rejected',
                  }.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(entry.key == 'pending' && total('pending').count > 0
                            ? '${entry.value} (${total('pending').count})'
                            : entry.value),
                        selected: _status == entry.key,
                        onSelected: (_) {
                          _status = entry.key;
                          _reload();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                PeriodButton(
                  value: _period,
                  onChanged: (value) {
                    _period = value;
                    _reload();
                  },
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FutureBuilder<List<ExpenseCategory>>(
                    future: _categories,
                    builder: (context, snapshot) => DropdownButtonFormField<String?>(
                      key: ValueKey('cat-${snapshot.data?.length}'),
                      initialValue: _category,
                      isExpanded: true,
                      decoration: const InputDecoration(
                          labelText: 'Category', border: OutlineInputBorder(), isDense: true),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('All')),
                        ...(snapshot.data ?? []).map(
                            (c) => DropdownMenuItem<String?>(value: c.id, child: Text(c.name))),
                      ],
                      onChanged: (value) {
                        _category = value;
                        _reload();
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            BranchFilterField(
              value: _branch,
              onChanged: (value) {
                _branch = value;
                _reload();
              },
            ),
            const SizedBox(height: 12),
            if (_data != null) ...[
              StatGrid(children: [
                StatTile(
                    label: 'Approved',
                    value: formatMoney(total('approved').amount),
                    hint: '${total('approved').count} expenses',
                    strong: true),
                StatTile(
                    label: 'Pending approval',
                    value: formatMoney(total('pending').amount),
                    hint: '${total('pending').count} expenses'),
              ]),
              if (_data!.byCategory.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _data!.byCategory
                      .map((c) => Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('${c.name} · ${formatMoney(c.amount)}'),
                          ))
                      .toList(),
                ),
              ],
              const SizedBox(height: 12),
            ],
            if (_loading)
              const Padding(
                  padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              ListMessage(_error!)
            else if (_items.isEmpty)
              const ListMessage('No expenses for these filters.')
            else
              ..._items.map((expense) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: () => _open(expense),
                      title: Text(expense.categoryName ?? 'Expense',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text([
                            expense.expenseNumber,
                            if (expense.date != null) shortDate.format(expense.date!),
                            if (expense.branchName != null) expense.branchName!,
                            if (expense.payeeName != null) 'for ${expense.payeeName}',
                          ].join(' · ')),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _StatusPill(expense.status),
                              if (expense.attachmentCount > 0) ...[
                                const SizedBox(width: 6),
                                Icon(Icons.attach_file, size: 14, color: theme.hintColor),
                                Text('${expense.attachmentCount}', style: theme.textTheme.bodySmall),
                              ],
                            ],
                          ),
                        ],
                      ),
                      trailing: Text(formatMoney(expense.amount),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  )),
            if (_loadingMore)
              const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          ],
        ),
      ),
    );
  }
}

/// One expense: details, receipts, approval history and its ledger entry, with
/// Approve / Reject / Edit / Delete. Pops `true` when anything changed. Also
/// opened from a ledger entry whose source is an expense.
class ExpenseDetailsPage extends StatefulWidget {
  const ExpenseDetailsPage({super.key, required this.expenseId});

  final String expenseId;

  @override
  State<ExpenseDetailsPage> createState() => _ExpenseDetailsPageState();
}

class _ExpenseDetailsPageState extends State<ExpenseDetailsPage> {
  final _repo = FinanceRepo();
  late Future<Expense> _future = _repo.expense(widget.expenseId);
  bool _changed = false;
  bool _busy = false;

  void _reload() => setState(() => _future = _repo.expense(widget.expenseId));

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      _changed = true;
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: success);
      _reload();
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Expense')),
        body: ClinicBarScope.wrap(context, FutureBuilder<Expense>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) return ListMessage(errorText(snapshot.error!));
            final expense = snapshot.data!;
            final urls = expense.attachments.map((a) => a.url).whereType<String>().toList();
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(expense.categoryName ?? 'Expense',
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    _StatusPill(expense.status),
                  ],
                ),
                Text(
                    '${expense.expenseNumber} · ${expenseTypeLabels[expense.type] ?? expense.type}',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
                const SizedBox(height: 12),
                Text(formatMoney(expense.amount),
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                if (_busy) const LinearProgressIndicator(),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (_canApprove && expense.isPending) ...[
                      FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _run(() => _repo.approveExpense(expense.id), 'Approved and posted'),
                        icon: const Icon(Icons.check),
                        label: const Text('Approve'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () async {
                                final reason = await askReason(context,
                                    title: 'Reject ${expense.expenseNumber}?',
                                    message: 'Nothing is posted. The person who recorded it sees your reason.',
                                    confirmLabel: 'Reject');
                                if (reason == null) return;
                                await _run(() => _repo.rejectExpense(expense.id, reason), 'Expense rejected');
                              },
                        icon: const Icon(Icons.close),
                        label: const Text('Reject'),
                      ),
                    ],
                    if (_canRecord)
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () async {
                                final saved = await showExpenseForm(context, expense: expense);
                                if (saved == null) return;
                                _changed = true;
                                _reload();
                              },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                    if (_canRecord)
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () async {
                                final ok = await confirmAction(context,
                                    title: 'Delete ${expense.expenseNumber}?',
                                    message: expense.isApproved
                                        ? 'Its ledger entry is reversed.'
                                        : 'Nothing was posted for it.');
                                if (!ok || !context.mounted) return;
                                setState(() => _busy = true);
                                try {
                                  await _repo.deleteExpense(expense.id);
                                  if (!context.mounted) return;
                                  SnackbarService.showSuccess(context, message: 'Expense deleted');
                                  Navigator.of(context).pop(true);
                                } catch (e) {
                                  if (!context.mounted) return;
                                  SnackbarService.showError(context, message: errorText(e));
                                  setState(() => _busy = false);
                                }
                              },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        if (expense.date != null) AmountRow('Date', shortDate.format(expense.date!)),
                        AmountRow('Branch', expense.branchName ?? 'Clinic-wide'),
                        AmountRow('Paid from', expense.fromAccountName ?? '—'),
                        if (expense.payeeName != null) AmountRow('For', expense.payeeName!),
                        if (expense.toAccountName != null) AmountRow('Paid to', expense.toAccountName!),
                        if (expense.note != null && expense.note!.isNotEmpty) AmountRow('Note', expense.note!),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text('Receipts (${expense.attachments.length})', style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                if (expense.attachments.isEmpty)
                  Text('No receipt attached.', style: TextStyle(color: theme.hintColor))
                else
                  SizedBox(
                    height: 96,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: urls
                          .asMap()
                          .entries
                          .map((entry) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: InkWell(
                                  onTap: () => Get.to(() => FullscreenImageViewer(
                                      imageUrls: urls, initialIndex: entry.key)),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(entry.value,
                                        width: 96,
                                        height: 96,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                            width: 96,
                                            height: 96,
                                            color: theme.dividerColor,
                                            child: const Icon(Icons.receipt_long_outlined))),
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                const SizedBox(height: 12),
                Text('History', style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                if (expense.createdAt != null)
                  AmountRow('Recorded${expense.createdBy == null ? '' : ' by ${expense.createdBy}'}',
                      shortDate.format(expense.createdAt!), muted: true),
                if (expense.approvedAt != null)
                  AmountRow(
                      expense.autoApproved
                          ? 'Approved at once (receipt attached)'
                          : 'Approved${expense.approvedBy == null ? '' : ' by ${expense.approvedBy}'}',
                      shortDate.format(expense.approvedAt!),
                      muted: true),
                if (expense.rejectedAt != null)
                  AmountRow(
                      'Rejected${expense.rejectedBy == null ? '' : ' by ${expense.rejectedBy}'}: ${expense.rejectionReason ?? ''}',
                      shortDate.format(expense.rejectedAt!),
                      muted: true),
                if (expense.entries.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Ledger', style: theme.textTheme.titleSmall),
                  ...expense.entries.map((entry) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                            '${entry.fromAccount ?? '—'} → ${entry.toAccount ?? 'expense'}${entry.reversed ? ' · reversed' : ''}'),
                        subtitle: entry.createdAt == null ? null : Text(shortDate.format(entry.createdAt!)),
                        trailing: Text(formatMoney(entry.amount)),
                      )),
                ],
              ],
            );
          },
        )),
      ),
    );
  }
}
