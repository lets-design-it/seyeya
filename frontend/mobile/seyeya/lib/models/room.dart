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

  RoomCategoryModel({
    required this.id,
    required this.name,
    required this.description,
    required this.baseRate,
    this.isActive = true,
    this.availableCount = 0,
    required this.imageUrl,
    this.maxOccupancy = 2,
    this.roomSize = "45 m²",
    this.amenities = const [],
  });

  factory RoomCategoryModel.fromJson(Map<String, dynamic> json) {
    List<String> amList = [];
    if (json['amenities'] != null && json['amenities'] is List) {
      amList = (json['amenities'] as List).map((e) => e.toString()).toList();
    }
    if (amList.isEmpty) {
      amList = ["Free Wi-Fi", "Air Conditioning", "Private Bathroom", "Smart TV"];
    }

    final String photo = (json['image_url'] != null && json['image_url'].toString().isNotEmpty)
        ? json['image_url'].toString()
        : "https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=600&q=80";

    return RoomCategoryModel(
      id: _safeParseInt(json['room_category_id']),
      name: json['category_name']?.toString() ?? 'Deluxe Room',
      description: json['description']?.toString() ?? "Experience luxurious accommodation designed with ultra-modern elegance and top-tier amenities.",
      baseRate: _safeParseDouble(json['base_rate_usd'], 250000.0),
      isActive: json['is_active'] ?? true,
      availableCount: _safeParseInt(json['available_count'], 0),
      imageUrl: photo,
      maxOccupancy: _safeParseInt(json['max_occupancy'], 2),
      roomSize: json['room_size']?.toString() ?? "45 m²",
      amenities: amList,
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
    if (json['amenities'] != null && json['amenities'] is String) {
      roomAmenities = (json['amenities'] as String)
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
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

    final roomId = (json['id'] ?? json['room_id'] ?? json['room_category_id'] ?? 0).toString();
    final roomName = (json['category_name'] != null && (json['category_name'] as String).isNotEmpty)
        ? json['category_name']
        : (json['category'] != null && json['category']['category_name'] != null)
            ? json['category']['category_name']
            : (json['room_name'] != null && (json['room_name'] as String).isNotEmpty)
                ? json['room_name']
                : "Deluxe Suite";

    final roomSize = json['room_size'] != null
        ? "${json['room_size']} ${json['room_size_unit'] ?? 'm²'}"
        : "45 m²";

    return Room(
      id: roomId,
      name: roomName,
      description: json['description'] ?? "Experience luxurious accommodation designed with ultra-modern elegance and top-tier amenities.",
      rating: 4.9,
      reviewsCount: 96,
      pricePerNight: price,
      imageUrl: mainImage,
      galleryImages: imageList.isNotEmpty ? imageList : [mainImage],
      amenities: roomAmenities,
      capacity: (json['max_occupancy'] as num?)?.toInt() ?? 2,
      size: roomSize,
      bedType: bedConfig,
      isAvailable: json['room_status'] == 'Available',
      categoryId: catId,
      categoryName: catName,
    );
  }

  static const List<Room> mockRooms = [
    Room(
      id: "room_1",
      name: "Deluxe King Room",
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
      id: "room_2",
      name: "Executive Twin Room",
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
      id: "room_3",
      name: "Seyeya Royal Honeymoon Suite",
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
  final String bookingReference;
  final String status;
  final DateTime? createdAt;

  RoomReservation({
    required this.id,
    required this.room,
    required this.checkIn,
    required this.checkOut,
    required this.guests,
    required this.totalPrice,
    required this.bookingReference,
    this.status = "RESERVED",
    this.createdAt,
  });

  factory RoomReservation.fromJson(Map<String, dynamic> json, List<Room> availableRooms) {
    final roomIdStr = (json['room_id'] ?? json['roomId'] ?? 0).toString();
    Room matchedRoom = availableRooms.firstWhere(
      (r) => r.id == roomIdStr || r.categoryId.toString() == roomIdStr,
      orElse: () {
        final Map<String, dynamic>? roomJson = json['room'] is Map<String, dynamic> ? json['room'] : null;
        final Map<String, dynamic>? catJson = roomJson != null && roomJson['category'] is Map<String, dynamic> ? roomJson['category'] : null;
        final String roomNum = roomJson?['room_number']?.toString() ?? roomIdStr;
        final String catName = catJson?['category_name']?.toString() ?? "Deluxe Suite";
        final String imgUrl = catJson?['image_url']?.toString() ?? "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=600&q=80";

        return Room(
          id: roomIdStr,
          name: roomNum.startsWith("Room") ? roomNum : "Room $roomNum",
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
      createdTime = DateTime.tryParse(json['created_at'].toString());
    }

    return RoomReservation(
      id: (json['reservation_id'] ?? json['id'] ?? '').toString(),
      room: matchedRoom,
      checkIn: json['check_in_date'] != null ? DateTime.parse(json['check_in_date'].toString()) : DateTime.now(),
      checkOut: json['check_out_date'] != null ? DateTime.parse(json['check_out_date'].toString()) : DateTime.now().add(const Duration(days: 1)),
      guests: _safeParseInt(json['num_adults'], 1) + _safeParseInt(json['num_children'], 0),
      totalPrice: _safeParseDouble(json['total_amount'], matchedRoom.pricePerNight),
      bookingReference: json['reservation_code'] ?? json['bookingReference'] ?? "ROOM-RES",
      status: json['reservation_status'] ?? json['status'] ?? "RESERVED",
      createdAt: createdTime,
    );
  }

}

