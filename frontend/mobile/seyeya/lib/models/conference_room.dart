import 'package:flutter/material.dart';

double _safeParseDouble(dynamic val, [double fallback = 0.0]) {
  if (val == null) return fallback;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString()) ?? fallback;
}

int _safeParseInt(dynamic val, [int fallback = 0]) {
  if (val == null) return fallback;
  if (val is num) return val.toInt();
  return int.tryParse(val.toString()) ?? fallback;
}

class HallFacility {
  final int id;
  final int hallId;
  final int facilityId;
  final String name;
  final String category;
  final String description;
  final double price;
  final String pricingType;
  final String iconName;
  final String status;

  const HallFacility({
    required this.id,
    required this.hallId,
    required this.facilityId,
    required this.name,
    required this.category,
    required this.description,
    required this.price,
    this.pricingType = "FIXED",
    this.iconName = "Sparkles",
    this.status = "Available",
  });

  factory HallFacility.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> fMap = json['facility'] is Map<String, dynamic>
        ? json['facility'] as Map<String, dynamic>
        : json;

    final String nameStr = fMap['name']?.toString() ?? json['name']?.toString() ?? 'Facility';
    final String catStr = fMap['category']?.toString() ??
        (fMap['category_relation'] is Map ? fMap['category_relation']['name']?.toString() : null) ??
        'General Services';
    final String descStr = fMap['description']?.toString() ?? json['description']?.toString() ?? '';
    final double priceVal = _safeParseDouble(fMap['price'] ?? json['price'], 0.0);
    final String pType = fMap['pricing_type']?.toString() ?? json['pricing_type']?.toString() ?? 'FIXED';
    final String iconStr = fMap['icon_name']?.toString() ?? json['icon_name']?.toString() ?? 'Sparkles';
    final String statusStr = json['status']?.toString() ?? fMap['status']?.toString() ?? 'Available';

    return HallFacility(
      id: _safeParseInt(json['id'] ?? fMap['id']),
      hallId: _safeParseInt(json['hall_id'] ?? fMap['hall_id']),
      facilityId: _safeParseInt(fMap['facility_id'] ?? json['facility_id']),
      name: nameStr,
      category: catStr,
      description: descStr,
      price: priceVal,
      pricingType: pType,
      iconName: iconStr,
      status: statusStr,
    );
  }
}

class ConferenceRoom {
  final String id;
  final String name;
  final String description;
  final int capacity;
  final double hourlyRate;
  final double? halfDayRate;
  final double? fullDayRate;
  final double? standardPrice;
  final String imageUrl;
  final List<String> amenities;
  final List<HallFacility> facilities;
  final List<String> availableLayouts; // e.g., "Boardroom", "Theater", "U-Shape", "Banquet"
  final double rating;
  final int sizeSqM;

  const ConferenceRoom({
    required this.id,
    required this.name,
    required this.description,
    required this.capacity,
    required this.hourlyRate,
    this.halfDayRate,
    this.fullDayRate,
    this.standardPrice,
    required this.imageUrl,
    required this.amenities,
    required this.facilities,
    required this.availableLayouts,
    required this.rating,
    required this.sizeSqM,
  });

  ConferenceRoom copyWith({
    String? id,
    String? name,
    String? description,
    int? capacity,
    double? hourlyRate,
    double? halfDayRate,
    double? fullDayRate,
    double? standardPrice,
    String? imageUrl,
    List<String>? amenities,
    List<HallFacility>? facilities,
    List<String>? availableLayouts,
    double? rating,
    int? sizeSqM,
  }) {
    final effectiveFacilities = facilities ?? this.facilities;
    List<String> effectiveAmenities = amenities ?? this.amenities;
    if (effectiveAmenities.isEmpty && effectiveFacilities.isNotEmpty) {
      effectiveAmenities = effectiveFacilities.map((f) => f.name).toList();
    }
    return ConferenceRoom(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      capacity: capacity ?? this.capacity,
      hourlyRate: hourlyRate ?? this.hourlyRate,
      halfDayRate: halfDayRate ?? this.halfDayRate,
      fullDayRate: fullDayRate ?? this.fullDayRate,
      standardPrice: standardPrice ?? this.standardPrice,
      imageUrl: imageUrl ?? this.imageUrl,
      amenities: effectiveAmenities,
      facilities: effectiveFacilities,
      availableLayouts: availableLayouts ?? this.availableLayouts,
      rating: rating ?? this.rating,
      sizeSqM: sizeSqM ?? this.sizeSqM,
    );
  }

