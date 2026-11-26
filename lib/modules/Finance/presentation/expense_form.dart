import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/utils/snackbar_service.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';

/// Record or edit an expense (cycle 4 item 10): type → category, amount, date,
/// branch, paid-from account, optionally the person it is for (their account is
/// the to-account, found by the API), note and receipts (camera or gallery). Says
/// live whether it will be approved at once (a receipt is attached) or wait.
///
/// Resolves to the saved expense, or null when dismissed.
Future<Expense?> showExpenseForm(BuildContext context, {Expense? expense}) =>
    showModalBottomSheet<Expense>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _ExpenseForm(expense: expense),
    );

class _ExpenseForm extends StatefulWidget {
  const _ExpenseForm({this.expense});

  final Expense? expense;

  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  final _repo = FinanceRepo();
  Expense? get e => widget.expense;

  late String _type = e?.type ?? 'oneTime';
  late String? _category = e?.categoryId;
  late final _amount = TextEditingController(text: e == null ? '' : '${e!.amount}');
  late DateTime _date = e?.date ?? DateTime.now();
  late String? _branch = e?.branchId ?? AccountingScope.ownBranchId;
  late String? _fromAccount = e?.fromAccountId;
  late String? _payee = e?.payeeId;
  late final _note = TextEditingController(text: e?.note ?? '');
  late final List<String> _attachments = (e?.attachments ?? []).map((a) => a.key).toList();
  bool _uploading = false;
  bool _saving = false;

  late final Future<List<ExpenseCategory>> _categories = _repo.expenseCategories(isActive: true);
  late final Future<List<Option>> _accounts = _repo.expenseAccounts();
  late final Future<List<Payee>> _payees = _repo.payees();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  num? get _value => num.tryParse(_amount.text.trim());
  String? get _amountError {
    if (_amount.text.trim().isEmpty) return null;
    final value = _value;
    if (value == null || value < 0.01) return 'Enter an amount above 0';
    return null;
  }

  bool get _isValid =>
      _category != null && _fromAccount != null && _amount.text.trim().isNotEmpty && _amountError == null;

  String get _approvalNote {
    if (e == null) {
      return _attachments.isNotEmpty
          ? 'Will be approved and posted now (a receipt is attached).'
          : 'Needs approval: nothing is posted until someone who approves expenses approves it.';
    }
    if (e!.isApproved) return 'Approved: saving reverses the posted entry and posts the new one.';
    if (e!.status == 'rejected') return 'Rejected: saving sends it back for approval.';
    return 'Pending approval. Adding a receipt now does not approve it.';
  }

  bool get _willApprove => e == null ? _attachments.isNotEmpty : e!.isApproved;

