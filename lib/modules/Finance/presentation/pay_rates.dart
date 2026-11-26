import 'package:flutter/material.dart';

import '../../../core/utils/snackbar_service.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';

/// Hourly rate, overtime hourly rate and daily hours (cycle 4 item 9), as three
/// fields. Kept here so the employee form and [PayRatesCard] read the same.
class PayRatesFields extends StatefulWidget {
  const PayRatesFields({super.key, required this.initial, required this.onChanged});

  final PayRates initial;

  /// Null while a field is invalid.
  final ValueChanged<PayRates?> onChanged;

  @override
  State<PayRatesFields> createState() => _PayRatesFieldsState();
}

class _PayRatesFieldsState extends State<PayRatesFields> {
  late final _hourly = TextEditingController(text: _text(widget.initial.hourlyRate));
  late final _overtime = TextEditingController(text: _text(widget.initial.overtimeHourlyRate));
  late final _daily = TextEditingController(text: _text(widget.initial.dailyHours));

  static String _text(num? value) => value == null ? '' : '$value';

  @override
  void dispose() {
    _hourly.dispose();
    _overtime.dispose();
    _daily.dispose();
    super.dispose();
  }

  String? _error(TextEditingController controller, {num? max}) {
    final text = controller.text.trim();
    if (text.isEmpty) return null;
    final value = num.tryParse(text);
    if (value == null || value < 0) return 'Enter 0 or more';
    if (max != null && value > max) return 'At most $max';
    return null;
  }

  void _emit() {
    setState(() {});
    final valid = _error(_hourly) == null &&
        _error(_overtime) == null &&
        _error(_daily, max: 24) == null;
    num? read(TextEditingController c) =>
        c.text.trim().isEmpty ? null : num.tryParse(c.text.trim());
    widget.onChanged(valid
        ? PayRates(
            hourlyRate: read(_hourly),
            overtimeHourlyRate: read(_overtime),
            dailyHours: read(_daily),
          )
        : null);
  }

  Widget _field(TextEditingController controller, String label, {num? max, String? suffix}) =>
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => _emit(),
        decoration: InputDecoration(
          labelText: label,
          suffixText: suffix,
          border: const OutlineInputBorder(),
          isDense: true,
          errorText: _error(controller, max: max),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _field(_hourly, 'Hourly rate', suffix: 'EGP')),
            const SizedBox(width: 8),
            Expanded(child: _field(_overtime, 'Overtime hourly', suffix: 'EGP')),
          ],
        ),
        const SizedBox(height: 8),
        _field(_daily, 'Daily hours', max: 24, suffix: 'h'),
      ],
    );
  }
}

/// A user's *Pay* section (doctor, receptionist, agent, admin profile). Loads
/// `GET /users/:id/pay-rates` and hides itself when that is refused — only those
/// who manage the user see or change their rates.
class PayRatesCard extends StatefulWidget {
  const PayRatesCard({super.key, required this.userId});

  final String userId;

  @override
  State<PayRatesCard> createState() => _PayRatesCardState();
}

class _PayRatesCardState extends State<PayRatesCard> {
  late final Future<PayRates> _future = FinanceRepo().payRates(widget.userId);
  PayRates? _edited;
  bool _dirty = false;
  bool _saving = false;

  Future<void> _save() async {
    final rates = _edited;
    if (rates == null) return;
    setState(() => _saving = true);
    try {
      await FinanceRepo().savePayRates(widget.userId, rates);
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: 'Pay rates saved');
      setState(() => _dirty = false);
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PayRates>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError || snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        final theme = Theme.of(context);
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Pay', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text('Used by attendance and payroll. Leave a field empty when it does not apply.',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
                const SizedBox(height: 12),
                PayRatesFields(
                  initial: snapshot.data!,
                  onChanged: (rates) => setState(() {
                    _edited = rates;
                    _dirty = true;
                  }),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _dirty && _edited != null && !_saving ? _save : null,
                    child: Text(_saving ? 'Saving…' : 'Save pay'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
