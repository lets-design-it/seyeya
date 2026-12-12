import 'dart:math';

double _safeParseDouble(dynamic val, [double fallback = 250000.0]) {
  if (val == null) return fallback;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString()) ?? fallback;
}

int _safeParseInt(dynamic val, [int fallback = 0]) {
  if (val == null) return fallback;
  if (val is num) return val.toInt();
  return int.tryParse(val.toString()) ?? fallback;
}

String cleanDescription(String? raw) {
  if (raw == null || raw.trim().isEmpty) return "";
  String text = raw.trim();

  // 1. Check if description has pipe-separated sections ('|') from CRM/Admin export
  if (text.contains('|')) {
    final parts = text.split('|');
    if (parts.isNotEmpty && parts[0].trim().isNotEmpty) {
      text = parts[0].trim();
    }
  }

  // 2. Remove URLs (http://... or https://... or /uploads/...)
  text = text.replaceAll(RegExp(r'https?://[^\s,]+', caseSensitive: false), '');
  text = text.replaceAll(RegExp(r'/uploads/[^\s,]+', caseSensitive: false), '');

  // 3. Remove multiline/appended sections starting with Amenities, Features, Facilities, Image, Photo, Specs, etc.
  text = text.replaceAll(RegExp(r'(Amenities|Features|Facilities|Images?|Photos?|Image\s*URL|Photo\s*URL|Specs|Specifications|Capacity|Bedding|View|Size|Rates|Policies)\s*:[\s\S]*$', caseSensitive: false), '');

  // 4. Remove inline key-values like "Amenities: ..."
  text = text.replaceAll(RegExp(r'(Amenities|Features|Facilities|Images?|Photos?|Image\s*URL|Photo\s*URL)\s*:[^,.]*', caseSensitive: false), '');

  // 5. Clean up any trailing punctuation/dashes/colons/commas/spaces
  text = text.replaceAll(RegExp(r'[\s,:\-–]+$'), '').trim();

  return text;
}

class RoomCategoryModel {
  final int id;
  final String name;
  final String description;
  final double baseRate;
  final bool isActive;
  final int availableCount;
  final String imageUrl;
  final int maxOccupancy;
  final String roomSize;
  final List<String> amenities;
  final List<Map<String, dynamic>> availableRates;
  final List<Map<String, dynamic>> policies;
  final List<Map<String, dynamic>> rawAmenitiesGrouped;
  final String bedType;
  final List<String> galleryImages;

  RoomCategoryModel({
    required this.id,
    required this.name,
    required this.description,
    required this.baseRate,
    this.isActive = true,
    this.availableCount = 0,
    required this.imageUrl,
    this.maxOccupancy = 2,
    this.roomSize = "",
    this.amenities = const [],
    this.availableRates = const [],
    this.policies = const [],
    this.rawAmenitiesGrouped = const [],
    this.bedType = "",
    this.galleryImages = const [],
  });

