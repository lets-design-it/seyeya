import 'dart:async';
import 'package:flutter/material.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/booking_success_dialog.dart';
import '../../widgets/checkout_payment_sheet.dart';
import '../../state/app_state.dart';
import '../../models/food_item.dart';
import '../main_navigation.dart';
import '../profile/profile_screen.dart';
import '../bookings/bookings_history_screen.dart';

// ==========================================
// 1. RESTAURANT MENU SCREEN
// ==========================================
class RestaurantMenuScreen extends StatefulWidget {
  const RestaurantMenuScreen({super.key});

  @override
  State<RestaurantMenuScreen> createState() => _RestaurantMenuScreenState();
}

class _RestaurantMenuScreenState extends State<RestaurantMenuScreen> {
  MenuCategory? _selectedCategory;
  String _searchQuery = "";
  bool _showFilters = false;
  bool _onlyVegetarian = false;
  bool _onlySpicy = false;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  double _scrollOffset = 0.0;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (mounted) {
        setState(() {
          _scrollOffset = _scrollController.offset;
        });
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final state = AppStateProvider.of(context);
      await state.fetchMenu();
      if (state.categories.isNotEmpty) {
        setState(() {
          _selectedCategory = state.categories.first;
        });
      }
    });

    // Poll the backend every 5 seconds for database changes (without full-screen loading interruption)
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted) {
        AppStateProvider.of(context).fetchMenu(showLoadingSpinner: false);
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    if (_selectedCategory == null && state.categories.isNotEmpty) {
      _selectedCategory = state.categories.first;
    }

    // Filtering items
    final filteredMenu = state.menu.where((item) {
      final matchesCategory = _selectedCategory == null || item.categoryId == _selectedCategory!.id;
      final matchesSearch = item.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                            item.description.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesVegetarian = !_onlyVegetarian || item.isVegetarian;
      final matchesSpicy = !_onlySpicy || item.isSpicy;
      
      return matchesCategory && matchesSearch && matchesVegetarian && matchesSpicy;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 160.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Immersive Hero Image & Scroll Parallax
                _buildImmersiveHero(context),
                const SizedBox(height: 24),
                
                // 2. Safari Lodging Details Card
                //_buildRestaurantInfoSection(),
                //const SizedBox(height: 32),

                // 3. Today's Chef Recommendation Card
                //_buildChefRecommendation(context, state),
                //const SizedBox(height: 32),

                // 4. Search and Filter Bar
                _buildPremiumSearchBar(),
                if (_showFilters) ...[
                  const SizedBox(height: 16),
                  _buildFilterPillsRow(),
                ],
                const SizedBox(height: 32),

                // 5. Cuisine Collections
                _buildCuisineMoodCollections(),
                const SizedBox(height: 32),

                // 6. Food Categories & Emojis
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Text(
                    "Explore the Menu",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: HotelTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _buildCategorySelectorRow(state),
                const SizedBox(height: 24),

                // 7. Menu List
                state.isLoadingMenu
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24.0),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : filteredMenu.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: Text(
                                "No gourmet dishes found.",
                                style: TextStyle(color: HotelTheme.textSecondary),
                              ),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            itemCount: filteredMenu.length,
                            itemBuilder: (context, index) {
                              final item = filteredMenu[index];
                              return _buildMockupFoodCard(item, state);
                            },
                          ),
              ],
            ),
          ),

          // Floating Cart Bar (Safari lodge style)
          if (state.cartCount > 0)
            Positioned(
              bottom: 110,
              left: 16,
              right: 16,
              child: _buildFloatingCartBar(state),
            ),
        ],
      ),
    );
  }

  Widget _buildImmersiveHero(BuildContext context) {
    double heroHeight = 360.0 - (_scrollOffset * 0.4);
    if (heroHeight < 160) heroHeight = 160;
    
    return Stack(
      children: [
        Container(
          height: heroHeight,
          width: double.infinity,
          child: Image.network(
            "https://images.unsplash.com/photo-1600565193348-f74bd3c7ccdf?q=80&w=1200&auto=format&fit=crop",
            fit: BoxFit.cover,
          ),
        ),
        Container(
          height: heroHeight,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.black.withOpacity(0.85),
                Colors.black.withOpacity(0.2),
                Colors.transparent,
              ],
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
            ),
          ),
        ),
        Positioned(
          bottom: 24,
          left: 20,
          right: 20,
          child: AnimatedOpacity(
            opacity: heroHeight > 200 ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.star, color: Colors.amber, size: 14),
                    Icon(Icons.star, color: Colors.amber, size: 14),
                    Icon(Icons.star, color: Colors.amber, size: 14),
                    Icon(Icons.star, color: Colors.amber, size: 14),
                    Icon(Icons.star, color: Colors.amber, size: 14),
                    SizedBox(width: 6),
                    Text(
                      "4.9",
                      style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  "Seyeya Restaurant",
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Fine Dining • African Fusion",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withOpacity(0.8),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Breakfast • Lunch • Dinner",
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.white60),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => _showBookTableDialog(context),
                        child: const Text(
                          "Book Table",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: HotelTheme.primaryGold,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () {
                          _scrollController.animateTo(
                            720.0,
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.easeInOut,
                          );
                        },
                        child: const Text(
                          "Explore Menu",
                          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showBookTableDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (c) => BookingSuccessDialog(
        title: "Safari Table Reserved",
        subtitle: "We have reserved a premium savannah-view table for you.",
        bookingType: "table",
        details: const {
          "Location": "Seyeya Main Deck",
          "Guests": "2 Persons",
          "Time": "Today, 7:30 PM",
          "Status": "Confirmed",
        },
        onViewBookings: () => Navigator.pop(c),
      ),
    );
  }

  Widget _buildRestaurantInfoSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: HotelTheme.backgroundCards,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildSafariBadgeItem(Icons.star, "★★★★★ 4.9", Colors.amber),
          _buildSafariBadgeItem(Icons.restaurant, "African Fusion", HotelTheme.primaryGold),
          _buildSafariBadgeItem(Icons.access_time, "Open till 11PM", Colors.green),
          _buildSafariBadgeItem(Icons.eco, "Farm to Table", Colors.teal),
        ],
      ),
    );
  }

  Widget _buildSafariBadgeItem(IconData icon, String text, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(height: 6),
        Text(
          text,
          style: TextStyle(
            color: HotelTheme.textPrimary,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildChefRecommendation(BuildContext context, AppState state) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Today's Chef Recommendation",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: HotelTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: HotelTheme.backgroundCards,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.black.withOpacity(0.06)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  child: Image.network(
                    "https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2?q=80&w=600&auto=format&fit=crop",
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              "Grilled Tilapia",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: HotelTheme.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            state.formatPrice(32.00),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: HotelTheme.primaryGold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: const [
                          Icon(Icons.star, color: Colors.amber, size: 14),
                          Icon(Icons.star, color: Colors.amber, size: 14),
                          Icon(Icons.star, color: Colors.amber, size: 14),
                          Icon(Icons.star, color: Colors.amber, size: 14),
                          Icon(Icons.star, color: Colors.amber, size: 14),
                          SizedBox(width: 6),
                          Text(
                            "★★★★★ (Chef James Special)",
                            style: TextStyle(color: Colors.grey, fontSize: 11, fontStyle: FontStyle.italic),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Fresh woodfired Grilled Tilapia prepared by Chef James, seasoned with wild garlic, indigenous bush herbs, served with organic tubers.",
                        style: TextStyle(
                          fontSize: 13,
                          color: HotelTheme.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _buildMiniChip("⏱ 20 min"),
                          const SizedBox(width: 8),
                          _buildMiniChip("🔥 Mild"),
                          const SizedBox(width: 8),
                          _buildMiniChip("🥩 Protein-Rich"),
                          const SizedBox(width: 8),
                          _buildMiniChip("🌱 Organic"),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: HotelTheme.primaryGold,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            final customTilapia = FoodItem(
                              id: "chef_grilled_tilapia",
                              name: "Grilled Tilapia",
                              description: "Fresh woodfired Grilled Tilapia prepared by Chef James.",
                              price: 32.0,
                              imageUrl: "https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2?q=80&w=600&auto=format&fit=crop",
                              categoryId: 999,
                              prepTime: "20 min",
                              rating: 4.9,
                              isSpicy: false,
                              isVegetarian: false,
                              extras: [],
                            );
                            state.addToCart(customTilapia);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text("Added Grilled Tilapia to cart"),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          child: const Text(
                            "Reserve",
                            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.04),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: HotelTheme.textSecondary,
        ),
      ),
    );
  }

  Widget _buildPremiumSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: HotelTheme.backgroundCards,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.black.withOpacity(0.06)),
        ),
        child: Row(
          children: [
            Icon(Icons.search, size: 18, color: Colors.orange[400]),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val;
                  });
                },
                style: TextStyle(fontSize: 14, color: HotelTheme.textPrimary),
                decoration: InputDecoration(
                  hintText: "Search Signature Dishes",
                  hintStyle: TextStyle(color: HotelTheme.textSecondary.withOpacity(0.5)),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (_searchQuery.isNotEmpty)
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(Icons.clear, size: 18, color: HotelTheme.textSecondary),
                onPressed: () {
                  setState(() {
                    _searchController.clear();
                    _searchQuery = "";
                  });
                },
              ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: () {
                setState(() {
                  _showFilters = !_showFilters;
                });
              },
              child: Icon(
                Icons.tune_outlined,
                size: 20,
                color: _showFilters ? HotelTheme.primaryGold : HotelTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCuisineMoodCollections() {
    final List<Map<String, String>> collections = [
      {
        "title": "African Fusion",
        "count": "8 Dishes",
        "image": "https://images.unsplash.com/photo-1544025162-d76694265947?q=80&w=300&auto=format&fit=crop"
      },
      {
        "title": "Woodfired Grill",
        "count": "12 Dishes",
        "image": "https://images.unsplash.com/photo-1555939594-58d7cb561ad1?q=80&w=300&auto=format&fit=crop"
      },
      {
        "title": "Wilderness Salads",
        "count": "5 Dishes",
        "image": "https://images.unsplash.com/photo-1512621776951-a57141f2eefd?q=80&w=300&auto=format&fit=crop"
      },
      {
        "title": "Lodge Cocktails",
        "count": "6 Dishes",
        "image": "https://images.unsplash.com/photo-1514362545857-3bc16c4c7d1b?q=80&w=300&auto=format&fit=crop"
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Text(
            "Cuisine Collections",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: HotelTheme.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 140,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            itemCount: collections.length,
            itemBuilder: (context, index) {
              final col = collections[index];
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _searchQuery = col["title"]!;
                    _searchController.text = col["title"]!;
                  });
                },
                child: Container(
                  width: 140,
                  margin: const EdgeInsets.symmetric(horizontal: 4.0),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    image: DecorationImage(
                      image: NetworkImage(col["image"]!),
                      fit: BoxFit.cover,
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withOpacity(0.7),
                          Colors.black.withOpacity(0.1),
                        ],
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                      ),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          col["title"]!,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          col["count"]!,
                          style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCategorySelectorRow(AppState state) {
    if (state.categories.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 38,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20.0),
        itemCount: state.categories.length + 1,
        itemBuilder: (context, index) {
          final isAllOption = index == 0;
          final category = isAllOption ? null : state.categories[index - 1];
          final isSelected = isAllOption ? _selectedCategory == null : _selectedCategory?.id == category?.id;

          String emoji = "🍽";
          final catName = (category?.name ?? "").toLowerCase();
          if (isAllOption) {
            emoji = "🍽";
          } else if (catName.contains("breakfast")) {
            emoji = "🍳";
          } else if (catName.contains("dining") || catName.contains("main") || catName.contains("grill")) {
            emoji = "🥩";
          } else if (catName.contains("dessert") || catName.contains("sweet") || catName.contains("cake")) {
            emoji = "🍰";
          } else if (catName.contains("drink") || catName.contains("wine") || catName.contains("beverage") || catName.contains("cocktail")) {
            emoji = "🍷";
          } else if (catName.contains("salad") || catName.contains("veg")) {
            emoji = "🥗";
          }

          final label = isAllOption ? "All" : "$emoji ${category?.name}";
          
          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ChoiceChip(
              label: Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : HotelTheme.textSecondary,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _selectedCategory = category;
                  });
                }
              },
              selectedColor: HotelTheme.primaryGold,
              backgroundColor: HotelTheme.backgroundCards,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isSelected ? HotelTheme.primaryGold : Colors.black.withOpacity(0.06),
                ),
              ),
              showCheckmark: false,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterPillsRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Row(
        children: [
          _buildFilterPill(
            label: "Vegetarian",
            icon: Icons.spa_outlined,
            activeColor: Colors.green,
            isActive: _onlyVegetarian,
            onTap: () {
              setState(() {
                _onlyVegetarian = !_onlyVegetarian;
              });
            },
          ),
          _buildFilterPill(
            label: "Spicy",
            icon: Icons.whatshot_outlined,
            activeColor: Colors.orange,
            isActive: _onlySpicy,
            onTap: () {
              setState(() {
                _onlySpicy = !_onlySpicy;
              });
            },
          ),
          _buildFilterPill(
            label: "Bestseller",
            icon: Icons.workspace_premium_outlined,
            activeColor: Colors.purple,
            isActive: false,
            onTap: () {},
          ),
          _buildFilterPill(
            label: "Top Rated",
            icon: Icons.star_border_rounded,
            activeColor: Colors.amber,
            isActive: false,
            onTap: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPill({
    required String label,
    required IconData icon,
    required Color activeColor,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? activeColor.withOpacity(0.12) : HotelTheme.backgroundCards,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive ? activeColor : Colors.black.withOpacity(0.06),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 14, color: isActive ? activeColor : HotelTheme.textSecondary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isActive ? activeColor : HotelTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMockupFoodCard(FoodItem item, AppState state) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: HotelTheme.backgroundCards,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => FoodDetailScreen(foodItem: item),
            ),
          );
        },
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  item.imageUrl,
                  height: 95,
                  width: 95,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      height: 95,
                      width: 95,
                      color: Colors.grey[100],
                      alignment: Alignment.center,
                      child: Icon(Icons.restaurant, color: Colors.orange[400], size: 28),
                    );
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: HotelTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: const [
                        Icon(Icons.star, color: Colors.amber, size: 12),
                        Icon(Icons.star, color: Colors.amber, size: 12),
                        Icon(Icons.star, color: Colors.amber, size: 12),
                        Icon(Icons.star, color: Colors.amber, size: 12),
                        Icon(Icons.star_half, color: Colors.amber, size: 12),
                        SizedBox(width: 4),
                        Text(
                          "4.8 (123 Reviews)",
                          style: TextStyle(color: Colors.grey, fontSize: 10),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text("⏱ ${item.prepTime}", style: const TextStyle(fontSize: 10, color: Colors.grey)),
                        const SizedBox(width: 6),
                        if (item.isSpicy) ...[
                          const Text("🔥 Mild", style: TextStyle(fontSize: 10, color: Colors.orange)),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          item.isVegetarian ? "🌿 Organic" : "🥩 Protein",
                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.formatPrice(item.price),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: HotelTheme.primaryGold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () {
                  state.addToCart(item);
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: HotelTheme.primaryGold,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: HotelTheme.primaryGold.withOpacity(0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      )
                    ],
                  ),
                  child: const Center(
                    child: Icon(Icons.add, color: Colors.black, size: 18),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingCartBar(AppState state) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.15), width: 0.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: GlassCard(
          blur: 15,
          radius: 24,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.shopping_bag_outlined, color: Colors.orange, size: 22),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "🛒 ${state.cartCount} Courses Selected",
                        style: TextStyle(
                          color: HotelTheme.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "Fine Dining Order",
                        style: TextStyle(
                          color: HotelTheme.textSecondary.withOpacity(0.7),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const FoodCartScreen(),
                    ),
                  );
                },
                child: Row(
                  children: [
                    Text(
                      state.formatPrice(state.cartTotal),
                      style: TextStyle(
                        color: HotelTheme.primaryGold,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      "Review Order →",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 2. FOOD DETAIL SCREEN (DISH MODIFIERS)
// ==========================================
class FoodDetailScreen extends StatefulWidget {
  final FoodItem foodItem;

  const FoodDetailScreen({super.key, required this.foodItem});

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  int _quantity = 1;
  String _spiciness = "Medium"; // "Mild", "Medium", "Spicy"
  String _portion = "Regular"; // "Regular", "Large"
  final TextEditingController _notesController = TextEditingController();
  MenuChoice? _selectedChoice;
  MenuAccompaniment? _selectedAccompaniment;
  final List<MenuExtra> _selectedExtras = [];

  @override
  void initState() {
    super.initState();
    if (widget.foodItem.choices.isNotEmpty) {
      _selectedChoice = widget.foodItem.choices.first;
    }
    if (widget.foodItem.accompaniments.isNotEmpty) {
      _selectedAccompaniment = widget.foodItem.accompaniments.first;
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Widget _buildHorizontalSelectableCard({
    required String title,
    required String? priceText,
    required bool isSelected,
    required VoidCallback onTap,
    IconData? leadingIcon,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? HotelTheme.primaryGold.withOpacity(0.12) : Colors.white.withOpacity(0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? HotelTheme.primaryGold : Colors.white.withOpacity(0.08),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leadingIcon != null) ...[
              Icon(
                leadingIcon,
                color: isSelected ? HotelTheme.primaryGold : Colors.white30,
                size: 18,
              ),
              const SizedBox(width: 8),
            ],
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: isSelected ? HotelTheme.primaryGold : HotelTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (priceText != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    priceText,
                    style: TextStyle(
                      color: HotelTheme.primaryGold,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    double basePrice = widget.foodItem.price;
    if (_selectedChoice != null) {
      basePrice += _selectedChoice!.price;
    }
    if (_selectedAccompaniment != null) {
      basePrice += _selectedAccompaniment!.price;
    }
    for (var extra in _selectedExtras) {
      basePrice += extra.price;
    }
    final portionMarkup = _portion == "Large" ? 8.0 : 0.0;
    final finalPrice = (basePrice + portionMarkup) * _quantity;

    return Scaffold(
      body: Stack(
        children: [
          Container(decoration: BoxDecoration(gradient: HotelTheme.bgGradient)),
          
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Large Top Hero Image
                Stack(
                  children: [
                    Container(
                      height: 320,
                      width: double.infinity,
                      child: Image.network(
                        widget.foodItem.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            height: 320,
                            color: Colors.white.withOpacity(0.05),
                            child: Center(
                              child: Icon(
                                Icons.restaurant_menu_outlined,
                                color: HotelTheme.primaryGold,
                                size: 64,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Container(
                      height: 320,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withOpacity(0.7),
                            Colors.black.withOpacity(0.1),
                            Colors.transparent,
                          ],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 44,
                      left: 16,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.5),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ),
                  ],
                ),
                
                // 2. Title, Ratings & Price
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            "${widget.foodItem.rating.toStringAsFixed(1)} Rating",
                            style: TextStyle(color: HotelTheme.textSecondary, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              widget.foodItem.name,
                              style: TextStyle(
                                fontSize: 24, 
                                fontWeight: FontWeight.bold, 
                                color: HotelTheme.textPrimary,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          Text(
                            state.formatPrice(widget.foodItem.price),
                            style: TextStyle(
                              fontSize: 24, 
                              fontWeight: FontWeight.bold, 
                              color: HotelTheme.primaryGold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.foodItem.description,
                        style: TextStyle(color: HotelTheme.textSecondary, height: 1.5, fontSize: 13),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(Icons.access_time_rounded, size: 14, color: HotelTheme.primaryGold),
                          const SizedBox(width: 6),
                          Text(
                            "Preparation time: ${widget.foodItem.prepTime}",
                            style: TextStyle(color: HotelTheme.textSecondary, fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      const Divider(color: Colors.white10, height: 32),

                      // 6. Spice Level (if applicable)
                      if (widget.foodItem.isSpicy) ...[
                        Text("Spice Modifier", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: HotelTheme.textPrimary)),
                        const SizedBox(height: 12),
                        Row(
                          children: ["Mild", "Medium", "Spicy"].map((opt) {
                            final isSel = _spiciness == opt;
                            return Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                child: InteractiveCard(
                                  onTap: () => setState(() => _spiciness = opt),
                                  child: GlassCard(
                                    blur: 5,
                                    radius: 12,
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    gradient: isSel ? HotelTheme.goldGradient : null,
                                    child: Center(
                                      child: Text(
                                        opt,
                                        style: TextStyle(
                                          color: isSel ? const Color(0xFF020617) : Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Choices Section
                      if (widget.foodItem.choices.isNotEmpty) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: HotelTheme.primaryGold.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.tune_rounded,
                                size: 16,
                                color: HotelTheme.primaryGold,
                              ),
                            ),

                            const SizedBox(width: 10),

                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Customize Style",
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: HotelTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "Required • Select one",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: HotelTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Column(
                          children: widget.foodItem.choices.map((choice) {
                            final isSelected = _selectedChoice?.id == choice.id;
                            return GestureDetector(
                              onTap: () => setState(() => _selectedChoice = choice),
                              child: AnimatedScale(
                                scale: isSelected ? 1.015 : 1,
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOut,
                                child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOut,
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                                decoration: BoxDecoration(
                                  color: isSelected ? HotelTheme.primaryGold.withOpacity(0.12) : Colors.white.withOpacity(0.03),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected ? HotelTheme.primaryGold : Colors.white.withOpacity(0.08),
                                    width: 1.5,
                                  ),
                                  boxShadow: isSelected ? [
                                    BoxShadow(
                                      color: HotelTheme.primaryGold.withOpacity(0.08),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    )
                                  ] : [],
                                ),
                                child: Row(
                                  children: [
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isSelected
                                              ? HotelTheme.primaryGold
                                              : Colors.white.withOpacity(.35),
                                          width: 2,
                                        ),
                                      ),
                                      child: isSelected
                                          ? Center(
                                              child: Container(
                                                width: 10,
                                                height: 10,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: HotelTheme.primaryGold,
                                                ),
                                              ),
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        choice.name,
                                        style: TextStyle(
                                          color: isSelected ? HotelTheme.primaryGold : HotelTheme.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (choice.price > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: HotelTheme.primaryGold.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          "+${state.formatPrice(choice.price)}",
                                          style: TextStyle(
                                            color: HotelTheme.primaryGold,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      )
                                  ],
                                ),
                              ),
                              
                            ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Accompaniments Section
                      if (widget.foodItem.accompaniments.isNotEmpty) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: HotelTheme.primaryGold.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.flatware_rounded,
                                size: 16,
                                color: HotelTheme.primaryGold,
                              ),
                            ),

                            const SizedBox(width: 10),

                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Select Side Dish",
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: HotelTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "Optional • Select one",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: HotelTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: widget.foodItem.accompaniments.map((acc) {
                              final isSelected = _selectedAccompaniment?.id == acc.id;

                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedAccompaniment = acc;
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    width: 150,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? HotelTheme.primaryGold.withOpacity(0.12)
                                          : Colors.white.withOpacity(0.03),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isSelected
                                            ? HotelTheme.primaryGold
                                            : Colors.white.withOpacity(0.10),
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                      boxShadow: isSelected
                                          ? [
                                              BoxShadow(
                                                color: HotelTheme.primaryGold.withOpacity(.15),
                                                blurRadius: 12,
                                                offset: const Offset(0, 5),
                                              )
                                            ]
                                          : [],
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [

                                        // Row(
                                        //   mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        //   children: [
                                        //     Icon(
                                        //       Icons.restaurant_rounded,
                                        //       size: 18,
                                        //       color: isSelected
                                        //           ? HotelTheme.primaryGold
                                        //           : HotelTheme.textSecondary,
                                        //     ),

                                        //     if (isSelected)
                                        //       Icon(
                                        //         Icons.check_circle_rounded,
                                        //         size: 18,
                                        //         color: HotelTheme.primaryGold,
                                        //       ),
                                        //   ],
                                        // ),
                                        Text(
                                          acc.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: isSelected
                                                ? HotelTheme.primaryGold
                                                : HotelTheme.textPrimary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),

                                        const SizedBox(height: 6),

                                        Text(
                                          acc.price > 0
                                              ? "+${state.formatPrice(acc.price)}"
                                              : "Included",
                                          style: TextStyle(
                                            color: HotelTheme.primaryGold,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Extras Section
                      if (widget.foodItem.extras.isNotEmpty) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: HotelTheme.primaryGold.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.add_circle_outline_rounded,
                                size: 16,
                                color: HotelTheme.primaryGold,
                              ),
                            ),

                            const SizedBox(width: 10),

                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Add Toppings & Extras",
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: HotelTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "Optional • Select multiple",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: HotelTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: widget.foodItem.extras.map((extra) {
                            final isSelected = _selectedExtras.any((e) => e.id == extra.id);

                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedExtras.removeWhere((e) => e.id == extra.id);
                                  } else {
                                    _selectedExtras.add(extra);
                                  }
                                });
                              },
                              child: AnimatedScale(
                                scale: isSelected ? 1.05 : 1,
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOut,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOut,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? HotelTheme.primaryGold.withOpacity(0.15)
                                        : Colors.white.withOpacity(0.03),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: isSelected
                                          ? HotelTheme.primaryGold
                                          : Colors.white.withOpacity(0.10),
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                    boxShadow: isSelected
                                        ? [
                                            BoxShadow(
                                              color: HotelTheme.primaryGold.withOpacity(0.15),
                                              blurRadius: 12,
                                              offset: const Offset(0, 5),
                                            ),
                                          ]
                                        : [],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AnimatedSwitcher(
                                        duration: const Duration(milliseconds: 180),
                                        child: isSelected
                                            ? Icon(
          Icons.check_circle_rounded,
          key: const ValueKey(true),
          size: 22,
          color: HotelTheme.primaryGold,
        )
                                            : Icon(
          Icons.circle_outlined,
          key: const ValueKey(false),
          size: 22,
          color: Colors.white38,
        ),
                                      ),

                                      if (isSelected)
                                        const SizedBox(width: 6),

                                      Text(
                                        extra.name,
                                        style: TextStyle(
                                          color: isSelected
                                              ? HotelTheme.primaryGold
                                              : HotelTheme.textSecondary,
                                          fontSize: 12,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                        ),
                                      ),

                                      if (extra.price > 0) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: HotelTheme.primaryGold.withOpacity(.12),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            "+${state.formatPrice(extra.price)}",
                                            style: TextStyle(
                                              color: HotelTheme.primaryGold,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // 7. Special Notes Text Field
                      Text("Special Requests / Allergy info", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: HotelTheme.textPrimary)),
                      const SizedBox(height: 8),
                      GlassCard(
                        blur: 10,
                        radius: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: TextField(
                          controller: _notesController,
                          maxLines: 2,
                          style: TextStyle(color: HotelTheme.textPrimary, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: "E.g. No onions, sauce on the side, extra ice...",
                            hintStyle: TextStyle(color: HotelTheme.textSecondary.withOpacity(0.5)),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // 8. Quantity Counter
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("Set Quantity", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: HotelTheme.textPrimary)),
                          Row(
                            children: [
                              IconButton(
                                icon: Icon(Icons.remove_circle_outline, color: HotelTheme.textSecondary),
                                onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                              ),
                              Text(
                                "$_quantity",
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              IconButton(
                                icon: Icon(Icons.add_circle_outline, color: HotelTheme.primaryGold),
                                onPressed: () => setState(() => _quantity++),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Bottom Add button
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: GoldButton(
                  onTap: () {
                    final List<String> specList = [];
                    if (_portion != "Regular") specList.add("Portion: $_portion");
                    if (widget.foodItem.isSpicy) specList.add("Spicy: $_spiciness");
                    if (_notesController.text.trim().isNotEmpty) specList.add("Note: ${_notesController.text}");
                    
                    final combinedNotes = specList.isEmpty ? null : specList.join(" | ");

                    state.addToCart(
                      widget.foodItem,
                      quantity: _quantity,
                      notes: combinedNotes,
                      selectedChoice: _selectedChoice,
                      selectedAccompaniment: _selectedAccompaniment,
                      selectedExtras: List.from(_selectedExtras),
                    );
                    Navigator.pop(context);
                  },
                  child: Text("Add to Dining Order • ${state.formatPrice(finalPrice)}"),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailMetricCard(String title, String val) {
    return Container(
      width: 100,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: HotelTheme.backgroundCards,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(color: HotelTheme.textSecondary, fontSize: 10, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            val,
            style: TextStyle(color: HotelTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 3. FOOD CART SCREEN (DELIVERY OPTIONS)
// ==========================================
class FoodCartScreen extends StatefulWidget {
  const FoodCartScreen({super.key});

  @override
  State<FoodCartScreen> createState() => _FoodCartScreenState();
}

class _FoodCartScreenState extends State<FoodCartScreen> {
  String _deliveryMethod = "Room Service"; // "Room Service", "Restaurant Table"
  final TextEditingController _destinationController = TextEditingController(text: "402"); // default room

  @override
  void dispose() {
    _destinationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final subtotal = state.cartTotal;
    const serviceCharge = 5.0;
    final total = subtotal + serviceCharge;

    return Scaffold(
      appBar: AppBar(
        title: const Text("DINING CART REVIEW"),
      ),
      body: Stack(
        children: [
          Container(decoration: BoxDecoration(gradient: HotelTheme.bgGradient)),
          
          state.cart.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shopping_bag_outlined, size: 60, color: HotelTheme.textMuted),
                      const SizedBox(height: 16),
                      Text("Your cart is empty", style: TextStyle(color: HotelTheme.textSecondary, fontSize: 16)),
                      const SizedBox(height: 16),
                      GlassButton(
                        width: 160,
                        onTap: () => Navigator.pop(context),
                        child: const Text("Back to Menu"),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Cart Item List
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: state.cart.length,
                        itemBuilder: (context, index) {
                          final item = state.cart[index];
                          return _buildCartItemCard(item, state);
                        },
                      ),
                      const SizedBox(height: 24),

                      // Delivery Toggles
                      Text("Serving Options", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: HotelTheme.textPrimary)),
                      const SizedBox(height: 12),
                      Row(
                        children: ["Room Service", "Restaurant Table"].map((opt) {
                          final isSel = _deliveryMethod == opt;
                          return Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              child: InteractiveCard(
                                onTap: () {
                                  setState(() {
                                    _deliveryMethod = opt;
                                    _destinationController.text = opt == "Room Service" ? "402" : "Table 15";
                                  });
                                },
                                child: GlassCard(
                                  blur: 5,
                                  radius: 14,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  gradient: isSel ? HotelTheme.goldGradient : null,
                                  child: Center(
                                    child: Text(
                                      opt,
                                      style: TextStyle(
                                        color: isSel ? const Color(0xFF020617) : Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      // Serving Destination Input
                      GlassCard(
                        blur: 10,
                        radius: 14,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Row(
                          children: [
                            Icon(
                              _deliveryMethod == "Room Service" ? Icons.room_service : Icons.table_bar,
                              color: HotelTheme.primaryGold,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _destinationController,
                                style: TextStyle(color: HotelTheme.textPrimary, fontSize: 14),
                                decoration: InputDecoration(
                                  labelText: _deliveryMethod == "Room Service" ? "Room Suite Number" : "Table Number",
                                  labelStyle: TextStyle(color: HotelTheme.textSecondary, fontSize: 12),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Invoice Summary
                      Text("Summary", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: HotelTheme.textPrimary)),
                      const SizedBox(height: 12),
                      GlassCard(
                        blur: 10,
                        radius: 16,
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Items Subtotal", style: TextStyle(color: HotelTheme.textSecondary)),
                                Text(state.formatPrice(subtotal), style: const TextStyle(fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("In-Room Delivery / Service Fee", style: TextStyle(color: HotelTheme.textSecondary)),
                                Text(state.formatPrice(5.0), style: const TextStyle(fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const Divider(color: Colors.white10, height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "Dining Total",
                                  style: TextStyle(color: HotelTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                                Text(
                                  state.formatPrice(total),
                                  style: TextStyle(color: HotelTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 18),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

          // Bottom Trigger
          if (state.cart.isNotEmpty)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: GoldButton(
                    onTap: () {
                      final destination = _destinationController.text.trim();
                      final finalDest = destination.isEmpty ? (_deliveryMethod == "Room Service" ? "402" : "Table 15") : destination;

                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (context) {
                          return CheckoutPaymentSheet(
                            totalAmount: total,
                            bookingType: 'food',
                            onConfirm: ({
                              required String ordererName,
                              required String ordererPhone,
                              required String ordererEmail,
                              required String paymentMethod,
                              required Map<String, dynamic> paymentDetails,
                            }) async {
                              // Show loading dialog
                              showDialog(
                                context: context,
                                barrierDismissible: false,
                                builder: (context) => const Center(
                                  child: CircularProgressIndicator(),
                                ),
                              );

                              try {
                                final order = await state.placeFoodOrder(_deliveryMethod, finalDest);
                                
                                if (!mounted) return;

                                // Close loading dialog
                                Navigator.pop(context);

                                // Calculate summary breakdown for dialog
                                final foodSummaryMap = <String, String>{};
                                for (var item in order.items) {
                                  foodSummaryMap[item.foodItem.name] = "${item.quantity}x (${state.formatPrice(item.totalPrice)})";
                                }
                                foodSummaryMap["Orderer"] = "$ordererName ($ordererPhone)";
                                foodSummaryMap["Delivery Type"] = _deliveryMethod;
                                foodSummaryMap["Destination"] = finalDest;
                                foodSummaryMap["Service Charge"] = state.formatPrice(serviceCharge.toDouble());
                                foodSummaryMap["Payment"] = paymentMethod.toUpperCase();
                                foodSummaryMap["Order Reference"] = order.orderReference;
                                foodSummaryMap["Total Cost"] = state.formatPrice(order.totalPrice + serviceCharge);

                                // Success modal
                                showDialog(
                                  context: context,
                                  barrierDismissible: false,
                                  builder: (context) {
                                    return BookingSuccessDialog(
                                      title: "Gastronomy Order Placed!",
                                      subtitle: "Our kitchen is prepping your gourmet selections.",
                                      bookingType: 'food',
                                      details: foodSummaryMap,
                                      onViewBookings: () {
                                        Navigator.of(context).pushAndRemoveUntil(
                                          MaterialPageRoute(builder: (context) => const MainNavigation(initialTab: 0)),
                                          (route) => false,
                                        );
                                        Navigator.of(context).push(
                                          MaterialPageRoute(builder: (context) => const ProfileScreen()),
                                        );
                                        Navigator.of(context).push(
                                          MaterialPageRoute(builder: (context) => const BookingsHistoryScreen()),
                                        );
                                      },
                                    );
                                  },
                                );
                              } catch (e) {
                                if (!mounted) return;
                                // Close loading dialog
                                Navigator.pop(context);

                                // Show error SnackBar
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text("Failed to place order: $e"),
                                    backgroundColor: Colors.red[800],
                                  ),
                                );
                              }
                            },
                          );
                        },
                      );
                    },
                    child: Text("Place Culinary Order • ${state.formatPrice(total)}"),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCartItemCard(CartItem item, AppState state) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        blur: 10,
        radius: 16,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                item.foodItem.imageUrl,
                height: 55,
                width: 55,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    height: 55,
                    width: 55,
                    color: Colors.white.withOpacity(0.05),
                    child: Center(
                      child: Icon(
                        Icons.restaurant_menu_outlined,
                        color: HotelTheme.primaryGold,
                        size: 20,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.foodItem.name,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: HotelTheme.textPrimary),
                  ),
                  if (item.selectedChoice != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      "Choice: ${item.selectedChoice!.name}",
                      style: TextStyle(color: HotelTheme.textSecondary, fontSize: 11),
                    ),
                  ],
                  if (item.selectedAccompaniment != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      "Accompaniment: ${item.selectedAccompaniment!.name}",
                      style: TextStyle(color: HotelTheme.textSecondary, fontSize: 11),
                    ),
                  ],
                  if (item.selectedExtras.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      "Extras: ${item.selectedExtras.map((e) => e.name).join(', ')}",
                      style: TextStyle(color: HotelTheme.textSecondary, fontSize: 11),
                    ),
                  ],
                  if (item.notes != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      item.notes!,
                      style: TextStyle(color: HotelTheme.primaryGold, fontSize: 10, fontStyle: FontStyle.italic),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    "${state.formatPrice(item.unitPrice)} each",
                    style: TextStyle(color: HotelTheme.textSecondary, fontSize: 11),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.remove_circle_outline, color: HotelTheme.textSecondary, size: 20),
                  onPressed: () => state.decrementCartItem(item),
                ),
                Text(
                  "${item.quantity}",
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: Icon(Icons.add_circle_outline, color: HotelTheme.primaryGold, size: 20),
                  onPressed: () => state.incrementCartItem(item),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}