/// Pure, schema-accurate payload builders matching the live Seyeya backend
/// OpenAPI contracts for Restaurant Orders, Accommodation Reservations, and
/// Conference Hall Reservations.
class BookingPayloadBuilder {
  BookingPayloadBuilder._();

  static double _roundMoney(double value) {
    if (!value.isFinite) return 0.0;
    return double.parse(value.toStringAsFixed(2));
  }

  /// Formats a date strictly as `YYYY-MM-DD`.
  static String formatIsoDate(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}';
  }

  /// Formats a single-day conference start/end time range as `HH:MM:00` while
  /// guaranteeing `end_time > start_time` (clamped at `23:59:00`).
  static ({String startTime, String endTime}) formatConferenceTimeRange({
    required int startHour,
    required int startMinute,
    required int durationHours,
  }) {
    final safeStartH = startHour.clamp(0, 23);
    final safeStartM = startMinute.clamp(0, 59);
    final safeDuration = durationHours <= 0 ? 1 : durationHours;

    final startTotalMinutes = safeStartH * 60 + safeStartM;
    final rawEndTotalMinutes = startTotalMinutes + (safeDuration * 60);
    // Clamp to 23:59 so end_time never wraps to 00:00 (which fails overlap/time checks)
    final clampedEndMinutes = rawEndTotalMinutes >= (24 * 60)
        ? (23 * 60 + 59)
        : rawEndTotalMinutes;
    final endH = clampedEndMinutes ~/ 60;
    final endM = clampedEndMinutes % 60;

    final startStr =
        '${safeStartH.toString().padLeft(2, '0')}:${safeStartM.toString().padLeft(2, '0')}:00';
    final endStr =
        '${endH.toString().padLeft(2, '0')}:${endM.toString().padLeft(2, '0')}:00';
    return (startTime: startStr, endTime: endStr);
  }

  /// Computes the exact payment fields to send for an order/booking based on
  /// whether payment was actually verified through the online payment gateway.
  static ({double amountPaid, double balanceDue, String paymentStatus})
      resolvePaymentFields({
    required double totalAmount,
    required bool paidOnline,
    double? verifiedOnlineAmount,
  }) {
    final safeTotal = _roundMoney(totalAmount < 0 ? 0.0 : totalAmount);
    if (!paidOnline) {
      return (
        amountPaid: 0.0,
        balanceDue: safeTotal,
        paymentStatus: 'Pending',
      );
    }

    final paid = _roundMoney(
      (verifiedOnlineAmount ?? safeTotal).clamp(0.0, double.infinity),
    );
    final balance = _roundMoney((safeTotal - paid).clamp(0.0, double.infinity));
    final String status;
    if (paid <= 0.0) {
      status = 'Pending';
    } else if (safeTotal > 0 && paid + 0.5 >= safeTotal) {
      status = 'Paid';
    } else {
      status = 'Partially Paid';
    }
    return (
      amountPaid: paid,
      balanceDue: status == 'Paid' ? 0.0 : balance,
      paymentStatus: status,
    );
  }

  /// Builds a payload matching `RestaurantOrderCreate`.
  static Map<String, dynamic> buildRestaurantOrderPayload({
    required int customerId,
    required String deliveryMethod,
    required String destinationDetail,
    required List<Map<String, dynamic>> items,
    double? deliveryLat,
    double? deliveryLng,
    double? deliveryCharge,
    required double amountPaid,
    required String paymentStatus,
    String? orderMadeBy,
    String? specialInstructions,
  }) {
    final bool isOutside = deliveryMethod == 'For Delivery';
    final safePaid = _roundMoney(amountPaid < 0 ? 0.0 : amountPaid);
    final safeStatus =
        safePaid <= 0.0 ? 'Pending' : (paymentStatus.trim().isEmpty ? 'Pending' : paymentStatus.trim());

    return <String, dynamic>{
      'customer_id': customerId,
      'seating_location': deliveryMethod,
      'delivery_option': isOutside ? 'Outside' : 'Premises',
      'delivery_address': destinationDetail,
      if (isOutside && deliveryLat != null) 'delivery_lat': deliveryLat,
      if (isOutside && deliveryLng != null) 'delivery_lng': deliveryLng,
      if (isOutside && deliveryCharge != null && deliveryCharge > 0)
        'delivery_charge': _roundMoney(deliveryCharge),
      if (orderMadeBy != null && orderMadeBy.trim().isNotEmpty)
        'order_made_by': orderMadeBy.trim(),
      if (specialInstructions != null && specialInstructions.trim().isNotEmpty)
        'special_instr': specialInstructions.trim(),
      'amount_paid': safePaid,
      'payment_status': safeStatus,
      'items': items,
    };
  }

  /// Builds a payload matching `AccommodationReservationCreate`.
  ///
  /// Live backend `GuestReservationDetail` requires integer `customer_id`.
  /// Any companion guest entries without a backend `customer_id` are summarized
  /// into `special_requests` instead of triggering HTTP 422 validation errors.
  static Map<String, dynamic> buildRoomReservationPayload({
    required int customerId,
    required int roomCategoryId,
    int? physicalRoomId,
    required DateTime checkIn,
    required DateTime checkOut,
    required int numAdults,
    int numChildren = 0,
    String? specialRequests,
    List<Map<String, dynamic>>? guestDetails,
    required bool paidOnline,
  }) {
    final List<Map<String, dynamic>> validApiGuests = [];
    final List<String> companionNotes = [];

    if (guestDetails != null && guestDetails.isNotEmpty) {
      for (final g in guestDetails) {
        final rawGuestCustId = g['customer_id'];
        final int? guestCustId = rawGuestCustId is int
            ? rawGuestCustId
            : int.tryParse(rawGuestCustId?.toString() ?? '');
        if (guestCustId != null && guestCustId > 0) {
          validApiGuests.add({
            'customer_id': guestCustId,
            'is_child': g['is_child'] == true,
          });
        } else if (g['is_primary'] != true) {
          final name = (g['guest_name'] ?? '').toString().trim();
          if (name.isNotEmpty) {
            final role = g['is_child'] == true ? 'Child' : 'Adult';
            companionNotes.add('$name ($role)');
          }
        }
      }
    }

    final notesParts = <String>[
      if (specialRequests != null && specialRequests.trim().isNotEmpty)
        specialRequests.trim(),
      if (companionNotes.isNotEmpty)
        'Additional Guests: ${companionNotes.join(', ')}',
    ];
    final combinedSpecialRequests = notesParts.isNotEmpty ? notesParts.join(' • ') : null;

    return <String, dynamic>{
      'customer_id': customerId,
      'room_category_id': roomCategoryId,
      'room_id': ?physicalRoomId,
      'check_in_date': formatIsoDate(checkIn),
      'check_out_date': formatIsoDate(checkOut),
      'num_adults': numAdults > 0 ? numAdults : 1,
      'num_children': numChildren < 0 ? 0 : numChildren,
      'special_requests': ?combinedSpecialRequests,
      // Proper Title Case matching backend room status sync checks
      'reservation_status': paidOnline ? 'Confirmed' : 'Pending',
      if (validApiGuests.isNotEmpty) 'guests': validApiGuests,
    };
  }

  /// Builds a follow-up `AccommodationReservationUpdate` PATCH payload when a
  /// room reservation was paid online via Mobile Money or Card.
  static Map<String, dynamic> buildRoomPaymentPatchPayload({
    required double totalAmount,
    required double amountPaid,
  }) {
    final resolved = resolvePaymentFields(
      totalAmount: totalAmount,
      paidOnline: amountPaid > 0,
      verifiedOnlineAmount: amountPaid,
    );
    return <String, dynamic>{
      'reservation_status': resolved.amountPaid > 0 ? 'Confirmed' : 'Pending',
      'payment_status': resolved.paymentStatus,
      'amount_paid': resolved.amountPaid,
    };
  }

  /// Builds a payload matching `ConferenceReservationCreate`.
  static Map<String, dynamic> buildConferenceReservationPayload({
    required int customerId,
    required int hallId,
    required String eventName,
    required DateTime eventDate,
    required int startHour,
    required int startMinute,
    required int durationHours,
    required int numParticipants,
    required double hallStandardPrice,
    required double totalAmount,
    required bool paidOnline,
    double? verifiedOnlineAmount,
    required String bookingType,
    required String paymentResponsibility,
    String? specialRequests,
    List<Map<String, dynamic>>? facilities,
  }) {
    final times = formatConferenceTimeRange(
      startHour: startHour,
      startMinute: startMinute,
      durationHours: durationHours,
    );
    final safeTotal = _roundMoney(totalAmount < 0 ? 0.0 : totalAmount);
    final resolved = resolvePaymentFields(
      totalAmount: safeTotal,
      paidOnline: paidOnline,
      verifiedOnlineAmount: verifiedOnlineAmount,
    );

    return <String, dynamic>{
      'customer_id': customerId,
      'hall_id': hallId,
      'event_name': eventName,
      'event_start_date': formatIsoDate(eventDate),
      'event_end_date': formatIsoDate(eventDate),
      'start_time': times.startTime,
      'end_time': times.endTime,
      'num_participants': numParticipants > 0 ? numParticipants : 1,
      'hall_standard_price': _roundMoney(hallStandardPrice < 0 ? 0.0 : hallStandardPrice),
      'subtotal': safeTotal,
      'total_amount': safeTotal,
      'amount_paid': resolved.amountPaid,
      'balance_due': resolved.balanceDue,
      'booking_type': bookingType.trim().isEmpty ? 'Standard' : bookingType.trim(),
      'payment_responsibility':
          paymentResponsibility.trim().isEmpty ? 'Individual' : paymentResponsibility.trim(),
      if (specialRequests != null && specialRequests.trim().isNotEmpty)
        'special_requests': specialRequests.trim(),
      if (facilities != null && facilities.isNotEmpty) 'facilities': facilities,
    };
  }

  /// Builds a follow-up `ConferenceReservationUpdate` PATCH payload when a
  /// conference reservation was paid online via Mobile Money or Card.
  static Map<String, dynamic> buildConferencePaymentPatchPayload({
    required double totalAmount,
    required double amountPaid,
  }) {
    final resolved = resolvePaymentFields(
      totalAmount: totalAmount,
      paidOnline: amountPaid > 0,
      verifiedOnlineAmount: amountPaid,
    );
    return <String, dynamic>{
      'payment_status': resolved.paymentStatus,
      'amount_paid': resolved.amountPaid,
      'balance_due': resolved.balanceDue,
    };
  }
}