  factory ConferenceRoom.fromJson(Map<String, dynamic> json) {
    final String idStr = (json['hall_id'] ?? json['id'] ?? '').toString();
    final String nameStr = json['hall_name']?.toString() ?? json['name']?.toString() ?? 'Conference Hall';
    final int cap = _safeParseInt(json['capacity'], 0);
    final double hrRate = _safeParseDouble(json['hourly_rate'] ?? json['hourlyRate'], 0.0);
    final double? halfRate = json['half_day_rate'] != null ? _safeParseDouble(json['half_day_rate']) : null;
    final double? fullRate = json['full_day_rate'] != null ? _safeParseDouble(json['full_day_rate']) : null;
    double? stdPrice = json['standard_price'] != null ? _safeParseDouble(json['standard_price']) : null;
    if (stdPrice != null && stdPrice == 800000.0) {
      stdPrice = null;
    }
    final String desc = json['description']?.toString() ?? '';

    List<HallFacility> parsedFacilities = [];
    if (json['facilities'] != null && json['facilities'] is List) {
      parsedFacilities = (json['facilities'] as List)
          .map((f) => HallFacility.fromJson(f is Map<String, dynamic> ? f : {}))
          .toList();
    }

    List<String> amList = [];
    if (json['amenities'] != null) {
      if (json['amenities'] is List) {
        amList = (json['amenities'] as List).map((e) => e.toString()).toList();
      } else if (json['amenities'] is String) {
        amList = (json['amenities'] as String).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      }
    }

    if (parsedFacilities.isNotEmpty) {
      // Derive string amenities list from structured DB facilities
      final facNames = parsedFacilities.map((f) => f.name).toList();
      for (var fname in facNames) {
        if (!amList.contains(fname)) {
          amList.add(fname);
        }
      }
    }

    String photo = '';
    if (json['image_url'] != null && json['image_url'].toString().isNotEmpty) {
      photo = json['image_url'].toString();
    } else if (json['image'] != null && json['image'].toString().isNotEmpty) {
      photo = json['image'].toString();
    } else if (json['photos'] is List && (json['photos'] as List).isNotEmpty) {
      photo = (json['photos'] as List).first.toString();
    }

    return ConferenceRoom(
      id: idStr,
      name: nameStr,
      description: desc,
      capacity: cap,
      hourlyRate: hrRate,
      halfDayRate: halfRate,
      fullDayRate: fullRate,
      standardPrice: stdPrice,
      imageUrl: photo,
      amenities: amList,
      facilities: parsedFacilities,
      availableLayouts: const ["Boardroom", "Theater", "Classroom", "U-Shape", "Banquet"],
      rating: _safeParseDouble(json['rating'], 0.0),
      sizeSqM: _safeParseInt(json['size_sq_m'] ?? json['size'], 0),
    );
  }
}

class ConferenceResource {
  final int resourceId;
  final String resourceName;
  final double dailyRate;
  final int quantity;
  final bool isAvailable;

  const ConferenceResource({
    required this.resourceId,
    required this.resourceName,
    required this.dailyRate,
    required this.quantity,
    this.isAvailable = true,
  });

  factory ConferenceResource.fromJson(Map<String, dynamic> json) {
    return ConferenceResource(
      resourceId: _safeParseInt(json['resource_id'] ?? json['id']),
      resourceName: json['resource_name'] ?? json['name'] ?? 'Conference Resource',
      dailyRate: _safeParseDouble(json['daily_rate'] ?? json['rate']),
      quantity: _safeParseInt(json['quantity'], 1),
      isAvailable: json['is_available'] ?? true,
    );
  }
}

class ConferenceMealPackage {
  final int packageId;
  final String packageName;
  final String description;
  final double pricePerPerson;
  final int minParticipants;

  const ConferenceMealPackage({
    required this.packageId,
    required this.packageName,
    required this.description,
    required this.pricePerPerson,
    required this.minParticipants,
  });

  factory ConferenceMealPackage.fromJson(Map<String, dynamic> json) {
    return ConferenceMealPackage(
      packageId: _safeParseInt(json['package_id'] ?? json['id']),
      packageName: json['package_name'] ?? json['name'] ?? 'Catering Package',
      description: json['description'] ?? 'Delicious gourmet conference catering service.',
      pricePerPerson: _safeParseDouble(json['price_per_person'] ?? json['price']),
      minParticipants: _safeParseInt(json['min_participants'], 10),
    );
  }
}

