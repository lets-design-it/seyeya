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

class LodgeEvent {
  final int eventId;
  final String eventName;
  final String description;
  final String photoUrl;
  final double price;
  final double discount;
  final DateTime? eventDate;
  final String location;
  final int capacity;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const LodgeEvent({
    required this.eventId,
    required this.eventName,
    required this.description,
    required this.photoUrl,
    required this.price,
    this.discount = 0.0,
    this.eventDate,
    this.location = "Seyeya Resort Grounds",
    this.capacity = 100,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  double get effectivePrice => (price - discount) > 0 ? (price - discount) : price;

  factory LodgeEvent.fromJson(Map<String, dynamic> json) {
    DateTime? dateVal;
    if (json['event_date'] != null) {
      dateVal = DateTime.tryParse(json['event_date'].toString());
    }

    DateTime? createdVal;
    if (json['created_at'] != null) {
      createdVal = DateTime.tryParse(json['created_at'].toString());
    }

    DateTime? updatedVal;
    if (json['updated_at'] != null) {
      updatedVal = DateTime.tryParse(json['updated_at'].toString());
    }

    final String photo = (json['photo_url'] != null && json['photo_url'].toString().isNotEmpty)
        ? json['photo_url'].toString()
        : "https://images.unsplash.com/photo-1492684223066-81342ee5ff30?auto=format&fit=crop&w=800&q=80";

    return LodgeEvent(
      eventId: _safeParseInt(json['event_id'] ?? json['id']),
      eventName: json['event_name']?.toString() ?? 'Lodge Special Event',
      description: json['description']?.toString() ?? 'Experience world-class resort events and entertainment at Seyeya.',
      photoUrl: photo,
      price: _safeParseDouble(json['price']),
      discount: _safeParseDouble(json['discount']),
      eventDate: dateVal,
      location: json['location']?.toString() ?? 'Seyeya Resort Grounds',
      capacity: _safeParseInt(json['capacity'], 100),
      isActive: json['is_active'] ?? true,
      createdAt: createdVal,
      updatedAt: updatedVal,
    );
  }
}
