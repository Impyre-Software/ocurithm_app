import 'package:flutter/material.dart';

import '../../../../../core/utils/capability_keys.dart';
import '../../../../../core/utils/capability_services.dart';
import '../../../../Billing/data/models/billing_models.dart';
import '../../../../Billing/data/repos/billing_repo.dart';
import '../../../../Billing/presentation/widgets/billing_widgets.dart';
import '../../../../Finance/data/finance_models.dart';
import '../../../../Finance/data/finance_repo.dart';
import '../../../../Finance/presentation/appointment_sources_view.dart';
import '../../../data/models/booking_money.dart';

/// Price at the chosen branch, discount or coupon, and money taken now, on the
/// booking flow's last step (new appointments). Writes into [money], which the
/// cubit reads when the appointment is created.
class BookingMoneyCard extends StatefulWidget {
  const BookingMoneyCard({
    super.key,
    required this.money,
    required this.examinationTypeId,
    required this.branchId,
    required this.patientId,
    this.clinicId,
    this.basePrice,
    this.defaultPaymentMethod,
    this.edit = false,
    this.initialSource,
  });

  /// Editing an existing appointment: source and discount only, no payment.
  final bool edit;
  final String? initialSource;

  final BookingMoney money;
  final String? examinationTypeId;
  final String? branchId;
  final String? patientId;
  final String? clinicId;
  final num? basePrice;
  final String? defaultPaymentMethod;

  @override
  State<BookingMoneyCard> createState() => _BookingMoneyCardState();
}

class _BookingMoneyCardState extends State<BookingMoneyCard> {
  final _repo = BillingRepo();
  final _discountValue = TextEditingController();
  final _discountReason = TextEditingController();
  final _couponCode = TextEditingController();
  final _partialAmount = TextEditingController();
  bool _loadingPrice = true;
  bool _checkingCoupon = false;
  CouponValidation? _couponResult;

  /// Active sources; empty (and the picker hidden) when the clinic has none or
  /// the list is refused.
  late final Future<List<AppointmentSource>> _sources = FinanceRepo()
      .sources(isActive: true, clinic: widget.clinicId)
      .catchError((Object _) => <AppointmentSource>[]);

  BookingMoney get _m => widget.money;
  bool get _canDiscount => CapabilityServices.hasCapability(CapabilityKeys.applyDiscounts);

  @override
  void initState() {
    super.initState();
    _m.reset();
    if (widget.edit) _m.adjustmentKind = 'keep';
    _m.paymentMethod = widget.defaultPaymentMethod;
    _m.price = widget.basePrice ?? 0;
    _loadPrice();
  }

  @override
  void dispose() {
    _discountValue.dispose();
    _discountReason.dispose();
    _couponCode.dispose();
    _partialAmount.dispose();
    super.dispose();
  }

  Future<void> _loadPrice() async {
    if (widget.examinationTypeId == null || widget.branchId == null) {
      setState(() => _loadingPrice = false);
      return;
    }
    try {
      final price = await _repo.effectivePrice(widget.examinationTypeId!, widget.branchId!);
      _m.price = price;
    } catch (_) {
      // Keep the base price shown on the type.
    }
    if (mounted) setState(() => _loadingPrice = false);
  }

  Future<void> _applyCoupon() async {
    final code = _couponCode.text.trim();
    if (code.isEmpty || widget.patientId == null) return;
    setState(() => _checkingCoupon = true);
    try {
      final result = await _repo.validateCoupon(
        code: code,
        patient: widget.patientId!,
        branch: widget.branchId!,
        examinationType: widget.examinationTypeId!,
        clinic: widget.clinicId,
      );
      _couponResult = result;
      _m.couponApplied = result.valid ? (result.code ?? code.toUpperCase()) : null;
      _m.couponAmount = result.valid ? result.amount : 0;
    } catch (e) {
      _couponResult = CouponValidation(
          valid: false,
          message: e.toString().replaceFirst('Exception: ', ''),
          amount: 0,
          total: _m.price);
      _m.couponApplied = null;
    }
    if (mounted) setState(() => _checkingCoupon = false);
  }

  Widget _choice(String value, String label, String group, ValueChanged<String> onChanged) {
    final selected = value == group;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => onChanged(value)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.hintColor);