  Future<void> _addReceipt(ImageSource source) async {
    if (_attachments.length >= 10) return;
    final file = await ImagePicker().pickImage(source: source, imageQuality: 80, maxWidth: 2000);
    if (file == null) return;
    setState(() => _uploading = true);
    try {
      final key = await _repo.uploadReceipt(file.path);
      if (mounted) setState(() => _attachments.add(key));
    } catch (error) {
      if (mounted) SnackbarService.showError(context, message: errorText(error));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final saved = await _repo.saveExpense({
        'category': _category,
        'amount': (_value! * 100).round() / 100,
        'date': FinanceRepo.day(_date),
        if (_branch != null) 'branch': _branch,
        'fromAccount': _fromAccount,
        if (_payee != null) 'payee': _payee else if (e?.payeeId != null) 'payee': null,
        'note': _note.text.trim(),
        'attachments': _attachments,
      }, id: e?.id);
      if (!mounted) return;
      SnackbarService.showSuccess(context,
          message: e != null
              ? 'Expense updated'
              : saved.isApproved
                  ? 'Expense ${saved.expenseNumber} recorded and posted'
                  : 'Expense ${saved.expenseNumber} sent for approval');
      Navigator.pop(context, saved);
    } catch (error) {
      if (!mounted) return;
      SnackbarService.showError(context, message: errorText(error));
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.hintColor);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(e == null ? 'Record an expense' : 'Edit ${e!.expenseNumber}',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _type,
                    decoration: const InputDecoration(
                        labelText: 'Type', border: OutlineInputBorder(), isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'oneTime', child: Text('One-time')),
                      DropdownMenuItem(value: 'recurring', child: Text('Recurring')),
                    ],
                    onChanged: (value) => setState(() {
                      _type = value ?? 'oneTime';
                      _category = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FutureBuilder<List<ExpenseCategory>>(
                    future: _categories,
                    builder: (context, snapshot) {
                      final options = (snapshot.data ?? []).where((c) => c.type == _type).toList();
                      final value = options.any((c) => c.id == _category) ? _category : null;
                      return DropdownButtonFormField<String>(
                        key: ValueKey('$_type-${options.length}-$value'),
                        initialValue: value,
                        isExpanded: true,
                        decoration: const InputDecoration(
                            labelText: 'Category', border: OutlineInputBorder(), isDense: true),
                        hint: Text(options.isEmpty ? 'None of this type' : 'Choose'),
                        items: options
                            .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                            .toList(),
                        onChanged: (value) => setState(() => _category = value),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Amount (EGP)',
                      border: const OutlineInputBorder(),
                      isDense: true,
                      errorText: _amountError,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.event, size: 18),
                    label: Text(shortDate.format(_date)),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2023),
                        lastDate: DateTime.now().add(const Duration(days: 31)),
                      );
                      if (picked != null) setState(() => _date = picked);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            BranchFilterField(
              value: _branch,
              label: 'Branch (empty: clinic-wide)',
              onChanged: (value) => setState(() => _branch = value),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<Option>>(
              future: _accounts,
              builder: (context, snapshot) {
                final accounts = snapshot.data ?? const <Option>[];
                final value = accounts.any((a) => a.id == _fromAccount) ? _fromAccount : null;
                return DropdownButtonFormField<String>(
                  key: ValueKey('${accounts.length}-$value'),
                  initialValue: value,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Paid from',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    helperText: snapshot.hasError ? errorText(snapshot.error!) : null,
                  ),
                  items: accounts
                      .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
                      .toList(),
                  onChanged: (value) => setState(() => _fromAccount = value),
                );
              },
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<Payee>>(
              future: _payees,
              builder: (context, snapshot) {
                final payees = (snapshot.data ?? const <Payee>[]).where((p) => p.isActive).toList();
                // Keep the saved payee visible even when the list does not include them.
                if (e?.payeeId != null && !payees.any((p) => p.id == e!.payeeId)) {
                  payees.insert(0,
                      Payee(id: e!.payeeId!, name: e!.payeeName ?? '…', userType: '', isActive: true));
                }
                final value = payees.any((p) => p.id == _payee) ? _payee : null;
                final chosen = payees.where((p) => p.id == value).firstOrNull;
                return DropdownButtonFormField<String?>(
                  key: ValueKey('${payees.length}-$value'),
                  initialValue: value,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'For (optional)',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    helperText: chosen == null
                        ? 'A shop, a bill: nobody in the clinic'
                        : "Paid to ${chosen.name}'s account",
                  ),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Nobody (a shop, a bill)')),
                    ...payees.map((p) => DropdownMenuItem<String?>(
                          value: p.id,
                          child: Text(p.description.isEmpty ? p.name : '${p.name} · ${p.description}',
                              overflow: TextOverflow.ellipsis),
                        )),
                  ],
                  onChanged: (value) => setState(() => _payee = value),
                );
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Note (optional)', border: OutlineInputBorder()),
            ),
            Text('Receipts (${_attachments.length})',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._attachments.asMap().entries.map((entry) => InputChip(
                      avatar: const Icon(Icons.receipt_long_outlined, size: 18),
                      label: Text('Receipt ${entry.key + 1}'),
                      onDeleted: () => setState(() => _attachments.removeAt(entry.key)),
                    )),
                if (_attachments.length < 10) ...[
                  OutlinedButton.icon(
                    onPressed: _uploading ? null : () => _addReceipt(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                    label: const Text('Camera'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _uploading ? null : () => _addReceipt(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Gallery'),
                  ),
                ],
              ],
            ),
            if (_uploading) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (_willApprove ? Colors.green : Colors.orange).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(_willApprove ? Icons.check_circle_outline : Icons.hourglass_empty,
                      size: 18, color: _willApprove ? Colors.green.shade700 : Colors.orange.shade800),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_approvalNote, style: muted?.copyWith(color: null))),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _isValid && !_saving && !_uploading ? _save : null,
              child: Text(_saving ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }
}
