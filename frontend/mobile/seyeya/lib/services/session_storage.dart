import 'dart:convert';

import 'session_storage_stub.dart'
    if (dart.library.js_interop) 'session_storage_web.dart'
    if (dart.library.io) 'session_storage_io.dart' as platform_storage;

/// Default login session retention period (24 hours).
const Duration kSessionRetentionDuration = Duration(hours: 24);

/// Serializable snapshot of an authenticated user's session.
class SavedSession {
  final String accessToken;
  final DateTime savedAt;
  final DateTime expiresAt;
  final int? customerId;
  final String name;
  final String email;
  final String phone;
  final String profilePicUrl;
  final String? gender;
  final String? dateOfBirth;
  final String? nationality;
  final String? address;
  final String? nin;
  final String? passportNumber;
  final int? loyaltyPoints;
  final double? totalSpent;
  final int? visitCount;
  final String? customerTier;

  const SavedSession({
    required this.accessToken,
    required this.savedAt,
    required this.expiresAt,
    this.customerId,
    required this.name,
    required this.email,
    required this.phone,
    this.profilePicUrl = '',
    this.gender,
    this.dateOfBirth,
    this.nationality,
    this.address,
    this.nin,
    this.passportNumber,
    this.loyaltyPoints,
    this.totalSpent,
    this.visitCount,
    this.customerTier,
  });

  factory SavedSession.create({
    required String accessToken,
    int? customerId,
    required String name,
    required String email,
    required String phone,
    String profilePicUrl = '',
    String? gender,
    String? dateOfBirth,
    String? nationality,
    String? address,
    String? nin,
    String? passportNumber,
    int? loyaltyPoints,
    double? totalSpent,
    int? visitCount,
    String? customerTier,
    DateTime? now,
    Duration ttl = kSessionRetentionDuration,
  }) {
    final currentUtc = (now ?? DateTime.now()).toUtc();
    return SavedSession(
      accessToken: accessToken,
      savedAt: currentUtc,
      expiresAt: currentUtc.add(ttl),
      customerId: customerId,
      name: name,
      email: email,
      phone: phone,
      profilePicUrl: profilePicUrl,
      gender: gender,
      dateOfBirth: dateOfBirth,
      nationality: nationality,
      address: address,
      nin: nin,
      passportNumber: passportNumber,
      loyaltyPoints: loyaltyPoints,
      totalSpent: totalSpent,
      visitCount: visitCount,
      customerTier: customerTier,
    );
  }

  bool isExpired({DateTime? now}) {
    final currentUtc = (now ?? DateTime.now()).toUtc();
    return !currentUtc.isBefore(expiresAt.toUtc());
  }

  Duration remainingDuration({DateTime? now}) {
    final currentUtc = (now ?? DateTime.now()).toUtc();
    final diff = expiresAt.toUtc().difference(currentUtc);
    return diff.isNegative ? Duration.zero : diff;
  }

  Map<String, dynamic> toJson() {
    return {
      'access_token': accessToken,
      'saved_at': savedAt.toUtc().toIso8601String(),
      'expires_at': expiresAt.toUtc().toIso8601String(),
      'customer_id': customerId,
      'name': name,
      'email': email,
      'phone': phone,
      'profile_pic_url': profilePicUrl,
      'gender': gender,
      'date_of_birth': dateOfBirth,
      'nationality': nationality,
      'address': address,
      'nin': nin,
      'passport_number': passportNumber,
      'loyalty_points': loyaltyPoints,
      'total_spent': totalSpent,
      'visit_count': visitCount,
      'customer_tier': customerTier,
    };
  }

  static SavedSession? fromJson(Map<String, dynamic> json) {
    final token = (json['access_token'] ?? '').toString().trim();
    if (token.isEmpty) return null;

    final savedAt = DateTime.tryParse((json['saved_at'] ?? '').toString())?.toUtc();
    final expiresAt = DateTime.tryParse((json['expires_at'] ?? '').toString())?.toUtc();
    if (savedAt == null || expiresAt == null) return null;

    final rawCustId = json['customer_id'];
    final int? custId = rawCustId is int
        ? rawCustId
        : int.tryParse(rawCustId?.toString() ?? '');

    final rawLoyalty = json['loyalty_points'];
    final int? loyalty = rawLoyalty is int
        ? rawLoyalty
        : int.tryParse(rawLoyalty?.toString() ?? '');

    final rawVisits = json['visit_count'];
    final int? visits = rawVisits is int
        ? rawVisits
        : int.tryParse(rawVisits?.toString() ?? '');

    final rawTotalSpent = json['total_spent'];
    final double? totalSpent = rawTotalSpent is num
        ? rawTotalSpent.toDouble()
        : double.tryParse(rawTotalSpent?.toString() ?? '');

    return SavedSession(
      accessToken: token,
      savedAt: savedAt,
      expiresAt: expiresAt,
      customerId: custId,
      name: (json['name'] ?? 'Guest').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      profilePicUrl: (json['profile_pic_url'] ?? '').toString(),
      gender: json['gender']?.toString(),
      dateOfBirth: json['date_of_birth']?.toString(),
      nationality: json['nationality']?.toString(),
      address: json['address']?.toString(),
      nin: json['nin']?.toString(),
      passportNumber: json['passport_number']?.toString(),
      loyaltyPoints: loyalty,
      totalSpent: totalSpent,
      visitCount: visits,
      customerTier: json['customer_tier']?.toString(),
    );
  }
}

/// Cross-platform persistence for the user's 24-hour login session.
class SessionStorage {
  SessionStorage._();

  static Future<void> save(SavedSession session) async {
    try {
      final encoded = jsonEncode(session.toJson());
      await platform_storage.writeSessionPayload(encoded);
    } catch (_) {
      // Ignore storage errors so login is never blocked.
    }
  }

  static Future<SavedSession?> load({DateTime? now}) async {
    try {
      final raw = await platform_storage.readSessionPayload();
      if (raw == null || raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        await clear();
        return null;
      }
      final session = SavedSession.fromJson(Map<String, dynamic>.from(decoded));
      if (session == null || session.isExpired(now: now)) {
        await clear();
        return null;
      }
      return session;
    } catch (_) {
      await clear();
      return null;
    }
  }

  static Future<void> clear() async {
    try {
      await platform_storage.clearSessionPayload();
    } catch (_) {}
  }
}
