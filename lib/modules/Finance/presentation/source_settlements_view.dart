import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/utils/auth_service.dart';
import '../../../core/utils/capability_keys.dart';
import '../../../core/utils/capability_services.dart';
import '../../../core/utils/snackbar_service.dart';
import '../../../core/widgets/scaffold_style.dart';
import '../../Billing/data/models/billing_models.dart';
import '../../Billing/presentation/widgets/billing_widgets.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';

bool get _canManage => CapabilityServices.hasCapability(CapabilityKeys.manageAppointmentSources);

/// Accounting → Source settlements (cycle 4 item 12): pick a source and period,
/// tick the visits to settle, see both totals netted, and record the money that
/// moved (received from or paid to the source). History below.
class SourceSettlementsView extends StatefulWidget {
  const SourceSettlementsView({super.key});

  @override
  State<SourceSettlementsView> createState() => _SourceSettlementsViewState();
}

class _SourceSettlementsViewState extends State<SourceSettlementsView> {
  final _repo = FinanceRepo();
  late final Future<List<AppointmentSource>> _sources = _repo.sources();
  late Future<({List<Settlement> items, int totalPages})> _history = _repo.settlements();

  void _reloadHistory() => setState(() => _history = _repo.settlements());

  Future<void> _settle() async {
    final settlement = await Get.to<Settlement>(() => _NewSettlementPage(sources: _sources));
    if (settlement == null) return;
    _reloadHistory();
    final changed = await Get.to<bool>(() => SettlementPage(settlementId: settlement.id));
    if (changed == true) _reloadHistory();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScaffold(
      title: 'Source Settlements',
      body: RefreshIndicator(
        onRefresh: () async => _reloadHistory(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (_canManage)
              FilledButton.icon(
                onPressed: _settle,
                icon: const Icon(Icons.handshake_outlined),
                label: const Text('Settle with a source'),
              ),
            const SizedBox(height: 16),
            Text('History', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            FutureBuilder<({List<Settlement> items, int totalPages})>(
              future: _history,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                      padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
                }
                if (snapshot.hasError) return ListMessage(errorText(snapshot.error!));
                final items = snapshot.data!.items;
                if (items.isEmpty) return const ListMessage('No settlements yet.');
                return Column(
                  children: items
                      .map((settlement) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              onTap: () async {
                                final changed = await Get.to<bool>(
                                    () => SettlementPage(settlementId: settlement.id));
                                if (changed == true) _reloadHistory();
                              },
                              title: Text('${settlement.settlementNumber} · ${settlement.sourceName}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    decoration: settlement.isVoided ? TextDecoration.lineThrough : null,
                                  )),
                              subtitle: Text([
                                if (settlement.createdAt != null) shortDate.format(settlement.createdAt!),
                                settlement.directionLabel,
                                if (settlement.isVoided) 'Voided',
                              ].join(' · ')),
                              trailing: Text(formatMoney(settlement.amount),
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ))
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _NewSettlementPage extends StatefulWidget {
  const _NewSettlementPage({required this.sources});

  final Future<List<AppointmentSource>> sources;

  @override
  State<_NewSettlementPage> createState() => _NewSettlementPageState();
}

class _NewSettlementPageState extends State<_NewSettlementPage> {
  final _repo = FinanceRepo();
  final _note = TextEditingController();

  /// One per opening: a retried confirm records one settlement.
  final String _requestId = newRequestId();
  String? _source;
  String? _branch;
  DateTimeRange? _period;
  Future<SettlementPreview>? _preview;
  final Set<String> _excluded = {};
  String? _paymentMethod;
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _load() {
    _excluded.clear();
    setState(() => _preview = _source == null
        ? null
        : _repo.settlementPreview(
            source: _source!, from: _period?.start, to: _period?.end, branch: _branch));
  }

  Future<void> _create(List<SettlementItem> chosen, SettlementTotals totals) async {
    setState(() => _saving = true);
    try {
      final settlement = await _repo.createSettlement({
        'source': _source,
        if (_period != null) 'from': FinanceRepo.day(_period!.start),
        if (_period != null) 'to': FinanceRepo.day(_period!.end),
        if (_branch != null) 'branch': _branch,
        'bills': chosen.map((item) => item.bill).toList(),
        if (totals.direction != 'none') 'paymentMethod': _paymentMethod,
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
        'requestId': _requestId,
      });
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: 'Settlement ${settlement.settlementNumber} recorded');
      Navigator.of(context).pop(settlement);
    } catch (e) {
      if (!mounted) return;
      SnackbarService.showError(context, message: errorText(e));
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.hintColor);
    return Scaffold(
      appBar: AppBar(title: const Text('Settle with a source')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FutureBuilder<List<AppointmentSource>>(
            future: widget.sources,
            builder: (context, snapshot) => DropdownButtonFormField<String>(
              key: ValueKey('src-${snapshot.data?.length}'),
              initialValue: _source,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Source', border: OutlineInputBorder()),
              items: (snapshot.data ?? [])
                  .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                  .toList(),
              onChanged: (value) {
                _source = value;
                _load();
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.date_range, size: 18),
                label: Text(_period == null
                    ? 'Any date'
                    : '${shortDate.format(_period!.start)} – ${shortDate.format(_period!.end)}'),
                onPressed: () async {
                  final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2023),
                    lastDate: DateTime.now(),
                    initialDateRange: _period,
                  );
                  if (picked == null) return;
                  _period = picked;
                  _load();
                },
              ),
              if (_period != null)
                IconButton(
                  tooltip: 'Any date',
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _period = null;
                    _load();
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          BranchFilterField(
            value: _branch,
            onChanged: (value) {
              _branch = value;
              _load();
            },
          ),
          const SizedBox(height: 16),
          if (_preview == null)
            const ListMessage('Choose a source to see its unsettled visits.')
          else
            FutureBuilder<SettlementPreview>(
              future: _preview,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                      padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
                }
                if (snapshot.hasError) return ListMessage(errorText(snapshot.error!));
                final items = snapshot.data!.items;
                if (items.isEmpty) return const ListMessage('No unsettled visits for this filter.');
                final chosen = items.where((item) => !_excluded.contains(item.bill)).toList();
                final totals = SettlementTotals.fromItems(chosen);
                final needsMethod = totals.direction != 'none';
                final canSave = _canManage &&
                    chosen.isNotEmpty &&
                    (!needsMethod || _paymentMethod != null) &&
                    !_saving;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${chosen.length} of ${items.length} visits', style: muted),
                    ...items.map((item) => CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: !_excluded.contains(item.bill),
                          onChanged: (value) => setState(() =>
                              value == true ? _excluded.remove(item.bill) : _excluded.add(item.bill)),
                          title: Text(
                              '${item.patientName ?? 'Patient'} · ${item.billNumber ?? ''}'),
                          subtitle: Text([
                            if (item.appointmentDate != null) shortDate.format(item.appointmentDate!),
                            if (item.branchName != null) item.branchName!,
                            'net ${formatMoney(item.net)}',
                            'share ${formatMoney(item.share + item.vat)}',
                          ].join(' · ')),
                          secondary: Text(
                            item.dueFromSource > 0
                                ? '+${formatMoney(item.dueFromSource)}'
                                : '−${formatMoney(item.owedToSource)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: item.dueFromSource > 0 ? Colors.green.shade700 : Colors.red.shade600,
                            ),
                          ),
                        )),
                    const Divider(),
                    AmountRow('Due from the source', formatMoney(totals.dueFromSource)),
                    AmountRow('Owed to the source', formatMoney(totals.owedToSource)),
                    const SizedBox(height: 4),
                    Text(
                      totals.direction == 'in'
                          ? 'Receive ${formatMoney(totals.amount)} from the source'
                          : totals.direction == 'out'
                              ? 'Pay ${formatMoney(totals.amount)} to the source'
                              : 'Both sides cancel out: no money moves',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    if (needsMethod)
                      PaymentMethodDropdown(
                        value: _paymentMethod,
                        label: totals.direction == 'in' ? 'Received into' : 'Paid from',
                        onChanged: (value) => setState(() => _paymentMethod = value),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _note,
                      maxLength: 500,
                      decoration: const InputDecoration(
                          labelText: 'Note (optional)', border: OutlineInputBorder()),
                    ),
                    FilledButton(
                      onPressed: canSave ? () => _create(chosen, totals) : null,
                      child: Text(_saving
                          ? 'Saving…'
                          : totals.direction == 'in'
                              ? 'Record receiving ${formatMoney(totals.amount)}'
                              : totals.direction == 'out'
                                  ? 'Record paying ${formatMoney(totals.amount)}'
                                  : 'Settle ${chosen.length} visits'),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

/// One settlement: the statement of visits, totals, the money that moved,
/// Print / share (PDF) and Void. Pops `true` when voided.
class SettlementPage extends StatefulWidget {
  const SettlementPage({super.key, required this.settlementId});

  final String settlementId;

  @override
  State<SettlementPage> createState() => _SettlementPageState();
}

class _SettlementPageState extends State<SettlementPage> {
  final _repo = FinanceRepo();
  late Future<Settlement> _future = _repo.settlement(widget.settlementId);
  bool _changed = false;
  bool _busy = false;

  Future<void> _void(Settlement settlement) async {
    final reason = await askReason(context,
        title: 'Void ${settlement.settlementNumber}?',
        message: 'Its ledger entries are reversed and the visits become unsettled again.',
        confirmLabel: 'Void');
    if (reason == null) return;
    setState(() => _busy = true);
    try {
      final updated = await _repo.voidSettlement(settlement.id, reason);
      _changed = true;
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: 'Settlement voided');
      setState(() => _future = Future.value(updated));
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
      child: FutureBuilder<Settlement>(
        future: _future,
        builder: (context, snapshot) {
          final settlement = snapshot.data;
          return Scaffold(
            appBar: AppBar(
              title: Text(settlement == null ? 'Settlement' : settlement.settlementNumber),
              actions: [
                if (settlement != null)
                  IconButton(
                    tooltip: 'Print / share',
                    icon: const Icon(Icons.print_outlined),
                    onPressed: () => SettlementPdf.print(settlement),
                  ),
              ],
            ),
            body: snapshot.connectionState != ConnectionState.done
                ? const Center(child: CircularProgressIndicator())
                : snapshot.hasError
                    ? ListMessage(errorText(snapshot.error!))
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text(settlement!.sourceName,
                              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                          Text(
                              [
                                if (settlement.createdAt != null) shortDate.format(settlement.createdAt!),
                                if (settlement.branchName != null) settlement.branchName!,
                                if (settlement.periodFrom != null && settlement.periodTo != null)
                                  '${shortDate.format(settlement.periodFrom!)} – ${shortDate.format(settlement.periodTo!)}',
                              ].join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
                          if (settlement.isVoided) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                  'Voided${settlement.voidedBy == null ? '' : ' by ${settlement.voidedBy}'}: ${settlement.voidReason ?? ''}'),
                            ),
                          ],
                          const SizedBox(height: 12),
                          StatGrid(children: [
                            StatTile(label: 'Due from the source', value: formatMoney(settlement.totalDueFromSource)),
                            StatTile(label: 'Owed to the source', value: formatMoney(settlement.totalOwedToSource)),
                            StatTile(
                                label: settlement.directionLabel,
                                value: formatMoney(settlement.amount),
                                hint: settlement.paymentMethod,
                                strong: true),
                            StatTile(label: 'Visits', value: '${settlement.items.length}'),
                          ]),
                          if (settlement.note != null && settlement.note!.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(settlement.note!),
                          ],
                          const SizedBox(height: 12),
                          if (_busy) const LinearProgressIndicator(),
                          if (_canManage && !settlement.isVoided)
                            OutlinedButton.icon(
                              onPressed: _busy ? null : () => _void(settlement),
                              icon: const Icon(Icons.block),
                              label: const Text('Void settlement'),
                            ),
                          const SizedBox(height: 12),
                          Text('Visits', style: theme.textTheme.titleSmall),
                          ...settlement.items.map((item) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text('${item.patientName ?? 'Patient'} · ${item.billNumber ?? ''}'),
                                subtitle: Text([
                                  if (item.appointmentDate != null) shortDate.format(item.appointmentDate!),
                                  'net ${formatMoney(item.net)}',
                                  'share ${formatMoney(item.share + item.vat)}',
                                ].join(' · ')),
                                trailing: Text(item.dueFromSource > 0
                                    ? '+${formatMoney(item.dueFromSource)}'
                                    : '−${formatMoney(item.owedToSource)}'),
                              )),
                        ],
                      ),
          );
        },
      ),
    );
  }
}

/// The printable settlement statement (A4), through the system print / share sheet.
class SettlementPdf {
  static Future<void> print(Settlement settlement) async {
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Bold.ttf'));
    pw.TextStyle style({bool strong = false, double size = 10}) =>
        pw.TextStyle(font: strong ? bold : regular, fontSize: size);
    String day(DateTime? date) => date == null ? '' : shortDate.format(date);

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (context) => [
        pw.Text('Settlement ${settlement.settlementNumber}', style: style(strong: true, size: 18)),
        pw.Text(
            [
              settlement.sourceName,
              if (settlement.branchName != null) settlement.branchName!,
              if (settlement.periodFrom != null) '${day(settlement.periodFrom)} – ${day(settlement.periodTo)}',
              if (settlement.isVoided) 'VOIDED',
            ].join(' · '),
            style: style()),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headerStyle: style(strong: true, size: 9),
          cellStyle: style(size: 9),
          headers: ['Date', 'Bill', 'Patient', 'Net', 'Share + VAT', 'Due', 'Owed'],
          data: settlement.items
              .map((item) => [
                    day(item.appointmentDate),
                    item.billNumber ?? '',
                    item.patientName ?? '',
                    formatMoney(item.net),
                    formatMoney(item.share + item.vat),
                    formatMoney(item.dueFromSource),
                    formatMoney(item.owedToSource),
                  ])
              .toList(),
        ),
        pw.SizedBox(height: 12),
        pw.Text('Due from the source: ${formatMoney(settlement.totalDueFromSource)}', style: style()),
        pw.Text('Owed to the source: ${formatMoney(settlement.totalOwedToSource)}', style: style()),
        pw.Text(
            '${settlement.directionLabel}: ${formatMoney(settlement.amount)}'
            '${settlement.paymentMethod == null ? '' : ' (${settlement.paymentMethod})'}',
            style: style(strong: true, size: 12)),
        if (settlement.note != null && settlement.note!.isNotEmpty)
          pw.Text('Note: ${settlement.note}', style: style()),
        pw.SizedBox(height: 16),
        pw.Text(
            'Printed${AuthService.currentUser?.name == null ? '' : ' by ${AuthService.currentUser!.name}'} '
            'at ${shortDate.format(DateTime.now())}',
            style: style(size: 8)),
      ],
    ));
    await Printing.layoutPdf(
        onLayout: (format) async => doc.save(), name: 'Settlement_${settlement.settlementNumber}.pdf');
  }
}
