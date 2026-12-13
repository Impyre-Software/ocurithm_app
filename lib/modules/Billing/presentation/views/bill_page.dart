import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/auth_service.dart';
import '../../../../core/utils/capability_keys.dart';
import '../../../../core/utils/capability_services.dart';
import '../../../../core/utils/snackbar_service.dart';
import '../../data/models/billing_models.dart';
import '../../data/repos/billing_repo.dart';
import '../widgets/bill_discount_sheet.dart';
import '../widgets/bill_pdf.dart';
import '../widgets/billing_widgets.dart';

/// One bill: lines, discount or coupon, totals, payments and refunds, and the
/// ledger entries it produced, with Collect / Refund / Void / Print. Opened for
/// an appointment (cards, patient history) or a bill (lists). Pops `true` when
/// money moved, so the caller can refresh.
class BillPage extends StatefulWidget {
  const BillPage({super.key, this.appointmentId, this.billId})
      : assert(appointmentId != null || billId != null);

  final String? appointmentId;
  final String? billId;

  @override
  State<BillPage> createState() => _BillPageState();
}

class _BillPageState extends State<BillPage> {
  final _repo = BillingRepo();
  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  String? _error;
  Bill? _bill;
  List<BillLedgerEntry> _legacyEntries = const [];
  bool _showLedger = false;

  static final _date = DateFormat('EEE, d MMM yyyy · h:mm a');
  static final _short = DateFormat('d MMM, h:mm a');

