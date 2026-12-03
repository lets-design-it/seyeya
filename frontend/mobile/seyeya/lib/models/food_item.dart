class MenuCategory {
  final int id;
  final String name;
  final String description;
  final String? imageUrl;
  final int sortOrder;
  final bool isActive;

  MenuCategory({
    required this.id,
    required this.name,
    required this.description,
    this.imageUrl,
    required this.sortOrder,
    required this.isActive,
  });

  factory MenuCategory.fromJson(Map<String, dynamic> json) {
    String? img = json['image_url'];
    if (img == "string" || img == null || img.isEmpty || !img.startsWith('http')) {
      img = 'https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=100&q=80';
    }
    return MenuCategory(
      id: json['category_id'] ?? 0,
      name: json['category_name'] ?? '',
      description: json['description'] ?? '',
      imageUrl: img,
      sortOrder: json['sort_order'] ?? 0,
      isActive: json['is_active'] ?? true,
    );
  }

  static final List<MenuCategory> mockCategories = [
    MenuCategory(id: 1, name: "Starters", description: "Beginning at the very meal", sortOrder: 0, isActive: true),
    MenuCategory(id: 2, name: "Drinks", description: "Cool refreshing beverages", sortOrder: 1, isActive: true),
    MenuCategory(id: 3, name: "Mains", description: "Satisfying main courses", sortOrder: 2, isActive: true),
    MenuCategory(id: 4, name: "Desserts", description: "Sweet delights", sortOrder: 3, isActive: true),
  ];
}

class MenuExtra {
  final int id;
  final int menuItemId;
  final String name;
  final double price;
  final bool isAvailable;

  MenuExtra({
    required this.id,
    required this.menuItemId,
    required this.name,
    required this.price,
    required this.isAvailable,
  });

  factory MenuExtra.fromJson(Map<String, dynamic> json) {
    return MenuExtra(
      id: json['extra_id'] ?? 0,
      menuItemId: json['menu_item_id'] ?? 0,
      name: json['extra_name'] ?? '',
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      isAvailable: json['is_available'] ?? true,
    );
  }
}

class MenuChoice {
  final int id;
  final int menuItemId;
  final String name;
  final double price;
  final bool isAvailable;

  MenuChoice({
    required this.id,
    required this.menuItemId,
    required this.name,
    required this.price,
    required this.isAvailable,
  });

  factory MenuChoice.fromJson(Map<String, dynamic> json) {
    return MenuChoice(
      id: json['choice_id'] ?? 0,
      menuItemId: json['menu_item_id'] ?? 0,
      name: json['choice_name'] ?? '',
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      isAvailable: json['is_available'] ?? true,
    );
  }
}

class MenuAccompaniment {
  final int id;
  final int menuItemId;
  final String name;
  final double price;
  final bool isAvailable;

  MenuAccompaniment({
    required this.id,
    required this.menuItemId,
    required this.name,
    required this.price,
    required this.isAvailable,
  });

  factory MenuAccompaniment.fromJson(Map<String, dynamic> json) {
    return MenuAccompaniment(
      id: json['accompaniment_id'] ?? 0,
      menuItemId: json['menu_item_id'] ?? 0,
      name: json['accompaniment_name'] ?? '',
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      isAvailable: json['is_available'] ?? true,
    );
  }
}

class FoodItem {
  final String id;
  final String name;
  final String description;
  final double price;
  final String imageUrl;
  final int categoryId;
  final String prepTime;
  final double rating;
  final bool isSpicy;
  final bool isVegetarian;
  final List<MenuExtra> extras;
  final List<MenuChoice> choices;
  final List<MenuAccompaniment> accompaniments;