  factory RoomCategoryModel.fromJson(Map<String, dynamic> json) {
    List<String> amList = [];
    List<Map<String, dynamic>> groupedAms = [];
    if (json['amenities'] != null && json['amenities'] is List) {
      for (var item in json['amenities']) {
        if (item is String) {
          amList.add(item);
        } else if (item is Map && item['category_name'] != null) {
          groupedAms.add(Map<String, dynamic>.from(item));
          final catName = item['category_name'].toString();
          if (item['amenities'] != null && item['amenities'] is List) {
            for (var sub in item['amenities']) {
              if (sub is Map && sub['name'] != null) {
                amList.add(sub['name'].toString());
              }
            }
          }
        }
      }
    }
    if (amList.isEmpty) {
      amList = ["Free Wi-Fi", "Air Conditioning", "Private Bathroom", "Smart TV"];
    }

    final String photo = (json['image_url'] != null && json['image_url'].toString().isNotEmpty)
        ? json['image_url'].toString()
        : "https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=600&q=80";

    List<Map<String, dynamic>> rates = [];
    if (json['available_rates'] != null && json['available_rates'] is List) {
      final seenNames = <String>{};
      for (var r in json['available_rates']) {
        if (r is Map) {
          final m = Map<String, dynamic>.from(r);
          final name = (m['rate_name'] ?? m['name'] ?? m['rate_id'] ?? '').toString().trim().toLowerCase();
          if (name.isNotEmpty) {
            if (!seenNames.contains(name)) {
              seenNames.add(name);
              rates.add(m);
            }
          } else {
            rates.add(m);
          }
        }
      }
    }

    List<Map<String, dynamic>> pols = [];
    if (json['policies'] != null && json['policies'] is List) {
      final seenPolicies = <String>{};
      for (var p in json['policies']) {
        if (p is Map) {
          final m = Map<String, dynamic>.from(p);
          final polObj = m['policy'];
          final key = (polObj is Map ? polObj['title'] : m['title'] ?? m['value'] ?? m['id'] ?? '').toString().trim().toLowerCase();
          if (key.isNotEmpty) {
            if (!seenPolicies.contains(key)) {
              seenPolicies.add(key);
              pols.add(m);
            }
          } else {
            pols.add(m);
          }
        }
      }
    }

    String bedConfig = "";
    if (json['beds'] != null && json['beds'] is List && (json['beds'] as List).isNotEmpty) {
      final bedList = json['beds'] as List;
      final bedStrings = bedList.map((b) {
        if (b is Map) {
          final count = b['quantity'] ?? 1;
          final type = b['bed_type'] ?? b['type'] ?? 'Bed';
          return "$count $type";
        }
        return b.toString();
      }).toList();
      bedConfig = bedStrings.join(" + ");
    }

    List<String> imageList = [];
    if (json['images'] != null && json['images'] is List) {
      for (var img in json['images']) {
        if (img is Map && img['photo_url'] != null) {
          imageList.add(img['photo_url'].toString());
        } else if (img is Map && img['image_url'] != null) {
          imageList.add(img['image_url'].toString());
        } else if (img is String && img.isNotEmpty) {
          imageList.add(img);
        }
      }
    }
    if (json['photos'] != null && json['photos'] is List) {
      for (var img in json['photos']) {
        if (img is Map && img['photo_url'] != null) {
          imageList.add(img['photo_url'].toString());
        } else if (img is Map && img['image_url'] != null) {
          imageList.add(img['image_url'].toString());
        } else if (img is String && img.isNotEmpty) {
          imageList.add(img);
        }
      }
    }

    final roomSizeStr = json['room_size'] != null ? "${json['room_size']} ${json['room_size_unit'] ?? 'm²'}" : "";

    return RoomCategoryModel(
      id: _safeParseInt(json['room_category_id']),
      name: json['category_name']?.toString() ?? 'Deluxe Room',
      description: cleanDescription(json['description']?.toString()),
      baseRate: _safeParseDouble(json['base_rate_usd'] ?? json['base_rate'], 0.0),
      isActive: json['is_active'] ?? true,
      availableCount: _safeParseInt(json['available_count'], 0),
      imageUrl: photo,
      maxOccupancy: _safeParseInt(json['max_occupancy'], 2),
      roomSize: roomSizeStr,
      amenities: amList,
      availableRates: rates,
      policies: pols,
      rawAmenitiesGrouped: groupedAms,
      bedType: bedConfig,
      galleryImages: imageList,
    );
  }
}

class Room {
  final String id;
  final String name;
  final String description;
  final double rating;
  final int reviewsCount;
  final double pricePerNight;
  final String imageUrl;
  final List<String> amenities;
  final int capacity;
  final String size;
  final String bedType;
  final bool isAvailable;
  final int? categoryId;
  final String categoryName;

  String get cleanDescriptionText => cleanDescription(description);

  String get safeCategoryName {
    try {
      final dynamic val = categoryName;
      if (val != null && val.toString().isNotEmpty) {
        return val.toString();
      }
    } catch (_) {}
    return "Deluxe";
  }

