abstract class GetTransactionsEvent {}

class GetAllTransactionsEvent extends GetTransactionsEvent {
  final int? page;
  final int? limit;
  final String? clinic;
  final String? accountId;
  final String? direction;
  final String? fromAccount;
  final String? toAccount;
  final String? source;
  final String? startDate;
  final String? endDate;
  final String? search;

  /// Branch filter (cycle 4 item 5); null: every branch the user may see.
  final String? branch;

  GetAllTransactionsEvent({
    this.page,
    this.limit,
    this.clinic,
    this.accountId,
    this.direction,
    this.fromAccount,
    this.toAccount,
    this.source,
    this.startDate,
    this.endDate,
    this.search,
    this.branch,
  });
}

class LoadMoreTransactionsEvent extends GetTransactionsEvent {}

class ResetTransactionFilters extends GetTransactionsEvent {}