  const FoodItem({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
    required this.categoryId,
    required this.prepTime,
    required this.rating,
    required this.isSpicy,
    required this.isVegetarian,
    this.extras = const [],
    this.choices = const [],
    this.accompaniments = const [],
  });

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    final name = json['item_name'] ?? '';
    final description = json['description'] ?? '';
    final isSpicy = name.toLowerCase().contains('spicy') || description.toLowerCase().contains('spicy') || description.toLowerCase().contains('fiery');
    final isVegetarian = name.toLowerCase().contains('vegetarian') || description.toLowerCase().contains('vegetarian') || description.toLowerCase().contains('tofu') || description.toLowerCase().contains('salad') || description.toLowerCase().contains('vegan') || name.toLowerCase().contains('salad');

    double price = 0.0;
    if (json['price'] != null) {
      price = double.tryParse(json['price'].toString()) ?? 0.0;
    }

    String prepTime = "15 min";
    if (json['preparation_time'] != null) {
      prepTime = "${json['preparation_time']} min";
    }

    List<MenuExtra> extrasList = [];
    if (json['extras'] != null) {
      extrasList = (json['extras'] as List).map((e) => MenuExtra.fromJson(e)).toList();
    }

    List<MenuChoice> choicesList = [];
    if (json['choices'] != null) {
      choicesList = (json['choices'] as List).map((e) => MenuChoice.fromJson(e)).toList();
    }

    List<MenuAccompaniment> accompanimentsList = [];
    if (json['accompaniments'] != null) {
      accompanimentsList = (json['accompaniments'] as List).map((e) => MenuAccompaniment.fromJson(e)).toList();
    }

    String img = json['image_url'] ?? '';
    if (img == "string" || img.isEmpty || !img.startsWith('http')) {
      img = 'https://images.unsplash.com/photo-1546964124-0cce460f38ef?auto=format&fit=crop&w=600&q=80';
    }

