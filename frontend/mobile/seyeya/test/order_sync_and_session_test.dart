import 'package:flutter_test/flutter_test.dart';
import 'package:seyeya/models/conference_room.dart';
import 'package:seyeya/models/food_item.dart';
import 'package:seyeya/models/room.dart';
import 'package:seyeya/services/booking_payload_builder.dart';
import 'package:seyeya/services/session_storage.dart';

void main() {
  group('FoodOrder UTC timestamp & DB record parsing', () {
    test('parseBackendDateTimeToLocal treats naive ISO timestamps as UTC and converts to local', () {
      final parsed = FoodOrder.parseBackendDateTimeToLocal('2026-12-11T14:30:00');
      expect(parsed.isUtc, isFalse);
      expect(parsed.toUtc(), DateTime.utc(2026, 12, 11, 14, 30, 0));

      final withZ = FoodOrder.parseBackendDateTimeToLocal('2026-12-11T14:30:00Z');
      expect(withZ.isUtc, isFalse);
      expect(withZ.toUtc(), DateTime.utc(2026, 12, 11, 14, 30, 0));

      final withOffset = FoodOrder.parseBackendDateTimeToLocal('2026-12-11T17:30:00+03:00');
      expect(withOffset.isUtc, isFalse);
      expect(withOffset.toUtc(), DateTime.utc(2026, 12, 11, 14, 30, 0));
    });

    test('parses unpaid Cash on Delivery order from DB with full balance due and non-zero total', () {
      final dbJson = <String, dynamic>{
        'order_id': 42,
        'customer_id': 7,
        'order_number': 'ORD-20261211-0042',
        'seating_location': 'Dine In',
        'delivery_option': 'Premises',
        'delivery_address': 'Table 4',
        'delivery_charge': '0.00',
        'tax_amount': '8640.00',
        'sub_total': '48000.00',
        'total_amount': '56640.00',
        'amount_paid': '0.00',
        'balance_due': '0.00', // Even if DB sends 0, unpaid COD balance must equal total
        'order_status': 'Pending',
        'payment_status': 'Pending',
        'created_at': '2026-12-11T12:15:00',
        'items': [
          {
            'order_item_id': 101,
            'menu_item_id': 9,
            'quantity': 2,
            'unit_price': '28320.00',
            'total_price': '56640.00',
            'menu_item': {
              'menu_item_id': 9,
              'name': 'Grilled Tilapia Fillet',
              'price': '28320.00',
            },
          },
        ],
      };

      final order = FoodOrder.fromJson(dbJson, const []);

      expect(order.id, '42');
      expect(order.customerId, 7);
      expect(order.orderReference, 'ORD-20261211-0042');
      expect(order.totalPrice, closeTo(56640.0, 0.01));
      expect(order.amountPaid, 0.0);
      expect(order.balanceDue, closeTo(56640.0, 0.01));
      expect(order.paymentStatus, 'Pending');
      expect(order.items.length, 1);
      expect(order.items.first.foodItem.name, 'Grilled Tilapia Fillet');
      expect(order.items.first.totalPrice, closeTo(56640.0, 0.01));
      expect(order.orderTime.toUtc(), DateTime.utc(2026, 12, 11, 12, 15, 0));
    });

    test('derives non-zero total from item total_price when total_amount is 0 or missing', () {
      final dbJson = <String, dynamic>{
        'order_id': 55,
        'customer_id': 12,
        'order_number': 'ORD-20261211-0055',
        'seating_location': 'For Delivery',
        'delivery_option': 'Outside',
        'delivery_address': 'Kololo',
        'delivery_charge': '5000.00',
        'total_amount': '0.00',
        'amount_paid': '20000.00',
        'payment_status': 'Partially Paid',
        'created_at': '2026-12-11T09:00:00Z',
        'items': [
          {
            'order_item_id': 201,
            'menu_item_id': 15,
            'quantity': 1,
            'unit_price': '35000.00',
            'total_price': '35000.00',
            'menu_item': {
              'menu_item_id': 15,
              'name': 'Chef Signature Platter',
              'price': '35000.00',
            },
          },
        ],
      };

      final order = FoodOrder.fromJson(dbJson, const []);

      expect(order.totalPrice, closeTo(40000.0, 0.01));
      expect(order.amountPaid, closeTo(20000.0, 0.01));
      expect(order.balanceDue, closeTo(20000.0, 0.01));
      expect(order.deliveryFee, closeTo(5000.0, 0.01));
    });
  });

  group('BookingPayloadBuilder backend OpenAPI contract verification', () {
    test('builds exact RestaurantOrderCreate payloads for COD vs verified online payment', () {
      final codPayload = BookingPayloadBuilder.buildRestaurantOrderPayload(
        customerId: 14,
        deliveryMethod: 'Dine In',
        destinationDetail: 'Table 5',
        items: [
          {'menu_item_id': 3, 'quantity': 2},
        ],
        deliveryLat: 0.3476,
        deliveryLng: 32.5825,
        deliveryCharge: 5000.0,
        amountPaid: 0.0,
        paymentStatus: 'Paid', // Guard must still coerce to Pending when amountPaid == 0
        orderMadeBy: 'Bruce Guest',
        specialInstructions: 'Cash on Delivery / Premises (Pending)',
      );

      expect(codPayload['customer_id'], 14);
      expect(codPayload['delivery_option'], 'Premises');
      expect(codPayload['amount_paid'], 0.0);
      expect(codPayload['payment_status'], 'Pending');
      expect(codPayload.containsKey('delivery_lat'), isFalse);
      expect(codPayload.containsKey('delivery_charge'), isFalse);
      expect(codPayload.containsKey('payment_method'), isFalse);
      expect(codPayload['order_made_by'], 'Bruce Guest');

      final onlineDepositPayload = BookingPayloadBuilder.buildRestaurantOrderPayload(
        customerId: 14,
        deliveryMethod: 'For Delivery',
        destinationDetail: 'Kololo Hill',
        items: [
          {'menu_item_id': 3, 'quantity': 2},
        ],
        deliveryLat: 0.3476,
        deliveryLng: 32.5825,
        deliveryCharge: 8500.0,
        amountPaid: 32500.0,
        paymentStatus: 'Partially Paid',
        orderMadeBy: 'Bruce Guest',
        specialInstructions: 'Paid via MTN MoMo (Ref: PAY123)',
      );

      expect(onlineDepositPayload['delivery_option'], 'Outside');
      expect(onlineDepositPayload['delivery_lat'], 0.3476);
      expect(onlineDepositPayload['delivery_lng'], 32.5825);
      expect(onlineDepositPayload['delivery_charge'], 8500.0);
      expect(onlineDepositPayload['amount_paid'], 32500.0);
      expect(onlineDepositPayload['payment_status'], 'Partially Paid');
    });

    test('builds live-schema-safe AccommodationReservationCreate payload (strips guests lacking customer_id)', () {
      final frontDeskPayload = BookingPayloadBuilder.buildRoomReservationPayload(
        customerId: 22,
        roomCategoryId: 4,
        physicalRoomId: 108,
        checkIn: DateTime(2026, 12, 15),
        checkOut: DateTime(2026, 12, 18),
        numAdults: 2,
        numChildren: 1,
        specialRequests: 'Late arrival',
        guestDetails: [
          {'guest_name': 'Primary Guest', 'is_primary': true, 'is_child': false},
          {'guest_name': 'Sarah Companion', 'is_primary': false, 'is_child': false},
          {'guest_name': 'Junior Guest', 'is_primary': false, 'is_child': true},
        ],
        paidOnline: false,
      );

      expect(frontDeskPayload['customer_id'], 22);
      expect(frontDeskPayload['room_category_id'], 4);
      expect(frontDeskPayload['room_id'], 108);
      expect(frontDeskPayload['check_in_date'], '2026-12-15');
      expect(frontDeskPayload['check_out_date'], '2026-12-18');
      expect(frontDeskPayload['reservation_status'], 'Pending');
      // Must NOT include invalid guests without integer customer_id (live server HTTP 422)
      expect(frontDeskPayload.containsKey('guests'), isFalse);
      expect(frontDeskPayload['special_requests'], contains('Sarah Companion (Adult)'));
      expect(frontDeskPayload['special_requests'], contains('Junior Guest (Child)'));

      final paidRoomPayload = BookingPayloadBuilder.buildRoomReservationPayload(
        customerId: 22,
        roomCategoryId: 4,
        checkIn: DateTime(2026, 12, 15),
        checkOut: DateTime(2026, 12, 18),
        numAdults: 1,
        paidOnline: true,
      );
      expect(paidRoomPayload['reservation_status'], 'Confirmed');

      final patchPayload = BookingPayloadBuilder.buildRoomPaymentPatchPayload(
        totalAmount: 750000.0,
        amountPaid: 750000.0,
      );
      expect(patchPayload['reservation_status'], 'Confirmed');
      expect(patchPayload['payment_status'], 'Paid');
      expect(patchPayload['amount_paid'], 750000.0);
    });

    test('builds exact ConferenceReservationCreate payloads for Corporate Invoice vs verified Online Payment', () {
      final corpInvoicePayload = BookingPayloadBuilder.buildConferenceReservationPayload(
        customerId: 31,
        hallId: 2,
        eventName: 'Corporate Event: Acme Ltd (John)',
        eventDate: DateTime(2026, 12, 20),
        startHour: 23,
        startMinute: 30,
        durationHours: 2,
        numParticipants: 40,
        hallStandardPrice: 1200000.0,
        totalAmount: 1500000.0,
        paidOnline: false,
        bookingType: 'Standard',
        paymentResponsibility: 'Corporate',
        specialRequests: 'Projector, Client: Corporate (Acme Ltd)',
      );

      expect(corpInvoicePayload['customer_id'], 31);
      expect(corpInvoicePayload['hall_id'], 2);
      expect(corpInvoicePayload['start_time'], '23:30:00');
      expect(corpInvoicePayload['end_time'], '23:59:00');
      expect(corpInvoicePayload['subtotal'], 1500000.0);
      expect(corpInvoicePayload['total_amount'], 1500000.0);
      expect(corpInvoicePayload['amount_paid'], 0.0);
      expect(corpInvoicePayload['balance_due'], 1500000.0);
      expect(corpInvoicePayload['payment_responsibility'], 'Corporate');

      final onlineConfPayload = BookingPayloadBuilder.buildConferenceReservationPayload(
        customerId: 31,
        hallId: 2,
        eventName: 'Conference Booking by John',
        eventDate: DateTime(2026, 12, 20),
        startHour: 9,
        startMinute: 0,
        durationHours: 4,
        numParticipants: 25,
        hallStandardPrice: 1200000.0,
        totalAmount: 1200000.0,
        paidOnline: true,
        verifiedOnlineAmount: 1200000.0,
        bookingType: 'Standard',
        paymentResponsibility: 'Individual',
      );

      expect(onlineConfPayload['start_time'], '09:00:00');
      expect(onlineConfPayload['end_time'], '13:00:00');
      expect(onlineConfPayload['amount_paid'], 1200000.0);
      expect(onlineConfPayload['balance_due'], 0.0);

      final confPatch = BookingPayloadBuilder.buildConferencePaymentPatchPayload(
        totalAmount: 1200000.0,
        amountPaid: 1200000.0,
      );
      expect(confPatch['payment_status'], 'Paid');
      expect(confPatch['amount_paid'], 1200000.0);
      expect(confPatch['balance_due'], 0.0);
    });

    test('RoomReservation and ConferenceReservation parse DB payment fields accurately', () {
      final roomRes = RoomReservation.fromJson({
        'reservation_id': 91,
        'customer_id': 22,
        'room_category_id': 4,
        'reservation_code': 'RES-2026-0091',
        'check_in_date': '2026-12-15',
        'check_out_date': '2026-12-17',
        'total_amount': '500000.00',
        'amount_paid': '500000.00',
        'balance_due': '0.00',
        'reservation_status': 'Confirmed',
        'payment_status': 'Paid',
        'created_at': '2026-12-11T10:00:00',
      }, const []);

      expect(roomRes.amountPaid, 500000.0);
      expect(roomRes.balanceDue, 0.0);
      expect(roomRes.paymentStatus, 'Paid');
      expect(roomRes.createdAt?.toUtc(), DateTime.utc(2026, 12, 11, 10, 0, 0));

      final confRes = ConferenceReservation.fromJson({
        'conference_res_id': 12,
        'customer_id': 31,
        'hall_id': 2,
        'reservation_code': 'CON-2026-0012',
        'event_name': 'Board Summit',
        'event_start_date': '2026-12-20',
        'start_time': '09:00:00',
        'end_time': '13:00:00',
        'total_amount': '1200000.00',
        'amount_paid': '0.00',
        'balance_due': '1200000.00',
        'reservation_status': 'Pending',
        'payment_status': 'Pending',
      }, const []);

      expect(confRes.totalPrice, 1200000.0);
      expect(confRes.amountPaid, 0.0);
      expect(confRes.balanceDue, 1200000.0);
      expect(confRes.paymentStatus, 'Pending');
    });
  });

  group('24-hour SavedSession persistence model', () {
    test('retains session for 24 hours and expires afterwards', () {
      final loginTime = DateTime.utc(2026, 12, 11, 10, 0, 0);
      final session = SavedSession.create(
        accessToken: 'jwt-sample-token',
        customerId: 19,
        name: 'Jane Guest',
        email: 'jane@example.com',
        phone: '+256771000111',
        loyaltyPoints: 250,
        customerTier: 'Silver VIP',
        now: loginTime,
      );

      expect(session.expiresAt, DateTime.utc(2026, 12, 12, 10, 0, 0));
      expect(session.isExpired(now: loginTime.add(const Duration(hours: 23, minutes: 59))), isFalse);
      expect(session.isExpired(now: loginTime.add(const Duration(hours: 24))), isTrue);
      expect(
        session.remainingDuration(now: loginTime.add(const Duration(hours: 6))),
        const Duration(hours: 18),
      );
      expect(
        session.remainingDuration(now: loginTime.add(const Duration(hours: 25))),
        Duration.zero,
      );

      final roundTrip = SavedSession.fromJson(session.toJson());
      expect(roundTrip, isNotNull);
      expect(roundTrip!.accessToken, 'jwt-sample-token');
      expect(roundTrip.customerId, 19);
      expect(roundTrip.name, 'Jane Guest');
      expect(roundTrip.email, 'jane@example.com');
      expect(roundTrip.loyaltyPoints, 250);
      expect(roundTrip.expiresAt, session.expiresAt);
    });

    test('rejects invalid or empty token session payloads', () {
      expect(SavedSession.fromJson({'access_token': ''}), isNull);
      expect(
        SavedSession.fromJson({
          'access_token': 'abc',
          'saved_at': 'not-a-date',
          'expires_at': 'not-a-date',
        }),
        isNull,
      );
    });
  });
}