  final List<String> galleryImages;
  final List<Map<String, dynamic>> availableRates;
  final List<Map<String, dynamic>> policies;
  final List<Map<String, dynamic>> rawAmenitiesGrouped;

  const Room({
    required this.id,
    required this.name,
    required this.description,
    required this.rating,
    required this.reviewsCount,
    required this.pricePerNight,
    required this.imageUrl,
    this.galleryImages = const [],
    required this.amenities,
    required this.capacity,
    required this.size,
    required this.bedType,
    this.isAvailable = true,
    this.categoryId,
    this.categoryName = "Deluxe",
    this.availableRates = const [],
    this.policies = const [],
    this.rawAmenitiesGrouped = const [],
  });

  factory Room.fromJson(Map<String, dynamic> json) {
    int? catId;
    String catName = "Deluxe";
    if (json['category'] != null && json['category'] is Map) {
      catId = _safeParseInt(json['category']['room_category_id']);
      if (json['category']['category_name'] != null) {
        catName = json['category']['category_name'].toString();
      }
    } else if (json['category_name'] != null) {
      catName = json['category_name'].toString();
    }
    if (json['room_category_id'] != null) {
      catId = _safeParseInt(json['room_category_id']);
    }
    double price = 250000.0;
    if (json['category'] != null && json['category']['base_rate_usd'] != null) {
      price = _safeParseDouble(json['category']['base_rate_usd'], 250000.0);
    } else if (json['price_per_night'] != null) {
      price = _safeParseDouble(json['price_per_night'], 250000.0);
    } else if (json['base_rate_usd'] != null) {
      price = _safeParseDouble(json['base_rate_usd'], 250000.0);
    } else if (json['base_rate'] != null) {
      price = _safeParseDouble(json['base_rate'], 250000.0);
    }

    List<String> imageList = [];
    if (json['images'] != null && json['images'] is List) {
      for (var img in json['images']) {
        if (img is Map && img['photo_url'] != null) {
          imageList.add(img['photo_url'].toString());
        } else if (img is Map && img['image_url'] != null) {
          imageList.add(img['image_url'].toString());
        } else if (img is String && img.isNotEmpty) {
          imageList.add(img);
        }
      }
    }
    if (json['photos'] != null && json['photos'] is List) {
      for (var img in json['photos']) {
        if (img is Map && img['photo_url'] != null) {
          imageList.add(img['photo_url'].toString());
        } else if (img is Map && img['image_url'] != null) {
          imageList.add(img['image_url'].toString());
        } else if (img is String && img.isNotEmpty) {
          imageList.add(img);
        }
      }
    }

    String mainImage = imageList.isNotEmpty
        ? imageList.first
        : "https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=600&q=80";

    List<String> roomAmenities = [];
    List<Map<String, dynamic>> groupedAms = [];
    if (json['amenities'] != null && json['amenities'] is String) {
      roomAmenities = (json['amenities'] as String)
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } else if (json['amenities'] != null && json['amenities'] is List) {
      for (var item in json['amenities']) {
        if (item is String) {
          roomAmenities.add(item);
        } else if (item is Map && item['category_name'] != null && item['amenities'] is List) {
          groupedAms.add(Map<String, dynamic>.from(item));
          for (var sub in item['amenities']) {
            if (sub is Map && sub['name'] != null) {
              roomAmenities.add(sub['name'].toString());
            }
          }
        }
      }
    }
    if (json['views'] != null && json['views'] is List) {
      roomAmenities.addAll((json['views'] as List).map((e) => e.toString()));
    }
    if (json['bathroom_features'] != null && json['bathroom_features'] is List) {
      roomAmenities.addAll((json['bathroom_features'] as List).map((e) => e.toString()));
    }
    if (json['room_facilities'] != null && json['room_facilities'] is List) {
      roomAmenities.addAll((json['room_facilities'] as List).map((e) => e.toString()));
    }

    if (roomAmenities.isEmpty) {
      roomAmenities = ["Free Wi-Fi", "Air Conditioning", "Private Bathroom", "Smart TV", "Room Service"];
    } else {
      roomAmenities = roomAmenities.toSet().toList();
    }

    String bedConfig = "1 King Bed";
    if (json['beds'] != null && json['beds'] is List && (json['beds'] as List).isNotEmpty) {
      final bedList = json['beds'] as List;
      final bedStrings = bedList.map((b) {
        if (b is Map) {
          final count = b['quantity'] ?? 1;
          final type = b['bed_type'] ?? 'Bed';
          return "$count $type";
        }
        return b.toString();
      }).toList();
      bedConfig = bedStrings.join(" + ");
    }

    List<Map<String, dynamic>> rates = [];
    if (json['available_rates'] != null && json['available_rates'] is List) {
      final seenNames = <String>{};
      for (var r in json['available_rates']) {
        if (r is Map) {
          final m = Map<String, dynamic>.from(r);
          final name = (m['rate_name'] ?? m['name'] ?? m['rate_id'] ?? '').toString().trim().toLowerCase();
          if (name.isNotEmpty) {
            if (!seenNames.contains(name)) {
              seenNames.add(name);
              rates.add(m);
            }
          } else {
            rates.add(m);
          }
        }
      }
    }

    List<Map<String, dynamic>> pols = [];
    if (json['policies'] != null && json['policies'] is List) {
      final seenPolicies = <String>{};
      for (var p in json['policies']) {
        if (p is Map) {
          final m = Map<String, dynamic>.from(p);
          final polObj = m['policy'];
          final key = (polObj is Map ? polObj['title'] : m['title'] ?? m['value'] ?? m['id'] ?? '').toString().trim().toLowerCase();
          if (key.isNotEmpty) {
            if (!seenPolicies.contains(key)) {
              seenPolicies.add(key);
              pols.add(m);
            }
          } else {
            pols.add(m);
          }
        }
      }
    }

    final roomId = (json['id'] ?? json['room_id'] ?? json['room_category_id'] ?? 0).toString();
    final roomName = (json['category_name'] != null && (json['category_name'] as String).isNotEmpty)
        ? json['category_name']
        : (json['category'] != null && json['category']['category_name'] != null)
            ? json['category']['category_name']
            : (json['room_name'] != null && (json['room_name'] as String).isNotEmpty)
                ? json['room_name']
                : "Suite";

    final roomSize = json['room_size'] != null
        ? "${json['room_size']} ${json['room_size_unit'] ?? 'm²'}"
        : "";

    return Room(
      id: roomId,
      name: roomName,
      description: cleanDescription(json['description']?.toString()),
      rating: _safeParseDouble(json['rating'] ?? json['average_rating'], 0.0),
      reviewsCount: _safeParseInt(json['reviews_count'], 0),
      pricePerNight: price,
      imageUrl: mainImage,
      galleryImages: imageList.isNotEmpty ? imageList : (mainImage.isNotEmpty ? [mainImage] : []),
      amenities: roomAmenities,
      rawAmenitiesGrouped: groupedAms,
      capacity: (json['max_occupancy'] as num?)?.toInt() ?? 2,
      size: roomSize,
      bedType: bedConfig,
      isAvailable: json['room_status'] == 'Available' || (json['available_count'] != null && (json['available_count'] as num) > 0),
      categoryId: catId,
      categoryName: catName,
      availableRates: rates,
      policies: pols,
    );
  }

