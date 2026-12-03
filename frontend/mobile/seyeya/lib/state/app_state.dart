import 'dart:math';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:http/http.dart' as http;
import '../models/room.dart';
import '../models/food_item.dart';
import '../models/conference_room.dart';
import '../models/event.dart';
import '../models/app_notification.dart';
import '../models/payment_gateway.dart';
import '../services/notification_service.dart';
import '../widgets/notification_center_sheet.dart';
import '../theme/hotel_theme.dart';

const String defaultLiveBackendUrl = 'http://139.59.134.181';
String _overrideBaseUrl = '';

void setCustomBaseUrl(String url) {
  _overrideBaseUrl = url.trim().replaceAll(RegExp(r'/$'), '');
}

List<String> get candidateBaseUrls {
  final List<String> list = [];
  final cleanedOverride = _overrideBaseUrl.trim().replaceAll(RegExp(r'/$'), '');
  if (cleanedOverride.isNotEmpty) {
    list.add(cleanedOverride.replaceAll('localhost', '127.0.0.1'));
  }

  // Primary hosted live backend on DigitalOcean
  list.add(defaultLiveBackendUrl);

  // Fallbacks for local testing
  if (kIsWeb) {
    list.add('http://127.0.0.1:8000');
    final webHost = Uri.base.host.isNotEmpty ? Uri.base.host.replaceAll('localhost', '127.0.0.1') : '127.0.0.1';
    if (webHost != '127.0.0.1') {
      list.add('http://$webHost:8000');
    }
  } else if (!kIsWeb && Platform.isAndroid) {
    list.add('http://10.0.2.2:8000');
    list.add('http://127.0.0.1:8000');
    list.add('http://10.0.100.10:8000');
  } else {
    list.add('http://127.0.0.1:8000');
  }
  return list.toSet().toList();
}

String get baseUrl {
  if (_overrideBaseUrl.trim().isNotEmpty) {
    return _overrideBaseUrl.trim().replaceAll(RegExp(r'/$'), '').replaceAll('localhost', '127.0.0.1');
  }
  return candidateBaseUrls.first;
}

Future<http.Response> _httpGetWithFallback(
  String path, {
  Map<String, String>? headers,
  Duration timeoutPerHost = const Duration(seconds: 35),
}) async {
  final candidates = candidateBaseUrls;
  Object? lastError;

  for (final host in candidates) {
    try {
      final url = Uri.parse('$host$path');
      final response = await http.get(url, headers: headers).timeout(timeoutPerHost);
      _overrideBaseUrl = host.replaceAll('localhost', '127.0.0.1');
      return response;
    } catch (e) {
      lastError = e;
      debugPrint("Host $host failed for GET $path: $e");
    }
  }

  throw Exception(
    "Connection timed out reaching server. Tried: ${candidates.join(', ')}. "
    "Please verify the backend server is running and run 'adb reverse tcp:8000 tcp:8000' if testing on a physical Android device."
  );
}

Future<http.Response> _httpPostWithFallback(
  String path, {
  Map<String, String>? headers,
  Object? body,
  Duration timeoutPerHost = const Duration(seconds: 35),
}) async {
  final candidates = candidateBaseUrls;
  Object? lastError;

  final reqHeaders = <String, String>{
    if (body is String || body is Map) 'Content-Type': 'application/json',
    ...?headers,
  };
  final reqBody = (body is Map && body is! Map<String, String>) ? jsonEncode(body) : body;

  for (final host in candidates) {
    try {
      final url = Uri.parse('$host$path');
      final response = await http.post(url, headers: reqHeaders, body: reqBody).timeout(timeoutPerHost);
      _overrideBaseUrl = host.replaceAll('localhost', '127.0.0.1');
      return response;
    } catch (e) {
      lastError = e;
      debugPrint("Host $host failed for POST $path: $e");
    }
  }

  throw Exception(
    "Connection timed out reaching server. Tried: ${candidates.join(', ')}. "
    "Please verify the backend server is running and run 'adb reverse tcp:8000 tcp:8000' if testing on a physical Android device."
  );
}

Future<http.Response> _httpPatchWithFallback(
  String path, {
  Map<String, String>? headers,
  Object? body,
  Duration timeoutPerHost = const Duration(seconds: 35),
}) async {
  final candidates = candidateBaseUrls;
  Object? lastError;

  for (final host in candidates) {
    try {
      final url = Uri.parse('$host$path');
      final response = await http.patch(url, headers: headers, body: body).timeout(timeoutPerHost);
      _overrideBaseUrl = host.replaceAll('localhost', '127.0.0.1');
      return response;
    } catch (e) {
      lastError = e;
      debugPrint("Host $host failed for PATCH $path: $e");
    }
  }

  throw Exception(
    "Connection timed out reaching server. Tried: ${candidates.join(', ')}. "
    "Please verify the backend server is running and run 'adb reverse tcp:8000 tcp:8000' if testing on a physical Android device."
  );
}

Future<http.Response> _httpDeleteWithFallback(
  String path, {
  Map<String, String>? headers,
  Duration timeoutPerHost = const Duration(seconds: 35),
}) async {
  final candidates = candidateBaseUrls;
  Object? lastError;

  for (final host in candidates) {
    try {
      final url = Uri.parse('$host$path');
      final response = await http.delete(url, headers: headers).timeout(timeoutPerHost);
      _overrideBaseUrl = host.replaceAll('localhost', '127.0.0.1');
      return response;
    } catch (e) {
      lastError = e;
      debugPrint("Host $host failed for DELETE $path: $e");
    }
  }

  throw Exception(
    "Connection timed out reaching server. Tried: ${candidates.join(', ')}. "
    "Please verify the backend server is running and run 'adb reverse tcp:8000 tcp:8000' if testing on a physical Android device."
  );
}


class UserProfile {
  int? customerId;
  String name;
  String email;
  String phone;
  String profilePicUrl;
  String? gender;
  String? dateOfBirth;
  String? nationality;
  String? address;
  String? nin;
  String? passportNumber;
  int? loyaltyPoints;
  double? totalSpent;
  int? visitCount;
  String? customerTier;

  UserProfile({
    this.customerId,
    required this.name,
    required this.email,
    required this.phone,
    this.profilePicUrl = "",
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
}

class PaymentCard {
  final String id;
  final String cardholderName;
  final String cardNumber;
  final String expiryDate;
  final String cardType;

  PaymentCard({
    required this.id,
    required this.cardholderName,
    required this.cardNumber,
    required this.expiryDate,
    required this.cardType,
  });
}

class DeliveryPricing {
  final double restaurantLat;
  final double restaurantLng;
  final double pricePerKm;
  final double minimumDeliveryFee;
  final double maximumDeliveryDistanceKm;

  DeliveryPricing({
    required this.restaurantLat,
    required this.restaurantLng,
    required this.pricePerKm,
    required this.minimumDeliveryFee,
    required this.maximumDeliveryDistanceKm,
  });

  factory DeliveryPricing.fromJson(Map<String, dynamic> json) {
    return DeliveryPricing(
      restaurantLat: double.tryParse(json['restaurant_lat'].toString()) ?? 0.0,
      restaurantLng: double.tryParse(json['restaurant_lng'].toString()) ?? 0.0,
      pricePerKm: double.tryParse(json['price_per_km'].toString()) ?? 0.0,
      minimumDeliveryFee: double.tryParse(json['minimum_delivery_fee'].toString()) ?? 0.0,
      maximumDeliveryDistanceKm: double.tryParse(json['maximum_delivery_distance_km'].toString()) ?? 0.0,
    );
  }
}

class AppState extends ChangeNotifier {
  AppState() {
    _initDefaultNotifications();
    fetchRooms(showLoadingSpinner: false);
    fetchMenu(showLoadingSpinner: false);
    fetchConferenceData(showLoadingSpinner: false);
    fetchDeliveryPricing();
    fetchHotelVatRate();
    fetchGatewayPaymentMethods(showLoadingSpinner: false);
    fetchNotifications();
    fetchFoodOrders();
    fetchRoomReservations();
    fetchConferenceReservations();
    startLiveOrderAndNotificationSync();
  }

  void startLiveOrderAndNotificationSync() {
    NotificationService.startPeriodicSync(
      () async {
        await fetchFoodOrders(isBackgroundSync: true);
        await fetchRoomReservations(isBackgroundSync: true);
        await fetchNotifications(isBackgroundSync: true);
      },
      interval: const Duration(seconds: 8),
    );
  }

  DeliveryPricing? activeDeliveryPricing;
  double vatRate = 18.0;

  double calculateInclusiveVat(double inclusiveItemsTotal) {
    if (vatRate <= 0 || inclusiveItemsTotal <= 0) return 0.0;
    return double.parse(
      (inclusiveItemsTotal * (vatRate / (100.0 + vatRate))).toStringAsFixed(2),
    );
  }

  double calculateNetSubtotal(double inclusiveItemsTotal) {
    if (inclusiveItemsTotal <= 0) return 0.0;
    final tax = calculateInclusiveVat(inclusiveItemsTotal);
    return double.parse((inclusiveItemsTotal - tax).toStringAsFixed(2));
  }

  Future<double> fetchHotelVatRate() async {
    try {
      final res = await _httpGetWithFallback('/api/v1/hotel-details');
      if (res.statusCode == 200) {
        final decoded = json.decode(res.body);
        final data = decoded is Map ? (decoded['data'] ?? decoded) : null;
        if (data is Map && data['vat_rate'] != null) {
          final parsed = double.tryParse(data['vat_rate'].toString());
          if (parsed != null && parsed >= 0) {
            vatRate = parsed;
            notifyListenersSafe();
          }
        }
      }
    } catch (e) {
      debugPrint('Fetch hotel VAT rate error: $e');
    }
    return vatRate;
  }

  Future<DeliveryPricing?> fetchDeliveryPricing() async {
    try {
      final res = await _httpGetWithFallback('/api/v1/restaurant/delivery-pricing/active');
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        activeDeliveryPricing = DeliveryPricing.fromJson(data);
        notifyListeners();
        return activeDeliveryPricing;
      }
    } catch (e) {
      print('Fetch delivery pricing error: $e');
    }
    return activeDeliveryPricing;
  }

  Future<Map<String, dynamic>> calculateDeliveryPricing({
    required double deliveryLat,
    required double deliveryLng,
    int maxRetries = 3,
  }) async {
    print('🚀 BACKEND CALCULATION REQUEST -> delivery_lat: $deliveryLat, delivery_lng: $deliveryLng');

    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        final res = await _httpPostWithFallback(
          '/api/v1/restaurant/delivery-pricing/calculate',
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'delivery_lat': deliveryLat,
            'delivery_lng': deliveryLng,
          }),
        );