    return FoodItem(
      id: (json['menu_item_id'] ?? '').toString(),
      name: name,
      description: description,
      price: price,
      imageUrl: img,
      categoryId: json['category_id'] ?? 0,
      prepTime: prepTime,
      rating: 4.5 + (name.length % 5) * 0.1,
      isSpicy: isSpicy,
      isVegetarian: isVegetarian,
      extras: extrasList,
      choices: choicesList,
      accompaniments: accompanimentsList,
    );
  }

  static const List<FoodItem> mockMenu = [
    // Starters
    FoodItem(
      id: "food_1",
      name: "Truffle Burrata Salad",
      description: "Creamy Italian burrata served over heirloom cherry tomatoes, wild arugula, drizzled with white truffle oil and an aged balsamic glaze.",
      price: 18.0,
      imageUrl: "https://images.unsplash.com/photo-1540420773420-3366772f4999?auto=format&fit=crop&w=600&q=80",
      categoryId: 1,
      prepTime: "12 min",
      rating: 4.8,
      isSpicy: false,
      isVegetarian: true,
    ),
    FoodItem(
      id: "food_2",
      name: "Seared Scallops",
      description: "Pan-seared jumbo Atlantic scallops resting on a velvet cauliflower purée, topped with crispy pancetta crumbles and herb oil.",
      price: 24.0,
      imageUrl: "https://images.unsplash.com/photo-1532550907401-a500c9a57435?auto=format&fit=crop&w=600&q=80",
      categoryId: 1,
      prepTime: "15 min",
      rating: 4.9,
      isSpicy: false,
      isVegetarian: false,
    ),
    
    // Mains
    FoodItem(
      id: "food_3",
      name: "Wagyu Ribeye Steak",
      description: "Grade A5 Wagyu ribeye grilled to perfection, glazed with garlic-herb butter, accompanied by roasted asparagus and truffle mash.",
      price: 85.0,
      imageUrl: "https://images.unsplash.com/photo-1546964124-0cce460f38ef?auto=format&fit=crop&w=600&q=80",
      categoryId: 3,
      prepTime: "25 min",
      rating: 5.0,
      isSpicy: false,
      isVegetarian: false,
    ),
    FoodItem(
      id: "food_4",
      name: "Lobster Ravioli",
      description: "Handcrafted pasta pockets stuffed with Maine lobster meat in a rich, creamy saffron-brandy reduction sauce and fresh tarragon.",
      price: 42.0,
      imageUrl: "https://images.unsplash.com/photo-1559742811-822873691df8?auto=format&fit=crop&w=600&q=80",
      categoryId: 3,
      prepTime: "20 min",
      rating: 4.7,
      isSpicy: false,
      isVegetarian: false,
    ),
    FoodItem(
      id: "food_5",
      name: "Spicy Sichuan Tofu",
      description: "Silken tofu simmered in a fiery fermented chili bean sauce with Sichuan peppercorns, scallions, and served with jasmine rice.",
      price: 28.0,
      imageUrl: "https://images.unsplash.com/photo-1563379091339-03b21ab4a4f8?auto=format&fit=crop&w=600&q=80",
      categoryId: 3,
      prepTime: "15 min",
      rating: 4.6,
      isSpicy: true,
      isVegetarian: true,
    ),

    // Desserts
    FoodItem(
      id: "food_6",
      name: "Deconstructed Tiramisu",
      description: "Espresso-soaked ladyfingers, whipped mascarpone mousse, dusted with rich Belgian cocoa powder, and dark chocolate curls.",
      price: 14.0,
      imageUrl: "https://images.unsplash.com/photo-1571877227200-a0d98ea607e9?auto=format&fit=crop&w=600&q=80",
      categoryId: 4,
      prepTime: "10 min",
      rating: 4.9,
      isSpicy: false,
      isVegetarian: true,
    ),
    FoodItem(
      id: "food_7",
      name: "Lava Cake with Berries",
      description: "Decadent dark chocolate cake with a molten fudge core, served hot with fresh raspberries and a scoop of vanilla bean gelato.",
      price: 16.0,
      imageUrl: "https://images.unsplash.com/photo-1563729784474-d77dbb933a9e?auto=format&fit=crop&w=600&q=80",
      categoryId: 4,
      prepTime: "12 min",
      rating: 4.8,
      isSpicy: false,
      isVegetarian: true,
    ),

    // Drinks
    FoodItem(
      id: "food_8",
      name: "Signature Golden Elixir",
      description: "A refreshing mocktail crafted with fresh pineapple juice, passionfruit purée, turmeric honey syrup, and topped with sparkling water and edible gold flake.",
      price: 12.0,
      imageUrl: "https://images.unsplash.com/photo-1513558161293-cdaf765ed2fd?auto=format&fit=crop&w=600&q=80",
      categoryId: 2,
      prepTime: "5 min",
      rating: 4.9,
      isSpicy: false,
      isVegetarian: true,
    ),
    FoodItem(
      id: "food_9",
      name: "Vintage Cabernet Sauvignon",
      description: "A full-bodied red wine with notes of dark blackberry, plum, toasted oak, and a velvety smooth dry finish.",
      price: 22.0,
      imageUrl: "https://images.unsplash.com/photo-1506377247377-2a5b3b417ebb?auto=format&fit=crop&w=600&q=80",
      categoryId: 2,
      prepTime: "3 min",
      rating: 4.9,
      isSpicy: false,
      isVegetarian: true,
    ),
  ];
}

class CartItem {
  final FoodItem foodItem;
  int quantity;
  String? notes;
  final MenuChoice? selectedChoice;
  final MenuAccompaniment? selectedAccompaniment;
  final List<MenuExtra> selectedExtras;

  CartItem({
    required this.foodItem,
    this.quantity = 1,
    this.notes,
    this.selectedChoice,
    this.selectedAccompaniment,
    this.selectedExtras = const [],
  });

  double get unitPrice {
    double price = foodItem.price;
    if (selectedChoice != null) {
      price += selectedChoice!.price;
    }
    if (selectedAccompaniment != null) {
      price += selectedAccompaniment!.price;
    }
    for (var extra in selectedExtras) {
      price += extra.price;
    }
    // Check for portion markup in notes
    if (notes != null && notes!.contains("Portion: Large")) {
      price += 8.0;
    }
    return price;
  }

  double get totalPrice => unitPrice * quantity;
}

