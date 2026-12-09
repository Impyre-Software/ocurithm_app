import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/auth_service.dart';
import '../../../../core/utils/snackbar_service.dart';
import '../../../../core/widgets/scaffold_style.dart';
import '../../data/models/billing_models.dart';
import '../../data/repos/billing_repo.dart';

/// Configuration → Coupons: codes for money off the examination price at
/// booking, with validity, usage limits and scope. Mirrors web's Coupons page.
class CouponsView extends StatefulWidget {
  const CouponsView({super.key});

  @override
  State<CouponsView> createState() => _CouponsViewState();
}

class _CouponsViewState extends State<CouponsView> {
  final _repo = BillingRepo();
  late Future<List<Coupon>> _future = _repo.listCoupons();
  static final _day = DateFormat('d MMM yyyy');

  void _reload() => setState(() => _future = _repo.listCoupons());

  Future<void> _openForm([Coupon? coupon]) async {
    final saved = await Get.to<bool>(() => CouponFormPage(coupon: coupon));
    if (saved == true) _reload();
  }

  Future<void> _delete(Coupon coupon) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${coupon.code}?'),
        content: const Text('It has never been used, so it can be deleted. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repo.deleteCoupon(coupon.id);
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: 'Coupon deleted');
      _reload();
    } catch (e) {
      if (!mounted) return;
      SnackbarService.showError(context, message: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Color _stateColor(String state) {
    switch (state) {
      case 'Active':
        return Colors.green.shade600;
      case 'Expired':
        return Colors.red.shade600;
      case 'Used up':
        return Colors.orange.shade800;
      case 'Upcoming':
        return Colors.lightBlue.shade700;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScaffold(
      title: 'Coupons',
      actions: [
        IconButton(
          tooltip: 'New coupon',
          icon: Icon(Icons.add_circle_outline, color: theme.primaryColor),
          onPressed: () => _openForm(),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<List<Coupon>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ListView(children: [
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(snapshot.error.toString().replaceFirst('Exception: ', '')),
                ),
              ]);
            }
            final coupons = snapshot.data ?? [];
            if (coupons.isEmpty) {
              return ListView(children: [
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                      child: Text('No coupons yet.', style: TextStyle(color: theme.hintColor))),
                ),
              ]);
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: coupons.length,
              itemBuilder: (context, index) {
                final coupon = coupons[index];
                final state = coupon.stateLabel;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    onTap: () => _openForm(coupon),
                    title: Row(
                      children: [
                        Text(coupon.code,
                            style: const TextStyle(
                                fontFamily: 'monospace', fontWeight: FontWeight.w700)),
                        const SizedBox(width: 8),
                        Text(state,
                            style: TextStyle(
                                color: _stateColor(state),
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                    subtitle: Text([
                      '${describeAdjustment(coupon.type, coupon.value)} off',
                      if (coupon.validFrom != null || coupon.validUntil != null)
                        '${coupon.validFrom == null ? '…' : _day.format(coupon.validFrom!)} – ${coupon.validUntil == null ? '…' : _day.format(coupon.validUntil!)}',
                      'Uses ${coupon.usedCount}/${coupon.maxUses ?? '∞'}',
                      if (coupon.examinationTypes.isNotEmpty)
                        'Types: ${coupon.examinationTypes.map((e) => e.value).join(', ')}',
                      if (coupon.branches.isNotEmpty)
                        'Branches: ${coupon.branches.map((e) => e.value).join(', ')}',
                    ].join('\n')),
                    isThreeLine: true,
                    trailing: coupon.usedCount == 0
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(coupon),
                          )
                        : null,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Create or edit a coupon. Pops `true` when saved.
class CouponFormPage extends StatefulWidget {
  const CouponFormPage({super.key, this.coupon});

  final Coupon? coupon;

  @override
  State<CouponFormPage> createState() => _CouponFormPageState();
}

class _CouponFormPageState extends State<CouponFormPage> {
  final _repo = BillingRepo();
  late final _code = TextEditingController(text: widget.coupon?.code ?? '');
  late final _description = TextEditingController(text: widget.coupon?.description ?? '');
  late final _value = TextEditingController(
      text: widget.coupon == null ? '' : widget.coupon!.value.toString());
  late final _maxUses =
      TextEditingController(text: widget.coupon?.maxUses?.toString() ?? '');
  late final _maxPerPatient =
      TextEditingController(text: widget.coupon?.maxUsesPerPatient?.toString() ?? '');
  late String _type = widget.coupon?.type ?? 'percentage';
  late DateTime? _validFrom = widget.coupon?.validFrom;
  late DateTime? _validUntil = widget.coupon?.validUntil;
  late bool _isActive = widget.coupon?.isActive ?? true;
  late final Set<String> _types =
      (widget.coupon?.examinationTypes ?? []).map((e) => e.key).toSet();
  late final Set<String> _branches = (widget.coupon?.branches ?? []).map((e) => e.key).toSet();
  bool _saving = false;

  late final Future<List<MapEntry<String, String>>> _typesFuture =
      _repo.examinationTypes(clinic: AuthService.userClinic?.id);
  late final Future<List<MapEntry<String, String>>> _branchesFuture =
      _repo.branches(clinic: AuthService.userClinic?.id);

  static final _day = DateFormat('d MMM yyyy');

  @override
  void dispose() {
    _code.dispose();
    _description.dispose();
    _value.dispose();
    _maxUses.dispose();
    _maxPerPatient.dispose();
    super.dispose();
  }

  String? get _problem {
    if (!RegExp(r'^[A-Za-z0-9_-]{3,30}$').hasMatch(_code.text.trim())) {
      return 'Code: 3–30 letters, digits, - or _';
    }
    final value = num.tryParse(_value.text.trim());
    if (value == null || value <= 0) return 'Enter a value above 0';
    if (_type == 'percentage' && value > 100) return 'A percentage cannot exceed 100';
    if (_validFrom != null && _validUntil != null && _validFrom!.isAfter(_validUntil!)) {
      return '"Valid until" must be after "valid from"';
    }
    if (_maxUses.text.trim().isNotEmpty && (int.tryParse(_maxUses.text.trim()) ?? 0) < 1) {
      return 'Maximum uses must be at least 1';
    }
    if (_maxPerPatient.text.trim().isNotEmpty &&
        (int.tryParse(_maxPerPatient.text.trim()) ?? 0) < 1) {
      return 'Uses per patient must be at least 1';
    }
    return null;
  }

  Future<void> _save() async {
    final problem = _problem;
    if (problem != null) {
      SnackbarService.showError(context, message: problem);
      return;
    }
    setState(() => _saving = true);
    try {
      await _repo.saveCoupon({
        'code': _code.text.trim().toUpperCase(),
        'description': _description.text.trim(),
        'type': _type,
        'value': num.parse(_value.text.trim()),
        'validFrom': _validFrom == null
            ? null
            : DateTime(_validFrom!.year, _validFrom!.month, _validFrom!.day)
                .toUtc()
                .toIso8601String(),
        'validUntil': _validUntil == null
            ? null
            : DateTime(_validUntil!.year, _validUntil!.month, _validUntil!.day, 23, 59, 59, 999)
                .toUtc()
                .toIso8601String(),
        'maxUses': int.tryParse(_maxUses.text.trim()),
        'maxUsesPerPatient': int.tryParse(_maxPerPatient.text.trim()),
        'examinationTypes': _types.toList(),
        'branches': _branches.toList(),
        'isActive': _isActive,
      }, id: widget.coupon?.id);
      if (!mounted) return;
      SnackbarService.showSuccess(context,
          message: widget.coupon == null ? 'Coupon created' : 'Coupon updated');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      SnackbarService.showError(context, message: e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate(bool from) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (from ? _validFrom : _validUntil) ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked == null) return;
    setState(() => from ? _validFrom = picked : _validUntil = picked);
  }

  Widget _checklist(String title, String hint, Future<List<MapEntry<String, String>>> future,
      Set<String> selected) {
    final theme = Theme.of(context);
    return FutureBuilder<List<MapEntry<String, String>>>(
      future: future,
      builder: (context, snapshot) {
        final options = snapshot.data ?? const [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(hint, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
            ...options.map((option) => CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: selected.contains(option.key),
                  title: Text(option.value),
                  onChanged: (checked) => setState(() =>
                      checked == true ? selected.add(option.key) : selected.remove(option.key)),
                )),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.coupon == null ? 'New coupon' : 'Edit ${widget.coupon!.code}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Code', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            decoration: const InputDecoration(
                labelText: 'Description (optional)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            ChoiceChip(
                label: const Text('Percentage (%)'),
                selected: _type == 'percentage',
                onSelected: (_) => setState(() => _type = 'percentage')),
            ChoiceChip(
                label: const Text('Fixed (EGP)'),
                selected: _type == 'fixed',
                onSelected: (_) => setState(() => _type = 'fixed')),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: _value,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: _type == 'percentage' ? 'Percent off' : 'EGP off',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pickDate(true),
                child: Text(_validFrom == null ? 'Valid from: any' : 'From ${_day.format(_validFrom!)}'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pickDate(false),
                child: Text(
                    _validUntil == null ? 'Valid until: any' : 'Until ${_day.format(_validUntil!)}'),
              ),
            ),
          ]),
          if (_validFrom != null || _validUntil != null)
            TextButton(
              onPressed: () => setState(() {
                _validFrom = null;
                _validUntil = null;
              }),
              child: const Text('Clear dates'),
            ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _maxUses,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Max uses (all)', hintText: 'Unlimited', border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _maxPerPatient,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Per patient', hintText: 'Unlimited', border: OutlineInputBorder()),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          _checklist('Examination types', 'None ticked: valid for every type.', _typesFuture, _types),
          const SizedBox(height: 8),
          _checklist('Branches', 'None ticked: valid at every branch.', _branchesFuture, _branches),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Active (can be used at booking)'),
            value: _isActive,
            onChanged: (value) => setState(() => _isActive = value),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : (widget.coupon == null ? 'Create' : 'Update')),
          ),
        ],
      ),
    );
  }
}
