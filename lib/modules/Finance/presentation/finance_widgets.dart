import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/api/clinic_scope.dart';
import '../../../core/utils/auth_service.dart';
import '../../../core/utils/capability_keys.dart';
import '../../../core/utils/capability_services.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';

String errorText(Object error) => error.toString().replaceFirst('Exception: ', '');

final DateFormat shortDate = DateFormat('d MMM yyyy');

/// Who sees which branch's accounting (cycle 4 item 5), as the API's
/// `canSeeAllBranches`: super admins, holders of `viewAllBranchesAccounting` and
/// users without a branch see every branch; anyone else is locked to their own.
class AccountingScope {
  static String? get ownBranchId => AuthService.currentUser?.branchId;
  static String? get ownBranchName => AuthService.currentUser?.branchName;

  static bool get canSeeAllBranches =>
      ownBranchId == null ||
      CapabilityServices.hasCapability(CapabilityKeys.viewAllBranchesAccounting);
}

/// The current month, first to last day.
DateTimeRange thisMonth() {
  final now = DateTime.now();
  return DateTimeRange(
      start: DateTime(now.year, now.month, 1), end: DateTime(now.year, now.month + 1, 0));
}

/// A clinic's branches, loaded once per app run for each clinic.
class BranchOptions {
  static final Map<String, Future<List<Option>>> _byClinic = {};

  static Future<List<Option>> load([String? clinic]) {
    final key = clinic ?? ClinicScope.active ?? '';
    return _byClinic[key] ??=
        FinanceRepo().branches(clinic: clinic).catchError((Object e) {
      _byClinic.remove(key);
      throw e;
    });
  }
}

/// Branch filter for accounting screens: null means all branches. Branch users
/// without `viewAllBranchesAccounting` see their own branch, locked.
class BranchFilterField extends StatelessWidget {
  const BranchFilterField({
    super.key,
    required this.value,
    required this.onChanged,
    this.allowAll = true,
    this.label = 'Branch',
    this.clinic,
  });

  final String? value;
  final ValueChanged<String?> onChanged;
  final bool allowAll;
  final String label;

  /// Limits the list to one clinic, for a super admin outside a scoped screen.
  final String? clinic;

  @override
  Widget build(BuildContext context) {
    if (!AccountingScope.canSeeAllBranches) {
      return InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: const Icon(Icons.lock_outline, size: 18),
        ),
        child: Text(AccountingScope.ownBranchName ?? 'Your branch'),
      );
    }
    return FutureBuilder<List<Option>>(
      future: BranchOptions.load(clinic),
      builder: (context, snapshot) {
        final branches = snapshot.data ?? const <Option>[];
        final selected = branches.any((b) => b.id == value) ? value : null;
        return DropdownButtonFormField<String?>(
          key: ValueKey('${branches.length}-$selected'),
          initialValue: selected,
          isExpanded: true,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder(), isDense: true),
          items: [
            if (allowAll) const DropdownMenuItem<String?>(value: null, child: Text('All branches')),
            ...branches.map((b) => DropdownMenuItem<String?>(value: b.id, child: Text(b.name))),
          ],
          onChanged: onChanged,
        );
      },
    );
  }
}

/// `1 Nov – 30 Nov 2026`, tapping opens a range picker (at most a year).
class PeriodButton extends StatelessWidget {
  const PeriodButton({super.key, required this.value, required this.onChanged});

  final DateTimeRange value;
  final ValueChanged<DateTimeRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final label =
        '${DateFormat('d MMM').format(value.start)} – ${shortDate.format(value.end)}';
    return OutlinedButton.icon(
      icon: const Icon(Icons.date_range, size: 18),
      label: Text(label),
      onPressed: () async {
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2023),
          lastDate: DateTime.now().add(const Duration(days: 365)),
          initialDateRange: value,
        );
        if (picked == null) return;
        if (picked.end.difference(picked.start).inDays > 366) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Pick a period of at most one year.')));
          }
          return;
        }
        onChanged(picked);
      },
    );
  }
}

/// Asks for a reason (reject, void). Null when dismissed.
Future<String?> askReason(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = true,
}) async {
  final controller = TextEditingController();
  final reason = await showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              maxLength: 200,
              onChanged: (_) => setDialogState(() {}),
              decoration: const InputDecoration(
                hintText: 'Reason',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(backgroundColor: Colors.red.shade600)
                : null,
            onPressed: controller.text.trim().length >= 3
                ? () => Navigator.pop(context, controller.text.trim())
                : null,
            child: Text(confirmLabel),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  return reason;
}

Future<bool> confirmAction(BuildContext context,
    {required String title, required String message, String confirmLabel = 'Delete'}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

/// A small label/value box for totals.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.hint, this.strong = false});

  final String label;
  final String value;
  final String? hint;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
          Text(value,
              style: TextStyle(
                  fontWeight: strong ? FontWeight.w800 : FontWeight.w700,
                  fontSize: strong ? 17 : 14)),
          if (hint != null)
            Text(hint!, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
        ],
      ),
    );
  }
}

/// Two-column grid of [StatTile]s.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = (constraints.maxWidth - 8) / 2;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: children.map((child) => SizedBox(width: width, child: child)).toList(),
      );
    });
  }
}

/// A labelled row: `Label ........ value`.
class AmountRow extends StatelessWidget {
  const AmountRow(this.label, this.value, {super.key, this.muted = false});

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final style = muted ? TextStyle(color: Theme.of(context).hintColor) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style ?? const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Empty / error / loading placeholder for lists.
class ListMessage extends StatelessWidget {
  const ListMessage(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Text(text,
              textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor)),
        ),
      );
}
