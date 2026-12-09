import 'package:flutter/material.dart';

import '../../../../../core/Network/shared.dart';
import '../../../../../core/utils/capability_keys.dart';
import '../../../../../core/utils/capability_services.dart';
import '../../../../../core/utils/snackbar_service.dart';
import '../../../data/models/appointment_model.dart';
import '../../../data/repos/assistant_repo.dart';

/// The assistant line on an appointment card (cycle 5 item 1): who assists, an
/// "Assisting" badge for the assistant, and the Assistant action for the front
/// desk and the primary doctor (any stage but cancelled).
class AppointmentAssistantRow extends StatelessWidget {
  const AppointmentAssistantRow({
    super.key,
    required this.appointment,
    required this.onChanged,
  });

  final Appointment appointment;
  final VoidCallback onChanged;

  bool get _viewerIsPrimary {
    final me = CacheHelper.getUser("user")?.id;
    return me != null && appointment.doctor?.userId == me;
  }

  bool get _viewerIsAssistant {
    final me = CacheHelper.getUser("user")?.id;
    return me != null && appointment.assistantDoctor?.user == me;
  }

  bool get _canChange =>
      appointment.status != 'Cancelled' &&
      (CapabilityServices.hasCapability(CapabilityKeys.manageCapability) ||
          CapabilityServices.hasCapability(
              CapabilityKeys.editAppointmentsReceptionist) ||
          (_viewerIsPrimary &&
              CapabilityServices.hasCapability(
                  CapabilityKeys.editAppointmentsDoctor)));

  @override
  Widget build(BuildContext context) {
    final assistant = appointment.assistantDoctor;
    if (assistant == null && !_canChange) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.people_alt_outlined,
              size: 18, color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              assistant != null ? 'Assistant: Dr. ${assistant.name ?? ''}' : 'No assistant',
              style: TextStyle(
                fontSize: 14,
                color: theme.textTheme.bodyMedium?.color?.withValues(alpha: assistant != null ? 1 : 0.6),
              ),
            ),
          ),
          if (_viewerIsAssistant)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.lightBlue.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text('Assisting',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.lightBlue)),
            ),
          if (_canChange)
            TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () async {
                final changed = await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AssistantSheet(appointment: appointment),
                );
                if (changed == true) onChanged();
              },
              icon: const Icon(Icons.person_add_alt, size: 16),
              label: const Text('Assistant'),
            ),
        ],
      ),
    );
  }
}

/// Pick, change or remove the assistant. Each doctor shows what they are busy
/// with at that time (no block). Removing it from a shared pair asks to confirm.
class AssistantSheet extends StatefulWidget {
  const AssistantSheet({super.key, required this.appointment});

  final Appointment appointment;

  @override
  State<AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<AssistantSheet> {
  final _repo = AssistantRepo();
  List<AssistantCandidate> _candidates = const [];
  bool _loading = true;
  bool _saving = false;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.appointment.assistantDoctor?.id;
    _load();
  }

  Future<void> _load() async {
    final a = widget.appointment;
    if (a.branch?.id == null || a.doctor?.id == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final list = await _repo.candidates(
        branch: a.branch!.id!,
        doctor: a.doctor!.id!,
        datetime: a.datetime,
        examinationType: a.examinationType?.id,
        appointment: a.id,
      );
      if (mounted) setState(() => _candidates = list);
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save({bool confirm = false}) async {
    setState(() => _saving = true);
    final result = await _repo.setAssistant(
      appointmentId: widget.appointment.id!,
      assistantDoctor: _selected,
      confirm: confirm,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (result.ok) {
      Navigator.pop(context, true);
      SnackbarService.showSuccess(context,
          message: _selected == null ? 'Assistant removed' : 'Assistant saved');
      return;
    }
    if (result.needsConfirm) {
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Remove the assistant?'),
          content: Text('${result.warning}.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove anyway')),
          ],
        ),
      );
      if (go == true) await _save(confirm: true);
      return;
    }
    SnackbarService.showError(context, message: result.error ?? 'Could not change the assistant');
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.appointment;
    final current = a.assistantDoctor?.id;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Assistant doctor', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              'The assistant can examine this patient; prints stay with Dr. ${a.doctor?.name ?? ''}.',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.5),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    RadioListTile<String?>(
                      value: null,
                      groupValue: _selected,
                      onChanged: (v) => setState(() => _selected = v),
                      title: const Text('No assistant'),
                    ),
                    for (final c in _candidates)
                      RadioListTile<String?>(
                        value: c.id,
                        groupValue: _selected,
                        onChanged: (v) => setState(() => _selected = v),
                        title: Text(c.name),
                        subtitle: c.busy.isEmpty
                            ? null
                            : Text('Busy then: ${c.busyText}',
                                style: const TextStyle(color: Colors.orange)),
                      ),
                    if (_candidates.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text('No other doctor works at ${a.branch?.name ?? 'this branch'}.'),
                      ),
                  ],
                ),
              ),
            if (a.billing == null)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('Booked before bills: no assistant commission is posted.',
                    style: TextStyle(fontSize: 12)),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving || _loading || _selected == current ? null : () => _save(),
                child: _saving
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
