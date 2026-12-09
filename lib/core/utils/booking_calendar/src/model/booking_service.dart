import 'package:flutter/material.dart';

class BookingService {
  ///
  /// The userId of the currently logged user
  /// who will start the new booking
  final String? userId;

  /// The userName of the currently logged user
  /// who will start the new booking
  final String? userName;

  /// The userEmail of the currently logged user
  /// who will start the new booking
  final String? userEmail;

  /// The userPhoneNumber of the currently logged user
  /// who will start the new booking
  final String? userPhoneNumber;

  /// The id of the currently selected Service
  /// for this service will the user start the new booking

  final String? serviceId;

  ///The name of the currently selected Service
  final String serviceName;

  ///The duration of the currently selected Service

  final int serviceDuration;

  ///The price of the currently selected Service

  final int? servicePrice;

  ///The selected booking slot's starting time
  DateTime bookingStart;

  ///The selected booking slot's ending time
  DateTime bookingEnd;

  /// The doctor's bookable ranges on a date (cycle 5): one per shift, cut to the
  /// branch hours. When null, the day runs from [bookingStart] to [bookingEnd]
  /// (the single range older callers pass).
  List<DateTimeRange> Function(DateTime date)? dayRanges;

  /// The appointment being booked or moved has an assistant: it may then share
  /// a time with one of the doctor's appointments ("two rooms", cycle 5).
  bool hasAssistant;

  BookingService({
    this.userEmail,
    this.userPhoneNumber,
    this.userId,
    this.userName,
    required this.bookingStart,
    required this.bookingEnd,
    this.serviceId,
    required this.serviceName,
    required this.serviceDuration,
    this.servicePrice,
    this.dayRanges,
    this.hasAssistant = false,
  });

  BookingService.fromJson(Map<String, dynamic> json)
      : userEmail = json['userEmail'] as String?,
        userPhoneNumber = json['userPhoneNumber'] as String?,
        userId = json['userId'] as String?,
        userName = json['userName'] as String?,
        bookingStart = DateTime.parse(json['bookingStart'] as String),
        bookingEnd = DateTime.parse(json['bookingEnd'] as String),
        serviceId = json['serviceId'] as String?,
        serviceName = json['serviceName'] as String,
        serviceDuration = json['serviceDuration'] as int,
        servicePrice = json['servicePrice'] as int?,
        dayRanges = null,
        hasAssistant = false;

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'userName': userName,
        'userEmail': userEmail,
        'userPhoneNumber': userPhoneNumber,
        'serviceId': serviceId,
        'serviceName': serviceName,
        'serviceDuration': serviceDuration,
        'servicePrice': servicePrice,
        'bookingStart': bookingStart.toIso8601String(),
        'bookingEnd': bookingEnd.toIso8601String(),
      };
}