    if (_loadingPrice) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_m.price <= 0) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('This examination is free at this branch: nothing to pay.',
              style: theme.textTheme.bodyMedium),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Price, discount and payment',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Price at this branch: ${formatMoney(_m.price)}', style: muted),
            const SizedBox(height: 12),

            _sourcePicker(context),

            // Discount or coupon
            const Text('Discount or coupon', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                if (widget.edit)
                  _choice('keep', 'Keep', _m.adjustmentKind, (v) => _m.adjustmentKind = v),
                _choice('none', widget.edit ? 'Remove' : 'None', _m.adjustmentKind,
                    (v) => _m.adjustmentKind = v),
                if (_canDiscount)
                  _choice('discount', 'Discount', _m.adjustmentKind,
                      (v) => _m.adjustmentKind = v),
                _choice('coupon', 'Coupon', _m.adjustmentKind, (v) => _m.adjustmentKind = v),
              ],
            ),
            if (_m.adjustmentKind == 'discount') ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  _choice('percentage', '%', _m.discountType, (v) => _m.discountType = v),
                  _choice('fixed', 'EGP', _m.discountType, (v) => _m.discountType = v),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _discountValue,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (value) => setState(() => _m.discountValue = num.tryParse(value)),
                decoration: InputDecoration(
                  labelText: _m.discountType == 'percentage' ? 'Percent' : 'Amount (EGP)',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _discountReason,
                maxLength: 200,
                onChanged: (value) => setState(() => _m.discountReason = value),
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  hintText: 'e.g. Staff family',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            if (_m.adjustmentKind == 'coupon') ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _couponCode,
                      textCapitalization: TextCapitalization.characters,
                      onChanged: (_) => setState(() {
                        _m.couponApplied = null;
                        _couponResult = null;
                      }),
                      decoration: const InputDecoration(
                        labelText: 'Coupon code',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _checkingCoupon ? null : _applyCoupon,
                    child: Text(_checkingCoupon ? 'Checking…' : 'Apply'),
                  ),
                ],
              ),
              if (_couponResult != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _couponResult!.message,
                    style: TextStyle(
                      color: _couponResult!.valid ? Colors.green.shade700 : Colors.red.shade600,
                    ),
                  ),
                ),
            ],

            const Divider(height: 24),
            _row('Price', formatMoney(_m.price)),
            _row('Discount', _m.adjustment > 0 ? '−${formatMoney(_m.adjustment)}' : '—'),
            _row('Total', formatMoney(_m.total, freeForZero: true), strong: true),

            if (!widget.edit && _m.total > 0 && _m.sourceCollects) ...[
              const Divider(height: 24),
              Text('${_m.source!.name} pays for this visit: nothing is taken from the patient.',
                  style: TextStyle(color: Colors.green.shade700)),
            ],
            if (!widget.edit && _m.total > 0 && !_m.sourceCollects) ...[
              const Divider(height: 24),
              const Text('Payment now', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  _choice('unpaid', 'Unpaid', _m.paymentStatus, (v) => _m.paymentStatus = v),
                  _choice('partial', 'Partially paid', _m.paymentStatus,
                      (v) => _m.paymentStatus = v),
                  _choice('paid', 'Paid in full', _m.paymentStatus, (v) => _m.paymentStatus = v),
                ],
              ),
              if (_m.paymentStatus == 'partial') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _partialAmount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (value) => setState(() => _m.partialAmount = num.tryParse(value)),
                  decoration: const InputDecoration(
                    labelText: 'Amount paid now (EGP)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              if (_m.paymentStatus != 'unpaid') ...[
                const SizedBox(height: 8),
                PaymentMethodDropdown(
                  value: _m.paymentMethod,
                  clinicId: widget.clinicId,
                  label: 'Paid with',
                  onChanged: (value) => setState(() => _m.paymentMethod = value),
                ),
              ],
              const SizedBox(height: 8),
              _row('Due at check-in', formatMoney(_m.dueAtCheckIn), strong: true),
            ],
            if (_m.problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_m.problem!, style: TextStyle(color: Colors.orange.shade800)),
              ),
          ],
        ),
      ),
    );
  }

  /// Optional source (insurer, partner): who pays and what it takes.
  Widget _sourcePicker(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<List<AppointmentSource>>(
      future: _sources,
      builder: (context, snapshot) {
        final sources = snapshot.data ?? const <AppointmentSource>[];
        if (sources.isEmpty) return const SizedBox.shrink();
        // Editing starts from the appointment's own source until the picker is touched.
        if (widget.edit && !_m.sourceTouched && _m.source == null) {
          _m.source = sources.where((s) => s.id == widget.initialSource).firstOrNull;
        }
        final value = sources.any((s) => s.id == _m.source?.id) ? _m.source!.id : null;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String?>(
                key: ValueKey('source-${sources.length}'),
                initialValue: value,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Source (optional)',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('None (walk-in)')),
                  ...sources.map((s) => DropdownMenuItem<String?>(value: s.id, child: Text(s.name))),
                ],
                onChanged: (id) => setState(() {
                  _m.source = sources.where((s) => s.id == id).firstOrNull;
                  _m.sourceTouched = true;
                }),
              ),
              if (_m.source != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    [describeSource(_m.source!), sourceExample(_m.source!, _m.total)]
                        .join('\n'),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label),
            Text(value, style: TextStyle(fontWeight: strong ? FontWeight.w700 : FontWeight.w500)),
          ],
        ),
      );
}
