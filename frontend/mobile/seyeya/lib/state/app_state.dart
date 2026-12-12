import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kDebugMode, kIsWeb;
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
import '../services/session_storage.dart';
import '../services/booking_payload_builder.dart';
import '../widgets/notification_center_sheet.dart';
import '../theme/hotel_theme.dart';

const String _configuredApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://139.59.134.181',
);
String _activeApiBaseUrl = '';

const String _genericConnectionErrorMessage =
    'Unable to connect right now. Please check your internet connection and try again.';

/// Sanitizes raw backend error details so internal SQL / SQLAlchemy / stack trace
/// strings are never exposed in the mobile UI, while preserving user-facing validation errors.
String _sanitizeBackendErrorDetail(String? raw, String fallback) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) return fallback;
  final lower = text.toLowerCase();
  if (lower.contains('sqlalchemy') ||
      lower.contains('asyncpg') ||
      lower.contains('psycopg') ||
      lower.contains('infailedsqltransactionerror') ||
      lower.contains('current transaction is aborted') ||
      lower.contains('[sql:') ||
      lower.contains('[parameters:') ||
      lower.contains('traceback (most recent call last)') ||
      lower.contains('select ') ||
      lower.contains('insert into ') ||
      lower.contains('update ') && lower.contains(' where ')) {
    return fallback;
  }
  return text;
}

List<String> get _candidateBaseUrls {
  final List<String> list = [];
  final cleanedActive = _activeApiBaseUrl.trim().replaceAll(RegExp(r'/$'), '');
  if (cleanedActive.isNotEmpty) {
    list.add(cleanedActive.replaceAll('localhost', '127.0.0.1'));
  }

  final configured = _configuredApiBaseUrl.trim().replaceAll(RegExp(r'/$'), '');
  if (configured.isNotEmpty) {
    list.add(configured);
  }

  // Local development fallbacks are restricted to debug builds only.
  if (kDebugMode) {
    if (kIsWeb) {
      list.add('http://127.0.0.1:8000');
      final webHost = Uri.base.host.isNotEmpty
          ? Uri.base.host.replaceAll('localhost', '127.0.0.1')
          : '127.0.0.1';
      if (webHost != '127.0.0.1') {
        list.add('http://$webHost:8000');
      }
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      list.add('http://10.0.2.2:8000');
      list.add('http://127.0.0.1:8000');
    } else {
      list.add('http://127.0.0.1:8000');
    }
  }
  return list.toSet().toList();
}

String get _apiBaseUrl {
  if (_activeApiBaseUrl.trim().isNotEmpty) {
    return _activeApiBaseUrl
        .trim()
        .replaceAll(RegExp(r'/$'), '')
        .replaceAll('localhost', '127.0.0.1');
  }
  return _candidateBaseUrls.first;
}

Future<http.Response> _httpGetWithFallback(
  String path, {
  Map<String, String>? headers,
  Duration timeoutPerHost = const Duration(seconds: 35),
}) async {
  final candidates = _candidateBaseUrls;

  for (final host in candidates) {
    try {
      final url = Uri.parse('$host$path');
      final response = await http.get(url, headers: headers).timeout(timeoutPerHost);
      _activeApiBaseUrl = host.replaceAll('localhost', '127.0.0.1');
      return response;
    } catch (_) {
      if (kDebugMode) {
        debugPrint('Request failed for GET $path');
      }
    }
  }

  throw Exception(_genericConnectionErrorMessage);
}

Future<http.Response> _httpPostWithFallback(
  String path, {
  Map<String, String>? headers,
  Object? body,
  Duration timeoutPerHost = const Duration(seconds: 35),
}) async {
  final candidates = _candidateBaseUrls;

  final reqHeaders = <String, String>{
    if (body is String || body is Map) 'Content-Type': 'application/json',
    ...?headers,
  };
  final reqBody = (body is Map && body is! Map<String, String>) ? jsonEncode(body) : body;

  for (final host in candidates) {
    try {
      final url = Uri.parse('$host$path');
      final response = await http.post(url, headers: reqHeaders, body: reqBody).timeout(timeoutPerHost);
      _activeApiBaseUrl = host.replaceAll('localhost', '127.0.0.1');
      return response;
    } catch (_) {
      if (kDebugMode) {
        debugPrint('Request failed for POST $path');
      }
    }
  }

  throw Exception(_genericConnectionErrorMessage);
}

Future<http.Response> _httpPatchWithFallback(
  String path, {
  Map<String, String>? headers,
  Object? body,
  Duration timeoutPerHost = const Duration(seconds: 35),
}) async {
  final candidates = _candidateBaseUrls;

  for (final host in candidates) {
    try {
      final url = Uri.parse('$host$path');
      final response = await http.patch(url, headers: headers, body: body).timeout(timeoutPerHost);
      _activeApiBaseUrl = host.replaceAll('localhost', '127.0.0.1');
      return response;
    } catch (_) {
      if (kDebugMode) {
        debugPrint('Request failed for PATCH $path');
      }
    }
  }

  throw Exception(_genericConnectionErrorMessage);
}

Future<http.Response> _httpDeleteWithFallback(
  String path, {
  Map<String, String>? headers,
  Duration timeoutPerHost = const Duration(seconds: 35),
}) async {
  final candidates = _candidateBaseUrls;

  for (final host in candidates) {
    try {
      final url = Uri.parse('$host$path');
      final response = await http.delete(url, headers: headers).timeout(timeoutPerHost);
      _activeApiBaseUrl = host.replaceAll('localhost', '127.0.0.1');
      return response;
    } catch (_) {
      if (kDebugMode) {
        debugPrint('Request failed for DELETE $path');
      }
    }
  }

  throw Exception(_genericConnectionErrorMessage);
}

