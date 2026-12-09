import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/api/api_handler.dart';
import '../../../core/utils/snackbar_service.dart';
import '../../../core/widgets/scaffold_style.dart';
import '../../Billing/data/models/billing_models.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';

/// Accounting → Report (cycle 6 item 9): one row per visit with its bill and shares,
/// filtered by branches, exam types, sources, save reasons and doctors (several of
/// each), with totals over every match and a CSV copy.
class AccountingReportView extends StatefulWidget {
  const AccountingReportView({super.key});

  @override
  State<AccountingReportView> createState() => _AccountingReportViewState();
}

class _AccountingReportViewState extends State<AccountingReportView> {
  final _api = ApiHandler();
  DateTimeRange _period = thisMonth();
  final Map<String, Set<String>> _picked = {
    'branches': {},
    'examinationTypes': {},
    'sources': {},
    'saveReasons': {},
    'doctors': {},
  };
  final Map<String, List<Option>> _options = {};
  bool _includeCancelled = false;
  int _page = 1;
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadOptions();
    _load();
  }

  Map<String, dynamic> get _query => {
        'from': FinanceRepo.day(_period.start),
        'to': FinanceRepo.day(_period.end),
        for (final entry in _picked.entries)
          if (entry.value.isNotEmpty) entry.key: entry.value.join(','),
        if (_includeCancelled) 'includeCancelled': true,
      };

  Future<List<Option>> _lookup(String path, String listKey, {String nameKey = 'name'}) async {
    final result = await _api.get<List<Option>>(
      path,
      queryParameters: {'pagination': 'false'},
      fromJson: (json) => fList(json, listKey)
          .map((x) => Option(fId(x) ?? '', (x[nameKey] ?? x['user']?['name'] ?? '').toString()))
          .toList(),
    );
    return result.data ?? const [];
  }

  Future<void> _loadOptions() async {
    final repo = FinanceRepo();
    final results = await Future.wait([
      repo.branches().catchError((Object _) => <Option>[]),
      _lookup('examinationTypes', 'examinationTypes').catchError((Object _) => <Option>[]),
      repo.sources().then((s) => s.map((x) => Option(x.id, x.name)).toList()).catchError((Object _) => <Option>[]),
      _lookup('saveReasons', 'saveReasons').catchError((Object _) => <Option>[]),
      _lookup('doctors', 'doctors').catchError((Object _) => <Option>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _options['branches'] = results[0];
      _options['examinationTypes'] = results[1];
      _options['sources'] = results[2];
      _options['saveReasons'] = results[3];
      _options['doctors'] = results[4];
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _api.get<Map<String, dynamic>>(
        'accounting/report',
        queryParameters: {..._query, 'page': _page, 'limit': 50},
        cancelKey: 'accountingReport',
        fromJson: (json) => Map<String, dynamic>.from(json as Map),
      );
      if (result.success != true || result.data == null) {
        throw Exception(result.message ?? 'Could not load the report');
      }
      _data = result.data;
    } catch (e) {
      _error = errorText(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _copyCsv() async {
    try {
      final result = await _api.get<String>(
        'accounting/report/export',
        queryParameters: _query,
        fromJson: (json) => json.toString(),
      );
      if (result.success != true || result.data == null) {
        throw Exception(result.message ?? 'Could not export');
      }
      await Clipboard.setData(ClipboardData(text: result.data!));
      if (mounted) SnackbarService.showSuccess(context, message: 'CSV copied. Paste it into a sheet.');
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    }
  }

  Future<void> _pick(String key, String title) async {
    final options = _options[key] ?? const <Option>[];
    final selected = Set<String>.from(_picked[key]!);
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                trailing: TextButton(
                    onPressed: () => setSheet(selected.clear), child: const Text('Clear')),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final option in options)
                      CheckboxListTile(
                        value: selected.contains(option.id),
                        title: Text(option.name),
                        onChanged: (value) => setSheet(() =>
                            value == true ? selected.add(option.id) : selected.remove(option.id)),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: () => Navigator.pop(context, true), child: const Text('Apply')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (done == true) {
      _picked[key] = selected;
      _page = 1;
      _load();
    }
  }

  Widget _filterChip(String key, String label) {
    final count = _picked[key]!.length;
    return ActionChip(
      label: Text(count == 0 ? 'All $label' : '$count $label'),
      onPressed: () => _pick(key, label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totals = (_data?['totals'] as Map?)?.cast<String, dynamic>() ?? {};
    final rows = ((_data?['rows'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final pagination = (_data?['pagination'] as Map?)?.cast<String, dynamic>() ?? {};
    final totalPages = (pagination['totalPages'] as num?)?.toInt() ?? 1;
    num n(dynamic v) => v is num ? v : 0;

    return CustomScaffold(
      title: 'Accounting Report',
      actions: [
        IconButton(tooltip: 'Copy CSV', icon: const Icon(Icons.copy_all_outlined), onPressed: _copyCsv),
      ],
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.date_range),
              label: Text('${shortDate.format(_period.start)} → ${shortDate.format(_period.end)}'),
              onPressed: () async {
                final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                    initialDateRange: _period);
                if (picked != null) {
                  _period = picked;
                  _page = 1;
                  _load();
                }
              },
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [
              _filterChip('branches', 'branches'),
              _filterChip('examinationTypes', 'exam types'),
              _filterChip('sources', 'sources'),
              _filterChip('saveReasons', 'save reasons'),
              _filterChip('doctors', 'doctors'),
              FilterChip(
                label: const Text('Include cancelled'),
                selected: _includeCancelled,
                onSelected: (value) {
                  _includeCancelled = value;
                  _page = 1;
                  _load();
                },
              ),
            ]),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              ListMessage(_error!)
            else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(spacing: 16, runSpacing: 8, children: [
                    for (final entry in const {
                      'Visits': 'visits',
                      'Examination': 'examination',
                      'Add-ons': 'addOns',
                      'Discount': 'discount',
                      'Total': 'total',
                      'Paid': 'paid',
                      'Refunded': 'refunded',
                      'Balance due': 'balanceDue',
                      'Doctors': 'doctorShare',
                      'Assistants': 'assistantShare',
                      'Branch share': 'branchShare',
                      'Source share': 'sourceShare',
                    }.entries)
                      SizedBox(
                        width: 140,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(entry.key, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          Text(entry.value == 'visits' ? '${n(totals['visits'])}' : formatMoney(n(totals[entry.value])),
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                        ]),
                      ),
                  ]),
                ),
              ),
              if (rows.isEmpty) const ListMessage('No visits match these filters.'),
              for (final row in rows)
                Card(
                  margin: const EdgeInsets.only(top: 8),
                  child: ListTile(
                    title: Text('${row['patient']} · ${row['examinationType']}'),
                    subtitle: Text([
                      '${row['date']}'.split('T').first,
                      row['branch'],
                      row['doctor'],
                      if ((row['source'] ?? '').toString().isNotEmpty) row['source'],
                      if ((row['saveReasons'] as List?)?.isNotEmpty ?? false)
                        (row['saveReasons'] as List).join(', '),
                      'Paid ${formatMoney(n(row['paid']))}',
                      if (n(row['balanceDue']) > 0) 'Due ${formatMoney(n(row['balanceDue']))}',
                    ].join(' · ')),
                    trailing: Text(formatMoney(n(row['total'])),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                      onPressed: _page > 1 ? () { _page--; _load(); } : null,
                      child: const Text('Previous')),
                  Text('Page $_page of ${totalPages < 1 ? 1 : totalPages}'),
                  TextButton(
                      onPressed: _page < totalPages ? () { _page++; _load(); } : null,
                      child: const Text('Next')),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