  static const List<Room> mockRooms = [
    Room(
      id: "1",
      categoryId: 1,
      name: "Deluxe King Room",
      categoryName: "Deluxe Room",
      description: "Indulge in absolute comfort featuring a spacious king-size bed, private marble bathroom, a smart entertainment center, and floor-to-ceiling windows offering scenic city views.",
      rating: 4.8,
      reviewsCount: 124,
      pricePerNight: 250000.0,
      imageUrl: "https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=600&q=80",
      amenities: ["Free Wi-Fi", "Mini Bar", "Smart TV", "Coffee Maker", "AC", "24/7 Room Service"],
      capacity: 2,
      size: "45 m²",
      bedType: "1 King Bed",
    ),
    Room(
      id: "2",
      categoryId: 2,
      name: "Executive Twin Room",
      categoryName: "Executive Suite",
      description: "Experience premium luxury. This state-of-the-art suite features a separate living area, workspace, high-end espresso machine, premium rain shower, and a private balcony overlooking the coast.",
      rating: 4.9,
      reviewsCount: 86,
      pricePerNight: 370000.0,
      imageUrl: "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=600&q=80",
      amenities: ["Nile View", "Private Balcony", "Living Area", "Espresso Machine", "Bath Tub", "Lounge Access"],
      capacity: 3,
      size: "82 m²",
      bedType: "1 Super King Bed + 1 Sofa Bed",
    ),
    Room(
      id: "3",
      categoryId: 3,
      name: "Seyeya Royal Honeymoon Suite",
      categoryName: "Presidential Suite",
      description: "The peak of luxury hospitality. Spanning across a private high floor, this suite offers 360 panoramic views, a private jacuzzi, full butler service, private dining salon, and elite styling throughout.",
      rating: 5.0,
      reviewsCount: 42,
      pricePerNight: 550000.0,
      imageUrl: "https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?auto=format&fit=crop&w=600&q=80",
      amenities: ["Butler Service", "Private Jacuzzi", "Helipad Access", "Dining Salon", "Premium Bar", "Airport Transfer"],
      capacity: 5,
      size: "210 m²",
      bedType: "2 Grand Master Beds",
    ),
  ];
}