class FoodOrder {
  final String id;
  final List<CartItem> items;
  final DateTime orderTime;
  final String deliveryMethod; // "Room Service", "Table", or "Delivery"
  final String destinationDetail; // e.g. "Room 402", "Table #12", "Address..."
  final double subtotal;
  final double deliveryFee;
  final double taxAmount;
  final double totalPrice;
  final String orderReference;
  String status; // "Order Placed", "Confirmed", "Preparing", "Ready", "Out for Delivery", "Delivered", "Cancelled"
  final double amountPaid;
  final double balanceDue;
  final String paymentStatus;
  final int? customerId;
  final String rawStatus;

  FoodOrder({
    required this.id,
    required this.items,
    required this.orderTime,
    required this.deliveryMethod,
    required this.destinationDetail,
    required this.subtotal,
    required this.deliveryFee,
    required this.taxAmount,
    required this.totalPrice,
    required this.orderReference,
    this.status = "Preparing",
    this.amountPaid = 0.0,
    this.balanceDue = 0.0,
    this.paymentStatus = "Pending",
    this.customerId,
    this.rawStatus = "Pending",
  });

  FoodOrder copyWith({
    String? id,
    List<CartItem>? items,
    DateTime? orderTime,
    String? deliveryMethod,
    String? destinationDetail,
    double? subtotal,
    double? deliveryFee,
    double? taxAmount,
    double? totalPrice,
    String? orderReference,
    String? status,
    double? amountPaid,
    double? balanceDue,
    String? paymentStatus,
    int? customerId,
    String? rawStatus,
  }) {
    return FoodOrder(
      id: id ?? this.id,
      items: items ?? this.items,
      orderTime: orderTime ?? this.orderTime,
      deliveryMethod: deliveryMethod ?? this.deliveryMethod,
      destinationDetail: destinationDetail ?? this.destinationDetail,
      subtotal: subtotal ?? this.subtotal,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      taxAmount: taxAmount ?? this.taxAmount,
      totalPrice: totalPrice ?? this.totalPrice,
      orderReference: orderReference ?? this.orderReference,
      status: status ?? this.status,
      amountPaid: amountPaid ?? this.amountPaid,
      balanceDue: balanceDue ?? this.balanceDue,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      customerId: customerId ?? this.customerId,
      rawStatus: rawStatus ?? this.rawStatus,
    );
  }

