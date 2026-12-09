import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/utils/capability_keys.dart';
import '../../../core/utils/capability_services.dart';
import '../../../core/utils/snackbar_service.dart';
import '../../../core/widgets/scaffold_style.dart';
import '../../Billing/data/models/billing_models.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';
import 'attendance_card.dart';
import 'clinic_scoped.dart';
import 'pay_rates.dart';

/// Management → Employees (cycle 4 item 8): staff who never log in (nurses,
/// cleaners, drivers). They have pay rates and an account, so expenses can be
/// paid to them, but no password or capabilities.
class EmployeesView extends StatefulWidget {
  const EmployeesView({super.key});

  @override
  State<EmployeesView> createState() => _EmployeesViewState();
}

class _EmployeesViewState extends State<EmployeesView> {
  final _repo = FinanceRepo();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  String? _branch;
  bool? _active = true;

  final List<Employee> _items = [];
  int _page = 1;
  int _totalPages = 1;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  bool get _canManage => CapabilityServices.hasCapability(CapabilityKeys.manageEmployees);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _loadMore();
    });
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
    });
    try {
      final result = await _repo.employees(
          page: 1, search: _search.text.trim(), branch: _branch, isActive: _active);
      _items
        ..clear()
        ..addAll(result.items);
      _totalPages = result.totalPages;
    } catch (e) {
      _error = errorText(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _page >= _totalPages) return;
    setState(() => _loadingMore = true);
    try {
      final result = await _repo.employees(
          page: _page + 1, search: _search.text.trim(), branch: _branch, isActive: _active);
      _page += 1;
      _items.addAll(result.items);
    } catch (_) {}
    if (mounted) setState(() => _loadingMore = false);
  }

  Future<void> _edit([Employee? employee]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _EmployeeForm(employee: employee),
    );
    if (saved == true) _reload();
  }

  Future<void> _delete(Employee employee) async {
    final ok = await confirmAction(context,
        title: 'Delete ${employee.name}?',
        message:
            'An employee with expenses or ledger entries cannot be deleted; make them inactive instead.');
    if (!ok) return;
    try {
      await _repo.deleteEmployee(employee.id);
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: 'Employee deleted');
      _reload();
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScaffold(
      title: 'Employees',
      actions: [
        if (_canManage)
          IconButton(tooltip: 'Add employee', icon: const Icon(Icons.add), onPressed: () => _edit()),
      ],
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _search,
              decoration: const InputDecoration(
                hintText: 'Search by name, job title or phone',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), _reload);
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: BranchFilterField(
                    value: _branch,
                    onChanged: (value) {
                      _branch = value;
                      _reload();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<bool?>(
                  value: _active,
                  items: const [
                    DropdownMenuItem(value: true, child: Text('Active')),
                    DropdownMenuItem(value: false, child: Text('Inactive')),
                    DropdownMenuItem(value: null, child: Text('All')),
                  ],
                  onChanged: (value) {
                    _active = value;
                    _reload();
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                  padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              ListMessage(_error!)
            else if (_items.isEmpty)
              const ListMessage('No employees yet.')
            else
              ..._items.map((employee) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: _canManage ? () => _edit(employee) : null,
                      title: Text(employee.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text([
                        if (employee.jobTitle != null && employee.jobTitle!.isNotEmpty) employee.jobTitle!,
                        if (employee.branchName != null) employee.branchName!,
                        if (employee.phone != null && employee.phone!.isNotEmpty) employee.phone!,
                        if (employee.rates.hourlyRate != null)
                          '${formatMoney(employee.rates.hourlyRate)}/h',
                      ].join(' · ')),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!employee.isActive)
                            Text('Inactive', style: TextStyle(color: theme.hintColor)),
                          if (employee.rates.hourlyRate != null)
                            AttendanceButton(userId: employee.id, userName: employee.name),
                          if (_canManage)
                            IconButton(
                              tooltip: 'Delete',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _delete(employee),
                            ),
                        ],
                      ),
                    ),
                  )),
            if (_loadingMore)
              const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          ],
        ),
      ),
    );
  }
}

class _EmployeeForm extends StatefulWidget {
  const _EmployeeForm({this.employee});

  final Employee? employee;

  @override
  State<_EmployeeForm> createState() => _EmployeeFormState();
}

class _EmployeeFormState extends State<_EmployeeForm> {
  Employee? get e => widget.employee;
  late final _name = TextEditingController(text: e?.name ?? '');
  late final _jobTitle = TextEditingController(text: e?.jobTitle ?? '');
  late final _phone = TextEditingController(text: e?.phone ?? '');
  late String? _branch = e?.branchId ?? AccountingScope.ownBranchId;
  late String? _clinic = e?.clinicId;
  // A super admin names the clinic of a new employee; for everyone else the API
  // takes it from the signed-in user.
  late final bool _needsClinic = e == null && isCrossClinicUser;
  late bool _isActive = e?.isActive ?? true;
  late PayRates? _rates = e?.rates ?? const PayRates();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _jobTitle.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool get _isValid =>
      _name.text.trim().length >= 2 && _rates != null && (!_needsClinic || _clinic != null);

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await FinanceRepo().saveEmployee({
        'name': _name.text.trim(),
        'jobTitle': _jobTitle.text.trim(),
        'phone': _phone.text.trim(),
        'branch': _branch,
        if (_needsClinic) 'clinic': _clinic,
        'isActive': _isActive,
        ..._rates!.toJson(),
      }, id: e?.id);
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: e == null ? 'Employee added' : 'Employee saved');
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      SnackbarService.showError(context, message: errorText(error));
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
            Text(e == null ? 'New employee' : 'Edit ${e!.name}',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text('Employees never log in: no password or capabilities.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
            const SizedBox(height: 16),
            if (_needsClinic) ...[
              ClinicField(
                value: _clinic,
                onChanged: (value) => setState(() {
                  _clinic = value;
                  _branch = null;
                }),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _jobTitle,
              decoration: const InputDecoration(
                  labelText: 'Job title (optional)', hintText: 'Nurse, cleaner…', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone (optional)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            BranchFilterField(
              key: ValueKey(_clinic),
              clinic: _clinic,
              value: _branch,
              allowAll: true,
              label: 'Branch (empty: clinic-wide)',
              onChanged: (value) => setState(() => _branch = value),
            ),
            const SizedBox(height: 16),
            Text('Pay', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            PayRatesFields(
              initial: e?.rates ?? const PayRates(),
              onChanged: (rates) => setState(() => _rates = rates),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              value: _isActive,
              onChanged: (value) => setState(() => _isActive = value),
            ),
            const SizedBox(height: 8),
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