  bool get _canHandleMoney =>
      CapabilityServices.hasCapability(CapabilityKeys.editAppointmentsReceptionist) ||
      CapabilityServices.hasCapability(CapabilityKeys.manageBillings);
  bool get _canVoid => CapabilityServices.hasCapability(CapabilityKeys.manageBillings);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (widget.billId != null) {
        _bill = await _repo.getBill(widget.billId!);
      } else {
        final result = await _repo.getByAppointment(widget.appointmentId!);
        _bill = result.bill;
        _legacyEntries = result.transactions;
      }
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _run(Future<Bill> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      final bill = await action();
      _changed = true;
      if (!mounted) return;
      setState(() => _bill = bill);
      SnackbarService.showSuccess(context, message: success);
    } catch (e) {
      if (!mounted) return;
      SnackbarService.showError(context, message: e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discount(Bill bill) async {
    final updated = await showBillDiscountSheet(context, bill: bill);
    if (updated == null || !mounted) return;
    _changed = true;
    setState(() => _bill = updated);
  }

  Future<void> _collect(Bill bill) async {
    // One id per opening: a retry of this confirm records the payment once.
    final requestId = newRequestId();
    final input = await showMoneySheet(
      context,
      title: 'Collect payment',
      subtitle: 'Bill ${bill.billNumber}. ${formatMoney(bill.balanceDue)} is due.',
      confirmLabel: 'Collect',
      defaultAmount: bill.balanceDue,
      maxAmount: bill.balanceDue,
      clinicId: bill.clinicId,
    );
    if (input == null) return;
    await _run(
      () => _repo.collect(bill.id,
          amount: input.amount,
          paymentMethod: input.paymentMethod,
          note: input.note,
          requestId: requestId),
      'Payment collected',
    );
  }

  Future<void> _refund(Bill bill) async {
    final requestId = newRequestId();
    final methods = bill.paidByMethod.entries
        .where((entry) => entry.value > 0)
        .map((entry) => entry.key)
        .toList();
    final input = await showMoneySheet(
      context,
      title: 'Refund',
      subtitle: 'Bill ${bill.billNumber}. Up to ${formatMoney(bill.netPaid)} can be refunded.',
      confirmLabel: 'Refund',
      defaultAmount: bill.balanceDue < 0 ? -bill.balanceDue : 0,
      maxAmount: bill.netPaid,
      clinicId: bill.clinicId,
      methods: methods,
      defaultMethod: methods.length == 1 ? methods.first : null,
    );
    if (input == null) return;
    await _run(
      () => _repo.refund(bill.id,
          amount: input.amount,
          paymentMethod: input.paymentMethod,
          note: input.note,
          requestId: requestId),
      'Refund recorded',
    );
  }

  Future<void> _void(Bill bill, BillLine line) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Void "${line.name}"?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'The line stays on the bill, struck through, with your reason. If it was collected, the bill shows the amount to refund.'),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: 200,
                onChanged: (_) => setDialogState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Why is it voided?',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep it')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
              onPressed: controller.text.trim().length >= 3
                  ? () => Navigator.pop(context, controller.text.trim())
                  : null,
              child: const Text('Void line'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (reason == null) return;
    await _run(() => _repo.voidLine(bill.id, line.id, reason), 'Line voided');
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_bill == null ? 'Bill' : 'Bill ${_bill!.billNumber}'),
          actions: [
            if (_bill != null)
              IconButton(
                tooltip: 'Print / share',
                icon: const Icon(Icons.print_outlined),
                onPressed: () => BillPdf.printBill(_bill!,
                    printedBy: AuthService.currentUser?.name),
              ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _bill == null ? _buildLegacy(context) : _buildBill(context, _bill!),
                  ),
      ),
    );
  }

  Widget _buildLegacy(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No bill (before billing)',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  'This appointment was booked before bills were introduced. Its ledger entries are listed below.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                ),
              ],
            ),
          ),
        ),
        _ledger(context, _legacyEntries),
      ],
    );
  }

  Widget _buildBill(BuildContext context, Bill bill) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.hintColor);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PaymentBadge(billing: bill.summary),
            if (bill.legacy)
              const Chip(label: Text('Before bills'), visualDensity: VisualDensity.compact),
          ],
        ),
        const SizedBox(height: 8),
        if (bill.patientName != null)
          Text(
            '${bill.patientName}${bill.patientSerial == null ? '' : ' · File ${bill.patientSerial}'}',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        Text(
          [
            if (bill.appointmentDate != null) _date.format(bill.appointmentDate!),
            if (bill.branchName != null) bill.branchName,
            if (bill.doctorName != null) 'Dr. ${bill.doctorName}',
          ].join(' · '),
          style: muted,
        ),
        const SizedBox(height: 12),
        if (_busy) const LinearProgressIndicator(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (canCollectPayments() && bill.isOpen && bill.balanceDue > 0)
              FilledButton.icon(
                onPressed: _busy ? null : () => _collect(bill),
                icon: const Icon(Icons.payments_outlined),
                label: Text('Collect ${formatMoney(bill.balanceDue)}'),
              ),
            if (_canHandleMoney && bill.isOpen && bill.netPaid > 0)
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _refund(bill),
                icon: const Icon(Icons.undo),
                label: Text(bill.balanceDue < 0
                    ? 'Refund ${formatMoney(-bill.balanceDue)}'
                    : 'Refund'),
              ),
            if (canApplyDiscounts() && bill.isOpen && bill.coupon == null)
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _discount(bill),
                icon: const Icon(Icons.percent),
                label: Text(bill.discount == null ? 'Discount' : 'Change discount'),
              ),
          ],
        ),
        if (bill.source != null) ...[
          const SizedBox(height: 12),
          _sourceCard(context, bill),
        ],
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ...bill.lines.map((line) => ListTile(
                    dense: true,
                    title: Text(
                      line.name,
                      style: line.voided
                          ? TextStyle(
                              decoration: TextDecoration.lineThrough, color: theme.hintColor)
                          : null,
                    ),
                    subtitle: Text([
                      line.kindLabel,
                      if (line.addedBy != null) 'added by ${line.addedBy}',
                      if (line.voided && line.voidReason != null) 'voided: ${line.voidReason}',
                    ].join(' · ')),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          formatMoney(line.amount),
                          style: line.voided
                              ? TextStyle(
                                  decoration: TextDecoration.lineThrough,
                                  color: theme.hintColor)
                              : null,
                        ),
                        if (_canVoid && bill.isOpen && !line.voided && line.kind != 'examination')
                          IconButton(
                            tooltip: 'Void this line',
                            icon: const Icon(Icons.block, size: 18),
                            onPressed: _busy ? null : () => _void(bill, line),
                          ),
                      ],
                    ),
                  )),
              if (bill.adjustmentLabel != null)
                ListTile(
                  dense: true,
                  title: Text(bill.adjustmentLabel!),
                  trailing: Text('−${formatMoney(bill.discountTotal)}'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            _tile(context, 'Total', formatMoney(bill.total)),
            _tile(context, 'Paid', formatMoney(bill.paidTotal)),
            _tile(context, 'Refunded', formatMoney(bill.refundedTotal)),
            _tile(context, bill.balanceDue < 0 ? 'Overpaid' : 'Balance due',
                formatMoney(bill.balanceDue.abs())),
          ],
        ),
        const SizedBox(height: 16),
        Text('Payments and refunds',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        if (bill.payments.isEmpty) Text('Nothing paid yet.', style: muted),
        ...bill.payments.map((payment) => ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                  '${payment.isRefund ? 'Refund' : 'Payment'} · ${paymentStageLabels[payment.stage] ?? payment.stage} · ${payment.paymentMethodTitle ?? '—'}'),
              subtitle: Text([
                if (payment.at != null) _short.format(payment.at!),
                if (payment.by != null) payment.by!,
                if (payment.note != null && payment.note!.isNotEmpty) payment.note!,
              ].join(' · ')),
              trailing: Text(
                '${payment.isRefund ? '−' : '+'}${formatMoney(payment.amount)}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: payment.isRefund ? Colors.red.shade600 : Colors.green.shade600,
                ),
              ),
            )),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => setState(() => _showLedger = !_showLedger),
          child: Text(
              '${_showLedger ? 'Hide' : 'Show'} ledger entries (${bill.transactions.length})'),
        ),
        if (_showLedger) ...[
          _ledger(context, bill.transactions),
          Text(
            'The doctor and branch shares are posted at check-in'
            '${bill.commissionPct > 0 ? ' (doctor commission ${bill.commissionPct}%)' : ''}'
            '${bill.assistantName != null ? ', assistant Dr. ${bill.assistantName} ${bill.assistantCommissionPct}%' : ''}; '
            'add-ons reach the branch when collected.',
            style: muted,
          ),
        ],
      ],
    );
  }

  /// The source the visit came through: its share, VAT, what it covers or owes.
  Widget _sourceCard(BuildContext context, Bill bill) {
    final theme = Theme.of(context);
    final source = bill.source!;
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.handshake_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Source: ${source.name}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Text(source.collectedByLabel, style: theme.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 8),
            row(
                'Share${source.shareMethod == null ? '' : ' (${describeAdjustment(source.shareMethod!, source.shareValue ?? 0)})'}',
                formatMoney(bill.sourceShare)),
            if (bill.sourceVat > 0)
              row('VAT${source.vatRate == null ? '' : ' ${source.vatRate}% ${source.vatMode ?? ''}'}',
                  formatMoney(bill.sourceVat)),
            if (bill.sourceCovered > 0) row('Paid by the source', formatMoney(bill.sourceCovered)),
            if (bill.dueFromSource > 0) row('Due from the source', formatMoney(bill.dueFromSource)),
            if (bill.owedToSource > 0) row('Owed to the source', formatMoney(bill.owedToSource)),
            const SizedBox(height: 4),
            Text(
              bill.settlementId == null
                  ? 'Not settled with the source yet.'
                  : 'Settled in ${bill.settlementNumber ?? 'a settlement'}.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _ledger(BuildContext context, List<BillLedgerEntry> entries) {
    final theme = Theme.of(context);
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text('No ledger entries.', style: TextStyle(color: theme.hintColor)),
      );
    }
    return Column(
      children: entries
          .map((entry) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${entry.label}${entry.isReversed ? ' · reversed' : ''}'),
                subtitle: Text([
                  if (entry.createdAt != null) _short.format(entry.createdAt!),
                  if (entry.accountName != null) entry.accountName!,
                ].join(' · ')),
                trailing: Text(
                  '${entry.isCredit ? '+' : '−'}${formatMoney(entry.amount)}',
                  style: TextStyle(
                    color: entry.isCredit ? Colors.green.shade600 : Colors.red.shade600,
                  ),
                ),
              ))
          .toList(),
    );
  }
}
