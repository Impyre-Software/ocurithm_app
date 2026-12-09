import '../../../Branch/data/model/branches_model.dart';
import '../../../Branch/data/model/data.dart';
import '../../../Patient/data/model/patient_examination.dart';
import '../model/doctor_model.dart';

/// Saving a branch schedule: done, future appointments outside it to confirm,
/// or an error.
class ScheduleSaveResult {
  ScheduleSaveResult.ok()
      : ok = true,
        outsideCount = null,
        outside = const [],
        error = null;
  ScheduleSaveResult.confirm(this.outsideCount, this.outside)
      : ok = false,
        error = null;
  ScheduleSaveResult.error(this.error)
      : ok = false,
        outsideCount = null,
        outside = const [];

  final bool ok;
  final int? outsideCount;
  final List<({DateTime datetime, String? patient})> outside;
  final String? error;
}

abstract class DoctorRepo {
  Future<Doctor> createDoctor({required Doctor doctor});

  Future<DoctorModel> getAllDoctors({
    int? page,
    String? search,
    String? branch,
    String? clinic,
    bool? isActive,
  });

  Future<Doctor> getDoctor({required String id});

  Future<Doctor> updateDoctor({required String id, required Doctor doctor});

  Future<DataModel> deleteDoctor({required String id});

  Future<BranchesModel> getAllBranches();

  Future<Doctor> addBranch(
      {required String doctorId,
      required String branchId,
      required String availableFrom,
      required String availableTo,
      required List availableDays});
  Future<Doctor> editBranch(
      {required String doctorId,
      required String branchId,
      required String availableFrom,
      required String availableTo,
      required List availableDays});
  Future<Doctor> deleteBranch(
      {required String doctorId, required String branchId});

  /// Replaces the doctor's weekly schedule at one branch (cycle 5 item 6).
  Future<ScheduleSaveResult> setBranchSchedule({
    required String doctorId,
    required String branchId,
    required List<Map<String, String>> shifts,
    bool confirm = false,
  });

  Future<Examinations> getDoctorExaminations({
    required String doctorId,
    int? page,
    int? limit,
    String? patientId,
    String? startDate,
    String? endDate,
  });
}