class RoomReservation {
  final String id;
  final Room room;
  final DateTime checkIn;
  final DateTime checkOut;
  final int guests;
  final double totalPrice;
  final double amountPaid;
  final double balanceDue;
  final String bookingReference;
  final String status;
  final String paymentStatus;
  final DateTime? createdAt;
  final List<Map<String, dynamic>> guestDetails;
  final int? customerId;
  final String? guestEmail;

  RoomReservation({
    required this.id,
    required this.room,
    required this.checkIn,
    required this.checkOut,
    required this.guests,
    required this.totalPrice,
    this.amountPaid = 0.0,
    this.balanceDue = 0.0,
    required this.bookingReference,
    this.status = "Pending",
    this.paymentStatus = "Pending",
    this.createdAt,
    this.guestDetails = const [],
    this.customerId,
    this.guestEmail,
  });

  factory RoomReservation.fromJson(
    Map<String, dynamic> json, 
    List<Room> availableRooms, {
    Room? fallbackRoom,
  }) {
    final Map<String, dynamic>? roomJson = json['room'] is Map<String, dynamic> ? json['room'] : null;
    final Map<String, dynamic>? catJson = roomJson != null && roomJson['category'] is Map<String, dynamic> ? roomJson['category'] : null;

    final int? resCatId = json['room_category_id'] != null 
        ? _safeParseInt(json['room_category_id']) 
        : (catJson != null && catJson['room_category_id'] != null 
            ? _safeParseInt(catJson['room_category_id']) 
            : (roomJson != null && roomJson['room_category_id'] != null 
                ? _safeParseInt(roomJson['room_category_id']) 
                : null));

    final String? rawCatName = catJson?['category_name']?.toString() ?? json['category_name']?.toString();
    final String catName = rawCatName ?? fallbackRoom?.categoryName ?? fallbackRoom?.name ?? "Deluxe Suite";
    final String roomNum = roomJson?['room_number']?.toString() ?? "";
    final String roomIdStr = (json['room_id'] ?? json['roomId'] ?? 0).toString();

    Room matchedRoom = availableRooms.firstWhere(
      (r) => (resCatId != null && r.categoryId == resCatId) || 
             (resCatId != null && r.id == resCatId.toString()) ||
             (rawCatName != null && r.name.toLowerCase() == rawCatName.toLowerCase()) ||
             (rawCatName != null && r.categoryName.toLowerCase() == rawCatName.toLowerCase()) ||
             (roomIdStr != "0" && r.id == roomIdStr),
      orElse: () {
        if (fallbackRoom != null) {
          return fallbackRoom;
        }

        final String imgUrl = catJson?['image_url']?.toString() ?? "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=600&q=80";
        final String displayName = catName.isNotEmpty ? catName : (roomNum.isNotEmpty ? "Room $roomNum" : "Deluxe Suite");

        return Room(
          id: roomIdStr,
          name: displayName,
          categoryName: catName,
          description: catJson?['description']?.toString() ?? "Luxury hotel room suite",
          pricePerNight: _safeParseDouble(json['total_amount'], _safeParseDouble(catJson?['base_rate_usd'], 250.0)),
          imageUrl: imgUrl.isNotEmpty ? imgUrl : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=600&q=80",
          rating: 4.8,
          reviewsCount: 12,
          capacity: _safeParseInt(json['num_adults'], 2),
          size: "45 m²",
          bedType: "King Bed",
          amenities: const ["Free Wi-Fi", "Air Conditioning", "Ocean View"],
        );
      },
    );

    DateTime? createdTime;
    if (json['created_at'] != null) {
      final rawCreated = json['created_at'].toString().trim();
      if (rawCreated.isNotEmpty) {
        final hasTz = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(rawCreated);
        final parsed = DateTime.tryParse(hasTz ? rawCreated : '${rawCreated}Z');
        createdTime = parsed?.toLocal();
      }
    }

    final List<Map<String, dynamic>> parsedGuestDetails = [];
    if (json['guest_details'] != null && json['guest_details'] is List) {
      for (var g in json['guest_details']) {
        if (g is Map) {
          parsedGuestDetails.add(Map<String, dynamic>.from(g));
        }
      }
    }

    final int numAdults = _safeParseInt(json['num_adults'], 1);
    final int numChildren = _safeParseInt(json['num_children'], 0);
    final int sumGuests = numAdults + numChildren;
    final int totalGuestCount = sumGuests > parsedGuestDetails.length ? sumGuests : parsedGuestDetails.length;

    final int? resCustId = json['customer_id'] is int 
        ? json['customer_id'] as int 
        : int.tryParse(json['customer_id']?.toString() ?? '');
    final String? resGuestEmail = json['guest_email']?.toString();

    final double parsedTotal = _safeParseDouble(json['total_amount'], matchedRoom.pricePerNight);
    final double parsedPaid = _safeParseDouble(json['amount_paid'], 0.0);
    final double parsedBalance = json['balance_due'] != null
        ? _safeParseDouble(json['balance_due'], (parsedTotal - parsedPaid).clamp(0.0, double.infinity))
        : (parsedTotal - parsedPaid).clamp(0.0, double.infinity);

    return RoomReservation(
      id: (json['reservation_id'] ?? json['id'] ?? '').toString(),
      room: matchedRoom,
      checkIn: json['check_in_date'] != null ? DateTime.parse(json['check_in_date'].toString()) : DateTime.now(),
      checkOut: json['check_out_date'] != null ? DateTime.parse(json['check_out_date'].toString()) : DateTime.now().add(const Duration(days: 1)),
      guests: totalGuestCount > 0 ? totalGuestCount : 1,
      totalPrice: parsedTotal,
      amountPaid: parsedPaid,
      balanceDue: parsedBalance,
      bookingReference: json['reservation_code'] ?? json['bookingReference'] ?? "ROOM-RES",
      status: json['reservation_status'] ?? json['status'] ?? "Pending",
      paymentStatus: (json['payment_status'] ?? (parsedPaid >= parsedTotal && parsedTotal > 0 ? "Paid" : "Pending")).toString(),
      createdAt: createdTime,
      guestDetails: parsedGuestDetails,
      customerId: resCustId,
      guestEmail: resGuestEmail,
    );
  }

}

