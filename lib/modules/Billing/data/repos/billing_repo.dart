import '../../../../core/api/api_constants.dart';
import '../../../../core/api/api_handler.dart';
import '../models/billing_models.dart';

/// Bills, front-desk money actions, coupons and the payment methods the money
/// sheets list. One small repo: these screens share models and endpoints.
class BillingRepo {
  BillingRepo({ApiHandler? apiHandler}) : _api = apiHandler ?? ApiHandler();

  final ApiHandler _api;

  T _unwrap<T>(dynamic result, String fallback) {
    if (result.success == true && result.data != null) return result.data as T;
    throw Exception(result.message ?? fallback);
  }

  Map<String, dynamic> _map(dynamic json) => Map<String, dynamic>.from(json as Map);

  // ---------------------------------------------------------------- bills

  Future<AppointmentBill> getByAppointment(String appointmentId) async {
    final result = await _api.get<AppointmentBill>(
      ApiConstants.billingByAppointment(appointmentId),
      fromJson: (json) => AppointmentBill.fromJson(_map(json)),
    );
    return _unwrap(result, 'Could not load the bill');
  }

  Future<Bill> getBill(String id) async {
    final result = await _api.get<Bill>(
      '${ApiConstants.billings}/$id',
      fromJson: (json) => Bill.fromJson(_map(json)),
    );
    return _unwrap(result, 'Could not load the bill');
  }

  Future<BillsPage> listBills({
    int page = 1,
    int limit = 20,
    String? search,
    String? paymentStatus,
    String? branch,
    DateTime? from,
    DateTime? to,
    String? source,
    bool? sourceSettled,
  }) async {
    final result = await _api.get<BillsPage>(
      ApiConstants.billings,
      queryParameters: {
        'page': page,
        'limit': limit,
        if (search != null && search.isNotEmpty) 'search': search,
        if (paymentStatus != null) 'paymentStatus': paymentStatus,
        if (branch != null) 'branch': branch,
        if (source != null) 'source': source,
        if (sourceSettled != null) 'sourceSettled': '$sourceSettled',
        if (from != null)
          'startDate': DateTime(from.year, from.month, from.day).toUtc().toIso8601String(),
        if (to != null)
          'endDate':
              DateTime(to.year, to.month, to.day, 23, 59, 59, 999).toUtc().toIso8601String(),
      },
      fromJson: (json) => BillsPage.fromJson(_map(json)),
    );
    return _unwrap(result, 'Could not load bills');
  }

  /// [requestId]: one per opening of the sheet, so a retry records nothing twice.
  Future<Bill> collect(String billId,
      {required num amount,
      required String paymentMethod,
      String? note,
      String? requestId}) async {
    final result = await _api.post<Bill>(
      '${ApiConstants.billings}/$billId/payments',
      data: {
        'amount': amount,
        'paymentMethod': paymentMethod,
        if (note != null && note.isNotEmpty) 'note': note,
        if (requestId != null) 'requestId': requestId,
      },
      fromJson: (json) => Bill.fromJson(_map(json)),
    );
    return _unwrap(result, 'Could not collect the payment');
  }

  Future<Bill> refund(String billId,
      {required num amount,
      required String paymentMethod,
      String? note,
      String? requestId}) async {
    final result = await _api.post<Bill>(
      '${ApiConstants.billings}/$billId/refunds',
      data: {
        'amount': amount,
        'paymentMethod': paymentMethod,
        if (note != null && note.isNotEmpty) 'note': note,
        if (requestId != null) 'requestId': requestId,
      },
      fromJson: (json) => Bill.fromJson(_map(json)),
    );
    return _unwrap(result, 'Could not record the refund');
  }

  /// Give, change ([discount] = `{type, value, reason}`) or remove (null) the
  /// discount on an open bill at any time (cycle 4 item 7). Anything paid above
  /// the new total is refunded in the same step, [refundMethod] first.
  Future<Bill> discount(String billId,
      {Map<String, dynamic>? discount, String? refundMethod, String? requestId}) async {
    final result = await _api.post<Bill>(
      '${ApiConstants.billings}/$billId/discount',
      data: {
        'discount': discount,
        if (refundMethod != null) 'refund': {'paymentMethod': refundMethod},
        if (requestId != null) 'requestId': requestId,
      },
      fromJson: (json) => Bill.fromJson(_map(json)),
    );
    return _unwrap(result, 'Could not apply the discount');
  }

