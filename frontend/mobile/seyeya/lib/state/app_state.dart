import 'dart:math';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/room.dart';
import '../models/food_item.dart';
import '../models/conference_room.dart';

String _overrideBaseUrl = '';

void setCustomBaseUrl(String url) {
  _overrideBaseUrl = url;
}

String get baseUrl {
  if (_overrideBaseUrl.isNotEmpty) {
    return _overrideBaseUrl;
  }
  if (kIsWeb) {
    // On web, resolve host dynamically from the browser page URL
    final host = Uri.base.host;
    final webHost = (host.isEmpty || host == 'localhost') ? '127.0.0.1' : host;
    return 'http://$webHost:8000';
  }
  try {
    if (Platform.isAndroid) {
      // 10.0.2.2 is standard for Android Emulator to connect to PC host 127.0.0.1
      // Use 'adb reverse tcp:8000 tcp:8000' if testing on physical Android devices
      return 'http://10.0.2.2:8000';
    }
  } catch (e) {
    // query Platform might throw on web or other environments
  }
  return 'http://127.0.0.1:8000';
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

  UserProfile({
    this.customerId,
    required this.name,
    required this.email,
    required this.phone,
    required this.profilePicUrl,
    this.gender,
    this.dateOfBirth,
    this.nationality,
    this.address,
    this.nin,
    this.passportNumber,
    this.loyaltyPoints,
    this.totalSpent,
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

class AppState extends ChangeNotifier {
  AppState() {
    fetchRooms(showLoadingSpinner: false);
    fetchConferenceData(showLoadingSpinner: false);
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
    profilePicUrl: "https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=150&q=80",
  );

  final List<PaymentCard> paymentCards = [
    PaymentCard(
      id: "card_1",
      cardholderName: "Alexandra Sterling",
      cardNumber: "**** **** **** 8842",
      expiryDate: "12/28",
      cardType: "Visa Premium",
    ),
  ];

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

  double convertPrice(double priceInUsd) {
    if (_selectedCurrency == "UGX") {
      return priceInUsd * 3700;
    }
    return priceInUsd;
  }

  String formatPrice(double priceInUsd) {
    final double converted = convertPrice(priceInUsd);
    if (_selectedCurrency == "UGX") {
      final RegExp reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
      final String Function(Match) mathFunc = (Match match) => '${match[1]},';
      final String formatted = converted.round().toString().replaceAllMapped(reg, mathFunc);
      return "UGX $formatted";
    } else {
      if (converted == converted.toInt()) {
        return "\$${converted.toInt()}";
      }
      return "\$${converted.toStringAsFixed(2)}";
    }
  }

  bool _isDarkMode = false; // Default is light mode (false)
  bool get isDarkMode => _isDarkMode;

  void toggleTheme(bool val) {
    _isDarkMode = val;
    notifyListeners();
  }

  Future<void> fetchUserProfile() async {
    if (_accessToken == null) return;
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $_accessToken',
    };
    try {
      final userResponse = await http.get(
        Uri.parse('$baseUrl/api/v1/auth/me'),
        headers: headers,
      );
      final customerResponse = await http.get(
        Uri.parse('$baseUrl/api/v1/crm/profile'),
        headers: headers,
      );

      if (userResponse.statusCode == 200) {
        final userData = jsonDecode(userResponse.body);
        Map<String, dynamic>? customerData;
        if (customerResponse.statusCode == 200) {
          customerData = jsonDecode(customerResponse.body);
        }

        userProfile = UserProfile(
          customerId: customerData?['customer_id'],
          name: userData['full_name'] ?? userProfile.name,
          email: userData['email'] ?? userProfile.email,
          phone: userData['phone_number'] ?? userProfile.phone,
          profilePicUrl: userProfile.profilePicUrl,
          gender: customerData?['gender'],
          dateOfBirth: customerData?['date_of_birth'],
          nationality: customerData?['nationality'],
          address: customerData?['address'],
          nin: customerData?['nin'],
          passportNumber: customerData?['passport_number'],
          loyaltyPoints: customerData?['loyalty_points'],
          totalSpent: customerData?['total_spent'] != null 
              ? double.tryParse(customerData!['total_spent'].toString()) 
              : null,
        );
        notifyListeners();
        fetchFoodOrders();
      }
    } catch (e) {
      debugPrint("Failed to fetch user profile: $e");
    }
  }

  Future<void> login(String email, String password) async {
    final url = Uri.parse('$baseUrl/api/v1/auth/login');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
        }),
      ).timeout(
        const Duration(seconds: 45),
        onTimeout: () {
          throw Exception("Connection timed out reaching server at $baseUrl. Please verify the backend is running.");
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _accessToken = data['access_token'];
        _refreshToken = data['refresh_token'];
        
        userProfile = UserProfile(
          name: data['full_name'] ?? 'Guest',
          email: data['email'] ?? email,
          phone: '',
          profilePicUrl: "https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=150&q=80",
        );
        _isLoggedIn = true;
        notifyListeners();
        
        // Fetch detailed profile in the background
        fetchUserProfile();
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


  Future<void> register(String name, String email, String phone, String password) async {
    final url = Uri.parse('$baseUrl/api/v1/crm/register');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'full_name': name,
          'email': email,
          'phone_number': phone,
          'password': password,
          'confirm_password': password,
        }),
      ).timeout(
        const Duration(seconds: 45),
        onTimeout: () {
          throw Exception("Connection timed out reaching server at $baseUrl. Please verify the backend is running.");
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _accessToken = data['access_token'];
        _refreshToken = data['refresh_token'];
        
        userProfile = UserProfile(
          name: name,
          email: email,
          phone: phone,
          profilePicUrl: "https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=150&q=80",
        );
        _isLoggedIn = true;
        notifyListeners();
        
        // Fetch detailed profile in the background
        fetchUserProfile();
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
      profilePicUrl: "https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=150&q=80",
    );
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
  }) async {
    if (_accessToken == null) return;
    final url = Uri.parse('$baseUrl/api/v1/crm/profile');
    try {
      final response = await http.patch(
        url,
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
        );
        notifyListeners();
      } else {
        String detail = 'Failed to update profile';
        try {
          final errBody = jsonDecode(response.body);
          if (errBody['detail'] != null) {
            detail = errBody['detail'].toString();
          }
        } catch (_) {}
        throw Exception(detail);
      }
    } catch (e) {
      debugPrint("Update profile error: $e");
      rethrow;
    }
  }

  void togglePushNotifications(bool val) {
    pushNotificationsEnabled = val;
    notifyListeners();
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

  void addPaymentCard(PaymentCard card) {

    paymentCards.add(card);
    notifyListeners();
  }

  void removePaymentCard(String id) {
    paymentCards.removeWhere((card) => card.id == id);
    notifyListeners();
  }
  // Accommodation State
  List<Room> rooms = List.from(Room.mockRooms);
  List<RoomCategoryModel> roomCategories = [];
  bool isLoadingRooms = false;

  Future<void> fetchRoomCategories() async {
    final urlsToTry = [
      '$baseUrl/api/v1/accommodation/categories',
      'http://127.0.0.1:8000/api/v1/accommodation/categories',
      'http://10.0.2.2:8000/api/v1/accommodation/categories',
      'http://localhost:8000/api/v1/accommodation/categories',
    ];

    for (var url in urlsToTry.toSet()) {
      try {
        final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) {
          final List<dynamic> data = jsonDecode(response.body);
          if (data.isNotEmpty) {
            roomCategories = data.map((json) => RoomCategoryModel.fromJson(json)).toList();
            rooms = roomCategories.map((cat) => Room(
              id: cat.id.toString(),
              name: cat.name,
              description: cat.description,
              rating: 4.9,
              reviewsCount: 92,
              pricePerNight: cat.baseRate > 0 ? cat.baseRate : 150.0,
              imageUrl: cat.imageUrl,
              amenities: cat.amenities,
              capacity: cat.maxOccupancy,
              size: cat.roomSize,
              bedType: "1 King Bed",
              isAvailable: cat.availableCount > 0,
              categoryId: cat.id,
              categoryName: cat.name,
            )).toList();
            break;
          }
        }
      } catch (e) {
        debugPrint("Attempt to fetch categories from $url failed: $e");
      }
    }
  }

  Future<void> fetchRooms({bool showLoadingSpinner = true}) async {
    if (showLoadingSpinner) {
      isLoadingRooms = true;
      notifyListeners();
    }

    try {
      await fetchRoomCategories();
    } catch (e) {
      debugPrint("Error in fetchRooms: $e");
    } finally {
      isLoadingRooms = false;
      notifyListeners();
    }
  }

  List<FoodItem> menu = List.from(FoodItem.mockMenu);
  List<MenuCategory> categories = List.from(MenuCategory.mockCategories);
  bool isLoadingMenu = false;
  
  List<ConferenceRoom> conferenceHalls = List.from(ConferenceRoom.mockConferenceRooms);
  List<ConferenceResource> conferenceResources = [];
  List<ConferenceMealPackage> conferenceMealPackages = [];
  bool isLoadingConference = false;

  List<ConferenceRoom> get conferenceRooms => conferenceHalls;

  // Active bookings and orders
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
      final categoriesResponse = await http.get(
        Uri.parse('$baseUrl/api/v1/restaurant/menu/categories'),
      );

      final itemsResponse = await http.get(
        Uri.parse('$baseUrl/api/v1/restaurant/menu/items'),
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
      final url = Uri.parse('$baseUrl/api/v1/accommodation/reservations');
      final headers = {
        'Content-Type': 'application/json',
        if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
      };
      final checkInStr = "${checkIn.year}-${checkIn.month.toString().padLeft(2, '0')}-${checkIn.day.toString().padLeft(2, '0')}";
      final checkOutStr = "${checkOut.year}-${checkOut.month.toString().padLeft(2, '0')}-${checkOut.day.toString().padLeft(2, '0')}";
      final roomIdInt = int.tryParse(room.id) ?? 1;

      final body = jsonEncode({
        'customer_id': custId,
        'room_id': roomIdInt,
        'check_in_date': checkInStr,
        'check_out_date': checkOutStr,
        'num_adults': guests,
        'num_children': numChildren,
        'special_requests': specialRequests,
        'total_amount': calculatedTotal,
        if (guestDetails != null && guestDetails.isNotEmpty) 'guests': guestDetails,
      });

      debugPrint("Sending reservation request to $url: $body");
      final response = await http.post(url, headers: headers, body: body).timeout(const Duration(seconds: 45));
      debugPrint("Reservation response (${response.statusCode}): ${response.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final serverReservation = RoomReservation.fromJson(data, rooms);
        roomReservations.insert(0, serverReservation);
        notifyListeners();
        return serverReservation;
      }
    } catch (e) {
      debugPrint("Error creating backend reservation: $e");
    }

    final reservation = RoomReservation(
      id: "res_${DateTime.now().millisecondsSinceEpoch}",
      room: room,
      checkIn: checkIn,
      checkOut: checkOut,
      guests: guests,
      totalPrice: calculatedTotal,
      bookingReference: bookingRef,
      status: "RESERVED",
    );

    roomReservations.insert(0, reservation);
    notifyListeners();
    return reservation;
  }

  Future<void> fetchRoomReservations() async {
    final custId = userProfile.customerId ?? 1;

    try {
      final url = Uri.parse('$baseUrl/api/v1/accommodation/reservations?customer_id=$custId');
      final headers = {
        'Content-Type': 'application/json',
        if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
      };
      final response = await http.get(url, headers: headers).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        final fetched = list.map((item) => RoomReservation.fromJson(item, rooms)).toList();
        roomReservations.clear();
        roomReservations.addAll(fetched);
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Error fetching room reservations: $e");
    }
  }



  // Food Order Actions
  Future<void> fetchFoodOrders() async {
    if (_accessToken == null || userProfile.customerId == null) return;
    
    final url = Uri.parse('$baseUrl/api/v1/restaurant/orders?customer_id=${userProfile.customerId}');
    try {
      final response = await http.get(
        url,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $_accessToken',
        },
      );
      
      if (response.statusCode == 200) {
        final List<dynamic> ordersJson = jsonDecode(response.body);
        foodOrders.clear();
        for (var orderJson in ordersJson) {
          foodOrders.add(FoodOrder.fromJson(orderJson, menu));
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Error fetching food orders: $e");
    }
  }

  Future<FoodOrder> placeFoodOrder(String deliveryMethod, String destinationDetail) async {
    if (_accessToken == null) {
      throw Exception("User is not authenticated");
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
      itemsList.add({
        "menu_item_id": int.parse(item.foodItem.id),
        "quantity": item.quantity,
        "special_notes": item.notes,
        "choice_id": item.selectedChoice?.id,
        "accompaniment_id": item.selectedAccompaniment?.id,
        if (extrasList.isNotEmpty) "extras": extrasList,
      });
    }

    final body = {
      "customer_id": userProfile.customerId,
      "seating_location": deliveryMethod == "Room Service" ? "Room Service" : "Table",
      "delivery_option": "Premises",
      "delivery_address": destinationDetail,
      "items": itemsList,
    };

    final url = Uri.parse('$baseUrl/api/v1/restaurant/orders');
    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_accessToken',
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final orderJson = jsonDecode(response.body);
        final newOrder = FoodOrder.fromJson(orderJson, menu);
        
        foodOrders.insert(0, newOrder);
        clearCart();
        notifyListeners();
        return newOrder;
      } else {
        String detail = 'Failed to place order';
        try {
          final errBody = jsonDecode(response.body);
          if (errBody['detail'] != null) {
            detail = errBody['detail'].toString();
          }
        } catch (_) {}
        throw Exception(detail);
      }
    } catch (e) {
      debugPrint("Error placing food order: $e");
      rethrow;
    }
  }

  // Conference Fetch & Booking Actions
  Future<void> fetchConferenceData({bool showLoadingSpinner = true}) async {
    if (showLoadingSpinner) {
      isLoadingConference = true;
      notifyListeners();
    }

    try {
      final hallsResp = await http.get(Uri.parse('$baseUrl/api/v1/conference/halls'));
      final resResp = await http.get(Uri.parse('$baseUrl/api/v1/conference/resources'));
      final mealsResp = await http.get(Uri.parse('$baseUrl/api/v1/conference/meal-packages'));

      if (hallsResp.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(hallsResp.body);
        if (jsonList.isNotEmpty) {
          conferenceHalls = jsonList.map((j) => ConferenceRoom.fromJson(j)).toList();
        }
      }

      if (resResp.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(resResp.body);
        conferenceResources = jsonList.map((j) => ConferenceResource.fromJson(j)).toList();
      }

      if (mealsResp.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(mealsResp.body);
        conferenceMealPackages = jsonList.map((j) => ConferenceMealPackage.fromJson(j)).toList();
      }

      if (_isLoggedIn && userProfile.customerId != null) {
        await fetchConferenceReservations();
      }
    } catch (e) {
      debugPrint("Error fetching conference data from backend: $e");
    } finally {
      isLoadingConference = false;
      notifyListeners();
    }
  }

  Future<void> fetchConferenceReservations() async {
    if (!_isLoggedIn || userProfile.customerId == null) return;
    try {
      final url = Uri.parse('$baseUrl/api/v1/conference/reservations?customer_id=${userProfile.customerId}');
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
        },
      );
      if (response.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(response.body);
        conferenceReservations.clear();
        for (var j in jsonList) {
          conferenceReservations.add(ConferenceReservation.fromJson(j, conferenceHalls));
        }
        notifyListeners();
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
    double? totalPriceOverride,
    String eventName = "Executive Meeting",
  }) async {
    final custId = userProfile.customerId ?? 1;
    final hallIdInt = int.tryParse(room.id) ?? 1;

    final dateStr = "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
    final startHourStr = "${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}:00";
    final endHour = (startTime.hour + durationHours) % 24;
    final endHourStr = "${endHour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}:00";

    final roomCharge = room.hourlyRate * durationHours;
    final amenityCharge = selectedAmenities.length * 15.0 * durationHours;
    final calculatedTotal = totalPriceOverride ?? (roomCharge + amenityCharge);

    final bookingRef = "CONF-${_generateRandomRef()}";

    try {
      final url = Uri.parse('$baseUrl/api/v1/conference/reservations');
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
        'num_participants': room.capacity > 0 ? room.capacity : 20,
        'booking_type': setupLayout,
        'special_requests': selectedAmenities.isNotEmpty ? selectedAmenities.join(', ') : null,
        if (selectedResources != null && selectedResources.isNotEmpty) 'resources': selectedResources,
        if (selectedMeals != null && selectedMeals.isNotEmpty) 'meals': selectedMeals,
      });

      debugPrint("Sending conference reservation request to $url: $body");
      final response = await http.post(url, headers: headers, body: body).timeout(const Duration(seconds: 45));
      debugPrint("Conference reservation response (${response.statusCode}): ${response.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final serverReservation = ConferenceReservation.fromJson(data, conferenceHalls);
        conferenceReservations.insert(0, serverReservation);
        notifyListeners();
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
