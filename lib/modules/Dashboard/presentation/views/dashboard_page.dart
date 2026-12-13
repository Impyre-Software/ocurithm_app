import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ocurithm/core/widgets/scaffold_style.dart';

import '../../../../core/utils/capability_keys.dart';
import '../../../../core/utils/capability_services.dart';
import '../../../../core/utils/colors.dart';
import '../../../../core/widgets/no_internet.dart';
import '../../../Finance/data/finance_models.dart';
import '../../../Finance/data/finance_repo.dart';

/// The frame the three dashboards share: loading, errors, pull to refresh, the
/// branch filter and, where asked for, a date range.
class DashboardPage<T> extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.title,
    required this.load,
    required this.builder,
    this.withRange = false,
    this.initialRange,
    this.refreshEvery,
  });

  final String title;
  final Future<T> Function(String? branch, DateTimeRange? range) load;
  final Widget Function(BuildContext context, T data, String? branch) builder;
  final bool withRange;
  final DateTimeRange? initialRange;

  /// Reloads quietly this often.
  final Duration? refreshEvery;

  @override
  State<DashboardPage<T>> createState() => _DashboardPageState<T>();
}

class _DashboardPageState<T> extends State<DashboardPage<T>> {
  T? _data;
  Object? _error;
  String? _branch;
  late DateTimeRange? _range = widget.initialRange;
  Timer? _timer;
  int _request = 0;

  /// Only those who see more than one branch; the API scopes the others.
  bool get _canPickBranch =>
      CapabilityServices.hasCapability(CapabilityKeys.manageCapability) ||
      CapabilityServices.hasCapability(CapabilityKeys.viewAllBranchesAccounting);

  late final Future<List<Option>> _branches = _canPickBranch
      ? FinanceRepo().branches().catchError((Object _) => <Option>[])
      : Future.value(<Option>[]);

  @override
  void initState() {
    super.initState();
    _load();
    final every = widget.refreshEvery;
    if (every != null) _timer = Timer.periodic(every, (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    final request = ++_request;
    if (!silent) {
      setState(() {
        _data = null;
        _error = null;
      });
    }
    try {
      final data = await widget.load(_branch, _range);
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } catch (e) {
      // A quiet reload keeps what is on screen.
      if (!mounted || request != _request || silent) return;
      setState(() => _error = e);
    }
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _range,
    );
    if (picked == null) return;
    _range = picked;
    _load();
  }

  Widget _branchFilter() => FutureBuilder<List<Option>>(
        future: _branches,
        builder: (context, snapshot) {
          final branches = snapshot.data ?? const <Option>[];
          if (branches.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: DropdownButtonFormField<String?>(
              key: ValueKey('${branches.length}-$_branch'),
              initialValue: _branch,
              isExpanded: true,
              decoration: const InputDecoration(
                  labelText: 'Branch', border: OutlineInputBorder(), isDense: true),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('All branches')),
                ...branches.map(
                    (b) => DropdownMenuItem<String?>(value: b.id, child: Text(b.name))),
              ],
              onChanged: (id) {
                _branch = id;
                _load();
              },
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final error = _error;
    final noConnection = '$error'.toLowerCase().contains('no internet connection');
    final range = _range;
    final day = DateFormat('d MMM yyyy');

    return CustomScaffold(
      title: widget.title,
      actions: [
        if (widget.withRange)
          IconButton(
            onPressed: _pickRange,
            icon: Icon(Icons.calendar_month, color: Colorz.primaryColor),
          ),
      ],
      body: noConnection
          ? NoInternet(onPressed: _load)
          : RefreshIndicator(
              onRefresh: () => _load(silent: data != null),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  _branchFilter(),
                  if (range != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Text('${day.format(range.start)} – ${day.format(range.end)}'),
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        children: [
                          Text('$error'.replaceFirst('Exception: ', ''),
                              textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(onPressed: _load, child: const Text('Retry')),
                        ],
                      ),
                    )
                  else if (data == null)
                    const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    widget.builder(context, data, _branch),
                ],
              ),
            ),
    );
  }
}
