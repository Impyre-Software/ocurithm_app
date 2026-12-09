import 'package:flutter/material.dart';

import '../../../core/utils/capability_keys.dart';
import '../../../core/utils/capability_services.dart';
import '../../../core/utils/snackbar_service.dart';
import '../../../core/widgets/scaffold_style.dart';
import '../../Billing/data/models/billing_models.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';

/// `20% + 14% VAT (exclusive) · the source pays`.
String describeSource(AppointmentSource source) => [
      '${describeAdjustment(source.shareMethod, source.shareValue)}'
          '${(source.vatRate ?? 0) > 0 ? ' + ${source.vatRate}% VAT (${source.vatMode ?? 'exclusive'})' : ''}',
      source.sourceCollects ? 'the source pays' : 'the patient pays the clinic',
    ].join(' · ');

/// One line on what a source takes from a visit of [net] EGP.
String sourceExample(AppointmentSource source, num net) {
  final split = SourceSplit.compute(
    shareMethod: source.shareMethod,
    shareValue: source.shareValue,
    vatRate: source.vatRate,
    vatMode: source.vatMode,
    sourceCollects: source.sourceCollects,
    net: net,
  );
  final base = 'On ${formatMoney(net)}: share ${formatMoney(split.share)}'
      '${split.vat > 0 ? ' + VAT ${formatMoney(split.vat)}' : ''}; '
      'doctor and branch split ${formatMoney(split.splitBase)}';
  return source.sourceCollects
      ? '$base · the source owes the clinic ${formatMoney(split.dueFromSource)}'
      : '$base · the clinic owes the source ${formatMoney(split.owedToSource)}';
}

/// Configuration → Appointment sources (cycle 4 item 11): insurers, partners
/// and agents a visit can come through, with their share and who collects.
class AppointmentSourcesView extends StatefulWidget {
  const AppointmentSourcesView({super.key});

  @override
  State<AppointmentSourcesView> createState() => _AppointmentSourcesViewState();
}

class _AppointmentSourcesViewState extends State<AppointmentSourcesView> {
  late Future<List<AppointmentSource>> _future = FinanceRepo().sources();

  bool get _canManage => CapabilityServices.hasCapability(CapabilityKeys.manageAppointmentSources);

  void _reload() => setState(() => _future = FinanceRepo().sources());

  Future<void> _edit([AppointmentSource? source]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _SourceForm(source: source),
    );
    if (saved == true) _reload();
  }

  Future<void> _delete(AppointmentSource source) async {
    final ok = await confirmAction(context,
        title: 'Delete ${source.name}?',
        message: 'A source with visits cannot be deleted; make it inactive instead.');
    if (!ok) return;
    try {
      await FinanceRepo().deleteSource(source.id);
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: 'Source deleted');
      _reload();
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScaffold(
      title: 'Appointment Sources',
      actions: [
        if (_canManage)
          IconButton(tooltip: 'Add source', icon: const Icon(Icons.add), onPressed: () => _edit()),
      ],
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<List<AppointmentSource>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) return ListView(children: [ListMessage(errorText(snapshot.error!))]);
            final sources = snapshot.data!;
            if (sources.isEmpty) {
              return ListView(children: const [
                ListMessage('No sources yet. Add the insurers and partners that send patients.'),
              ]);
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: sources
                  .map((source) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          onTap: _canManage ? () => _edit(source) : null,
                          title: Text(source.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(describeSource(source)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!source.isActive)
                                Text('Inactive', style: TextStyle(color: theme.hintColor)),
                              if (_canManage)
                                IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => _delete(source)),
                            ],
                          ),
                        ),
                      ))
                  .toList(),
            );
          },
        ),
      ),
    );
  }
}

class _SourceForm extends StatefulWidget {
  const _SourceForm({this.source});

  final AppointmentSource? source;

  @override
  State<_SourceForm> createState() => _SourceFormState();
}

class _SourceFormState extends State<_SourceForm> {
  AppointmentSource? get s => widget.source;
  late final _name = TextEditingController(text: s?.name ?? '');
  late final _share = TextEditingController(text: s == null ? '' : '${s!.shareValue}');
  late final _vat = TextEditingController(text: s?.vatRate == null ? '' : '${s!.vatRate}');
  late final _note = TextEditingController(text: s?.note ?? '');
  late String _collectedBy = s?.collectedBy ?? 'clinic';
  late String _shareMethod = s?.shareMethod ?? 'percentage';
  late String _vatMode = s?.vatMode ?? 'exclusive';
  late bool _isActive = s?.isActive ?? true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _share.dispose();
    _vat.dispose();
    _note.dispose();
    super.dispose();
  }

  num? get _shareValue => num.tryParse(_share.text.trim());
  num? get _vatRate => _vat.text.trim().isEmpty ? 0 : num.tryParse(_vat.text.trim());

  String? get _shareError {
    if (_share.text.trim().isEmpty) return null;
    final value = _shareValue;
    if (value == null || value < 0) return 'Enter 0 or more';
    if (_shareMethod == 'percentage' && value > 100) return 'At most 100%';
    return null;
  }

  String? get _vatError {
    final rate = _vatRate;
    if (rate == null || rate < 0 || rate > 100) return 'Between 0 and 100';
    return null;
  }

  bool get _isValid =>
      _name.text.trim().length >= 2 &&
      _share.text.trim().isNotEmpty &&
      _shareError == null &&
      _vatError == null;

  AppointmentSource get _draft => AppointmentSource(
        id: s?.id ?? '',
        name: _name.text.trim(),
        collectedBy: _collectedBy,
        shareMethod: _shareMethod,
        shareValue: _shareValue ?? 0,
        vatRate: _vatRate,
        vatMode: _vatMode,
        note: _note.text.trim(),
        isActive: _isActive,
      );

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await FinanceRepo().saveSource(_draft.toJson(), id: s?.id);
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: 'Source saved');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      SnackbarService.showError(context, message: errorText(e));
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s == null ? 'New source' : 'Edit ${s!.name}',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _collectedBy,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Who pays', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 'clinic', child: Text('The patient pays the clinic')),
                DropdownMenuItem(value: 'source', child: Text('The source pays (insurance)')),
              ],
              onChanged: (value) => setState(() => _collectedBy = value ?? 'clinic'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _shareMethod,
                    decoration: const InputDecoration(labelText: 'Share', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'percentage', child: Text('Percentage')),
                      DropdownMenuItem(value: 'fixed', child: Text('Fixed (EGP)')),
                    ],
                    onChanged: (value) => setState(() => _shareMethod = value ?? 'percentage'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _share,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _shareMethod == 'percentage' ? 'Percent' : 'Amount',
                      border: const OutlineInputBorder(),
                      errorText: _shareError,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _vat,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'VAT % (optional)',
                      border: const OutlineInputBorder(),
                      errorText: _vatError,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _vatMode,
                    decoration: const InputDecoration(labelText: 'VAT is', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'exclusive', child: Text('On top')),
                      DropdownMenuItem(value: 'inclusive', child: Text('Included')),
                    ],
                    onChanged: (value) => setState(() => _vatMode = value ?? 'exclusive'),
                  ),
                ),
              ],
            ),
            if (_isValid) ...[
              const SizedBox(height: 8),
              Text(sourceExample(_draft, 300),
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)', border: OutlineInputBorder()),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              subtitle: const Text('Inactive sources cannot be picked for new bookings.'),
              value: _isActive,
              onChanged: (value) => setState(() => _isActive = value),
            ),
            FilledButton(
              onPressed: _isValid && !_saving ? _save : null,
              child: Text(_saving ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }
}