/// Sends a single non-retrying POST to the active API host.
/// Used for non-idempotent payment gateway calls (`/collect`) and status checks
/// so a slow/timed-out request NEVER retries across fallback hosts and re-sends a USSD prompt.
Future<http.Response> _httpPostSingleHost(
  String path, {
  Map<String, String>? headers,
  Object? body,
  Duration timeout = const Duration(seconds: 75),
}) async {
  final host = _apiBaseUrl;
  final reqHeaders = <String, String>{
    if (body is String || body is Map) 'Content-Type': 'application/json',
    ...?headers,
  };
  final reqBody = (body is Map && body is! Map<String, String>) ? jsonEncode(body) : body;
  final url = Uri.parse('$host$path');
  return await http.post(url, headers: reqHeaders, body: reqBody).timeout(timeout);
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
  final int? backendId;
  final String cardholderName;
  final String cardNumber;
  final String expiryDate;
  final int? expiryMonth;
  final int? expiryYear;
  final String cardType;
  final String? billingAddress;
  final bool isDefault;

  PaymentCard({
    required this.id,
    this.backendId,
    required this.cardholderName,
    required this.cardNumber,
    required this.expiryDate,
    this.expiryMonth,
    this.expiryYear,
    required this.cardType,
    this.billingAddress,
    this.isDefault = false,
  });

  factory PaymentCard.fromApiJson(Map<String, dynamic> json) {
    final int? rawId = json['id'] is int
        ? json['id'] as int
        : int.tryParse(json['id']?.toString() ?? '');
    final int? expMonth = json['expiry_month'] is int
        ? json['expiry_month'] as int
        : int.tryParse(json['expiry_month']?.toString() ?? '');
    final int? expYear = json['expiry_year'] is int
        ? json['expiry_year'] as int
        : int.tryParse(json['expiry_year']?.toString() ?? '');

    String formattedExpiry = '--/--';
    if (expMonth != null && expYear != null) {
      final mm = expMonth.toString().padLeft(2, '0');
      final yy = (expYear % 100).toString().padLeft(2, '0');
      formattedExpiry = '$mm/$yy';
    }

    final provider = (json['provider'] ?? 'Visa').toString();
    final masked = (json['masked_card_number'] ?? json['display_name'] ?? '**** **** **** ****').toString();
    final holder = (json['cardholder_name'] ?? json['nickname'] ?? json['display_name'] ?? 'Cardholder').toString();

    return PaymentCard(
      id: rawId != null ? 'pm_$rawId' : 'card_${DateTime.now().millisecondsSinceEpoch}',
      backendId: rawId,
      cardholderName: holder,
      cardNumber: masked,
      expiryDate: formattedExpiry,
      expiryMonth: expMonth,
      expiryYear: expYear,
      cardType: provider,
      billingAddress: json['billing_address']?.toString(),
      isDefault: json['is_default'] == true,
    );
  }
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
  bool _isDisposed = false;
  DateTime? _sessionSavedAt;
  DateTime? _sessionExpiresAt;
  Timer? _sessionExpiryTimer;
  Future<void>? _sessionRestoreFuture;
  bool _sessionRestored = false;

  bool get isSessionRestored => _sessionRestored;
  DateTime? get sessionExpiresAt => _sessionExpiresAt;

  AppState() {
    _initDefaultNotifications();
    _sessionRestoreFuture = _restoreSavedSession();
    fetchRooms(showLoadingSpinner: false);
    fetchMenu(showLoadingSpinner: false);
    fetchConferenceData(showLoadingSpinner: false);
    fetchDeliveryPricing();
    fetchHotelVatRate();
  }

  /// Waits for any persisted 24-hour login session to finish restoring.
  Future<void> ensureSessionRestored() async {
    await (_sessionRestoreFuture ??= _restoreSavedSession());
  }

  Future<void> _restoreSavedSession() async {
    try {
      final saved = await SessionStorage.load();
      if (_isDisposed) return;
      if (saved == null) {
        _sessionRestored = true;
        return;
      }
      // If the user already signed in manually before disk restore finished, keep the new session.
      if (_isLoggedIn && _accessToken != null && _accessToken!.isNotEmpty) {
        _sessionRestored = true;
        return;
      }

      _accessToken = saved.accessToken;
      _sessionSavedAt = saved.savedAt;
      _sessionExpiresAt = saved.expiresAt;
      userProfile = UserProfile(
        customerId: saved.customerId,
        name: saved.name,
        email: saved.email,
        phone: saved.phone,
        profilePicUrl: saved.profilePicUrl,
        gender: saved.gender,
        dateOfBirth: saved.dateOfBirth,
        nationality: saved.nationality,
        address: saved.address,
        nin: saved.nin,
        passportNumber: saved.passportNumber,
        loyaltyPoints: saved.loyaltyPoints ?? 0,
        totalSpent: saved.totalSpent,
        visitCount: saved.visitCount ?? 0,
        customerTier: saved.customerTier ?? 'Classic Member',
      );
      _isLoggedIn = true;
      _sessionRestored = true;
      _scheduleSessionExpiry(saved.remainingDuration());
      notifyListenersSafe();

      unawaited(_syncAuthenticatedUserData());
    } catch (_) {
      _sessionRestored = true;
    }
  }

  Future<void> _persistSession({bool resetExpiry = false}) async {
    if (!_isLoggedIn || _accessToken == null || _accessToken!.trim().isEmpty) {
      return;
    }
    if (resetExpiry || _sessionSavedAt == null || _sessionExpiresAt == null) {
      final nowUtc = DateTime.now().toUtc();
      _sessionSavedAt = nowUtc;
      _sessionExpiresAt = nowUtc.add(kSessionRetentionDuration);
    }

    final session = SavedSession(
      accessToken: _accessToken!,
      savedAt: _sessionSavedAt!,
      expiresAt: _sessionExpiresAt!,
      customerId: userProfile.customerId,
      name: userProfile.name,
      email: userProfile.email,
      phone: userProfile.phone,
      profilePicUrl: userProfile.profilePicUrl,
      gender: userProfile.gender,
      dateOfBirth: userProfile.dateOfBirth,
      nationality: userProfile.nationality,
      address: userProfile.address,
      nin: userProfile.nin,
      passportNumber: userProfile.passportNumber,
      loyaltyPoints: userProfile.loyaltyPoints,
      totalSpent: userProfile.totalSpent,
      visitCount: userProfile.visitCount,
      customerTier: userProfile.customerTier,
    );

    _scheduleSessionExpiry(session.remainingDuration());
    await SessionStorage.save(session);
  }

  void _scheduleSessionExpiry(Duration remaining) {
    _sessionExpiryTimer?.cancel();
    if (_isDisposed) return;
    if (remaining <= Duration.zero) {
      logout();
      return;
    }
    _sessionExpiryTimer = Timer(remaining, () {
      if (!_isDisposed && _isLoggedIn) {
        logout();
      }
    });
  }

  Future<void> _syncAuthenticatedUserData() async {
    if (_isDisposed || !_isLoggedIn || _accessToken == null) return;
    // Always resolve true customer_id from CRM profile BEFORE fetching user bookings/orders.
    await fetchUserProfile(triggerBookingsSync: false);
    if (_isDisposed || !_isLoggedIn || _accessToken == null) return;
    await _persistSession(resetExpiry: false);
    if (_isDisposed || !_isLoggedIn || _accessToken == null) return;

    unawaited(fetchFoodOrders());
    unawaited(fetchRoomReservations());
    unawaited(fetchConferenceReservations());
    unawaited(fetchGatewayPaymentMethods(showLoadingSpinner: false));
    unawaited(fetchSavedPaymentCards());
    unawaited(fetchRooms(showLoadingSpinner: false));
    unawaited(fetchNotifications());
    startLiveOrderAndNotificationSync();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _sessionExpiryTimer?.cancel();
    NotificationService.stopPeriodicSync();
    super.dispose();
  }

  void startLiveOrderAndNotificationSync() {
    if (!_isLoggedIn || _accessToken == null) return;
    NotificationService.startPeriodicSync(
      () async {
        if (_isDisposed || !_isLoggedIn || _accessToken == null) return;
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
        notifyListenersSafe();
        return activeDeliveryPricing;
      }
    } catch (_) {
      if (kDebugMode) {
        debugPrint('Fetch delivery pricing failed');
      }
    }
    return activeDeliveryPricing;
  }

  Future<Map<String, dynamic>> calculateDeliveryPricing({
    required double deliveryLat,
    required double deliveryLng,
    int maxRetries = 3,
  }) async {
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

        if (res.statusCode == 200) {
          final data = json.decode(res.body);
          if (data is Map<String, dynamic>) {
            return data;
          }
        }
      } catch (_) {
        if (kDebugMode) {
          debugPrint('Calculate delivery pricing attempt $attempt failed');
        }
      }

      if (attempt < maxRetries) {
        await Future.delayed(Duration(milliseconds: 500 * attempt));
      }
    }

    // If delivery pricing calculation fails or cannot be reached, return zero fee.
    final zeroResponse = {
      'is_deliverable': false,
      'distance_km': '0.00',
      'price_per_km': '0.00',
      'delivery_charge': '0.00',
      'message': 'Unable to calculate delivery fee right now. Please try again.',
    };
    return zeroResponse;
  }

  // Auth and Profile
  bool _isLoggedIn = false;
  bool get isLoggedIn => _isLoggedIn;

  String? _accessToken;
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
        notifyListenersSafe();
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
          notifyListenersSafe();
        } else if (_notifications.isEmpty) {
          _initDefaultNotifications();
          notifyListenersSafe();
        }
      }
    } catch (_) {
      if (_notifications.isEmpty) {
        _initDefaultNotifications();
        notifyListenersSafe();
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

  Future<void> fetchUserProfile({bool triggerBookingsSync = true}) async {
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
      if (userResponse.statusCode == 401) {
        // Backend rejected the saved token (expired or revoked)
        logout();
        return;
      }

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
        notifyListenersSafe();
        unawaited(_persistSession(resetExpiry: false));
        if (triggerBookingsSync) {
          fetchFoodOrders();
          fetchRoomReservations();
          fetchConferenceReservations();
        }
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

        // Strictly read customer_id only (never fall back to user_id, which can differ in DB)
        final int? custId = data['customer_id'] is int
            ? data['customer_id'] as int
            : int.tryParse(data['customer_id']?.toString() ?? '');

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
        _lastKnownFoodOrderStatuses.clear();
        _lastKnownReservationStatuses.clear();
        paymentCards.clear();
        roomReservations.clear();
        foodOrders.clear();
        conferenceReservations.clear();
        allSystemRoomReservations.clear();
        await _persistSession(resetExpiry: true);
        notifyListenersSafe();

        // Resolve true customer_id first, then sync strictly this user's DB records
        unawaited(_syncAuthenticatedUserData());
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
      if (kDebugMode) {
        debugPrint('Login failed');
      }
      if (e.toString().contains('SocketException') || e.toString().contains('Connection refused')) {
        throw Exception(_genericConnectionErrorMessage);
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
      if (kDebugMode) {
        debugPrint('requestEmailVerification failed');
      }
      if (e.toString().contains('SocketException') || e.toString().contains('Connection refused')) {
        throw Exception(_genericConnectionErrorMessage);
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
      if (kDebugMode) {
        debugPrint('verifyEmailCode failed');
      }
      if (e.toString().contains('SocketException') || e.toString().contains('Connection refused')) {
        throw Exception(_genericConnectionErrorMessage);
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
      if (kDebugMode) {
        debugPrint('requestPasswordReset failed');
      }
      if (e.toString().contains('SocketException') || e.toString().contains('Connection refused')) {
        throw Exception(_genericConnectionErrorMessage);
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

        // Strictly read customer_id only (never fall back to user_id, which can differ in DB)
        final int? custId = data['customer_id'] is int
            ? data['customer_id'] as int
            : int.tryParse(data['customer_id']?.toString() ?? '');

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
        _lastKnownFoodOrderStatuses.clear();
        _lastKnownReservationStatuses.clear();
        paymentCards.clear();
        roomReservations.clear();
        foodOrders.clear();
        conferenceReservations.clear();
        allSystemRoomReservations.clear();
        await _persistSession(resetExpiry: true);
        notifyListenersSafe();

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

        // Resolve true customer_id first, then sync strictly this user's DB records
        unawaited(_syncAuthenticatedUserData());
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
    _sessionExpiryTimer?.cancel();
    _sessionExpiryTimer = null;
    _sessionSavedAt = null;
    _sessionExpiresAt = null;
    _accessToken = null;
    NotificationService.stopPeriodicSync();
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
    _lastKnownFoodOrderStatuses.clear();
    _lastKnownReservationStatuses.clear();
    paymentCards.clear();
    roomReservations.clear();
    foodOrders.clear();
    conferenceReservations.clear();
    allSystemRoomReservations.clear();
    _notifications.clear();
    _initDefaultNotifications();
    unawaited(SessionStorage.clear());
    notifyListenersSafe();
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
        unawaited(_persistSession(resetExpiry: false));
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Failed to update user profile: $e");
      rethrow;
    }
  }

  bool isLoadingSavedCards = false;

  Future<List<PaymentCard>> fetchSavedPaymentCards({bool showLoading = false}) async {
    if (_accessToken == null) return paymentCards;
    if (showLoading) {
      isLoadingSavedCards = true;
      notifyListenersSafe();
    }

    try {
      final response = await _httpGetWithFallback(
        '/api/v1/payment-methods',
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $_accessToken',
        },
        timeoutPerHost: const Duration(seconds: 20),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) {
          final List<PaymentCard> remoteCards = [];
          for (final item in decoded) {
            if (item is Map) {
              final map = Map<String, dynamic>.from(item);
              final pType = (map['payment_type'] ?? '').toString().toLowerCase();
              if (pType == 'card') {
                remoteCards.add(PaymentCard.fromApiJson(map));
              }
            }
          }
          // Preserve any purely local unsynced cards alongside synced backend cards
          final localOnly = paymentCards.where((c) => c.backendId == null).toList();
          paymentCards
            ..clear()
            ..addAll(remoteCards)
            ..addAll(localOnly);
          notifyListenersSafe();
        }
      }
    } catch (e) {
      debugPrint('Fetch saved payment cards error: $e');
    } finally {
      isLoadingSavedCards = false;
      notifyListenersSafe();
    }

    return paymentCards;
  }

  Future<PaymentCard> savePaymentCard({
    required String cardholderName,
    required String cardNumber,
    required int expiryMonth,
    required int expiryYear,
    required String cvv,
    String? provider,
    String? billingAddress,
    String? nickname,
  }) async {
    final cleanedDigits = cardNumber.replaceAll(RegExp(r'\D'), '');
    final detectedProvider = (provider != null && provider.trim().isNotEmpty)
        ? (provider.toLowerCase().contains('master') ? 'Mastercard' : 'Visa')
        : detectCardBrand(cleanedDigits);
    final mm = expiryMonth.toString().padLeft(2, '0');
    final yy = (expiryYear % 100).toString().padLeft(2, '0');
    final formattedExpiry = '$mm/$yy';

    if (_accessToken != null) {
      try {
        final payload = <String, dynamic>{
          'payment_type': 'card',
          'provider': detectedProvider,
          'cardholder_name': cardholderName.trim(),
          'card_number': cleanedDigits,
          'expiry_month': expiryMonth,
          'expiry_year': expiryYear,
          'cvv': cvv.trim(),
          if (billingAddress != null && billingAddress.trim().isNotEmpty)
            'billing_address': billingAddress.trim(),
          if (nickname != null && nickname.trim().isNotEmpty)
            'nickname': nickname.trim(),
        };

        final response = await _httpPostWithFallback(
          '/api/v1/payment-methods',
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $_accessToken',
          },
          body: jsonEncode(payload),
          timeoutPerHost: const Duration(seconds: 25),
        );

        if (response.statusCode == 200 || response.statusCode == 201) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            final saved = PaymentCard.fromApiJson({
              ...decoded,
              'cardholder_name': cardholderName.trim(),
            });
            paymentCards.removeWhere((c) => c.backendId == saved.backendId);
            paymentCards.insert(0, saved);
            notifyListenersSafe();
            return saved;
          }
        } else if (response.statusCode == 409) {
          // Card already saved for this user — refresh list and return existing match
          await fetchSavedPaymentCards();
          final last4 = cleanedDigits.length >= 4
              ? cleanedDigits.substring(cleanedDigits.length - 4)
              : cleanedDigits;
          for (final existing in paymentCards) {
            if (existing.cardNumber.endsWith(last4)) {
              return existing;
            }
          }
        } else {
          final err = _extractApiErrorMessage(
            response.body,
            'Could not save card (HTTP ${response.statusCode}).',
          );
          throw Exception(err);
        }
      } catch (e) {
        debugPrint('Save payment card to backend error: $e');
        rethrow;
      }
    }

    final localCard = PaymentCard(
      id: 'card_${DateTime.now().millisecondsSinceEpoch}',
      cardholderName: cardholderName.trim(),
      cardNumber: maskCardNumber(cleanedDigits),
      expiryDate: formattedExpiry,
      expiryMonth: expiryMonth,
      expiryYear: expiryYear,
      cardType: detectedProvider,
      billingAddress: billingAddress?.trim(),
    );
    paymentCards.insert(0, localCard);
    notifyListenersSafe();
    return localCard;
  }

  void addPaymentCard(PaymentCard card) {
    paymentCards.add(card);
    notifyListeners();
  }

  Future<void> removePaymentCard(String id) async {
    PaymentCard? target;
    for (final c in paymentCards) {
      if (c.id == id) {
        target = c;
        break;
      }
    }
    paymentCards.removeWhere((card) => card.id == id);
    notifyListeners();

    if (_accessToken != null && target?.backendId != null) {
      try {
        await _httpDeleteWithFallback(
          '/api/v1/payment-methods/${target!.backendId}',
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $_accessToken',
          },
        );
      } catch (e) {
        debugPrint('Delete saved payment card error: $e');
      }
    }
  }

  // Payment Gateway State
  List<PaymentGatewayMethod> gatewayPaymentMethods = [];
  bool isLoadingGatewayMethods = false;
  bool _isGatewayCollectionInFlight = false;
  String? gatewayMethodsError;
  GatewayCollectResult? lastGatewayCollection;
  final Set<String> _notifiedTerminalGatewayPayments = {};
  final Set<String> _activeBackgroundStatusMonitors = {};
  final Map<String, List<Future<void> Function(GatewayCollectResult)>> _backgroundMonitorCallbacks = {};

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
    if (_accessToken == null) {
      if (showLoadingSpinner) {
        isLoadingGatewayMethods = false;
        gatewayMethodsError = 'Please sign in to view payment methods.';
        notifyListenersSafe();
      }
      return gatewayPaymentMethods;
    }

    if (showLoadingSpinner) {
      isLoadingGatewayMethods = true;
      gatewayMethodsError = null;
      notifyListenersSafe();
    }

    try {
      final headers = <String, String>{
        'Accept': 'application/json',
        'Authorization': 'Bearer $_accessToken',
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
    if (_isGatewayCollectionInFlight) {
      throw Exception('A payment request is already in progress. Please wait.');
    }

    var normalizedProvider = providerCode.trim().toLowerCase();
    if (normalizedProvider.isEmpty) {
      throw Exception('Please select a payment gateway method.');
    }
    // Always map any card variant to the backend's exact `card_collections` provider code
    if (normalizedProvider == 'card' ||
        normalizedProvider == 'saved_card' ||
        normalizedProvider == 'new_card' ||
        normalizedProvider.contains('card')) {
      normalizedProvider = 'card_collections';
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

    _isGatewayCollectionInFlight = true;
    late final http.Response response;
    try {
      response = await _httpPostSingleHost(
        '/api/v1/payment-gateways/collect',
        headers: headers,
        body: jsonEncode(payload),
        timeout: const Duration(seconds: 75),
      );
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('TimeoutException')) {
        throw Exception(
          'The payment request timed out before receiving a confirmation. Please check your phone/wallet before trying again.',
        );
      }
      rethrow;
    } finally {
      _isGatewayCollectionInFlight = false;
    }

    if (kDebugMode) {
      debugPrint('Payment collect completed (HTTP ${response.statusCode})');
    }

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
        notifyGatewayTerminalStatus(result);
        throw Exception(
          result.message ?? 'Payment collection was declined by the payment provider.',
        );
      }

      lastGatewayCollection = result;
      notifyListenersSafe();

      if (result.isSuccess) {
        notifyGatewayTerminalStatus(result);
      }

      return result;
    }

    final detail = _extractApiErrorMessage(
      response.body,
      'Payment collection failed (HTTP ${response.statusCode}).',
    );
    throw Exception(detail);
  }

  /// Sends a single in-app push notification when a gateway transaction reaches a
  /// terminal status (`success` or `failed`). Deduplicated per `paymentId`.
  void notifyGatewayTerminalStatus(GatewayCollectResult result) {
    if (!result.isSuccess && !result.isFailed) return;

    final dedupeKey = result.paymentId != null && result.paymentId!.isNotEmpty
        ? '${result.paymentId}:${result.status}'
        : null;
    if (dedupeKey != null) {
      if (_notifiedTerminalGatewayPayments.contains(dedupeKey)) return;
      _notifiedTerminalGatewayPayments.add(dedupeKey);
    }

    final providerMeta = PaymentGatewayMethod.fromProviderCode(result.providerCode);
    final refSnippet = result.paymentId != null ? ' (Ref: ${result.paymentId})' : '';
    final amountText = result.amount > 0 ? ' of ${formatPrice(result.amount.toDouble())}' : '';

    if (result.isSuccess) {
      addNotification(
        AppNotification(
          id: 'gw-success-${DateTime.now().millisecondsSinceEpoch}',
          title: 'Payment Successful',
          message:
              'Your ${providerMeta.displayName} payment$amountText was successful$refSnippet.',
          category: 'PAYMENT',
          priority: 'HIGH',
          channel: 'PUSH',
          createdAt: DateTime.now(),
          referenceType: 'gateway_payment',
          referenceId: result.paymentId ?? result.externalId,
        ),
        showPush: true,
      );
    } else if (result.isFailed) {
      final reasonText = result.message != null && result.message!.isNotEmpty
          ? ' Reason: ${result.message}'
          : '';
      addNotification(
        AppNotification(
          id: 'gw-failed-${DateTime.now().millisecondsSinceEpoch}',
          title: 'Payment Failed',
          message:
              'Your ${providerMeta.displayName} payment$amountText failed$refSnippet.$reasonText',
          category: 'PAYMENT',
          priority: 'HIGH',
          channel: 'PUSH',
          createdAt: DateTime.now(),
          referenceType: 'gateway_payment',
          referenceId: result.paymentId ?? result.externalId,
        ),
        showPush: true,
      );
    }
  }

  /// Calls `POST /api/v1/payment-gateways/status` with `{"payment_id": paymentId}`
  /// to retrieve the latest transaction status (`pending`, `success`, or `failed`).
  Future<GatewayCollectResult> checkGatewayTransactionStatus({
    required String paymentId,
    String? providerCode,
    int? amount,
    String? externalId,
    String? currency,
    bool notifyOnTerminal = true,
  }) async {
    final trimmedId = paymentId.trim();
    if (trimmedId.isEmpty) {
      throw Exception('payment_id is required to check transaction status.');
    }

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
    };

    final payload = {'payment_id': trimmedId};

    final response = await _httpPostSingleHost(
      '/api/v1/payment-gateways/status',
      headers: headers,
      body: jsonEncode(payload),
      timeout: const Duration(seconds: 25),
    );

    if (kDebugMode) {
      debugPrint('Payment status check completed (HTTP ${response.statusCode})');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      final Map<String, dynamic> map = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{'status': 'pending'};

      final result = GatewayCollectResult.fromJson(
        map,
        providerCode: providerCode ?? lastGatewayCollection?.providerCode ?? '',
        amount: amount ?? lastGatewayCollection?.amount ?? 0,
        externalId: externalId ?? lastGatewayCollection?.externalId,
        currency: currency ?? lastGatewayCollection?.currency ?? 'UGX',
        fallbackPaymentId: trimmedId,
      );

      lastGatewayCollection = (lastGatewayCollection != null &&
              lastGatewayCollection!.paymentId == result.paymentId)
          ? lastGatewayCollection!.mergeWithStatus(result)
          : result;
      notifyListenersSafe();

      if (notifyOnTerminal && (result.isSuccess || result.isFailed)) {
        notifyGatewayTerminalStatus(lastGatewayCollection!);
      }

      return lastGatewayCollection!;
    }

    final detail = _extractApiErrorMessage(
      response.body,
      'Failed to check payment status (HTTP ${response.statusCode}).',
    );
    throw Exception(detail);
  }

  /// Polls `POST /api/v1/payment-gateways/status` until the transaction becomes
  /// `success` or `failed`, `maxDuration` elapses, or `isCancelled` returns true.
  Future<GatewayCollectResult> pollGatewayTransactionStatus({
    required GatewayCollectResult initialResult,
    Duration initialDelay = const Duration(seconds: 5),
    Duration pollInterval = const Duration(seconds: 5),
    Duration maxDuration = const Duration(seconds: 45),
    void Function(GatewayCollectResult latest, int attempt)? onStatusUpdate,
    bool Function()? isCancelled,
  }) async {
    final paymentId = initialResult.paymentId?.trim();
    if (paymentId == null || paymentId.isEmpty || initialResult.isSuccess || initialResult.isFailed) {
      if (initialResult.isSuccess || initialResult.isFailed) {
        notifyGatewayTerminalStatus(initialResult);
      }
      return initialResult;
    }

    GatewayCollectResult latest = initialResult;
    final deadline = DateTime.now().add(maxDuration);
    int attempt = 0;

    if (initialDelay > Duration.zero) {
      await Future.delayed(initialDelay);
    }
    if (isCancelled?.call() == true) return latest;

    while (DateTime.now().isBefore(deadline)) {
      if (isCancelled?.call() == true) break;
      attempt++;
      try {
        final checked = await checkGatewayTransactionStatus(
          paymentId: paymentId,
          providerCode: initialResult.providerCode,
          amount: initialResult.amount,
          externalId: initialResult.externalId,
          currency: initialResult.currency,
          notifyOnTerminal: true,
        );
        if (isCancelled?.call() == true) break;
        latest = initialResult.mergeWithStatus(checked);
        onStatusUpdate?.call(latest, attempt);
        if (latest.isSuccess || latest.isFailed) {
          return latest;
        }
      } catch (e) {
        debugPrint('Gateway status poll attempt $attempt failed for $paymentId: $e');
        if (isCancelled?.call() == true) break;
        final lowerErr = e.toString().toLowerCase();
        if (lowerErr.contains('not found') || lowerErr.contains('http 404') || lowerErr.contains('http 400')) {
          break;
        }
        onStatusUpdate?.call(latest, attempt);
      }

      if (isCancelled?.call() == true || !DateTime.now().isBefore(deadline)) {
        break;
      }
      await Future.delayed(pollInterval);
    }

    return latest;
  }

  /// Continues checking `POST /api/v1/payment-gateways/status` in the background
  /// for a pending transaction so the user is notified when it succeeds or fails.
  void startBackgroundGatewayStatusMonitor(
    GatewayCollectResult initialResult, {
    Duration pollInterval = const Duration(seconds: 6),
    Duration maxDuration = const Duration(minutes: 3),
    Future<void> Function(GatewayCollectResult finalResult)? onTerminalStatus,
  }) {
    final paymentId = initialResult.paymentId?.trim();
    if (paymentId == null || paymentId.isEmpty) return;
    if (initialResult.isSuccess || initialResult.isFailed) {
      notifyGatewayTerminalStatus(initialResult);
      return;
    }
    if (onTerminalStatus != null) {
      _backgroundMonitorCallbacks.putIfAbsent(paymentId, () => []).add(onTerminalStatus);
    }
    if (_activeBackgroundStatusMonitors.contains(paymentId)) return;
    _activeBackgroundStatusMonitors.add(paymentId);

    Future<void>(() async {
      try {
        final finalResult = await pollGatewayTransactionStatus(
          initialResult: initialResult,
          initialDelay: pollInterval,
          pollInterval: pollInterval,
          maxDuration: maxDuration,
        );
        if (finalResult.isSuccess || finalResult.isFailed) {
          final callbacks = List<Future<void> Function(GatewayCollectResult)>.from(
            _backgroundMonitorCallbacks[paymentId] ?? const [],
          );
          for (final cb in callbacks) {
            try {
              await cb(finalResult);
            } catch (e) {
              debugPrint('Background gateway callback error for $paymentId: $e');
            }
          }
        }
      } catch (e) {
        debugPrint('Background gateway status monitor error for $paymentId: $e');
      } finally {
        _activeBackgroundStatusMonitors.remove(paymentId);
        _backgroundMonitorCallbacks.remove(paymentId);
      }
    });
  }
  // Accommodation State
  List<Room> rooms = [];
  List<RoomCategoryModel> roomCategories = [];
  bool isLoadingRooms = false;

  Future<void> fetchRoomCategories() async {
    try {
      if (_accessToken != null) {
        final response = await _httpGetWithFallback(
          '/api/v1/accommodation/categories',
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $_accessToken',
          },
        );
        if (response.statusCode == 200) {
          final List<dynamic> data = jsonDecode(response.body);
          if (data.isNotEmpty) {
            roomCategories = data
                .whereType<Map>()
                .map((json) => RoomCategoryModel.fromJson(Map<String, dynamic>.from(json)))
                .toList();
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
            return;
          }
        }
      }

      // Public fallback for guests browsing before sign-in (or if /categories is unavailable):
      // GET /api/v1/accommodation/rooms?check_in=...&check_out=... is public and returns available rooms.
      final now = DateTime.now();
      final tomorrow = now.add(const Duration(days: 1));
      String fmt(DateTime d) =>
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

      final publicResp = await _httpGetWithFallback(
        '/api/v1/accommodation/rooms?check_in=${fmt(now)}&check_out=${fmt(tomorrow)}',
        headers: {
          'Accept': 'application/json',
          if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
        },
      );
      if (publicResp.statusCode == 200) {
        final List<dynamic> rawRooms = jsonDecode(publicResp.body);
        final mappedPhysical = rawRooms
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        if (mappedPhysical.isNotEmpty) {
          physicalRooms = mappedPhysical;
          final Map<int, List<Map<String, dynamic>>> byCategory = {};
          for (final rm in mappedPhysical) {
            final int catId = int.tryParse(rm['room_category_id']?.toString() ?? '') ?? 0;
            byCategory.putIfAbsent(catId, () => []).add(rm);
          }

          final fallbackImages = [
            'https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=800&q=80',
            'https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=800&q=80',
            'https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?auto=format&fit=crop&w=800&q=80',
          ];

          int idx = 0;
          final List<Room> derivedRooms = [];
          byCategory.forEach((catId, unitList) {
            final namedUnit = unitList.firstWhere(
              (u) => (u['room_name']?.toString().trim().isNotEmpty ?? false),
              orElse: () => unitList.first,
            );
            final rawName = namedUnit['room_name']?.toString().trim() ?? '';
            final floor = namedUnit['floor']?.toString().trim() ?? '';
            final building = namedUnit['building']?.toString().trim() ?? '';
            final wing = namedUnit['wing']?.toString().trim() ?? '';
            final displayName = rawName.isNotEmpty
                ? rawName
                : (floor.isNotEmpty ? 'Luxury Residence — $floor' : 'Luxury Residence Suite');

            final locationBits = [
              if (building.isNotEmpty) building,
              if (wing.isNotEmpty) wing,
              if (floor.isNotEmpty) floor,
            ].join(' • ');
            final availUnits = unitList
                .where((u) => (u['room_status']?.toString().toLowerCase() ?? 'available') == 'available')
                .length;

            final desc = [
              if (locationBits.isNotEmpty) locationBits,
              '$availUnits ${availUnits == 1 ? 'suite' : 'suites'} currently available at Seyeya Courts.',
            ].join(' — ');

            derivedRooms.add(Room(
              id: catId > 0 ? catId.toString() : (namedUnit['room_id'] ?? namedUnit['id'] ?? idx).toString(),
              name: displayName,
              description: desc,
              rating: 4.8,
              reviewsCount: 0,
              pricePerNight: 250000.0,
              imageUrl: fallbackImages[idx % fallbackImages.length],
              amenities: const ['Free Wi-Fi', 'Air Conditioning', 'Private Bathroom', 'Smart TV'],
              capacity: 2,
              size: '45 m²',
              bedType: 'King Bed',
              isAvailable: availUnits > 0,
              categoryId: catId > 0 ? catId : null,
              categoryName: displayName,
            ));
            idx++;
          });

          if (derivedRooms.isNotEmpty) {
            rooms = derivedRooms;
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error fetching room categories: $e');
      }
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
      notifyListenersSafe();
    }

    try {
      await fetchRoomCategories();
      if (_accessToken != null) {
        try {
          final roomsResp = await _httpGetWithFallback(
            '/api/v1/accommodation/rooms/all',
            headers: {'Authorization': 'Bearer $_accessToken'},
          );
          if (roomsResp.statusCode == 200) {
            final List<dynamic> rmList = jsonDecode(roomsResp.body);
            physicalRooms = rmList.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Error fetching physical rooms: $e');
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error in fetchRooms: $e');
      }
    } finally {
      isLoadingRooms = false;
      notifyListenersSafe();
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
      notifyListenersSafe();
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
      } else if (kDebugMode) {
        debugPrint("Failed to load menu: categories status ${categoriesResponse.statusCode}, items status ${itemsResponse.statusCode}");
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Error fetching menu: $e");
      }
    } finally {
      if (showLoadingSpinner) {
        isLoadingMenu = false;
      }
      notifyListenersSafe();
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
    bool paidOnline = false,
    double? amountPaid,
    String? paymentMethod,
    String? gatewayPaymentId,
  }) async {
    if (!_isLoggedIn || _accessToken == null) {
      throw Exception('Please sign in to place a room reservation.');
    }
    if (userProfile.customerId == null) {
      await fetchUserProfile(triggerBookingsSync: false);
    }
    final custId = userProfile.customerId;
    if (custId == null) {
      throw Exception('Unable to verify your customer profile. Please sign in again.');
    }

    final totalNights = checkOut.difference(checkIn).inDays;
    final finalNights = totalNights <= 0 ? 1 : totalNights;
    final calculatedTotal = totalPrice ?? (room.pricePerNight * finalNights);

    try {
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_accessToken',
      };
      final checkInStr = BookingPayloadBuilder.formatIsoDate(checkIn);
      final checkOutStr = BookingPayloadBuilder.formatIsoDate(checkOut);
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

      final notesParts = <String>[
        if (specialRequests != null && specialRequests.trim().isNotEmpty)
          specialRequests.trim(),
        if (paymentMethod != null && paymentMethod.trim().isNotEmpty)
          'Payment: ${paymentMethod.trim()}${gatewayPaymentId != null && gatewayPaymentId.trim().isNotEmpty ? ' (Ref: ${gatewayPaymentId.trim()})' : ''}',
      ];

      final payload = BookingPayloadBuilder.buildRoomReservationPayload(
        customerId: custId,
        roomCategoryId: catId,
        physicalRoomId: physicalRoomId,
        checkIn: checkIn,
        checkOut: checkOut,
        numAdults: guests,
        numChildren: numChildren,
        specialRequests: notesParts.isNotEmpty ? notesParts.join(' • ') : null,
        guestDetails: guestDetails,
        paidOnline: paidOnline,
      );

      final response = await _httpPostWithFallback(
        '/api/v1/accommodation/reservations',
        headers: headers,
        body: jsonEncode(payload),
        timeoutPerHost: const Duration(seconds: 30),
      );
      if (kDebugMode) {
        debugPrint('Reservation response (HTTP ${response.statusCode})');
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        var data = jsonDecode(response.body) as Map<String, dynamic>;
        var serverReservation = RoomReservation.fromJson(data, rooms, fallbackRoom: room);

        // If payment was verified online via Mobile Money or Card, immediately persist
        // amount_paid and payment_status="Paid" via PATCH /accommodation/reservations/{id}.
        final double verifiedPaid = paidOnline ? (amountPaid ?? calculatedTotal) : 0.0;
        final int? createdResId = int.tryParse(serverReservation.id);
        if (paidOnline && verifiedPaid > 0 && createdResId != null) {
          try {
            final effectiveTotal = serverReservation.totalPrice > 0
                ? serverReservation.totalPrice
                : calculatedTotal;
            final patchPayload = BookingPayloadBuilder.buildRoomPaymentPatchPayload(
              totalAmount: effectiveTotal,
              amountPaid: verifiedPaid,
            );
            final patchResponse = await _httpPatchWithFallback(
              '/api/v1/accommodation/reservations/$createdResId',
              headers: headers,
              body: jsonEncode(patchPayload),
              timeoutPerHost: const Duration(seconds: 25),
            );
            if (patchResponse.statusCode == 200) {
              data = jsonDecode(patchResponse.body) as Map<String, dynamic>;
              serverReservation = RoomReservation.fromJson(data, rooms, fallbackRoom: room);
            }
          } catch (e) {
            if (kDebugMode) {
              debugPrint('Room reservation payment PATCH failed: $e');
            }
          }
        }

        roomReservations.removeWhere((r) => r.id == serverReservation.id);
        roomReservations.insert(0, serverReservation);
        notifyListenersSafe();

        // Synchronize reservations list directly with DB
        await fetchRoomReservations();

        addNotification(
          AppNotification(
            id: 'res-${serverReservation.id}',
            title: paidOnline ? 'Suite Reservation Confirmed!' : 'Suite Reservation Submitted!',
            message: 'Your stay in ${room.name} is booked from $checkInStr to $checkOutStr.',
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
      }

      if (response.statusCode == 401) {
        logout();
        throw Exception('Your session has expired. Please sign in again.');
      }

      String detailMessage = "Unable to complete your reservation right now. Please try again shortly.";
      try {
        final errJson = jsonDecode(response.body);
        if (errJson is Map && errJson['detail'] != null) {
          detailMessage = _sanitizeBackendErrorDetail(
            errJson['detail'].toString(),
            detailMessage,
          );
        }
      } catch (_) {}
      throw Exception(detailMessage);
    } catch (e) {
      debugPrint("Error creating backend reservation: $e");
      rethrow;
    }
  }

  void notifyListenersSafe() {
    if (_isDisposed) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks || phase == SchedulerPhase.transientCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_isDisposed) {
          notifyListeners();
        }
      });
    } else {
      notifyListeners();
    }
  }

  Future<void> fetchRoomReservations({bool isBackgroundSync = false}) async {
    if (!_isLoggedIn || _accessToken == null) {
      if (roomReservations.isNotEmpty) {
        roomReservations.clear();
        notifyListenersSafe();
      }
      return;
    }
    if (userProfile.customerId == null) {
      await fetchUserProfile(triggerBookingsSync: false);
      if (!_isLoggedIn || _accessToken == null) return;
    }
    final int? custId = userProfile.customerId;
    final currentEmailCheck = userProfile.email.trim().toLowerCase();
    if (custId == null && currentEmailCheck.isEmpty) {
      return;
    }
    final String path = custId != null
        ? '/api/v1/accommodation/reservations?customer_id=$custId'
        : '/api/v1/accommodation/reservations';

    try {
      if (rooms.isEmpty) {
        await fetchRooms(showLoadingSpinner: false);
      }

      // Build physical room_id -> room_category_id mapping
      final Map<int, int> roomIdToCatIdMap = {};
      if (_accessToken != null) {
        try {
          final roomsResp = await _httpGetWithFallback(
            '/api/v1/accommodation/rooms/all',
            headers: {'Authorization': 'Bearer $_accessToken'},
          );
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
          if (kDebugMode) {
            debugPrint("Error fetching physical rooms mapping: $e");
          }
        }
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
    // Strictly require an authenticated user — never show unauthenticated or another user's orders
    if (!_isLoggedIn || _accessToken == null) {
      if (foodOrders.isNotEmpty) {
        foodOrders.clear();
        _lastKnownFoodOrderStatuses.clear();
        notifyListenersSafe();
      }
      return;
    }

    // Ensure the true DB customer_id is resolved before querying orders
    if (userProfile.customerId == null) {
      await fetchUserProfile(triggerBookingsSync: false);
      if (_isDisposed || !_isLoggedIn || _accessToken == null) return;
    }

    // Ensure menu catalog is loaded so dish names/images/prices resolve cleanly
    if (menu.isEmpty) {
      await fetchMenu(showLoadingSpinner: false);
      if (_isDisposed || !_isLoggedIn || _accessToken == null) return;
    }

    final int? custId = userProfile.customerId;
    final String currentEmail = userProfile.email.trim().toLowerCase();
    if (custId == null && currentEmail.isEmpty) {
      if (foodOrders.isNotEmpty) {
        foodOrders.clear();
        notifyListenersSafe();
      }
      return;
    }

    final String path = custId != null
        ? '/api/v1/restaurant/orders?customer_id=$custId'
        : '/api/v1/restaurant/orders';

    try {
      final headers = <String, String>{
        'Accept': 'application/json',
        'Authorization': 'Bearer $_accessToken',
      };

      final response = await _httpGetWithFallback(
        path,
        headers: headers,
        timeoutPerHost: const Duration(seconds: 15),
      );

      if (response.statusCode == 401) {
        logout();
        return;
      }

      if (response.statusCode == 200) {
        final List<dynamic> ordersJson = jsonDecode(response.body);
        final currentCustId = userProfile.customerId;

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

          final itemCustId = order.customerId ??
              (mapItem['customer_id'] is int
                  ? mapItem['customer_id'] as int
                  : int.tryParse(mapItem['customer_id']?.toString() ?? ''));
          final custMap = mapItem['customer'] is Map ? Map<String, dynamic>.from(mapItem['customer']) : null;
          final itemEmail = (custMap?['email'] ?? mapItem['customer_email'] ?? mapItem['email'] ?? '').toString().trim().toLowerCase();

          // Strict per-user isolation: match logged-in customer's DB customer_id (or email if customer_id absent)
          bool belongsToUser = false;
          if (currentCustId != null) {
            if (itemCustId != null) {
              belongsToUser = itemCustId == currentCustId;
            } else if (currentEmail.isNotEmpty && itemEmail.isNotEmpty) {
              belongsToUser = itemEmail == currentEmail;
            }
          } else if (currentEmail.isNotEmpty && itemEmail.isNotEmpty) {
            belongsToUser = itemEmail == currentEmail;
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

        // Sort newest-first and ALWAYS synchronize exactly with DB records for this user
        updatedList.sort((a, b) => b.orderTime.compareTo(a.orderTime));
        foodOrders
          ..clear()
          ..addAll(updatedList);
        notifyListenersSafe();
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
    double? deliveryCharge,
    double? amountPaid,
    String? paymentMethod,
    String? paymentStatus,
    String? orderMadeBy,
    String? specialInstructions,
  }) async {
    if (!_isLoggedIn || _accessToken == null) {
      throw Exception('Please sign in to place a food order.');
    }
    if (userProfile.customerId == null) {
      await fetchUserProfile(triggerBookingsSync: false);
    }
    final custId = userProfile.customerId;
    if (custId == null) {
      throw Exception('Unable to verify your customer profile. Please sign in again.');
    }

    final List<Map<String, dynamic>> itemsList = [];
    for (var item in cart) {
      final List<Map<String, dynamic>> extrasList = [];
      for (var extra in item.selectedExtras) {
        extrasList.add({
          "extra_id": extra.id,
          "quantity": 1,
        });
      }
      final parsedMenuId = int.tryParse(item.foodItem.id);
      if (parsedMenuId == null) continue;
      itemsList.add({
        "menu_item_id": parsedMenuId,
        "quantity": item.quantity,
        "special_notes": item.notes,
        "choice_id": item.selectedChoice?.id,
        "accompaniment_id": item.selectedAccompaniment?.id,
        if (extrasList.isNotEmpty) "extras": extrasList,
      });
    }

    if (itemsList.isEmpty) {
      throw Exception('Your cart has no valid menu items.');
    }

    final payload = BookingPayloadBuilder.buildRestaurantOrderPayload(
      customerId: custId,
      deliveryMethod: deliveryMethod,
      destinationDetail: destinationDetail,
      items: itemsList,
      deliveryLat: deliveryLat,
      deliveryLng: deliveryLng,
      deliveryCharge: deliveryCharge,
      amountPaid: amountPaid ?? 0.0,
      paymentStatus: paymentStatus ?? 'Pending',
      orderMadeBy: (orderMadeBy != null && orderMadeBy.trim().isNotEmpty)
          ? orderMadeBy.trim()
          : userProfile.name,
      specialInstructions: specialInstructions ??
          (paymentMethod != null && paymentMethod.trim().isNotEmpty
              ? 'Payment Method: ${paymentMethod.trim()}'
              : null),
    );

    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $_accessToken',
    };

    try {
      final response = await _httpPostWithFallback(
        '/api/v1/restaurant/orders',
        headers: headers,
        body: jsonEncode(payload),
        timeoutPerHost: const Duration(seconds: 30),
      );

      if (kDebugMode) {
        debugPrint('Food order response (HTTP ${response.statusCode})');
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        final orderJson = jsonDecode(response.body);
        final newOrder = FoodOrder.fromJson(orderJson, menu);

        foodOrders.removeWhere((o) => o.id == newOrder.id);
        foodOrders.insert(0, newOrder);
        _lastKnownFoodOrderStatuses[newOrder.id] =
            (newOrder.rawStatus.isNotEmpty ? newOrder.rawStatus : newOrder.status).trim().toLowerCase();
        notifyListenersSafe();

        // Synchronize immediately with DB records for this customer
        await fetchFoodOrders();

        addNotification(
          AppNotification(
            id: 'food-${newOrder.id}',
            title: 'Kitchen Order Placed!',
            message: 'Order #${newOrder.orderReference.isNotEmpty ? newOrder.orderReference : newOrder.id} has been submitted to the executive kitchen.',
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
      }

      if (response.statusCode == 401) {
        logout();
        throw Exception('Your session has expired. Please sign in again.');
      }

      String detailMessage = 'Unable to place your order right now. Please try again shortly.';
      try {
        final errJson = jsonDecode(response.body);
        if (errJson is Map && errJson['detail'] != null) {
          detailMessage = _sanitizeBackendErrorDetail(
            errJson['detail'].toString(),
            detailMessage,
          );
        }
      } catch (_) {}
      throw Exception(detailMessage);
    } catch (e) {
      debugPrint("❌ Error placing food order on backend: $e");
      rethrow;
    }
  }

  Future<bool> updateFoodOrderPayment(String orderId, double amountPaid, String paymentStatus) async {
    final intId = int.tryParse(orderId);
    if (intId == null) {
      throw Exception('Invalid order reference for payment update.');
    }
    if (!_isLoggedIn || _accessToken == null) {
      throw Exception('Please sign in to update your order payment.');
    }

    final body = jsonEncode({
      "amount_paid": double.parse(amountPaid.toStringAsFixed(2)),
      "payment_status": paymentStatus,
    });
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $_accessToken',
    };
    final response = await _httpPatchWithFallback(
      '/api/v1/restaurant/orders/$intId',
      headers: headers,
      body: body,
    );

    if (response.statusCode == 401) {
      logout();
      throw Exception('Your session has expired. Please sign in again.');
    }
    if (response.statusCode != 200) {
      String detail = 'Unable to update order payment status right now. Please try again shortly.';
      try {
        final err = jsonDecode(response.body);
        if (err is Map && err['detail'] != null) {
          detail = _sanitizeBackendErrorDetail(err['detail'].toString(), detail);
        }
      } catch (_) {}
      throw Exception(detail);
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
      notifyListenersSafe();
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
      if (kDebugMode) {
        debugPrint("Error fetching conference data: $e");
      }
    } finally {
      isLoadingConference = false;
      notifyListenersSafe();
    }
  }

  Future<void> fetchEvents({bool showLoadingSpinner = true}) async {
    if (showLoadingSpinner) {
      isLoadingEvents = true;
      notifyListenersSafe();
    }

    try {
      final resp = await _httpGetWithFallback('/api/v1/conference/events');
      if (resp.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(resp.body);
        lodgeEvents = jsonList.map((j) => LodgeEvent.fromJson(j)).toList();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Error fetching events: $e");
      }
    } finally {
      isLoadingEvents = false;
      notifyListenersSafe();
    }
  }

  Future<void> fetchConferenceReservations() async {
    if (!_isLoggedIn || _accessToken == null) {
      if (conferenceReservations.isNotEmpty) {
        conferenceReservations.clear();
        notifyListenersSafe();
      }
      return;
    }
    if (userProfile.customerId == null) {
      await fetchUserProfile(triggerBookingsSync: false);
      if (!_isLoggedIn || _accessToken == null) return;
    }
    final int? custId = userProfile.customerId;
    final currentEmailCheck = userProfile.email.trim().toLowerCase();
    if (custId == null && currentEmailCheck.isEmpty) {
      return;
    }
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
    bool paidOnline = false,
    double? amountPaid,
    String paymentResponsibility = "Individual",
  }) async {
    if (!_isLoggedIn || _accessToken == null) {
      throw Exception('Please sign in to book a conference hall.');
    }
    if (userProfile.customerId == null) {
      await fetchUserProfile(triggerBookingsSync: false);
    }
    final custId = userProfile.customerId;
    if (custId == null) {
      throw Exception('Unable to verify your customer profile. Please sign in again.');
    }

    final hallIdInt = int.tryParse(room.id);
    if (hallIdInt == null) {
      throw Exception('Invalid conference hall selected.');
    }

    final dateStr = BookingPayloadBuilder.formatIsoDate(date);
    final roomCharge = (room.standardPrice != null && room.standardPrice! > 0)
        ? room.standardPrice!
        : (room.hourlyRate > 0 ? room.hourlyRate * durationHours : 0.0);
    final calculatedTotal = totalPriceOverride ?? roomCharge;

    try {
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_accessToken',
      };

      final payload = BookingPayloadBuilder.buildConferenceReservationPayload(
        customerId: custId,
        hallId: hallIdInt,
        eventName: eventName,
        eventDate: date,
        startHour: startTime.hour,
        startMinute: startTime.minute,
        durationHours: durationHours,
        numParticipants: numParticipants ?? (room.capacity > 0 ? room.capacity : 20),
        hallStandardPrice: room.standardPrice ?? room.fullDayRate ?? room.hourlyRate,
        totalAmount: calculatedTotal,
        paidOnline: paidOnline,
        verifiedOnlineAmount: paidOnline ? (amountPaid ?? calculatedTotal) : 0.0,
        bookingType: setupLayout,
        paymentResponsibility: paymentResponsibility,
        specialRequests: selectedAmenities.isNotEmpty ? selectedAmenities.join(', ') : null,
        facilities: selectedFacilities,
      );

      final response = await _httpPostWithFallback(
        '/api/v1/conference/reservations',
        headers: headers,
        body: jsonEncode(payload),
        timeoutPerHost: const Duration(seconds: 30),
      );
      if (kDebugMode) {
        debugPrint('Conference reservation response (HTTP ${response.statusCode})');
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        var data = jsonDecode(response.body) as Map<String, dynamic>;
        var serverReservation = ConferenceReservation.fromJson(data, conferenceHalls);

        // Backend POST defaults payment_status="Pending"; when paid via Mobile Money or Card,
        // immediately PATCH payment_status="Paid" so the DB accurately reflects payment.
        final double verifiedPaid = paidOnline ? (amountPaid ?? calculatedTotal) : 0.0;
        final int? createdConfId = int.tryParse(serverReservation.id);
        if (paidOnline && verifiedPaid > 0 && createdConfId != null) {
          try {
            final effectiveTotal = serverReservation.totalPrice > 0
                ? serverReservation.totalPrice
                : calculatedTotal;
            final patchPayload = BookingPayloadBuilder.buildConferencePaymentPatchPayload(
              totalAmount: effectiveTotal,
              amountPaid: verifiedPaid,
            );
            final patchResponse = await _httpPatchWithFallback(
              '/api/v1/conference/reservations/$createdConfId',
              headers: headers,
              body: jsonEncode(patchPayload),
              timeoutPerHost: const Duration(seconds: 25),
            );
            if (patchResponse.statusCode == 200) {
              data = jsonDecode(patchResponse.body) as Map<String, dynamic>;
              serverReservation = ConferenceReservation.fromJson(data, conferenceHalls);
            }
          } catch (e) {
            if (kDebugMode) {
              debugPrint('Conference payment PATCH failed: $e');
            }
          }
        }

        conferenceReservations.removeWhere((r) => r.id == serverReservation.id);
        conferenceReservations.insert(0, serverReservation);
        notifyListenersSafe();

        await fetchConferenceReservations();

        addNotification(
          AppNotification(
            id: 'conf-${serverReservation.id}',
            title: 'Conference Hall Booked!',
            message: 'Your reservation for ${room.name} on $dateStr has been submitted.',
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

      if (response.statusCode == 401) {
        logout();
        throw Exception('Your session has expired. Please sign in again.');
      }

      String detailMessage = 'Unable to submit your conference booking right now. Please try again shortly.';
      try {
        final errJson = jsonDecode(response.body);
        if (errJson is Map && errJson['detail'] != null) {
          detailMessage = _sanitizeBackendErrorDetail(
            errJson['detail'].toString(),
            detailMessage,
          );
        }
      } catch (_) {}
      throw Exception(detailMessage);
    } catch (e) {
      debugPrint("Error creating backend conference reservation: $e");
      rethrow;
    }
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
