import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../Billing/data/models/billing_models.dart';
import '../../../../Billing/presentation/widgets/billing_widgets.dart';
import '../../../data/models/appointment_model.dart';

/// What the cancel sheet decided: why, and what happens to money already paid
/// (`null` when nothing was paid; the API then has nothing to refund).
class CancellationDecision {
  CancellationDecision({required this.reason, this.refund});

  final AppointmentCancellationReason reason;
  final Map<String, dynamic>? refund;
}

/// Asks why before cancelling and, when the patient paid, whether to refund.
/// Resolves to the decision, or null when the user backs out. A reason is
/// required (the API rejects a cancel without one), and "Other" requires the
/// typed text. Mirrors web's `AppointmentCancelDialog`.
Future<CancellationDecision?> showCancellationReasonSheet(
    BuildContext context, Appointment appointment) {
  return showModalBottomSheet<CancellationDecision>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _CancelAppointmentSheet(appointment: appointment),
  );
}

class _CancelAppointmentSheet extends StatefulWidget {
  const _CancelAppointmentSheet({required this.appointment});

  final Appointment appointment;

  @override
  State<_CancelAppointmentSheet> createState() =>
      _CancelAppointmentSheetState();
}

class _CancelAppointmentSheetState extends State<_CancelAppointmentSheet> {
  String? _code;
  final _noteController = TextEditingController();
  final _refundAmount = TextEditingController();
  String _refundMode = 'full';
  String? _refundMethod;

  @override
  void dispose() {
    _noteController.dispose();
    _refundAmount.dispose();
    super.dispose();
  }

  bool get _isOther => _code == 'other';

  /// Money the patient has paid on this visit's open bill.
  num get _paid {
    final billing = widget.appointment.billing;
    return billing != null && billing.isOpen ? billing.paidNet : 0;
  }

  num? get _partial => num.tryParse(_refundAmount.text.trim());

  bool get _refundValid {
    if (_paid <= 0 || _refundMode != 'partial') return true;
    final value = _partial;
    return value != null && value >= 0 && value <= _paid && _refundMethod != null;
  }

  bool get _isValid =>
      _code != null &&
      (!_isOther || _noteController.text.trim().isNotEmpty) &&
      _refundValid;

  void _submit() {
    if (!_isValid) return;
    Map<String, dynamic>? refund;
    if (_paid > 0) {
      refund = _refundMode == 'partial'
          ? {'mode': 'partial', 'amount': _partial, 'paymentMethod': _refundMethod}
          : {'mode': _refundMode};
    }
    Navigator.pop(
      context,
      CancellationDecision(
        reason: AppointmentCancellationReason(
          code: _code!,
          note: _isOther ? _noteController.text.trim() : null,
        ),
        refund: refund,
      ),
    );
  }

  Widget _refundSection(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Money paid: ${formatMoney(_paid)}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          RadioGroup<String>(
            groupValue: _refundMode,
            onChanged: (value) => setState(() => _refundMode = value ?? 'full'),
            child: const Column(
              children: [
                RadioListTile<String>(
                  value: 'full',
                  title: Text('Refund in full'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                RadioListTile<String>(
                  value: 'keep',
                  title: Text('Keep as cancellation fee'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                RadioListTile<String>(
                  value: 'partial',
                  title: Text('Refund part, keep the rest'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          if (_refundMode == 'partial') ...[
            TextField(
              controller: _refundAmount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Refund amount (up to ${formatMoney(_paid)})',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            PaymentMethodDropdown(
              value: _refundMethod,
              clinicId: widget.appointment.clinic?.id,
              label: 'Refund from',
              onChanged: (value) => setState(() => _refundMethod = value),
            ),
            if (_partial != null && _partial! <= _paid)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${formatMoney(_paid - _partial!)} is kept as a cancellation fee.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                ),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appointment = widget.appointment;
    final subtitle = [
      appointment.patient?.name,
      appointment.datetime == null
          ? null
          : DateFormat('EEE, MMM d · hh:mm a').format(appointment.datetime!),
    ].whereType<String>().join(' · ');

    return Padding(
      // Lift the sheet above the keyboard while typing an "Other" reason.
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Cancel appointment?',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(subtitle,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.hintColor)),
            ],
            const SizedBox(height: 4),
            Text('Choose why it is being cancelled.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.hintColor)),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _code,
              onChanged: (value) => setState(() => _code = value),
              child: Column(
                children: cancellationReasons
                    .map((reason) => RadioListTile<String>(
                          value: reason.key,
                          title: Text(reason.value),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        ))
                    .toList(),
              ),
            ),
            if (_isOther) ...[
              const SizedBox(height: 4),
              TextField(
                controller: _noteController,
                autofocus: true,
                maxLength: cancellationNoteMaxLength,
                maxLines: 3,
                minLines: 2,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Type the reason',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            if (_paid > 0) _refundSection(theme),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Keep appointment'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: Colors.red.shade600),
                    onPressed: _isValid ? _submit : null,
                    child: const Text('Cancel appointment'),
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
