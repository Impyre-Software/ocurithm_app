part of 'dashboard_cubit.dart';

@immutable
abstract class DashboardEvent {}

class GetDashboardEvent extends DashboardEvent {
  final DateTime? start;
  final DateTime? end;

  /// Branch filter and compare toggle (cycle 6); null keeps the current choice.
  final String? branch;
  final bool? compare;

  /// True to clear the branch filter.
  final bool clearBranch;

  GetDashboardEvent(
      {this.start, this.end, this.branch, this.compare, this.clearBranch = false});
}
