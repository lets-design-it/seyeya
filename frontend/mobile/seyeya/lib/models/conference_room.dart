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

class ConferenceRoom {
  final String id;
  final String name;
  final String description;
  final int capacity;
  final double hourlyRate;
  final double? halfDayRate;
  final double? fullDayRate;
  final String imageUrl;
  final List<String> amenities;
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
    required this.imageUrl,
    required this.amenities,
    required this.availableLayouts,
    required this.rating,
    required this.sizeSqM,
  });

  factory ConferenceRoom.fromJson(Map<String, dynamic> json) {
    final String idStr = (json['hall_id'] ?? json['id'] ?? '').toString();
    final String nameStr = json['hall_name'] ?? json['name'] ?? 'Executive Conference Hall';
    final int cap = _safeParseInt(json['capacity'], 50);
    final double hrRate = _safeParseDouble(json['hourly_rate'] ?? json['hourlyRate'], 75.0);
    final double? halfRate = json['half_day_rate'] != null ? _safeParseDouble(json['half_day_rate']) : null;
    final double? fullRate = json['full_day_rate'] != null ? _safeParseDouble(json['full_day_rate']) : null;
    final String desc = json['description'] ?? 'State-of-the-art conference space with high-speed Internet and premium AV system.';

    List<String> amList = [];
    if (json['amenities'] != null) {
      if (json['amenities'] is List) {
        amList = (json['amenities'] as List).map((e) => e.toString()).toList();
      } else if (json['amenities'] is String) {
        amList = (json['amenities'] as String).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      }
    }
    if (amList.isEmpty) {
      amList = ["High-Speed Wi-Fi", "HD Laser Projector", "Wireless Mics", "Air Conditioning", "Catering Service"];
    }

    final String photo = (json['image_url'] != null && json['image_url'].toString().isNotEmpty)
        ? json['image_url'].toString()
        : "https://images.unsplash.com/photo-1431540015161-0bf868a2d407?auto=format&fit=crop&w=600&q=80";

    return ConferenceRoom(
      id: idStr,
      name: nameStr,
      description: desc,
      capacity: cap,
      hourlyRate: hrRate,
      halfDayRate: halfRate,
      fullDayRate: fullRate,
      imageUrl: photo,
      amenities: amList,
      availableLayouts: const ["Boardroom", "Theater", "Classroom", "U-Shape", "Banquet"],
      rating: 4.8,
      sizeSqM: cap > 100 ? 300 : (cap > 40 ? 120 : 60),
    );
  }

  static const List<ConferenceRoom> mockConferenceRooms = [
    ConferenceRoom(
      id: "1",
      name: "Royal Opal Grand Ballroom",
      description: "A colossal, majestic hall perfect for keynote conferences, award banquets, and major symposiums.",
      capacity: 350,
      hourlyRate: 250000.0,
      halfDayRate: 900000.0,
      fullDayRate: 1500000.0,
      imageUrl: "https://images.unsplash.com/photo-1511578314322-379afb476865?auto=format&fit=crop&w=600&q=80",
      amenities: ["Concert PA & Sound", "Dual Laser Projectors", "Configurable Stage", "Dimmable LED RGB Lighting", "Dedicated Wi-Fi"],
      availableLayouts: ["Theater", "Banquet", "Classroom"],
      rating: 4.9,
      sizeSqM: 420,
    ),
    ConferenceRoom(
      id: "2",
      name: "The Obsidian Executive Boardroom",
      description: "Designed for high-profile executive decisions. Features ergonomic seating, oak conference table, and 4K display panels.",
      capacity: 20,
      hourlyRate: 75000.0,
      halfDayRate: 250000.0,
      fullDayRate: 450000.0,
      imageUrl: "https://images.unsplash.com/photo-1431540015161-0bf868a2d407?auto=format&fit=crop&w=600&q=80",
      amenities: ["Ultra HD Display", "Video Conferencing System", "Smart Whiteboard", "Privacy Glass", "Catering Service"],
      availableLayouts: ["Boardroom"],
      rating: 4.8,
      sizeSqM: 60,
    ),
    ConferenceRoom(
      id: "3",
      name: "Sapphire Seminar Studio",
      description: "A flexible seminar room ideal for mid-sized interactive workshops, academic training, and collaborative focus groups.",
      capacity: 60,
      hourlyRate: 110000.0,
      halfDayRate: 400000.0,
      fullDayRate: 700000.0,
      imageUrl: "https://images.unsplash.com/photo-1517502884422-41eaaced0168?auto=format&fit=crop&w=600&q=80",
      amenities: ["4K Short-throw Projector", "Wireless Mics", "Moveable Acoustic Dividers", "Self-service Coffee Station"],
      availableLayouts: ["Classroom", "U-Shape", "Theater"],
      rating: 4.7,
      sizeSqM: 110,
    ),
  ];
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
  final String bookingReference;
  final String status;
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
    required this.bookingReference,
    this.status = "RESERVED",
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
          capacity: 50,
          hourlyRate: 100.0,
          halfDayRate: 400.0,
          fullDayRate: 750.0,
          imageUrl: "https://images.unsplash.com/photo-1517245386807-bb43f82c33c4?auto=format&fit=crop&w=800&q=80",
          description: "Conference Hall",
          amenities: const ["Projector", "Wi-Fi"],
          availableLayouts: const ["Boardroom", "Theater"],
          rating: 4.8,
          sizeSqM: 150,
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

    return ConferenceReservation(
      id: (json['conference_res_id'] ?? json['id'] ?? '').toString(),
      conferenceRoom: matchedHall,
      date: eventDate,
      startTime: parsedTime,
      durationHours: duration,
      setupLayout: json['booking_type'] ?? "Boardroom",
      selectedAmenities: const [],
      totalPrice: _safeParseDouble(json['total_amount'], matchedHall.hourlyRate * duration),
      bookingReference: json['reservation_code'] ?? "CONF-RES",
      status: json['reservation_status'] ?? "RESERVED",
      eventName: json['event_name'] ?? "Executive Meeting",
      customerId: json['customer_id'] is int ? json['customer_id'] : int.tryParse(json['customer_id']?.toString() ?? ''),
    );
  }
}
