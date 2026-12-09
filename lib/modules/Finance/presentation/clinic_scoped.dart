import 'package:flutter/material.dart';

import '../../../core/api/clinic_scope.dart';
import '../../../core/Network/shared.dart';
import '../../../core/utils/capability_keys.dart';
import '../../../core/widgets/scaffold_style.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';

bool get isCrossClinicUser => CacheHelper.getStringList(key: "capabilities")
    .contains(CapabilityKeys.manageCapability);

/// Clinic dropdown. [onChanged] gets the chosen clinic id.
class ClinicField extends StatefulWidget {
  const ClinicField({super.key, required this.value, required this.onChanged, this.enabled = true});

  final String? value;
  final ValueChanged<String?> onChanged;
  final bool enabled;

  @visibleForTesting
  static Future<List<Option>> Function() load = () => FinanceRepo().clinics();

  @override
  State<ClinicField> createState() => _ClinicFieldState();
}

class _ClinicFieldState extends State<ClinicField> {
  late final Future<List<Option>> _clinics = ClinicField.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Option>>(
      future: _clinics,
      builder: (context, snapshot) {
        final clinics = snapshot.data ?? const <Option>[];
        final selected = clinics.any((c) => c.id == widget.value) ? widget.value : null;
        return DropdownButtonFormField<String>(
          key: ValueKey('${clinics.length}-$selected'),
          initialValue: selected,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Clinic',
            border: const OutlineInputBorder(),
            isDense: true,
            errorText: snapshot.hasError ? errorText(snapshot.error!) : null,
          ),
          hint: const Text('Choose a clinic'),
          items: clinics
              .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
              .toList(),
          onChanged: widget.enabled ? widget.onChanged : null,
        );
      },
    );
  }
}

/// For screens whose data belongs to one clinic: a super admin picks the clinic
/// first, and nothing is requested before that. Others see [child] as it is.
class ClinicScoped extends StatefulWidget {
  const ClinicScoped({super.key, required this.title, required this.child});

  /// Shown while no clinic is chosen yet.
  final String title;
  final Widget child;

  @override
  State<ClinicScoped> createState() => _ClinicScopedState();
}

class _ClinicScopedState extends State<ClinicScoped> {
  static const _storageKey = 'activeClinic';

  late String? _clinic = _initial();

  String? _initial() {
    final stored = CacheHelper.getData(key: _storageKey);
    if (stored is String && stored.isNotEmpty) return stored;
    return CacheHelper.getUser("user")?.clinic?.id;
  }

  void _choose(String? clinic) {
    if (clinic == null) return;
    CacheHelper.saveString(key: _storageKey, value: clinic);
    setState(() => _clinic = clinic);
  }

  // Left in `deactivate`, which runs before the next screen starts loading.
  @override
  void deactivate() {
    ClinicScope.leave(this);
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    if (!isCrossClinicUser) return widget.child;

    final picker = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: ClinicField(value: _clinic, onChanged: _choose),
    );
    final clinic = _clinic;
    if (clinic == null) {
      ClinicScope.leave(this);
      return CustomScaffold(
        title: widget.title,
        leading: Navigator.of(context).canPop() ? const BackButton() : null,
        body: Column(children: [picker, const ListMessage('Choose a clinic to continue.')]),
      );
    }
    // Set before the child builds, so its first request already names the clinic.
    ClinicScope.enter(this, clinic);
    return ClinicBarScope(
      bar: picker,
      child: KeyedSubtree(key: ValueKey(clinic), child: widget.child),
    );
  }
}
