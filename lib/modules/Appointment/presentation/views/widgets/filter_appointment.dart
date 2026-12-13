import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ocurithm/core/widgets/manage_capabilities.dart';

import '../../../../../core/utils/app_style.dart';
import '../../../../../core/utils/colors.dart';
import '../../../../../core/utils/capability_keys.dart';
import '../../../../../core/utils/capability_services.dart';
import '../../../../../core/widgets/DropdownPackage.dart';
import '../../../../../core/widgets/height_spacer.dart';
import '../../../../../core/widgets/my_line.dart';
import '../../../../../core/widgets/width_spacer.dart';
import '../../../../Examination Type/data/repos/examination_type_repo_impl.dart';
import '../../../../Finance/data/finance_repo.dart';
import '../../manager/Appointment cubit/appointment_cubit.dart';

filterAppointment(BuildContext context, AppointmentCubit cubit) {
  return showModalBottomSheet(
      isScrollControlled: true,
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return filterAppointmentData(
          cubit: cubit,
        );
      });
}

class filterAppointmentData extends StatefulWidget {
  const filterAppointmentData({super.key, required this.cubit});
  final AppointmentCubit cubit;

  @override
  State<filterAppointmentData> createState() => _filterAppointmentDataState();
}

class _filterAppointmentDataState extends State<filterAppointmentData> {
  @override
  void initState() {
    super.initState();
    widget.cubit.add(GetBranchesEvent());
    widget.cubit.add(GetDoctorsEvent());
    _types = _canFilter(const [
      CapabilityKeys.manageExaminationTypes,
      CapabilityKeys.manageExaminations,
    ])
        ? _loadTypes()
        : null;
    _loadSources();
  }

  Future<List<FilterOption>>? _types;
  Future<List<FilterOption>>? _sources;
  String? _sourcesClinic;

  /// The filter is offered to those who can already read the list behind it.
  bool _canFilter(List<String> capabilities) => [
        ...capabilities,
        CapabilityKeys.addAppointments,
        CapabilityKeys.editAppointmentsReceptionist,
        CapabilityKeys.manageCapability,
      ].any(CapabilityServices.hasCapability);

  Future<List<FilterOption>> _loadTypes() async {
    final result = await ExaminationTypeRepoImpl().getAllExaminationTypes();
    return [
      for (final type in result.examinationTypes ?? [])
        if (type.id != null) (id: type.id!, name: type.name ?? ''),
    ];
  }

  /// Sources belong to a clinic: a super admin names it by picking a branch.
  void _loadSources() {
    if (!_canFilter(const [
      CapabilityKeys.showAppointmentSources,
      CapabilityKeys.manageAppointmentSources,
    ])) {
      return;
    }
    _sourcesClinic = widget.cubit.selectedBranch?.clinic?.id;
    _sources = FinanceRepo().sources(clinic: _sourcesClinic).then(
        (items) => [for (final item in items) (id: item.id, name: item.name)]);
  }