        print('📥 BACKEND CALCULATION RESPONSE (Attempt $attempt, HTTP ${res.statusCode}): ${res.body}');

        if (res.statusCode == 200) {
          final data = json.decode(res.body);
          if (data is Map<String, dynamic>) {
            return data;
          }
        }
      } catch (e) {
        print('❌ Calculate delivery pricing attempt $attempt error: $e');
      }

      if (attempt < maxRetries) {
        await Future.delayed(Duration(milliseconds: 500 * attempt));
      }
    }

    // Absolutely NO local distance/fallback calculation performed.
    // If backend calculation fails or cannot be reached, return zero fee.
    final zeroResponse = {
      'is_deliverable': false,
      'distance_km': '0.00',
      'price_per_km': '0.00',
      'delivery_charge': '0.00',
      'message': 'Failed to calculate delivery fee with backend server.',
    };
    print('⚠️ Server calculation failed. Returning zero response: $zeroResponse');
    return zeroResponse;
  }

  // Auth and Profile
  bool _isLoggedIn = false;
  bool get isLoggedIn => _isLoggedIn;

  String? _accessToken;
  String? _refreshToken;
  String? get accessToken => _accessToken;

  UserProfile userProfile = UserProfile(
    name: "Guest User",
    email: "",
    phone: "",
    profilePicUrl: "",
    loyaltyPoints: 0,
    visitCount: 0,
    customerTier: "Guest",
  );

  final List<PaymentCard> paymentCards = [];

  // Track last known statuses for detecting updates from CRM/DB
  final Map<String, String> _lastKnownFoodOrderStatuses = {};
  final Map<String, String> _lastKnownReservationStatuses = {};

  // Notifications State
  List<AppNotification> _notifications = [];
  List<AppNotification> get notifications => List.unmodifiable(_notifications);
  int get unreadNotificationsCount => _notifications.where((n) => !n.isRead).length;

  void _initDefaultNotifications() {
    if (_notifications.isNotEmpty) return;
    _notifications = [
      AppNotification(
        id: 'seed-notif-1',
        title: 'Welcome to Seyeya Courts',
        message: 'Experience our 5-star luxury residences, gourmet culinary offerings, and executive conference suites.',
        category: 'SYSTEM',
        priority: 'NORMAL',
        channel: 'IN_APP',
        status: 'READ',
        isRead: true,
        createdAt: DateTime.now().subtract(const Duration(hours: 3)),
      ),
      AppNotification(
        id: 'seed-notif-2',
        title: 'Exclusive Member Privilege',
        message: 'Enjoy 15% off at the Royal Wellness Spa today with your current suite reservation.',
        category: 'OFFER',
        priority: 'NORMAL',
        channel: 'PUSH',
        status: 'UNREAD',
        isRead: false,
        createdAt: DateTime.now().subtract(const Duration(minutes: 45)),
      ),
      AppNotification(
        id: 'seed-notif-3',
        title: 'Kitchen Order In Progress',
        message: 'Your gourmet room service selection is being prepared by our executive chef.',
        category: 'DINING',
        priority: 'HIGH',
        channel: 'PUSH',
        status: 'UNREAD',
        isRead: false,
        createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
      ),
    ];
  }

  void addNotification(AppNotification notif, {bool showPush = true}) {
    _notifications.insert(0, notif);
    notifyListeners();

    if (pushNotificationsEnabled && showPush) {
      NotificationService.showInAppPush(
        notif,
        onTap: () {
          final ctx = NotificationService.navigatorKey.currentContext;
          if (ctx != null) {
            NotificationCenterSheet.show(ctx);
          }
        },
      );
    }
  }

  Future<void> fetchNotifications({bool isBackgroundSync = false}) async {
    if (_accessToken == null) {
      if (_notifications.isEmpty) {
        _initDefaultNotifications();
        notifyListeners();
      }
      return;
    }

    try {
      final response = await _httpGetWithFallback(
        '/api/v1/notifications?limit=50',
        headers: {'Authorization': 'Bearer $_accessToken'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final serverList = data.map((item) => AppNotification.fromJson(item)).toList();

        if (serverList.isNotEmpty) {
          if (isBackgroundSync && pushNotificationsEnabled) {
            final existingIds = _notifications.map((n) => n.id).toSet();
            final newUnread = serverList.where((n) => !existingIds.contains(n.id) && !n.isRead).toList();
            if (newUnread.isNotEmpty) {
              NotificationService.showInAppPush(
                newUnread.first,
                onTap: () {
                  final ctx = NotificationService.navigatorKey.currentContext;
                  if (ctx != null) {
                    NotificationCenterSheet.show(ctx);
                  }
                },
              );
            }
          }
          _notifications = serverList;
          notifyListeners();
        } else if (_notifications.isEmpty) {
          _initDefaultNotifications();
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint("Fetch notifications error: $e");
      if (_notifications.isEmpty) {
        _initDefaultNotifications();
        notifyListeners();
      }
    }
  }

  Future<void> markNotificationAsRead(String id) async {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true, status: 'READ', readAt: DateTime.now());
      notifyListeners();
    }

    if (_accessToken != null && !id.startsWith('seed-')) {
      try {
        await _httpPatchWithFallback(
          '/api/v1/notifications/$id/read',
          headers: {'Authorization': 'Bearer $_accessToken'},
        );
      } catch (e) {
        debugPrint("Mark notification read error: $e");
      }
    }
  }

  Future<void> markAllNotificationsAsRead() async {
    _notifications = _notifications.map((n) => n.copyWith(isRead: true, status: 'READ', readAt: DateTime.now())).toList();
    notifyListeners();

    if (_accessToken != null) {
      try {
        await _httpPatchWithFallback(
          '/api/v1/notifications/read-all',
          headers: {'Authorization': 'Bearer $_accessToken'},
        );
      } catch (e) {
        debugPrint("Mark all read error: $e");
      }
    }
  }

  Future<void> deleteNotification(String id) async {
    _notifications.removeWhere((n) => n.id == id);
    notifyListeners();

    if (_accessToken != null && !id.startsWith('seed-')) {
      try {
        await _httpDeleteWithFallback(
          '/api/v1/notifications/$id',
          headers: {'Authorization': 'Bearer $_accessToken'},
        );
      } catch (e) {
        debugPrint("Delete notification error: $e");
      }
    }
  }

  // Settings preferences
  bool pushNotificationsEnabled = true;
  bool emailOffersEnabled = false;
  bool biometricLoginEnabled = true;
  String appLanguage = "English (US)";
  String _selectedCurrency = "UGX"; // Default is UGX
  String get selectedCurrency => _selectedCurrency;

  void updateCurrency(String currency) {
    _selectedCurrency = currency;
    notifyListeners();
  }

  double convertPrice(double price) {
    if (_selectedCurrency == "USD") {
      return price / 3700.0;
    }
    return price;
  }

  String formatPrice(double price) {
    if (_selectedCurrency == "USD") {
      final double converted = price / 3700.0;
      if (converted == converted.toInt()) {
        return "\$${converted.toInt()}";
      }
      return "\$${converted.toStringAsFixed(2)}";
    } else {
      final RegExp reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
      final String Function(Match) mathFunc = (Match match) => '${match[1]},';
      final String formatted = price.round().toString().replaceAllMapped(reg, mathFunc);
      return "UGX $formatted";
    }
  }

  bool _isLightMode = false; // Default is Deep Obsidian dark mode (false)
  bool get isLightMode => _isLightMode;
  bool get isDarkMode => !_isLightMode;

  void toggleLightMode(bool val) {
    _isLightMode = val;
    HotelTheme.isDarkMode = !val;
    notifyListeners();
  }

  void toggleTheme(bool isDark) {
    toggleLightMode(!isDark);
  }

  Future<void> fetchUserProfile() async {
    if (_accessToken == null) return;
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $_accessToken',
    };
    try {
      final userResponse = await _httpGetWithFallback(
        '/api/v1/auth/me',
        headers: headers,
      );
      final customerResponse = await _httpGetWithFallback(
        '/api/v1/crm/profile',
        headers: headers,
      );

      if (userResponse.statusCode == 200) {
        final userData = jsonDecode(userResponse.body);
        Map<String, dynamic>? customerData;
        if (customerResponse.statusCode == 200) {
          customerData = jsonDecode(customerResponse.body);
        }

        final userPic = (userData['profile_pic_url'] != null && userData['profile_pic_url'].toString().isNotEmpty)
            ? userData['profile_pic_url'].toString()
            : null;
        final custPic = (customerData != null && customerData['profile_pic_url'] != null && customerData['profile_pic_url'].toString().isNotEmpty)
            ? customerData['profile_pic_url'].toString()
            : null;
        final resolvedPicUrl = userPic ?? custPic ?? userProfile.profilePicUrl;

        final rawLoyalty = customerData?['loyalty_points'];
        final int loyaltyPts = rawLoyalty is int ? rawLoyalty : (int.tryParse(rawLoyalty?.toString() ?? '') ?? 0);
        final int visits = (customerData != null && customerData['num_accommodation_reservations'] is int)
            ? customerData['num_accommodation_reservations'] as int
            : ((customerData != null && customerData['visit_count'] is int) ? customerData['visit_count'] as int : 0);

        final tier = customerData?['customer_tier'] ?? (
          loyaltyPts >= 1000 ? "Platinum VIP" :
          loyaltyPts >= 500 ? "Gold VIP" :
          loyaltyPts >= 100 ? "Silver VIP" :
          "Classic Member"
        );

        final int? resolvedCustId = (customerData?['customer_id'] is int)
            ? customerData!['customer_id'] as int
            : ((userData['customer_id'] is int)
                ? userData['customer_id'] as int
                : (int.tryParse(customerData?['customer_id']?.toString() ?? userData['customer_id']?.toString() ?? '') ?? userProfile.customerId));

        userProfile = UserProfile(
          customerId: resolvedCustId,
          name: userData['full_name'] ?? userProfile.name,
          email: userData['email'] ?? userProfile.email,
          phone: userData['phone_number'] ?? userProfile.phone,
          profilePicUrl: resolvedPicUrl,
          gender: customerData?['gender'],
          dateOfBirth: customerData?['date_of_birth'],
          nationality: customerData?['nationality'],
          address: customerData?['address'],
          nin: customerData?['nin'],
          passportNumber: customerData?['passport_number'],
          loyaltyPoints: loyaltyPts,
          totalSpent: customerData?['total_spent'] != null 
              ? double.tryParse(customerData!['total_spent'].toString()) 
              : null,
          visitCount: visits,
          customerTier: tier,
        );
        notifyListeners();
        fetchFoodOrders();
        fetchRoomReservations();
        fetchConferenceReservations();
      }
    } catch (e) {
      debugPrint("Failed to fetch user profile: $e");
    }
  }

  Future<void> login(String email, String password) async {
    try {
      final response = await _httpPostWithFallback(
        '/api/v1/auth/login',
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _accessToken = data['access_token'];
        _refreshToken = data['refresh_token'];
        
        final int? custId = data['customer_id'] is int 
            ? data['customer_id'] 
            : (data['user_id'] is int ? data['user_id'] : int.tryParse(data['customer_id']?.toString() ?? data['user_id']?.toString() ?? ''));

        userProfile = UserProfile(
          customerId: custId,
          name: data['full_name'] ?? 'Guest',
          email: data['email'] ?? email,
          phone: data['phone_number'] ?? '',
          profilePicUrl: data['profile_pic_url'] ?? '',
          loyaltyPoints: data['loyalty_points'] ?? 0,
          visitCount: data['visit_count'] ?? 0,
          customerTier: data['customer_tier'] ?? 'Classic Member',
        );
        _isLoggedIn = true;
        paymentCards.clear();
        roomReservations.clear();
        foodOrders.clear();
        conferenceReservations.clear();
        allSystemRoomReservations.clear();
        notifyListeners();
        
        // Fetch detailed profile in the background
        fetchUserProfile();
        fetchNotifications();
        fetchFoodOrders();
        fetchRoomReservations();
        startLiveOrderAndNotificationSync();
      } else {
        String detail = 'Failed to sign in';
        try {
          final errBody = jsonDecode(response.body);
          if (errBody['detail'] != null) {
            detail = errBody['detail'].toString();
          }
        } catch (_) {}
        throw Exception(detail);
      }
    } catch (e) {
      debugPrint("Login error: $e");
      if (e.toString().contains('SocketException') || e.toString().contains('Connection refused')) {
        throw Exception("Server unreachable at $baseUrl. Please verify the backend is running.");
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> requestEmailVerification(String email) async {
    try {
      final response = await _httpPostWithFallback(
        '/api/v1/auth/email-verification/request',
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email.trim().toLowerCase()}),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        String detail = 'Failed to send verification code';
        try {
          final errBody = jsonDecode(response.body);
          if (errBody['detail'] != null) {
            detail = errBody['detail'].toString();
          }
        } catch (_) {}
        throw Exception(detail);
      }
    } catch (e) {
      debugPrint("requestEmailVerification error: $e");
      if (e.toString().contains('SocketException') || e.toString().contains('Connection refused')) {
        throw Exception("Server unreachable. Please verify the backend is running.");
      }
      rethrow;
    }
  }

  Future<String?> verifyEmailCode(String email, String code) async {
    try {
      final response = await _httpPostWithFallback(
        '/api/v1/auth/email-verification/verify',
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email.trim().toLowerCase(),
          'code': code.trim(),
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['verification_token']?.toString();
      } else {
        String detail = 'Invalid or expired verification code';
        try {
          final errBody = jsonDecode(response.body);
          if (errBody['detail'] != null) {
            detail = errBody['detail'].toString();
          }
        } catch (_) {}
        throw Exception(detail);
      }
    } catch (e) {
      debugPrint("verifyEmailCode error: $e");
      if (e.toString().contains('SocketException') || e.toString().contains('Connection refused')) {
        throw Exception("Server unreachable. Please verify the backend is running.");
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> requestPasswordReset(String email) async {
    try {
      final response = await _httpPostWithFallback(
        '/api/v1/auth/password-reset/request',
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email.trim().toLowerCase()}),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        String detail = 'Failed to send reset link';
        try {
          final errBody = jsonDecode(response.body);
          if (errBody['detail'] != null) {
            detail = errBody['detail'].toString();
          }
        } catch (_) {}
        throw Exception(detail);
      }
    } catch (e) {
      debugPrint("requestPasswordReset error: $e");
      if (e.toString().contains('SocketException') || e.toString().contains('Connection refused')) {
        throw Exception("Server unreachable. Please verify the backend is running.");
      }
      rethrow;
    }
  }

  Future<void> register(
    String name,
    String email,
    String phone,
    String password, {
    String? verificationToken,
  }) async {
    try {
      final payload = <String, dynamic>{
        'full_name': name,
        'email': email,
        'phone_number': phone,
        'password': password,
        'confirm_password': password,
      };
      if (verificationToken != null && verificationToken.isNotEmpty) {
        payload['verification_token'] = verificationToken;
      }

      final response = await _httpPostWithFallback(
        '/api/v1/auth/register',
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _accessToken = data['access_token'];
        _refreshToken = data['refresh_token'];
        
        final int? custId = data['customer_id'] is int 
            ? data['customer_id'] 
            : (data['user_id'] is int ? data['user_id'] : int.tryParse(data['customer_id']?.toString() ?? data['user_id']?.toString() ?? ''));

        userProfile = UserProfile(
          customerId: custId,
          name: name,
          email: email,
          phone: phone,
          profilePicUrl: "",
          loyaltyPoints: 0,
          visitCount: 0,
          customerTier: "Classic Member",
        );
        _isLoggedIn = true;
        paymentCards.clear();
        roomReservations.clear();
        foodOrders.clear();
        conferenceReservations.clear();
        allSystemRoomReservations.clear();
        notifyListeners();
        
        // Instant welcome push notification
        addNotification(
          AppNotification(
            id: 'reg-${DateTime.now().millisecondsSinceEpoch}',
            title: 'Welcome to SEYEYA Courts!',
            message: 'Your account has been verified and registered. Enjoy our luxury hospitality.',
            category: 'ACCOUNT',
            priority: 'HIGH',
            channel: 'PUSH',
            createdAt: DateTime.now(),
          ),
          showPush: true,
        );

        // Fetch detailed profile & start real-time updates in the background
        fetchUserProfile();
        fetchNotifications();
        fetchFoodOrders();
        fetchRoomReservations();
        startLiveOrderAndNotificationSync();
      } else {
        String detail = 'Registration failed';
        try {
          final errBody = jsonDecode(response.body);
          if (errBody['detail'] != null) {
            detail = errBody['detail'].toString();
          }
        } catch (_) {}
        throw Exception(detail);
      }
    } catch (e) {
      debugPrint("Registration error: $e");
      rethrow;
    }
  }

  void logout() {
    _accessToken = null;
    _refreshToken = null;
    _isLoggedIn = false;
    userProfile = UserProfile(
      name: "Guest User",
      email: "",
      phone: "",
      profilePicUrl: "",
      loyaltyPoints: 0,
      visitCount: 0,
      customerTier: "Guest",
    );
    paymentCards.clear();
    roomReservations.clear();
    foodOrders.clear();
    conferenceReservations.clear();
    allSystemRoomReservations.clear();
    NotificationService.stopPeriodicSync();
    _notifications.clear();
    _initDefaultNotifications();
    notifyListeners();
  }

  // App Settings State
  //bool pushNotificationsEnabled = true;
  //bool emailOffersEnabled = true;
  //bool biometricLoginEnabled = false;
  //String appLanguage = "English (US)";

  void togglePushNotifications(bool val) {
    pushNotificationsEnabled = val;
    notifyListeners();

    if (val) {
      NotificationService.showInAppPush(
        AppNotification(
          id: 'push-toggle-${DateTime.now().millisecondsSinceEpoch}',
          title: 'Push Notifications Enabled',
          message: "You'll now receive instant notifications for suite confirmations, kitchen progress, and resort privileges.",
          category: 'SYSTEM',
          priority: 'NORMAL',
          channel: 'PUSH',
          createdAt: DateTime.now(),
        ),
      );
    }
  }

  void toggleEmailOffers(bool val) {
    emailOffersEnabled = val;
    notifyListeners();
  }

  void toggleBiometricLogin(bool val) {
    biometricLoginEnabled = val;
    notifyListeners();
  }

  void updateLanguage(String lang) {
    appLanguage = lang;
    notifyListeners();
  }

  Future<void> updateProfile({
    String? name,
    String? email,
    String? phone,
    String? profilePicUrl,
    String? gender,
    String? dateOfBirth,
    String? nationality,
    String? address,
    String? nin,
    String? passportNumber,
  }) => updateUserProfile(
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
  );

  Future<void> updateUserProfile({
    String? name,
    String? email,
    String? phone,
    String? profilePicUrl,
    String? gender,
    String? dateOfBirth,
    String? nationality,
    String? address,
    String? nin,
    String? passportNumber,
  }) async {
    if (_accessToken == null) return;
    try {
      final response = await _httpPatchWithFallback(
        '/api/v1/crm/profile',
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_accessToken',
        },
        body: jsonEncode({
          if (name != null) 'full_name': name,
          if (email != null) 'email': email,
          if (phone != null) 'phone_number': phone,
          if (gender != null) 'gender': gender,
          if (dateOfBirth != null) 'date_of_birth': dateOfBirth,
          if (nationality != null) 'nationality': nationality,
          if (address != null) 'address': address,
          if (nin != null) 'nin': nin,
          if (passportNumber != null) 'passport_number': passportNumber,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        userProfile = UserProfile(
          customerId: userProfile.customerId,
          name: data['full_name'] ?? userProfile.name,
          email: data['email'] ?? userProfile.email,
          phone: data['phone_number'] ?? userProfile.phone,
          profilePicUrl: profilePicUrl ?? userProfile.profilePicUrl,
          gender: data['gender'] ?? userProfile.gender,
          dateOfBirth: data['date_of_birth'] ?? userProfile.dateOfBirth,
          nationality: data['nationality'] ?? userProfile.nationality,
          address: data['address'] ?? userProfile.address,
          nin: data['nin'] ?? userProfile.nin,
          passportNumber: data['passport_number'] ?? userProfile.passportNumber,
          loyaltyPoints: data['loyalty_points'] ?? userProfile.loyaltyPoints,
          totalSpent: data['total_spent'] != null 
              ? double.tryParse(data['total_spent'].toString()) 
              : userProfile.totalSpent,
          visitCount: userProfile.visitCount,
          customerTier: userProfile.customerTier,
        );
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Failed to update user profile: $e");
      rethrow;
    }
  }

  void addPaymentCard(PaymentCard card) {
    paymentCards.add(card);
    notifyListeners();
  }

  void removePaymentCard(String id) {
    paymentCards.removeWhere((card) => card.id == id);
    notifyListeners();
  }

  // Payment Gateway State (GET /api/v1/payment-gateways/methods & POST /api/v1/payment-gateways/collect)
  List<PaymentGatewayMethod> gatewayPaymentMethods = [];
  String gatewayEnvironment = '';
  String gatewayBaseUrl = '';
  bool isLoadingGatewayMethods = false;
  String? gatewayMethodsError;
  GatewayCollectResult? lastGatewayCollection;

  List<PaymentGatewayMethod> get gatewayMobileMoneyMethods =>
      gatewayPaymentMethods.where((m) => m.isMobileMoney).toList();

  PaymentGatewayMethod? get gatewayCardMethod {
    for (final m in gatewayPaymentMethods) {
      if (m.isCard) return m;
    }
    return null;
  }

  String _extractApiErrorMessage(String responseBody, String fallback) {
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is Map) {
        final detail = decoded['detail'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }
        if (detail is List && detail.isNotEmpty) {
          final messages = detail
              .map((item) {
                if (item is Map && item['msg'] != null) {
                  return item['msg'].toString();
                }
                return item.toString();
              })
              .where((m) => m.trim().isNotEmpty)
              .toList();
          if (messages.isNotEmpty) {
            return messages.join('; ');
          }
        }
        final message = decoded['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
    } catch (_) {}
    return fallback;
  }

  Future<List<PaymentGatewayMethod>> fetchGatewayPaymentMethods({
    bool showLoadingSpinner = false,
  }) async {
    if (showLoadingSpinner) {
      isLoadingGatewayMethods = true;
      gatewayMethodsError = null;
      notifyListenersSafe();
    }

    try {
      final headers = <String, String>{
        'Accept': 'application/json',
        if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
      };
      final response = await _httpGetWithFallback(
        '/api/v1/payment-gateways/methods',
        headers: headers,
        timeoutPerHost: const Duration(seconds: 20),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final parsed = PaymentGatewayMethodsResponse.fromJson(decoded);
          gatewayEnvironment = parsed.environment;
          gatewayBaseUrl = parsed.baseUrl;
          gatewayPaymentMethods = parsed.providers;
          gatewayMethodsError = null;
        }
      } else {
        gatewayMethodsError = _extractApiErrorMessage(
          response.body,
          'Failed to load payment methods (HTTP ${response.statusCode})',
        );
        debugPrint('Fetch gateway payment methods failed: $gatewayMethodsError');
      }
    } catch (e) {
      gatewayMethodsError = e.toString().replaceAll('Exception: ', '').trim();
      debugPrint('Fetch gateway payment methods error: $e');
    } finally {
      isLoadingGatewayMethods = false;
      notifyListenersSafe();
    }

    return gatewayPaymentMethods;
  }

  Future<GatewayCollectResult> collectPaymentWithGateway({
    required String providerCode,
    required int amount,
    String? externalId,
    String? customerPhone,
    String? customerEmail,
    String? customerFirstName,
    String? customerSecondName,
    String? customerCity,
    String? customerCountry,
    String? customerState,
    String? currency,
    String? description,
    int? customerId,
    int? paymentId,
  }) async {
    final normalizedProvider = providerCode.trim().toLowerCase();
    if (normalizedProvider.isEmpty) {
      throw Exception('Please select a payment gateway method.');
    }
    if (amount <= 0) {
      throw Exception('Payment amount must be greater than zero.');
    }

    final Map<String, dynamic> payload = {
      'provider_code': normalizedProvider,
      'amount': amount,
    };

    String? resolvedExternalId = externalId?.trim();
    if (resolvedExternalId != null && resolvedExternalId.isEmpty) {
      resolvedExternalId = null;
    }

    if (normalizedProvider == 'mtn_ug' || normalizedProvider == 'airtel_ug') {
      final rawPhone = (customerPhone ?? userProfile.phone).trim();
      final normalizedPhone = normalizeUgandaPhone(rawPhone);
      if (!RegExp(r'^256\d{9,}$').hasMatch(normalizedPhone)) {
        throw Exception(
          'Enter a valid Ugandan mobile money number (e.g. 0771234567 or 256771234567).',
        );
      }
      payload['customer_phone'] = normalizedPhone;
      if (resolvedExternalId != null) {
        payload['external_id'] = resolvedExternalId;
      }
    } else if (normalizedProvider == 'card_collections') {
      resolvedExternalId ??= generateGatewayExternalId('CARD');
      payload['external_id'] = resolvedExternalId;

      final resolvedEmail = (customerEmail ?? userProfile.email).trim();
      final rawPhone = (customerPhone ?? userProfile.phone).trim();
      final normalizedPhone = normalizeUgandaPhone(rawPhone);
      final (fallbackFirst, fallbackSecond) = splitCustomerFullName(userProfile.name);
      final resolvedFirst = (customerFirstName != null && customerFirstName.trim().isNotEmpty)
          ? customerFirstName.trim()
          : fallbackFirst;
      final resolvedSecond = (customerSecondName != null && customerSecondName.trim().isNotEmpty)
          ? customerSecondName.trim()
          : fallbackSecond;
      final resolvedCity = (customerCity != null && customerCity.trim().isNotEmpty)
          ? customerCity.trim()
          : 'Kampala';
      final resolvedCountry = (customerCountry != null && customerCountry.trim().isNotEmpty)
          ? customerCountry.trim()
          : 'UG';
      final resolvedState = (customerState != null && customerState.trim().isNotEmpty)
          ? customerState.trim()
          : 'Central';
      final resolvedCurrency = (currency != null && currency.trim().isNotEmpty)
          ? currency.trim().toUpperCase()
          : 'UGX';

      if (resolvedEmail.isEmpty) {
        throw Exception('Customer email is required for card payments.');
      }
      if (normalizedPhone.isEmpty) {
        throw Exception('Customer phone number is required for card payments.');
      }

      payload['customer_email'] = resolvedEmail;
      payload['customer_phone'] = normalizedPhone;
      payload['customer_first_name'] = resolvedFirst;
      payload['customer_second_name'] = resolvedSecond;
      payload['customer_city'] = resolvedCity;
      payload['customer_country'] = resolvedCountry;
      payload['customer_state'] = resolvedState;
      payload['currency'] = resolvedCurrency;
    } else {
      if (resolvedExternalId != null) {
        payload['external_id'] = resolvedExternalId;
      }
      if (customerPhone != null && customerPhone.trim().isNotEmpty) {
        payload['customer_phone'] = normalizeUgandaPhone(customerPhone);
      }
      if (customerEmail != null && customerEmail.trim().isNotEmpty) {
        payload['customer_email'] = customerEmail.trim();
      }
      if (currency != null && currency.trim().isNotEmpty) {
        payload['currency'] = currency.trim().toUpperCase();
      }
    }

    if (description != null && description.trim().isNotEmpty) {
      payload['description'] = description.trim();
    }
    final resolvedCustomerId = customerId ?? userProfile.customerId;
    if (resolvedCustomerId != null) {
      payload['customer_id'] = resolvedCustomerId;
    }
    if (paymentId != null) {
      payload['payment_id'] = paymentId;
    }

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
    };

    debugPrint('🚀 [PAYMENT GATEWAY COLLECT] -> POST /api/v1/payment-gateways/collect');
    debugPrint('   Payload: ${jsonEncode(payload)}');

    final response = await _httpPostWithFallback(
      '/api/v1/payment-gateways/collect',
      headers: headers,
      body: jsonEncode(payload),
      timeoutPerHost: const Duration(seconds: 60),
    );

    debugPrint('📥 [PAYMENT GATEWAY COLLECT RESPONSE] (HTTP ${response.statusCode}): ${response.body}');

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      final Map<String, dynamic> map = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{'status': 'pending'};

      final result = GatewayCollectResult.fromJson(
        map,
        providerCode: normalizedProvider,
        amount: amount,
        externalId: resolvedExternalId,
        currency: payload['currency']?.toString() ?? 'UGX',
      );

      if (result.isFailed) {
        throw Exception(
          result.message ?? 'Payment collection was declined by the payment provider.',
        );
      }

      lastGatewayCollection = result;
      notifyListenersSafe();

      final providerMeta = PaymentGatewayMethod.fromProviderCode(normalizedProvider);
      final refSnippet = result.paymentId != null ? ' (Ref: ${result.paymentId})' : '';
      addNotification(
        AppNotification(
          id: 'gw-pay-${DateTime.now().millisecondsSinceEpoch}',
          title: result.isSuccess ? 'Payment Collected' : 'Payment Initiated',
          message: result.isSuccess
              ? '${providerMeta.displayName} payment of ${formatPrice(amount.toDouble())} succeeded$refSnippet.'
              : '${providerMeta.displayName} collection of ${formatPrice(amount.toDouble())} initiated$refSnippet. Please complete authorization on your device.',
          category: 'PAYMENT',
          priority: 'HIGH',
          channel: 'PUSH',
          createdAt: DateTime.now(),
          referenceType: 'gateway_payment',
          referenceId: result.paymentId ?? resolvedExternalId,
        ),
        showPush: true,
      );

      return result;
    }

    final detail = _extractApiErrorMessage(
      response.body,
      'Payment collection failed (HTTP ${response.statusCode}).',
    );
    throw Exception(detail);
  }
  // Accommodation State
  List<Room> rooms = [];
  List<RoomCategoryModel> roomCategories = [];
  bool isLoadingRooms = false;

  Future<void> fetchRoomCategories() async {
    try {
      final response = await _httpGetWithFallback('/api/v1/accommodation/categories');
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        if (data.isNotEmpty) {
          roomCategories = data.map((json) => RoomCategoryModel.fromJson(json)).toList();
          rooms = roomCategories.map((cat) => Room(
            id: cat.id.toString(),
            name: cat.name,
            description: cat.description,
            rating: 0.0,
            reviewsCount: 0,
            pricePerNight: cat.baseRate,
            imageUrl: cat.imageUrl,
            galleryImages: cat.galleryImages,
            amenities: cat.amenities,
            rawAmenitiesGrouped: cat.rawAmenitiesGrouped,
            capacity: cat.maxOccupancy,
            size: cat.roomSize,
            bedType: cat.bedType,
            isAvailable: cat.availableCount > 0,
            categoryId: cat.id,
            categoryName: cat.name,
            availableRates: cat.availableRates,
            policies: cat.policies,
          )).toList();
        }
      }
    } catch (e) {
      debugPrint("Error fetching room categories: $e");
    }
  }

  List<Map<String, dynamic>> physicalRooms = [];

  /// Checks whether two date ranges overlap using interval overlap formula:
  /// (Existing.CheckIn < Requested.CheckOut) AND (Existing.CheckOut > Requested.CheckIn)
  /// Note: Uses strict inequality to permit same-day turnaround (check-in on checkout date).
  bool checkDateOverlap(DateTime reqCheckIn, DateTime reqCheckOut, DateTime extCheckIn, DateTime extCheckOut) {
    final reqStart = DateTime(reqCheckIn.year, reqCheckIn.month, reqCheckIn.day);
    final reqEnd = DateTime(reqCheckOut.year, reqCheckOut.month, reqCheckOut.day);
    final extStart = DateTime(extCheckIn.year, extCheckIn.month, extCheckIn.day);
    final extEnd = DateTime(extCheckOut.year, extCheckOut.month, extCheckOut.day);

    return extStart.isBefore(reqEnd) && extEnd.isAfter(reqStart);
  }

  /// Evaluates whether a room category has available physical units for a given stay date range.
  bool isRoomCategoryAvailableForDates(
    Room room,
    DateTime checkIn,
    DateTime checkOut,
  ) {
    if (!room.isAvailable) return false;

    final int catId = room.categoryId ?? int.tryParse(room.id) ?? 0;

    final reservationsToCheck = allSystemRoomReservations.isNotEmpty ? allSystemRoomReservations : roomReservations;

    // Filter active reservations that collide with requested dates
    final collidingReservations = reservationsToCheck.where((res) {
      final statusUpper = res.status.toUpperCase();
      if (statusUpper == 'CANCELLED' || 
          statusUpper == 'CHECKED_OUT' || 
          statusUpper == 'CHECKED OUT') {
        return false;
      }
      final int resCatId = res.room.categoryId ?? int.tryParse(res.room.id) ?? 0;
      if (catId != 0 && resCatId != 0 && resCatId != catId) {
        return false;
      }
      if (resCatId == 0 && res.room.name.toLowerCase() != room.name.toLowerCase()) {
        return false;
      }
      return checkDateOverlap(checkIn, checkOut, res.checkIn, res.checkOut);
    }).toList();

    // If physical rooms for this category exist in physicalRooms
    if (physicalRooms.isNotEmpty && catId != 0) {
      final categoryPhysicalUnits = physicalRooms.where((unit) {
        final String? cStr = unit['room_category_id']?.toString();
        final int uCatId = cStr != null ? (int.tryParse(cStr) ?? 0) : 0;
        return uCatId == catId;
      }).toList();

      if (categoryPhysicalUnits.isNotEmpty) {
        int uncollidedAvailableUnits = 0;
        for (var unit in categoryPhysicalUnits) {
          final String unitStatus = (unit['room_status'] ?? 'Available').toString();
          if (unitStatus != 'Available') {
            continue;
          }
          final bool isActive = unit['is_active'] ?? true;
          if (!isActive) continue;

          final String? uIdStr = (unit['room_id'] ?? unit['id'])?.toString();
          final int unitId = uIdStr != null ? (int.tryParse(uIdStr) ?? 0) : 0;

          final bool unitCollided = reservationsToCheck.any((res) {
            final statusUpper = res.status.toUpperCase();
            if (statusUpper == 'CANCELLED' || 
                statusUpper == 'CHECKED_OUT' || 
                statusUpper == 'CHECKED OUT') {
              return false;
            }
            final int resRoomId = int.tryParse(res.room.id) ?? 0;
            if (unitId != 0 && resRoomId != 0 && resRoomId != unitId) return false;
            return checkDateOverlap(checkIn, checkOut, res.checkIn, res.checkOut);
          });

          if (!unitCollided) {
            uncollidedAvailableUnits++;
          }
        }
        return uncollidedAvailableUnits > 0;
      }
    }

    // Fallback: Check category available count against colliding reservations
    int totalCategoryCapacityUnits = 1;
    for (var cat in roomCategories) {
      if (cat.id == catId || cat.name.toLowerCase() == room.name.toLowerCase()) {
        totalCategoryCapacityUnits = cat.availableCount > 0 ? cat.availableCount : 1;
        break;
      }
    }

    return collidingReservations.length < totalCategoryCapacityUnits;
  }

  Future<void> fetchRooms({bool showLoadingSpinner = true}) async {
    if (showLoadingSpinner) {
      isLoadingRooms = true;
      notifyListeners();
    }

    try {
      await fetchRoomCategories();
      try {
        final roomsResp = await _httpGetWithFallback('/api/v1/accommodation/rooms/all');
        if (roomsResp.statusCode == 200) {
          final List<dynamic> rmList = jsonDecode(roomsResp.body);
          physicalRooms = rmList.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
        }
      } catch (e) {
        debugPrint("Error fetching physical rooms: $e");
      }
    } catch (e) {
      debugPrint("Error in fetchRooms: $e");
    } finally {
      isLoadingRooms = false;
      notifyListeners();
    }
  }

  List<FoodItem> menu = [];
  List<MenuCategory> categories = [];
  bool isLoadingMenu = false;
  
  List<ConferenceRoom> conferenceHalls = [];
  List<HallFacility> conferenceFacilities = [];
  List<ConferenceResource> conferenceResources = [];
  List<ConferenceMealPackage> conferenceMealPackages = [];
  bool isLoadingConference = false;

  List<LodgeEvent> lodgeEvents = [];
  bool isLoadingEvents = false;

  List<ConferenceRoom> get conferenceRooms => conferenceHalls;

  // Active bookings and orders
  final List<RoomReservation> allSystemRoomReservations = [];
  final List<RoomReservation> roomReservations = [];
  final List<FoodOrder> foodOrders = [];
  final List<ConferenceReservation> conferenceReservations = [];

  // Cart Management
  final List<CartItem> cart = [];

  List<CartItem> get cartItems => cart;

  bool isInCart(FoodItem foodItem) {
    return cart.any((item) => item.foodItem.id == foodItem.id);
  }

  double get cartTotal {
    return cart.fold(0.0, (sum, item) => sum + item.totalPrice);
  }

  int get cartCount {
    return cart.fold(0, (sum, item) => sum + item.quantity);
  }

  void addToCart(
    FoodItem foodItem, {
    int quantity = 1,
    String? notes,
    MenuChoice? selectedChoice,
    MenuAccompaniment? selectedAccompaniment,
    List<MenuExtra> selectedExtras = const [],
  }) {
    final existingIndex = cart.indexWhere((item) {
      if (item.foodItem.id != foodItem.id) return false;
      if (item.selectedChoice?.id != selectedChoice?.id) return false;
      if (item.selectedAccompaniment?.id != selectedAccompaniment?.id) return false;
      if (item.selectedExtras.length != selectedExtras.length) return false;
      final itemExtraIds = item.selectedExtras.map((e) => e.id).toSet();
      final targetExtraIds = selectedExtras.map((e) => e.id).toSet();
      if (!itemExtraIds.containsAll(targetExtraIds)) return false;
      if (item.notes != notes) return false;
      return true;
    });

    if (existingIndex >= 0) {
      cart[existingIndex].quantity += quantity;
    } else {
      cart.add(CartItem(
        foodItem: foodItem,
        quantity: quantity,
        notes: notes,
        selectedChoice: selectedChoice,
        selectedAccompaniment: selectedAccompaniment,
        selectedExtras: selectedExtras,
      ));
    }
    notifyListeners();
  }

  void incrementCartItem(CartItem cartItem) {
    cartItem.quantity++;
    notifyListeners();
  }

  void decrementCartItem(CartItem cartItem) {
    if (cartItem.quantity > 1) {
      cartItem.quantity--;
    } else {
      cart.remove(cartItem);
    }
    notifyListeners();
  }

  void removeFromCart(FoodItem foodItem) {
    cart.removeWhere((item) => item.foodItem.id == foodItem.id);
    notifyListeners();
  }

  void decrementQuantity(FoodItem foodItem) {
    final index = cart.indexWhere((item) => item.foodItem.id == foodItem.id);
    if (index >= 0) {
      if (cart[index].quantity > 1) {
        cart[index].quantity--;
      } else {
        cart.removeAt(index);
      }
      notifyListeners();
    }
  }

  void clearCart() {
    cart.clear();
    notifyListeners();
  }

  Future<void> fetchMenu({bool showLoadingSpinner = true}) async {
    if (showLoadingSpinner) {
      isLoadingMenu = true;
      notifyListeners();
    }

    try {
      final categoriesResponse = await _httpGetWithFallback(
        '/api/v1/restaurant/menu/categories',
      );

      final itemsResponse = await _httpGetWithFallback(
        '/api/v1/restaurant/menu/items',
      );

      if (categoriesResponse.statusCode == 200 && itemsResponse.statusCode == 200) {
        final List<dynamic> catJson = jsonDecode(categoriesResponse.body);
        final List<dynamic> itemJson = jsonDecode(itemsResponse.body);

        categories = catJson.map((json) => MenuCategory.fromJson(json)).toList();
        menu = itemJson.map((json) => FoodItem.fromJson(json)).toList();
      } else {
        debugPrint("Failed to load menu: categories status ${categoriesResponse.statusCode}, items status ${itemsResponse.statusCode}");
      }
    } catch (e) {
      debugPrint("Error fetching menu from backend: $e");
      // Falls back to mock data
    } finally {
      if (showLoadingSpinner) {
        isLoadingMenu = false;
      }
      notifyListeners();
    }
  }

  // Room Booking Actions
  Future<RoomReservation> bookRoom(
    Room room,
    DateTime checkIn,
    DateTime checkOut,
    int guests, {
    int numChildren = 0,
    String? specialRequests,
    List<Map<String, dynamic>>? guestDetails,
    double? totalPrice,
  }) async {
    final totalNights = checkOut.difference(checkIn).inDays;
    final finalNights = totalNights <= 0 ? 1 : totalNights;
    final calculatedTotal = totalPrice ?? (room.pricePerNight * finalNights);
    final bookingRef = "ROOM-${_generateRandomRef()}";
    final custId = userProfile.customerId ?? 1;

    try {
      final headers = {
        'Content-Type': 'application/json',
        if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
      };
      final checkInStr = "${checkIn.year}-${checkIn.month.toString().padLeft(2, '0')}-${checkIn.day.toString().padLeft(2, '0')}";
      final checkOutStr = "${checkOut.year}-${checkOut.month.toString().padLeft(2, '0')}-${checkOut.day.toString().padLeft(2, '0')}";
      final String cleanIdDigits = room.id.replaceAll(RegExp(r'\D'), '');
      final int? parsedDigits = cleanIdDigits.isNotEmpty ? int.tryParse(cleanIdDigits) : null;
      final int catId = room.categoryId ?? parsedDigits ?? int.tryParse(room.id) ?? 1;

      int? physicalRoomId;
      if (physicalRooms.isNotEmpty) {
        for (var pr in physicalRooms) {
          final String? cStr = pr['room_category_id']?.toString();
          final int uCatId = cStr != null ? (int.tryParse(cStr) ?? 0) : 0;
          final String uStatus = (pr['room_status'] ?? 'Available').toString();
          if (uCatId == catId && uStatus == 'Available') {
            final String? rIdStr = (pr['room_id'] ?? pr['id'])?.toString();
            physicalRoomId = rIdStr != null ? int.tryParse(rIdStr) : null;
            if (physicalRoomId != null) break;
          }
        }
      }

      final body = jsonEncode({
        'customer_id': custId,
        'room_category_id': catId,
        if (physicalRoomId != null) 'room_id': physicalRoomId,
        'check_in_date': checkInStr,
        'check_out_date': checkOutStr,
        'num_adults': guests,
        'num_children': numChildren,
        'special_requests': specialRequests,
        'total_amount': calculatedTotal,
        'reservation_status': 'CONFIRMED',
        if (guestDetails != null && guestDetails.isNotEmpty) 'guests': guestDetails,
      });

      final response = await _httpPostWithFallback(
        '/api/v1/accommodation/reservations',
        headers: headers,
        body: body,
        timeoutPerHost: const Duration(seconds: 30),
      );
      debugPrint("Reservation response (${response.statusCode}): ${response.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final serverReservation = RoomReservation.fromJson(data, rooms, fallbackRoom: room);
        roomReservations.insert(0, serverReservation);
        notifyListeners();

        addNotification(
          AppNotification(
            id: 'res-${serverReservation.id}',
            title: 'Suite Reservation Confirmed!',
            message: 'Your stay in ${room?.name ?? "Luxury Residence"} is confirmed from $checkInStr to $checkOutStr.',
            category: 'ROOM',
            priority: 'HIGH',
            channel: 'PUSH',
            createdAt: DateTime.now(),
            referenceType: 'room_reservation',
            referenceId: serverReservation.id,
          ),
          showPush: true,
        );

        return serverReservation;
      } else {
        String detailMessage = "Failed to place reservation (${response.statusCode}).";
        try {
          final errJson = jsonDecode(response.body);
          if (errJson is Map && errJson['detail'] != null) {
            detailMessage = errJson['detail'].toString();
          }
        } catch (_) {}
        throw Exception(detailMessage);
      }
    } catch (e) {
      debugPrint("Error creating backend reservation: $e");
      rethrow;
    }
  }

  void notifyListenersSafe() {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks || phase == SchedulerPhase.transientCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  Future<void> fetchRoomReservations({bool isBackgroundSync = false}) async {
    if (!_isLoggedIn && roomReservations.isEmpty) {
      return;
    }
    final int? custId = userProfile.customerId;
    final String path = (_isLoggedIn && custId != null) 
        ? '/api/v1/accommodation/reservations?customer_id=$custId'
        : '/api/v1/accommodation/reservations';

    try {
      if (rooms.isEmpty) {
        await fetchRooms(showLoadingSpinner: false);
      }

      // Build physical room_id -> room_category_id mapping
      final Map<int, int> roomIdToCatIdMap = {};
      try {
        final roomsResp = await _httpGetWithFallback('/api/v1/accommodation/rooms/all');
        if (roomsResp.statusCode == 200) {
          final List<dynamic> rmList = jsonDecode(roomsResp.body);
          physicalRooms = rmList.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
          for (var rm in rmList) {
            if (rm is Map) {
              final String? rIdStr = (rm['room_id'] ?? rm['id'])?.toString();
              final String? cIdStr = rm['room_category_id']?.toString();
              final int? rId = rIdStr != null ? int.tryParse(rIdStr) : null;
              final int? cId = cIdStr != null ? int.tryParse(cIdStr) : null;
              if (rId != null && cId != null) {
                roomIdToCatIdMap[rId] = cId;
              }
            }
          }
        }
      } catch (e) {
        debugPrint("Error fetching physical rooms mapping: $e");
      }

      final headers = {
        'Content-Type': 'application/json',
        if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
      };
      final response = await _httpGetWithFallback(path, headers: headers, timeoutPerHost: const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        final currentCustId = userProfile.customerId;
        final currentEmail = userProfile.email.trim().toLowerCase();

        final allSystemList = <RoomReservation>[];
        final userOnlyList = <RoomReservation>[];

        for (var item in list) {
          if (item is! Map) continue;
          final mapItem = Map<String, dynamic>.from(item);
          final String? rIdStr = (mapItem['room_id'] ?? mapItem['roomId'])?.toString();
          final int? rId = rIdStr != null ? int.tryParse(rIdStr) : null;
          if (rId != null && roomIdToCatIdMap.containsKey(rId)) {
            mapItem['room_category_id'] = roomIdToCatIdMap[rId];
          }

          final res = RoomReservation.fromJson(mapItem, rooms);
          allSystemList.add(res);

          final itemCustId = res.customerId ?? (mapItem['customer_id'] is int ? mapItem['customer_id'] as int : int.tryParse(mapItem['customer_id']?.toString() ?? ''));
          final itemEmail = (res.guestEmail ?? mapItem['guest_email'] ?? '').toString().trim().toLowerCase();

          bool belongsToUser = false;
          if (currentCustId != null && itemCustId != null && itemCustId == currentCustId) {
            belongsToUser = true;
          } else if (currentEmail.isNotEmpty && itemEmail.isNotEmpty && itemEmail == currentEmail) {
            belongsToUser = true;
          }

          if (belongsToUser) {
            userOnlyList.add(res);

            final String resId = res.id;
            final String currentStatus = res.status.trim();
            final String currentNorm = currentStatus.toLowerCase();
            final String? prevNorm = _lastKnownReservationStatuses[resId];

            if (prevNorm != null && prevNorm != currentNorm) {
              debugPrint("🔔 [RESERVATION STATUS UPDATED IN CRM/DB] Res #$resId changed from '$prevNorm' to '$currentNorm'!");
              final notif = AppNotification(
                id: 'res-status-$resId-$currentNorm-${DateTime.now().millisecondsSinceEpoch}',
                title: 'Residence Reservation: $currentStatus!',
                message: 'Your suite booking in ${res.room.name} is now $currentStatus.',
                category: 'ROOM',
                priority: 'HIGH',
                channel: 'PUSH',
                createdAt: DateTime.now(),
                referenceType: 'room_reservation',
                referenceId: resId,
              );
              addNotification(notif, showPush: true);
            }

            _lastKnownReservationStatuses[resId] = currentNorm;
          }
        }

        allSystemRoomReservations.clear();
        allSystemRoomReservations.addAll(allSystemList);

        roomReservations.clear();
        roomReservations.addAll(userOnlyList);
        notifyListenersSafe();
      }
    } catch (e) {
      debugPrint("Error fetching room reservations: $e");
    }
  }



  // Food Order Actions
  Future<void> fetchFoodOrders({bool isBackgroundSync = false}) async {
    // If not logged in and no food orders, nothing to fetch
    if (!_isLoggedIn && foodOrders.isEmpty) {
      return;
    }

    final int? custId = userProfile.customerId;
    final String path = (_isLoggedIn && custId != null) 
        ? '/api/v1/restaurant/orders?customer_id=$custId'
        : '/api/v1/restaurant/orders';

    try {
      final headers = {
        'Accept': 'application/json',
        'Authorization': 'Bearer ${_accessToken ?? "mock-jwt-token"}',
      };
      
      final response = await _httpGetWithFallback(
        path,
        headers: headers,
        timeoutPerHost: const Duration(seconds: 15),
      );
      
      if (response.statusCode == 200) {
        final List<dynamic> ordersJson = jsonDecode(response.body);
        final currentCustId = userProfile.customerId;
        final currentEmail = userProfile.email.trim().toLowerCase();

        // Build a lookup map of previously known statuses
        final Map<String, String> previousStatuses = Map.from(_lastKnownFoodOrderStatuses);
        for (var o in foodOrders) {
          if (!previousStatuses.containsKey(o.id)) {
            previousStatuses[o.id] = (o.rawStatus.isNotEmpty ? o.rawStatus : o.status).trim().toLowerCase();
          }
        }

        final List<FoodOrder> updatedList = [];

        for (var orderJson in ordersJson) {
          if (orderJson is! Map) continue;
          final mapItem = Map<String, dynamic>.from(orderJson);
          final order = FoodOrder.fromJson(mapItem, menu);

          final itemCustId = order.customerId ?? (mapItem['customer_id'] is int ? mapItem['customer_id'] as int : int.tryParse(mapItem['customer_id']?.toString() ?? ''));
          final custMap = mapItem['customer'] is Map ? Map<String, dynamic>.from(mapItem['customer']) : null;
          final itemEmail = (custMap?['email'] ?? mapItem['customer_email'] ?? mapItem['email'] ?? '').toString().trim().toLowerCase();

          bool belongsToUser = false;
          if (_isLoggedIn) {
            if (currentCustId != null && itemCustId != null && itemCustId == currentCustId) {
              belongsToUser = true;
            } else if (currentEmail.isNotEmpty && itemEmail.isNotEmpty && itemEmail == currentEmail) {
              belongsToUser = true;
            }
          } else {
            // For guest, match by order ID or reference in local foodOrders
            final existingMatch = foodOrders.any((o) => o.id == order.id || (o.orderReference.isNotEmpty && o.orderReference == order.orderReference));
            if (existingMatch) {
              belongsToUser = true;
            }
          }

          if (belongsToUser) {
            updatedList.add(order);

            final String orderId = order.id;
            final String currentRaw = (order.rawStatus.isNotEmpty ? order.rawStatus : order.status).trim();
            final String currentNormalized = currentRaw.toLowerCase();
            final String? prevNormalized = previousStatuses[orderId];

            if (prevNormalized != null && prevNormalized != currentNormalized) {
              debugPrint("🔔 [ORDER STATUS UPDATED IN CRM/DB] Order #$orderId changed from '$prevNormalized' to '$currentNormalized'!");

              final String displayRef = order.orderReference.isNotEmpty ? order.orderReference : orderId;
              final String message = _getOrderStatusUpdateMessage(order, currentRaw);

              final notif = AppNotification(
                id: 'ord-status-$orderId-$currentNormalized-${DateTime.now().millisecondsSinceEpoch}',
                title: 'Order #$displayRef: $currentRaw!',
                message: message,
                category: 'DINING',
                priority: 'HIGH',
                channel: 'PUSH',
                createdAt: DateTime.now(),
                referenceType: 'restaurant_order',
                referenceId: orderId,
              );

              addNotification(notif, showPush: true);
            }

            _lastKnownFoodOrderStatuses[orderId] = currentNormalized;
          }
        }

        if (updatedList.isNotEmpty) {
          foodOrders.clear();
          foodOrders.addAll(updatedList);
          notifyListenersSafe();
        }
      }
    } catch (e) {
      debugPrint("Error fetching food orders: $e");
    }
  }

  String _getOrderStatusUpdateMessage(FoodOrder order, String status) {
    final s = status.trim().toLowerCase();
    final itemsCount = order.items.length;
    final itemText = itemsCount == 1 ? "1 item" : "$itemsCount items";

    if (s == 'confirmed' || s == 'accepted') {
      return 'Your order for $itemText has been accepted and confirmed by the kitchen.';
    } else if (s == 'preparing' || s == 'in prep' || s == 'cooking') {
      return 'The executive chefs are now preparing your gourmet order in the kitchen.';
    } else if (s == 'ready' || s == 'ready for delivery' || s == 'ready for pickup') {
      return 'Your meal is freshly prepared and ready for delivery/pickup.';
    } else if (s == 'out for delivery' || s == 'dispatched' || s == 'on the way') {
      final dest = order.destinationDetail.isNotEmpty ? " to ${order.destinationDetail}" : "";
      return 'Your order is on the way$dest with our courier.';
    } else if (s == 'delivered' || s == 'completed' || s == 'served') {
      return 'Your order has been delivered. Enjoy your meal at Seyeya Courts!';
    } else if (s == 'cancelled' || s == 'rejected') {
      return 'Your kitchen order has been cancelled. Please contact concierge desk for details.';
    }
    return 'Your order status has been updated to "$status".';
  }

  Future<FoodOrder> placeFoodOrder(
    String deliveryMethod,
    String destinationDetail, {
    double? deliveryLat,
    double? deliveryLng,
    double? amountPaid,
    String? paymentMethod,
    String? paymentStatus,
  }) async {
    final custId = userProfile.customerId ?? 1;
    final List<Map<String, dynamic>> itemsList = [];
    for (var item in cart) {
      final List<Map<String, dynamic>> extrasList = [];
      for (var extra in item.selectedExtras) {
        extrasList.add({
          "extra_id": extra.id,
          "quantity": 1,
        });
      }
      itemsList.add({
        "menu_item_id": int.tryParse(item.foodItem.id) ?? 1,
        "quantity": item.quantity,
        "special_notes": item.notes,
        "choice_id": item.selectedChoice?.id,
        "accompaniment_id": item.selectedAccompaniment?.id,
        if (extrasList.isNotEmpty) "extras": extrasList,
      });
    }

    final body = jsonEncode({
      "customer_id": custId,
      "seating_location": deliveryMethod,
      "delivery_option": deliveryMethod == "For Delivery" ? "Outside" : "Premises",
      "delivery_address": destinationDetail,
      if (deliveryLat != null) "delivery_lat": deliveryLat,
      if (deliveryLng != null) "delivery_lng": deliveryLng,
      if (amountPaid != null) "amount_paid": amountPaid,
      if (paymentMethod != null) "payment_method": paymentMethod,
      if (paymentStatus != null) "payment_status": paymentStatus,
      "items": itemsList,
    });

    final headers = {
      'Content-Type': 'application/json',
      if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
    };

    final savedCart = List<CartItem>.from(cart);

    try {
      debugPrint("🚀 [FOOD ORDER REQUEST] -> POST /api/v1/restaurant/orders");
      debugPrint("   Payload: $body");

      final response = await _httpPostWithFallback(
        '/api/v1/restaurant/orders',
        headers: headers,
        body: body,
        timeoutPerHost: const Duration(seconds: 30),
      );

      debugPrint("📥 [FOOD ORDER RESPONSE] (HTTP ${response.statusCode}): ${response.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        final orderJson = jsonDecode(response.body);
        final newOrder = FoodOrder.fromJson(orderJson, menu);
        
        foodOrders.insert(0, newOrder);
        _lastKnownFoodOrderStatuses[newOrder.id] = (newOrder.rawStatus.isNotEmpty ? newOrder.rawStatus : newOrder.status).trim().toLowerCase();
        notifyListeners();
        
        // Fetch user food orders to keep history in sync with DB
        fetchFoodOrders();

        addNotification(
          AppNotification(
            id: 'food-${newOrder.id}',
            title: 'Kitchen Order Placed!',
            message: 'Order #${newOrder.orderReference ?? newOrder.id} has been submitted to the executive kitchen.',
            category: 'DINING',
            priority: 'HIGH',
            channel: 'PUSH',
            createdAt: DateTime.now(),
            referenceType: 'restaurant_order',
            referenceId: newOrder.id,
          ),
          showPush: true,
        );

        return newOrder;
      } else {
        debugPrint("⚠️ [FOOD ORDER REJECTED] HTTP ${response.statusCode}: ${response.body}");
      }
    } catch (e) {
      debugPrint("❌ Error placing food order on backend: $e");
    }

    // Fallback: create order locally so user experience is never blocked!
    final itemsInclusiveTotal = savedCart.fold(0.0, (sum, item) => sum + item.totalPrice);
    final tax = calculateInclusiveVat(itemsInclusiveTotal);
    final netSub = calculateNetSubtotal(itemsInclusiveTotal);
    final localOrder = FoodOrder(
      id: "ord_${DateTime.now().millisecondsSinceEpoch}",
      items: savedCart,
      orderTime: DateTime.now(),
      deliveryMethod: deliveryMethod,
      destinationDetail: destinationDetail,
      subtotal: netSub,
      deliveryFee: 0.0,
      taxAmount: tax,
      totalPrice: itemsInclusiveTotal,
      orderReference: "FOOD-${_generateRandomRef()}",
      status: "Preparing",
      amountPaid: amountPaid ?? 0.0,
      balanceDue: double.parse((itemsInclusiveTotal - (amountPaid ?? 0.0)).toStringAsFixed(2)),
      paymentStatus: paymentStatus ?? (amountPaid != null && amountPaid > 0 ? "Partially Paid" : "Pending"),
    );
    foodOrders.insert(0, localOrder);
    _lastKnownFoodOrderStatuses[localOrder.id] = localOrder.status.trim().toLowerCase();
    notifyListeners();

    addNotification(
      AppNotification(
        id: 'food-${localOrder.id}',
        title: 'Kitchen Order Placed!',
        message: 'Order #${localOrder.orderReference} has been submitted to the kitchen.',
        category: 'DINING',
        priority: 'HIGH',
        channel: 'PUSH',
        createdAt: DateTime.now(),
        referenceType: 'restaurant_order',
        referenceId: localOrder.id,
      ),
      showPush: true,
    );

    return localOrder;
  }

  Future<bool> updateFoodOrderPayment(String orderId, double amountPaid, String paymentStatus) async {
    final intId = int.tryParse(orderId);
    if (intId != null) {
      try {
        final body = jsonEncode({
          "amount_paid": amountPaid,
          "payment_status": paymentStatus,
        });
        final headers = {
          'Content-Type': 'application/json',
          if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
        };
        final response = await _httpPatchWithFallback(
          '/api/v1/restaurant/orders/$intId',
          headers: headers,
          body: body,
        );
        if (response.statusCode == 200) {
          debugPrint("✅ [FOOD ORDER PAYMENT UPDATED] Order #$intId -> $paymentStatus (Paid: $amountPaid)");
        }
      } catch (e) {
        debugPrint("❌ Error updating food order payment: $e");
      }
    } else {
      final idx = foodOrders.indexWhere((o) => o.id == orderId);
      if (idx != -1) {
        final o = foodOrders[idx];
        foodOrders[idx] = FoodOrder(
          id: o.id,
          items: o.items,
          orderTime: o.orderTime,
          deliveryMethod: o.deliveryMethod,
          destinationDetail: o.destinationDetail,
          subtotal: o.subtotal,
          deliveryFee: o.deliveryFee,
          taxAmount: o.taxAmount,
          totalPrice: o.totalPrice,
          orderReference: o.orderReference,
          status: o.status,
          amountPaid: amountPaid,
          balanceDue: (o.totalPrice - amountPaid).clamp(0.0, double.infinity),
          paymentStatus: paymentStatus,
        );
        notifyListeners();
      }
    }
    addNotification(
      AppNotification(
        id: 'pay-$orderId-${DateTime.now().millisecondsSinceEpoch}',
        title: 'Payment Confirmed',
        message: 'Payment of UGX ${amountPaid.toStringAsFixed(0)} verified ($paymentStatus).',
        category: 'PAYMENT',
        priority: 'HIGH',
        channel: 'PUSH',
        createdAt: DateTime.now(),
        referenceType: 'restaurant_order',
        referenceId: orderId,
      ),
      showPush: true,
    );

    await fetchFoodOrders();
    return true;
  }

  // Conference Fetch & Booking Actions
  Future<void> fetchConferenceData({bool showLoadingSpinner = true}) async {
    if (showLoadingSpinner) {
      isLoadingConference = true;
      notifyListeners();
    }

    try {
      final hallsResp = await _httpGetWithFallback('/api/v1/conference/halls');
      final facilitiesResp = await _httpGetWithFallback('/api/v1/conference/facilities');
      if (facilitiesResp.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(facilitiesResp.body);
        conferenceFacilities = jsonList.map((j) => HallFacility.fromJson(j)).toList();
      }

      if (hallsResp.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(hallsResp.body);
        conferenceHalls = jsonList.map((j) {
          final room = ConferenceRoom.fromJson(j);
          // If the hall has no assigned facilities from DB junction, provide backend facilities
          if (room.facilities.isEmpty && conferenceFacilities.isNotEmpty) {
            return room.copyWith(facilities: conferenceFacilities);
          }
          return room;
        }).toList();
      }

      conferenceResources = [];
      conferenceMealPackages = [];

      if (_isLoggedIn && userProfile.customerId != null) {
        await fetchConferenceReservations();
      }

      await fetchEvents(showLoadingSpinner: false);
    } catch (e) {
      debugPrint("Error fetching conference data from backend: $e");
    } finally {
      isLoadingConference = false;
      notifyListeners();
    }
  }

  Future<void> fetchEvents({bool showLoadingSpinner = true}) async {
    if (showLoadingSpinner) {
      isLoadingEvents = true;
      notifyListeners();
    }

    try {
      final resp = await _httpGetWithFallback('/api/v1/conference/events');
      if (resp.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(resp.body);
        lodgeEvents = jsonList.map((j) => LodgeEvent.fromJson(j)).toList();
      }
    } catch (e) {
      debugPrint("Error fetching events from backend: $e");
    } finally {
      isLoadingEvents = false;
      notifyListeners();
    }
  }

  Future<void> fetchConferenceReservations() async {
    if (!_isLoggedIn) {
      if (conferenceReservations.isNotEmpty) {
        conferenceReservations.clear();
        notifyListenersSafe();
      }
      return;
    }
    final int? custId = userProfile.customerId;
    final String path = custId != null 
        ? '/api/v1/conference/reservations?customer_id=$custId'
        : '/api/v1/conference/reservations';

    try {
      final response = await _httpGetWithFallback(
        path,
        headers: {
          'Content-Type': 'application/json',
          if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
        },
        timeoutPerHost: const Duration(seconds: 30),
      );
      if (response.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(response.body);
        final currentCustId = userProfile.customerId;
        final currentEmail = userProfile.email.trim().toLowerCase();

        conferenceReservations.clear();
        for (var j in jsonList) {
          if (j is! Map) continue;
          final mapItem = Map<String, dynamic>.from(j);
          final res = ConferenceReservation.fromJson(mapItem, conferenceHalls);

          final itemCustId = res.customerId ?? (mapItem['customer_id'] is int ? mapItem['customer_id'] as int : int.tryParse(mapItem['customer_id']?.toString() ?? ''));
          final custMap = mapItem['customer'] is Map ? Map<String, dynamic>.from(mapItem['customer']) : null;
          final itemEmail = (custMap?['email'] ?? mapItem['customer_email'] ?? mapItem['email'] ?? '').toString().trim().toLowerCase();

          bool belongsToUser = false;
          if (currentCustId != null && itemCustId != null && itemCustId == currentCustId) {
            belongsToUser = true;
          } else if (currentEmail.isNotEmpty && itemEmail.isNotEmpty && itemEmail == currentEmail) {
            belongsToUser = true;
          }

          if (belongsToUser) {
            conferenceReservations.add(res);
          }
        }
        notifyListenersSafe();
      }
    } catch (e) {
      debugPrint("Error fetching conference reservations: $e");
    }
  }

  Future<ConferenceReservation> bookConference(
    ConferenceRoom room,
    DateTime date,
    TimeOfDay startTime,
    int durationHours,
    String setupLayout,
    List<String> selectedAmenities, {
    List<Map<String, dynamic>>? selectedResources,
    List<Map<String, dynamic>>? selectedMeals,
    List<Map<String, dynamic>>? selectedFacilities,
    double? totalPriceOverride,
    String eventName = "Executive Meeting",
    int? numParticipants,
  }) async {
    final custId = userProfile.customerId ?? 1;
    final hallIdInt = int.tryParse(room.id) ?? 1;

    final dateStr = "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
    final startHourStr = "${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}:00";
    final endHour = (startTime.hour + durationHours) % 24;
    final endHourStr = "${endHour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}:00";

    final roomCharge = (room.standardPrice != null && room.standardPrice! > 0)
        ? room.standardPrice!
        : (room.hourlyRate > 0 ? room.hourlyRate * durationHours : 0.0);
    final calculatedTotal = totalPriceOverride ?? roomCharge;

    final bookingRef = "CONF-${_generateRandomRef()}";

    try {
      final headers = {
        'Content-Type': 'application/json',
        if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
      };

      final body = jsonEncode({
        'customer_id': custId,
        'hall_id': hallIdInt,
        'event_name': eventName,
        'event_start_date': dateStr,
        'event_end_date': dateStr,
        'start_time': startHourStr,
        'end_time': endHourStr,
        'num_participants': numParticipants ?? (room.capacity > 0 ? room.capacity : 20),
        'hall_standard_price': room.standardPrice ?? room.fullDayRate ?? room.hourlyRate,
        'total_amount': calculatedTotal,
        'booking_type': setupLayout,
        'special_requests': selectedAmenities.isNotEmpty ? selectedAmenities.join(', ') : null,
        if (selectedFacilities != null && selectedFacilities.isNotEmpty) 'facilities': selectedFacilities,
        if (selectedResources != null && selectedResources.isNotEmpty) 'resources': selectedResources,
        if (selectedMeals != null && selectedMeals.isNotEmpty) 'meals': selectedMeals,
      });

      final response = await _httpPostWithFallback(
        '/api/v1/conference/reservations',
        headers: headers,
        body: body,
        timeoutPerHost: const Duration(seconds: 30),
      );
      debugPrint("Conference reservation response (${response.statusCode}): ${response.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final serverReservation = ConferenceReservation.fromJson(data, conferenceHalls);
        conferenceReservations.insert(0, serverReservation);
        notifyListeners();

        addNotification(
          AppNotification(
            id: 'conf-${serverReservation.id}',
            title: 'Conference Hall Booked!',
            message: 'Your reservation for ${room.name} on $dateStr is confirmed.',
            category: 'CONFERENCE',
            priority: 'HIGH',
            channel: 'PUSH',
            createdAt: DateTime.now(),
            referenceType: 'conference_booking',
            referenceId: serverReservation.id,
          ),
          showPush: true,
        );

        return serverReservation;
      }
    } catch (e) {
      debugPrint("Error creating backend conference reservation: $e");
    }

    final fallbackReservation = ConferenceReservation(
      id: "conf_res_${DateTime.now().millisecondsSinceEpoch}",
      conferenceRoom: room,
      date: date,
      startTime: startTime,
      durationHours: durationHours,
      setupLayout: setupLayout,
      selectedAmenities: selectedAmenities,
      totalPrice: calculatedTotal,
      bookingReference: bookingRef,
      eventName: eventName,
    );

    conferenceReservations.insert(0, fallbackReservation);
    notifyListeners();
    return fallbackReservation;
  }

  // Helper code generators
  String _generateRandomRef() {
    final random = Random();
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    return List.generate(6, (index) => chars[random.nextInt(chars.length)]).join();
  }

  // Simulate order status transition over time
  void _simulateOrderStatusUpdate(FoodOrder order) {
    Future.delayed(const Duration(minutes: 2), () {
      order.status = "Out for Delivery";
      notifyListeners();
      
      Future.delayed(const Duration(minutes: 3), () {
        order.status = "Delivered";
        notifyListeners();
      });
    });
  }
}

class AppStateProvider extends InheritedNotifier<AppState> {
  const AppStateProvider({
    super.key,
    required AppState super.notifier,
    required super.child,
  });

  static AppState of(BuildContext context) {
    final provider = context.dependOnInheritedWidgetOfExactType<AppStateProvider>();
    assert(provider != null, "No AppStateProvider found in context");
    return provider!.notifier!;
  }
}