  factory FoodOrder.fromJson(Map<String, dynamic> json, List<FoodItem> menuItems) {
    final List<dynamic> itemsJson = json['items'] ?? [];
    final List<CartItem> cartItems = [];
    
    for (var itemJson in itemsJson) {
      final int menuItemId = itemJson['menu_item_id'] ?? 0;
      FoodItem? matchedFoodItem;
      try {
        matchedFoodItem = menuItems.firstWhere((item) => item.id == menuItemId.toString());
      } catch (_) {
        matchedFoodItem = FoodItem(
          id: menuItemId.toString(),
          name: "Dish #$menuItemId",
          description: "",
          price: double.tryParse(itemJson['unit_price']?.toString() ?? '0') ?? 0.0,
          imageUrl: "https://images.unsplash.com/photo-1546964124-0cce460f38ef?auto=format&fit=crop&w=600&q=80",
          categoryId: 0,
          prepTime: "15 min",
          rating: 4.5,
          isSpicy: false,
          isVegetarian: false,
        );
      }
      
      MenuChoice? choice;
      if (itemJson['choice_id'] != null) {
        try {
          choice = matchedFoodItem.choices.firstWhere((c) => c.id == itemJson['choice_id']);
        } catch (_) {}
      }
      
      MenuAccompaniment? accompaniment;
      if (itemJson['accompaniment_id'] != null) {
        try {
          accompaniment = matchedFoodItem.accompaniments.firstWhere((a) => a.id == itemJson['accompaniment_id']);
        } catch (_) {}
      }

      final List<MenuExtra> extras = [];
      if (itemJson['extras'] != null) {
        for (var extraJson in itemJson['extras']) {
          final int extraId = extraJson['extra_id'] ?? 0;
          try {
            final ext = matchedFoodItem.extras.firstWhere((e) => e.id == extraId);
            extras.add(ext);
          } catch (_) {}
        }
      }
      
      cartItems.add(CartItem(
        foodItem: matchedFoodItem,
        quantity: itemJson['quantity'] ?? 1,
        notes: itemJson['special_notes'],
        selectedChoice: choice,
        selectedAccompaniment: accompaniment,
        selectedExtras: extras,
      ));
    }
    
    final String backendStatus = (json['order_status'] ?? json['status'] ?? 'Pending').toString();
    final String normalized = backendStatus.trim().toLowerCase();
    String status = "Preparing";
    if (normalized == 'pending' || normalized == 'order placed') {
      status = "Order Placed";
    } else if (normalized == 'confirmed' || normalized == 'accepted') {
      status = "Confirmed";
    } else if (normalized == 'preparing' || normalized == 'in prep' || normalized == 'cooking') {
      status = "Preparing";
    } else if (normalized == 'ready' || normalized == 'ready for delivery' || normalized == 'ready for pickup') {
      status = "Ready";
    } else if (normalized == 'out for delivery' || normalized == 'dispatched' || normalized == 'on the way') {
      status = "Out for Delivery";
    } else if (normalized == 'delivered' || normalized == 'completed' || normalized == 'served') {
      status = "Delivered";
    } else if (normalized == 'cancelled' || normalized == 'rejected') {
      status = "Cancelled";
    } else {
      status = backendStatus;
    }
    
    final double rawSubtotal = double.tryParse(json['sub_total']?.toString() ?? '0') ?? 0.0;
    final double rawDelivery = double.tryParse(json['delivery_charge']?.toString() ?? '0') ?? 0.0;
    final double rawTax = double.tryParse(json['tax_amount']?.toString() ?? '0') ?? 0.0;
    final double rawTotal = double.tryParse(json['total_amount']?.toString() ?? '0') ?? 0.0;
    final double rawPaid = double.tryParse(json['amount_paid']?.toString() ?? '0') ?? 0.0;
    final double rawBalance = double.tryParse(json['balance_due']?.toString() ?? '0') ?? 0.0;

    final double itemsInclusiveTotal = cartItems.fold(0.0, (sum, item) => sum + item.totalPrice);
    final double fallbackTax = double.parse((itemsInclusiveTotal * (18.0 / 118.0)).toStringAsFixed(2));
    final double fallbackSubtotal = double.parse((itemsInclusiveTotal - fallbackTax).toStringAsFixed(2));
    final double finalSubtotal = rawSubtotal > 0 ? rawSubtotal : fallbackSubtotal;
    final double finalDelivery = rawDelivery;
    final double finalTax = rawTax > 0 ? rawTax : fallbackTax;
    final double finalTotal = rawTotal > 0 ? rawTotal : double.parse((itemsInclusiveTotal + finalDelivery).toStringAsFixed(2));

    final int? ordCustId = json['customer_id'] is int 
        ? json['customer_id'] as int 
        : int.tryParse(json['customer_id']?.toString() ?? '');

    return FoodOrder(
      id: (json['order_id'] ?? '').toString(),
      items: cartItems,
      orderTime: json['created_at'] != null ? DateTime.tryParse(json['created_at']) ?? DateTime.now() : DateTime.now(),
      deliveryMethod: (json['delivery_option'] == 'Remote' || json['delivery_option'] == 'Outside') ? 'Delivery' : 'Room Service',
      destinationDetail: json['delivery_address'] ?? '',
      subtotal: finalSubtotal,
      deliveryFee: finalDelivery,
      taxAmount: finalTax,
      totalPrice: finalTotal,
      orderReference: json['order_number'] ?? json['order_reference'] ?? '',
      status: status,
      amountPaid: rawPaid,
      balanceDue: rawBalance,
      paymentStatus: json['payment_status'] ?? 'Pending',
      customerId: ordCustId,
      rawStatus: backendStatus,
    );
  }
}
