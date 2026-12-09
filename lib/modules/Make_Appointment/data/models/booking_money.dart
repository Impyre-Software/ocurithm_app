import '../../../Finance/data/finance_models.dart';

/// Discount or coupon, and the money taken at booking, as the last step of the
/// booking flow sets them. Mirrors web's `BookingMoneyFields`.
class BookingMoney {
  /// The appointment source the visit comes through (cycle 4 item 11), or null.
  AppointmentSource? source;

  /// The source pays: nothing is taken from the patient now.
  bool get sourceCollects => source?.sourceCollects == true;

  /// The examination price at the chosen branch.
  num price = 0;

  /// `keep` (editing an appointment: leave it as it is), `none`, `discount` or
  /// `coupon`.
  String adjustmentKind = 'none';

  /// Editing: the source was changed in the picker (including to none).
  bool sourceTouched = false;
  String discountType = 'percentage';
  num? discountValue;
  String discountReason = '';

  /// The code that passed "Apply", and its amount.
  String? couponApplied;
  num couponAmount = 0;

  /// `unpaid`, `partial` or `paid`.
  String paymentStatus = 'unpaid';
  num? partialAmount;
  String? paymentMethod;

  num get adjustment {
    if (adjustmentKind == 'discount') {
      final value = discountValue ?? 0;
      if (value <= 0) return 0;
      final raw = discountType == 'percentage'
          ? price * (value > 100 ? 100 : value) / 100
          : (value > price ? price : value);
      return (raw * 100).round() / 100;
    }
    if (adjustmentKind == 'coupon' && couponApplied != null) {
      return couponAmount > price ? price : couponAmount;
    }
    return 0;
  }

  num get total => ((price - adjustment) * 100).round() / 100;

  num get paidNow => sourceCollects
      ? 0
      : paymentStatus == 'paid'
      ? total
      : paymentStatus == 'partial'
          ? (partialAmount ?? 0)
          : 0;

  num get dueAtCheckIn => total - paidNow < 0 ? 0 : total - paidNow;

  Map<String, dynamic>? get payment => paidNow > 0 && paymentMethod != null
      ? {'amount': paidNow, 'paymentMethod': paymentMethod}
      : null;

  Map<String, dynamic>? get discount => adjustmentKind == 'discount'
      ? {
          'type': discountType,
          'value': discountValue,
          'reason': discountReason.trim(),
        }
      : null;

  String? get couponCode => adjustmentKind == 'coupon' ? couponApplied : null;

  /// Why the booking cannot be saved yet, or null.
  String? get problem {
    if (adjustmentKind == 'discount') {
      if ((discountValue ?? 0) <= 0) return 'Enter the discount';
      if (discountType == 'percentage' && discountValue! > 100) {
        return 'A percentage cannot exceed 100';
      }
      if (discountReason.trim().length < 3) return 'Say why the discount is given';
    }
    if (adjustmentKind == 'coupon' && couponApplied == null) {
      return 'Apply a valid coupon, or choose another option';
    }
    if (!sourceCollects && paymentStatus != 'unpaid' && total > 0) {
      if (paymentMethod == null) return 'Choose how the patient paid';
      if (paymentStatus == 'partial') {
        final amount = partialAmount ?? 0;
        if (amount <= 0) return 'Enter the amount paid now';
        if (amount > total) return 'The amount is more than the total';
      }
    }
    return null;
  }

  void reset() {
    source = null;
    sourceTouched = false;
    price = 0;
    adjustmentKind = 'none';
    discountType = 'percentage';
    discountValue = null;
    discountReason = '';
    couponApplied = null;
    couponAmount = 0;
    paymentStatus = 'unpaid';
    partialAmount = null;
    paymentMethod = null;
  }
}