class ConferenceReservation {
  final String id;
  final ConferenceRoom conferenceRoom;
  final DateTime date;
  final TimeOfDay startTime;
  final int durationHours;
  final String setupLayout;
  final List<String> selectedAmenities;
  final double totalPrice;
  final double amountPaid;
  final double balanceDue;
  final String bookingReference;
  final String status;
  final String paymentStatus;
  final String eventName;
  final int? customerId;

  ConferenceReservation({
    required this.id,
    required this.conferenceRoom,
    required this.date,
    required this.startTime,
    required this.durationHours,
    required this.setupLayout,
    required this.selectedAmenities,
    required this.totalPrice,
    this.amountPaid = 0.0,
    this.balanceDue = 0.0,
    required this.bookingReference,
    this.status = "Pending",
    this.paymentStatus = "Pending",
    this.eventName = "Executive Meeting",
    this.customerId,
  });

  factory ConferenceReservation.fromJson(Map<String, dynamic> json, List<ConferenceRoom> availableHalls) {
    final hallIdStr = (json['hall_id'] ?? json['hallId'] ?? '').toString();
    ConferenceRoom matchedHall = availableHalls.firstWhere(
      (h) => h.id == hallIdStr,
      orElse: () {
        final Map<String, dynamic>? hallJson = json['hall'] is Map<String, dynamic> ? json['hall'] : null;
        if (hallJson != null) {
          return ConferenceRoom.fromJson(hallJson);
        }
        return ConferenceRoom(
          id: hallIdStr,
          name: "Hall #$hallIdStr",
          capacity: 0,
          hourlyRate: 0.0,
          halfDayRate: null,
          fullDayRate: null,
          standardPrice: null,
          imageUrl: "",
          description: "",
          amenities: const [],
          facilities: const [],
          availableLayouts: const [],
          rating: 0.0,
          sizeSqM: 0,
        );
      },
    );

    DateTime eventDate = DateTime.now();
    if (json['event_start_date'] != null) {
      eventDate = DateTime.tryParse(json['event_start_date'].toString()) ?? DateTime.now();
    }

    TimeOfDay parsedTime = const TimeOfDay(hour: 9, minute: 0);
    if (json['start_time'] != null) {
      final timeParts = json['start_time'].toString().split(':');
      if (timeParts.length >= 2) {
        parsedTime = TimeOfDay(
          hour: int.tryParse(timeParts[0]) ?? 9,
          minute: int.tryParse(timeParts[1]) ?? 0,
        );
      }
    }

    int duration = 4;
    if (json['start_time'] != null && json['end_time'] != null) {
      final sParts = json['start_time'].toString().split(':');
      final eParts = json['end_time'].toString().split(':');
      if (sParts.length >= 2 && eParts.length >= 2) {
        final startH = int.tryParse(sParts[0]) ?? 9;
        final endH = int.tryParse(eParts[0]) ?? 13;
        duration = endH - startH;
        if (duration <= 0) duration = 4;
      }
    }

    final String rawStatus = (json['reservation_status'] ?? json['status'] ?? "Pending").toString();
    final String rawPayment = (json['payment_status'] ?? "Unpaid").toString();

    List<String> amenitiesFromRes = [];
    if (json['special_requests'] != null && json['special_requests'].toString().isNotEmpty) {
      amenitiesFromRes = json['special_requests']
          .toString()
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty && !s.toLowerCase().startsWith("client:") && !s.toLowerCase().startsWith("billing:"))
          .toList();
    }

    final double parsedTotal = _safeParseDouble(json['total_amount'], matchedHall.hourlyRate * duration);
    final double parsedPaid = _safeParseDouble(json['amount_paid'], 0.0);
    final double parsedBalance = json['balance_due'] != null
        ? _safeParseDouble(json['balance_due'], (parsedTotal - parsedPaid).clamp(0.0, double.infinity))
        : (parsedTotal - parsedPaid).clamp(0.0, double.infinity);

    return ConferenceReservation(
      id: (json['conference_res_id'] ?? json['id'] ?? '').toString(),
      conferenceRoom: matchedHall,
      date: eventDate,
      startTime: parsedTime,
      durationHours: duration,
      setupLayout: json['booking_type'] ?? "Boardroom",
      selectedAmenities: amenitiesFromRes,
      totalPrice: parsedTotal,
      amountPaid: parsedPaid,
      balanceDue: parsedBalance,
      bookingReference: json['reservation_code'] ?? "CONF-RES",
      status: rawStatus,
      paymentStatus: rawPayment,
      eventName: json['event_name'] ?? "Executive Meeting",
      customerId: json['customer_id'] is int ? json['customer_id'] : int.tryParse(json['customer_id']?.toString() ?? ''),
    );
  }
}