  Widget _optionFilter(Future<List<FilterOption>>? future, String hint,
      FilterOption? selected, {bool isSource = false}) {
    if (future == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return FutureBuilder<List<FilterOption>>(
      future: future,
      builder: (context, snapshot) {
        final options = snapshot.data ?? const <FilterOption>[];
        if (snapshot.hasError || (options.isEmpty && selected == null)) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 15),
          child: DropdownItem(
            radius: 30,
            color: theme.brightness == Brightness.dark ? theme.canvasColor : Colorz.white,
            isShadow: true,
            iconData: Icon(Icons.arrow_drop_down_circle, color: Colorz.primaryColor),
            items: options,
            selectedValue: selected?.name,
            hintText: hint,
            itemAsString: (item) => item.name.toString(),
            onItemSelected: (item) {
              if (item != "Not Found") {
                widget.cubit.add(SelectFilterOptionEvent(item, isSource: isSource));
              }
            },
            isLoading: snapshot.connectionState == ConnectionState.waiting,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        WidgetsBinding.instance.focusManager.primaryFocus?.unfocus();
      },
      child: BlocConsumer<AppointmentCubit, AppointmentState>(
        bloc: widget.cubit,
        listener: (context, state) {
          final clinic = state.selectedBranch?.clinic?.id;
          if (clinic != _sourcesClinic) setState(_loadSources);
        },
        builder: (context, state) => Container(
          // height: MediaQuery.sizeOf(context).height * 0.4,
          // width: MediaQuery.sizeOf(context).width,
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            color: isDark ? theme.cardColor : Colorz.white,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const HeightSpacer(size: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        child: Text(
                          "Dismiss",
                          style: appStyle(context, 18, Colorz.redColor, FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      "Filter Appointment",
                      textAlign: TextAlign.center,
                      style: appStyle(context, 20, Colorz.primaryColor, FontWeight.w600),
                    ),
                  ),
                  const Expanded(
                    flex: 2,
                    child: SizedBox(),
                  ),
                ],
              ),
              const HeightSpacer(size: 10),
              MyLine(
                height: 1,
                color: isDark ? theme.dividerColor : Colorz.grey200,
              ),
              const HeightSpacer(size: 15),
              manageCapability(
                capability: 'showDoctors',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: DropdownItem(
                    radius: 30,
                    color: isDark ? theme.canvasColor : Colorz.white,
                    isShadow: true,
                    iconData: Icon(
                      Icons.arrow_drop_down_circle,
                      color: Colorz.primaryColor,
                    ),
                    items: state.doctors?.doctors,
                    selectedValue: state.selectedDoctor?.name,
                    hintText: 'Select Doctor',
                    itemAsString: (item) => item.name.toString(),
                    onItemSelected: (item) {
                      if (item != "Not Found") {
                        widget.cubit.add(SelectDoctorEvent(item));
                      }
                    },
                    isLoading: state.status == AppointmentUiState.loadingDoctors,
                  ),
                ),
              ),
              const HeightSpacer(size: 15),
              manageCapability(
                capability: 'showBranches',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: DropdownItem(
                    radius: 30,
                    color: isDark ? theme.canvasColor : Colorz.white,
                    isShadow: true,
                    iconData: Icon(
                      Icons.arrow_drop_down_circle,
                      color: Colorz.primaryColor,
                    ),
                    items: state.branches?.branches,
                    selectedValue: state.selectedBranch?.name,
                    hintText: 'Select Branch',
                    itemAsString: (item) => item.name.toString(),
                    onItemSelected: (item) {
                      if (item != "Not Found") {
                        widget.cubit.add(SelectBranchEvent(item));
                      }
                    },
                    isLoading: state.status == AppointmentUiState.loadingBranches,
                  ),
                ),
              ),
              const HeightSpacer(size: 15),
              _optionFilter(_types, 'Select Examination Type', state.selectedExaminationType),
              _optionFilter(_sources, 'Select Source', state.selectedSource, isSource: true),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colorz.redColor,
                          side:  BorderSide(width: 1, color: Colorz.redColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () {
                          widget.cubit.add(SelectDoctorEvent(null));
                          widget.cubit.add(SelectBranchEvent(null));
                          widget.cubit.add(SelectFilterOptionEvent(null));
                          widget.cubit.add(SelectFilterOptionEvent(null, isSource: true));
                          widget.cubit.add(GetAppointmentsEvent());
                          Navigator.pop(context);
                        },
                        child: Text("Reset", style: appStyle(context, 18, Colorz.redColor, FontWeight.w600)),
                      ),
                    ),
                    const WidthSpacer(size: 20),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colorz.primaryColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () {
                          widget.cubit.add(GetAppointmentsEvent());
                          Navigator.pop(context);
                        },
                        child: Text("Filter", style: appStyle(context, 18, Colors.white, FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ),
              const HeightSpacer(size: 22),

            ],
          ),
        ),
      ),
    );
  }
}
