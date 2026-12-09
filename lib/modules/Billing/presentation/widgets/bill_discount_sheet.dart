import 'package:flutter/material.dart';

import '../../../../core/utils/snackbar_service.dart';
import '../../data/models/billing_models.dart';
import '../../data/repos/billing_repo.dart';
import 'billing_widgets.dart';

num _round2(num value) => (value * 100).round() / 100;

/// A fixed amount capped at the price, or a % of it (as the API computes it).
num _adjustment(String type, num value, num base) {
  if (value <= 0 || base <= 0) return 0;
  return type == 'percentage'
      ? _round2(base * (value > 100 ? 100 : value) / 100)
      : _round2(value > base ? base : value);
}

/// Give, change or remove a discount on an open bill at any time (cycle 4 item 7):
/// also after payment, check-in or completion. The API re-splits the doctor's and
/// branch's shares, and anything the patient paid above the new total is refunded
/// in the same step (the chosen method first).
///
/// Pass the [bill], or its [billId] to load it (appointment cards). Resolves to the
/// updated bill, or null when nothing changed.
Future<Bill?> showBillDiscountSheet(BuildContext context, {Bill? bill, String? billId}) {
  assert(bill != null || billId != null);
  return showModalBottomSheet<Bill>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => bill != null ? _DiscountSheet(bill: bill) : _LoadingSheet(billId: billId!),
  );
}

class _LoadingSheet extends StatefulWidget {
  const _LoadingSheet({required this.billId});

  final String billId;

  @override
  State<_LoadingSheet> createState() => _LoadingSheetState();
}

class _LoadingSheetState extends State<_LoadingSheet> {
  late final Future<Bill> _future = BillingRepo().getBill(widget.billId);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Bill>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasData) return _DiscountSheet(bill: snapshot.data!);
        return Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: snapshot.hasError
                ? Text(snapshot.error.toString().replaceFirst('Exception: ', ''))
                : const CircularProgressIndicator(),
          ),
        );
      },
    );
  }
}

class _DiscountSheet extends StatefulWidget {
  const _DiscountSheet({required this.bill});

  final Bill bill;

  @override
  State<_DiscountSheet> createState() => _DiscountSheetState();
}

class _DiscountSheetState extends State<_DiscountSheet> {
  Bill get bill => widget.bill;

  late String _type = bill.discount?['type']?.toString() ?? 'fixed';
  late final _value = TextEditingController(
      text: bill.discount == null ? '' : '${bill.discount!['value'] ?? ''}');
  late final _reason =
      TextEditingController(text: bill.discount?['reason']?.toString() ?? '');

  /// One per opening: a retry of the same confirm changes nothing twice.
  final String _requestId = newRequestId();
  bool _busy = false;

  /// Net paid per method, largest first: what a refund can come from.
  late final List<String> _paidMethods = (bill.paidByMethod.entries
          .where((entry) => entry.value > 0)
          .toList()
        ..sort((a, b) => b.value.compareTo(a.value)))
      .map((entry) => entry.key)
      .toList();
  late String? _refundMethod = _paidMethods.isEmpty ? null : _paidMethods.first;

  @override
  void dispose() {
    _value.dispose();
    _reason.dispose();
    super.dispose();
  }

  num get _examination => bill.lines
      .where((line) => line.kind == 'examination' && !line.voided)
      .fold<num>(0, (sum, line) => sum + line.amount);

  num? get _numeric => num.tryParse(_value.text.trim());

  String? get _valueError {
    if (_value.text.trim().isEmpty) return null;
    final value = _numeric;
    if (value == null || value <= 0) return 'Enter a value above 0';
    if (_type == 'percentage' && value > 100) return 'At most 100%';
    return null;
  }

  num get _currentDiscount => num.tryParse('${bill.discount?['amount'] ?? 0}') ?? 0;
  num get _newDiscount => _valueError != null || _value.text.trim().isEmpty
      ? 0
      : _adjustment(_type, _numeric!, _examination);
  num get _newTotal => _round2(bill.total + _currentDiscount - _newDiscount);

  /// A source that collects pays the examination net instead of the patient.
  num get _covered {
    if (bill.source?.sourceCollects != true) return 0;
    final coupon = num.tryParse('${bill.coupon?['amount'] ?? 0}') ?? 0;
    final net = _examination - _newDiscount - coupon;
    return _round2(net > 0 ? net : 0);
  }

  num get _refund {
    final over = bill.netPaid + _covered - _newTotal;
    return _round2(over > 0 ? over : 0);
  }

  bool get _isValid =>
      _value.text.trim().isNotEmpty && _valueError == null && _reason.text.trim().length >= 3;

  Future<void> _submit({required bool remove}) async {
    setState(() => _busy = true);
    try {
      final updated = await BillingRepo().discount(
        bill.id,
        discount: remove
            ? null
            : {'type': _type, 'value': _numeric, 'reason': _reason.text.trim()},
        refundMethod: _refundMethod,
        requestId: _requestId,
      );
      if (!mounted) return;
      SnackbarService.showSuccess(context,
          message: remove ? 'Discount removed' : 'Discount applied');
      Navigator.pop(context, updated);
    } catch (e) {
      if (!mounted) return;
      SnackbarService.showError(context, message: e.toString().replaceFirst('Exception: ', ''));
      setState(() => _busy = false);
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
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(bill.discount == null ? 'Give a discount' : 'Change discount',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Bill ${bill.billNumber}. The discount comes off the examination price.',
                style: muted),
            const SizedBox(height: 16),
            if (bill.coupon != null)
              Text(
                  'This bill has the coupon ${bill.coupon!['code']}. A discount cannot be added on top of it.')
            else ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _type,
                      decoration: const InputDecoration(
                          labelText: 'Type', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: 'fixed', child: Text('Amount (EGP)')),
                        DropdownMenuItem(value: 'percentage', child: Text('Percentage')),
                      ],
                      onChanged: (value) => setState(() => _type = value ?? 'fixed'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _value,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: _type == 'percentage' ? 'Percent' : 'Amount (EGP)',
                        border: const OutlineInputBorder(),
                        errorText: _valueError,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reason,
                maxLength: 200,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  hintText: 'Why is it given?',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    _figure(context, 'Total now', formatMoney(bill.total)),
                    _figure(context, 'Discount', '−${formatMoney(_newDiscount)}'),
                    _figure(context, 'New total', formatMoney(_newTotal)),
                  ],
                ),
              ),
              if (_refund > 0) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.lightBlue.withValues(alpha: 0.08),
                    border: Border.all(color: Colors.lightBlue.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Refund ${formatMoney(_refund)} to the patient in the same step',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      PaymentMethodDropdown(
                        value: _refundMethod,
                        clinicId: bill.clinicId,
                        only: _paidMethods,
                        label: 'Refund from',
                        onChanged: (value) => setState(() => _refundMethod = value),
                      ),
                      const SizedBox(height: 4),
                      Text('If that method holds less, the rest comes from the other methods paid with.',
                          style: muted),
                    ],
                  ),
                ),
              ],
              if (bill.checkedInAt != null) ...[
                const SizedBox(height: 8),
                Text(
                    'The patient is checked in: the doctor\'s commission and the branch share are re-split on the new total, with visible reversals.',
                    style: muted),
              ],
              const SizedBox(height: 16),
              if (_busy) const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (bill.discount != null) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => _submit(remove: true),
                        child: const Text('Remove'),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _isValid && !_busy ? () => _submit(remove: false) : null,
                      child: Text(_refund > 0
                          ? 'Apply and refund ${formatMoney(_refund)}'
                          : 'Apply discount'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _figure(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