  Future<Bill> voidLine(String billId, String lineId, String reason) async {
    final result = await _api.post<Bill>(
      '${ApiConstants.billings}/$billId/lines/$lineId/void',
      data: {'reason': reason},
      fromJson: (json) => Bill.fromJson(_map(json)),
    );
    return _unwrap(result, 'Could not void the line');
  }

  // ---------------------------------------------------------------- prices

  /// What booking this type at [branch] costs: the branch's own price, or the base.
  Future<num> effectivePrice(String examinationType, String branch) async {
    final result = await _api.get<num>(
      '${ApiConstants.examinationTypes}/$examinationType',
      queryParameters: {'branch': branch},
      fromJson: (json) => (json['effectivePrice'] ?? json['price'] ?? 0) as num,
    );
    return _unwrap(result, 'Could not load the price');
  }

  /// The clinic's branches as (id, name) pairs, for branch prices and coupon scope.
  Future<List<MapEntry<String, String>>> branches({String? clinic}) async {
    final result = await _api.get<List<MapEntry<String, String>>>(
      ApiConstants.branches,
      queryParameters: {'pagination': 'false', if (clinic != null) 'clinic': clinic},
      fromJson: (json) => ((json['branches'] as List?) ?? [])
          .map((x) => MapEntry((x['id'] ?? x['_id']).toString(), x['name']?.toString() ?? ''))
          .toList(),
    );
    return _unwrap(result, 'Could not load branches');
  }

  /// The clinic's examination types as (id, name) pairs, for coupon scope.
  Future<List<MapEntry<String, String>>> examinationTypes({String? clinic}) async {
    final result = await _api.get<List<MapEntry<String, String>>>(
      ApiConstants.examinationTypes,
      queryParameters: {'pagination': 'false', if (clinic != null) 'clinic': clinic},
      fromJson: (json) => ((json['examinationTypes'] as List?) ?? [])
          .map((x) => MapEntry((x['id'] ?? x['_id']).toString(), x['name']?.toString() ?? ''))
          .toList(),
    );
    return _unwrap(result, 'Could not load examination types');
  }

  // ---------------------------------------------------------------- payment methods

  Future<List<PaymentMethodOption>> paymentMethods({String? clinic}) async {
    final result = await _api.get<List<PaymentMethodOption>>(
      ApiConstants.paymentMethods,
      queryParameters: {'pagination': 'false', if (clinic != null) 'clinic': clinic},
      fromJson: (json) => ((json['paymentMethods'] as List?) ?? [])
          .where((x) => x['isActive'] != false)
          .map((x) => PaymentMethodOption(
                id: (x['id'] ?? x['_id']).toString(),
                title: x['title']?.toString() ?? '',
              ))
          .toList(),
    );
    return _unwrap(result, 'Could not load payment methods');
  }

  // ---------------------------------------------------------------- coupons

  Future<CouponValidation> validateCoupon({
    required String code,
    required String patient,
    required String branch,
    required String examinationType,
    String? clinic,
    String? appointment,
  }) async {
    final result = await _api.post<CouponValidation>(
      ApiConstants.couponsValidate,
      data: {
        'code': code,
        'patient': patient,
        'branch': branch,
        'examinationType': examinationType,
        if (clinic != null) 'clinic': clinic,
        if (appointment != null) 'appointment': appointment,
      },
      fromJson: (json) => CouponValidation.fromJson(_map(json)),
    );
    return _unwrap(result, 'Could not check the coupon');
  }

  Future<List<Coupon>> listCoupons({String? search, String? state}) async {
    final result = await _api.get<List<Coupon>>(
      ApiConstants.coupons,
      queryParameters: {
        'pagination': 'false',
        if (search != null && search.isNotEmpty) 'search': search,
        if (state != null) 'state': state,
      },
      fromJson: (json) => ((json['coupons'] as List?) ?? [])
          .map((x) => Coupon.fromJson(Map<String, dynamic>.from(x)))
          .toList(),
    );
    return _unwrap(result, 'Could not load coupons');
  }

  Future<void> saveCoupon(Map<String, dynamic> body, {String? id}) async {
    final result = id == null
        ? await _api.post<dynamic>(ApiConstants.coupons, data: body, fromJson: (json) => json)
        : await _api.put<dynamic>('${ApiConstants.coupons}/$id',
            data: body, fromJson: (json) => json);
    _unwrap<dynamic>(result, 'Could not save the coupon');
  }

  Future<void> deleteCoupon(String id) async {
    final result = await _api.delete<dynamic>('${ApiConstants.coupons}/$id',
        fromJson: (json) => json);
    _unwrap<dynamic>(result, 'Could not delete the coupon');
  }
}
