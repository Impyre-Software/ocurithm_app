import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/utils/colors.dart';
import '../../../../../core/widgets/DropdownPackage.dart';
import '../../../../Appointment/data/repos/assistant_repo.dart';
import '../../manager/Make Appointment cubit/make_appointment_cubit.dart';

/// Optional assistant doctor at booking (cycle 5 item 1): active doctors who
/// work at the chosen branch, the primary left out. With an assistant the
/// primary may share a time with another of their appointments ("two rooms"),
/// so changing it clears a picked time.
class AssistantDropdown extends StatefulWidget {
  const AssistantDropdown({super.key});

  @override
  State<AssistantDropdown> createState() => _AssistantDropdownState();
}

class _AssistantDropdownState extends State<AssistantDropdown> {
  static final _none = AssistantCandidate(id: '', name: 'No assistant');
  final _repo = AssistantRepo();
  List<AssistantCandidate> _candidates = const [];
  bool _loading = false;
  String? _loadedFor;

  Future<void> _load(String branch, String doctor) async {
    final key = '$branch|$doctor';
    if (_loadedFor == key) return;
    _loadedFor = key;
    setState(() => _loading = true);
    try {
      final list = await _repo.candidates(branch: branch, doctor: doctor);
      if (!mounted || _loadedFor != key) return;
      setState(() => _candidates = list);
    } catch (_) {
      if (mounted) setState(() => _candidates = const []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MakeAppointmentCubit, MakeAppointmentState>(
      buildWhen: (a, b) =>
          a.selectedBranch?.id != b.selectedBranch?.id ||
          a.selectedDoctor?.id != b.selectedDoctor?.id ||
          a.selectedAssistantId != b.selectedAssistantId,
      builder: (context, state) {
        final cubit = context.read<MakeAppointmentCubit>();
        final branch = state.selectedBranch?.id;
        final doctor = state.selectedDoctor?.id;
        if (branch != null && doctor != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _load(branch, doctor));
        }
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return DropdownItem<AssistantCandidate>(
          radius: 30,
          color: isDark ? Colors.grey[800]! : Colorz.white,
          isShadow: true,
          iconData: Icon(Icons.arrow_drop_down_circle, color: Colorz.primaryColor),
          items: [_none, ..._candidates],
          isValid: true,
          validateText: '',
          selectedValue: state.selectedAssistantName,
          readOnly: branch == null || doctor == null,
          hintText: 'Assistant doctor (optional)',
          itemAsString: (item) => item.name,
          onItemSelected: (item) {
            final id = item.id.isEmpty ? null : item.id;
            if (id == state.selectedAssistantId) return;
            cubit.add(SelectAssistantEvent(id, id == null ? null : item.name));
            // Free times depend on the assistant (two rooms): pick the time again.
            cubit.add(SelectTimeEvent(null));
          },
          isLoading: _loading,
        );
      },
    );
  }
}
