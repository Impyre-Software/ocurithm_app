import 'package:flutter/material.dart';

import '../../../../core/utils/capability_keys.dart';
import '../../../../core/utils/capability_services.dart';
import '../../data/models/billing_models.dart';
import '../../data/repos/billing_repo.dart';

/// Who may open one appointment's bill (cycle 4 item 3): `viewBills`, or
/// `manageBillings`, which includes it — the API's BILL_VIEW_CAPABILITIES. Every
/// View bill entry point asks this, so they can't drift apart again.
bool canViewBills() =>
    CapabilityServices.hasCapability(CapabilityKeys.viewBills) ||
    CapabilityServices.hasCapability(CapabilityKeys.manageBillings);

/// Who may take money for a bill (cycle 7), with or without seeing bills.
bool canCollectPayments() =>
    CapabilityServices.hasCapability(CapabilityKeys.collectPayments) ||
    CapabilityServices.hasCapability(CapabilityKeys.manageCapability);

/// Who may give, change or remove a discount on a bill.
bool canApplyDiscounts() =>
    CapabilityServices.hasCapability(CapabilityKeys.applyDiscounts) ||
    CapabilityServices.hasCapability(CapabilityKeys.manageBillings);

/// Colours for a payment status, readable on light and dark surfaces.
Color paymentStatusColor(BillingSummary billing) {
  if (!billing.isOpen) return Colors.blueGrey;
  switch (billing.paymentStatus) {
    case 'unpaid':
      return Colors.red.shade600;
    case 'partial':
      return Colors.orange.shade700;
    case 'paid':
      return Colors.green.shade600;
    case 'overpaid':
      return Colors.lightBlue.shade700;
    default:
      return Colors.blueGrey;
  }
}

/// `Partially paid · Due 150 EGP` and friends, as a coloured pill.
class PaymentBadge extends StatelessWidget {
  const PaymentBadge({super.key, required this.billing});

  final BillingSummary billing;

  @override
  Widget build(BuildContext context) {
    final color = paymentStatusColor(billing);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.6)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        billing.badgeText,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// The clinic's payment methods as a dropdown, loaded once.
class PaymentMethodDropdown extends StatefulWidget {
  const PaymentMethodDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.clinicId,
    this.only,
    this.label = 'Payment method',
  });

  final String? value;
  final ValueChanged<String?> onChanged;
  final String? clinicId;

  /// Limit the list to these ids (refunds: the methods that were paid with).
  final List<String>? only;
  final String label;

  @override
  State<PaymentMethodDropdown> createState() => _PaymentMethodDropdownState();
}

class _PaymentMethodDropdownState extends State<PaymentMethodDropdown> {
  late final Future<List<PaymentMethodOption>> _future =
      BillingRepo().paymentMethods(clinic: widget.clinicId);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PaymentMethodOption>>(
      future: _future,
      builder: (context, snapshot) {
        final methods = (snapshot.data ?? [])
            .where((method) => widget.only == null || widget.only!.contains(method.id))
            .toList();
        final value = methods.any((method) => method.id == widget.value) ? widget.value : null;
        return DropdownButtonFormField<String>(
          // Rebuilt once the list arrives, so a preselected method shows.
          key: ValueKey('${methods.length}-$value'),
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: widget.label,
            border: const OutlineInputBorder(),
            helperText: snapshot.hasError ? 'Could not load payment methods' : null,
          ),
          hint: Text(snapshot.connectionState == ConnectionState.waiting
              ? 'Loading…'
              : 'Select payment method'),
          items: methods
              .map((method) => DropdownMenuItem(value: method.id, child: Text(method.title)))
              .toList(),
          onChanged: widget.onChanged,
        );
      },
    );
  }
}

/// Result of a money sheet: what to collect (or refund), and how.
class MoneyInput {
  MoneyInput({required this.amount, required this.paymentMethod, this.note});

  final num amount;
  final String paymentMethod;
  final String? note;

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'paymentMethod': paymentMethod,
        if (note != null && note!.isNotEmpty) 'note': note,
      };
}

/// Collect towards a bill, refund from it, or (with [lockAmount]) collect the
/// full balance before check-in. Resolves to the input, or null when dismissed.
Future<MoneyInput?> showMoneySheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String confirmLabel,
  required num defaultAmount,
  required num maxAmount,
  bool lockAmount = false,
  String? clinicId,
  String? defaultMethod,
  List<String>? methods,
}) {
  return showModalBottomSheet<MoneyInput>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _MoneySheet(
      title: title,
      subtitle: subtitle,
      confirmLabel: confirmLabel,
      defaultAmount: defaultAmount,
      maxAmount: maxAmount,
      lockAmount: lockAmount,
      clinicId: clinicId,
      defaultMethod: defaultMethod,
      methods: methods,
    ),
  );
}

class _MoneySheet extends StatefulWidget {
  const _MoneySheet({
    required this.title,
    required this.subtitle,
    required this.confirmLabel,
    required this.defaultAmount,
    required this.maxAmount,
    required this.lockAmount,
    this.clinicId,
    this.defaultMethod,
    this.methods,
  });

  final String title;
  final String subtitle;
  final String confirmLabel;
  final num defaultAmount;
  final num maxAmount;
  final bool lockAmount;
  final String? clinicId;
  final String? defaultMethod;
  final List<String>? methods;

  @override
  State<_MoneySheet> createState() => _MoneySheetState();
}

class _MoneySheetState extends State<_MoneySheet> {
  late final _amount = TextEditingController(
      text: widget.defaultAmount > 0 ? widget.defaultAmount.toString() : '');
  final _note = TextEditingController();
  late String? _method = widget.defaultMethod;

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
    if (value == null || value <= 0) return 'Enter an amount above 0';
    if (value > widget.maxAmount) return 'At most ${formatMoney(widget.maxAmount)}';
    return null;
  }

  bool get _isValid =>
      _amount.text.trim().isNotEmpty && _amountError == null && _method != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(widget.subtitle,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
            const SizedBox(height: 16),
            TextField(
              controller: _amount,
              enabled: !widget.lockAmount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Amount (EGP)',
                border: const OutlineInputBorder(),
                errorText: _amountError,
              ),
            ),
            const SizedBox(height: 12),
            PaymentMethodDropdown(
              value: _method,
              clinicId: widget.clinicId,
              only: widget.methods,
              onChanged: (value) => setState(() => _method = value),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _isValid
                        ? () => Navigator.pop(
                              context,
                              MoneyInput(
                                amount: _value!,
                                paymentMethod: _method!,
                                note: _note.text.trim(),
                              ),
                            )
                        : null,
                    child: Text(widget.confirmLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
