import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/booking_success_dialog.dart';
import '../../widgets/checkout_payment_sheet.dart';
import '../../state/app_state.dart';
import '../../models/food_item.dart';
import '../main_navigation.dart';
import '../profile/profile_screen.dart';
import '../bookings/bookings_history_screen.dart';

class PromotionalPackage {
  final String id;
  final String title;
  final String subtitle;
  final String tag;
  final String priceText;
  final String description;
  final String imageUrl;
  final List<String> highlights;

  const PromotionalPackage({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.priceText,
    required this.description,
    required this.imageUrl,
    required this.highlights,
  });
}

const List<PromotionalPackage> _promotionalPackages = [
  PromotionalPackage(
    id: "promo_val",
    title: "Valentine's Romantic Dinner",
    subtitle: "5-Course Gourmet Candlelight Experience",
    tag: "VALENTINE'S SPECIAL",
    priceText: "\$180 / Couple",
    description: "Includes champagne toast, imported oysters, wagyu steak, live violin performance, and chocolate fondue dessert.",
    imageUrl: "https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=800&q=80",
    highlights: ["5-Course Dinner", "Champagne Bottle", "Live Music", "Private Cabana"],
  ),
  PromotionalPackage(
    id: "promo_xmas",
    title: "Grand Christmas Gala Dinner",
    subtitle: "Festive Buffet & Premium Wine Pairing",
    tag: "FESTIVE PROMO",
    priceText: "\$120 / Person",
    description: "Traditional roasted turkey with trimmings, fresh lobster bar, artisan cheeses, christmas pudding & free-flow house wines.",
    imageUrl: "https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=800&q=80",
    highlights: ["Roasted Turkey", "Seafood Bar", "Wine Pairing", "Festive Choir"],
  ),
  PromotionalPackage(
    id: "promo_ny",
    title: "New Year's Eve Midnight Feast",
    subtitle: "Oceanfront Rooftop Party & Dinner",
    tag: "NEW YEAR SPECIAL",
    priceText: "\$220 / Person",
    description: "Multi-station gourmet dining, fireworks view over the ocean, live DJ performance, and complimentary midnight champagne.",
    imageUrl: "https://images.unsplash.com/photo-1555396273-367ea4eb4db5?auto=format&fit=crop&w=800&q=80",
    highlights: ["Ocean View Fireworks", "Live DJ Set", "Midnight Toast", "Seafood Buffet"],
  ),
  PromotionalPackage(
    id: "promo_sunset",
    title: "Sunset Wine & BBQ Cruise",
    subtitle: "Romantic Beachfront Barbecue Grill",
    tag: "WEEKEND EXCLUSIVE",
    priceText: "\$95 / Person",
    description: "Savor grilled jumbo prawns, tender lamb chops, and unlimited craft cocktails right on the beach at sunset.",
    imageUrl: "https://images.unsplash.com/photo-1550966871-3ed3cdb5ed0c?auto=format&fit=crop&w=800&q=80",
    highlights: ["Beach Barbecue", "Craft Cocktails", "Sunset Views", "Live Acoustic"],
  ),
];

// ==========================================
// 1. RESTAURANT MENU SCREEN
// ==========================================
class RestaurantMenuScreen extends StatefulWidget {

  const RestaurantMenuScreen({super.key});

  @override
  State<RestaurantMenuScreen> createState() => _RestaurantMenuScreenState();
}

enum DietaryPreference { all, vegetarian, vegan, glutenFree, keto, spicy }

class _DebouncedSearch {
  Timer? _timer;
  final Duration delay;
  final Function(String) onSearch;

  _DebouncedSearch({this.delay = const Duration(milliseconds: 300), required this.onSearch});

  void call(String query) {
    _timer?.cancel();
    _timer = Timer(delay, () => onSearch(query));
  }

  void dispose() {
    _timer?.cancel();
  }
}

class _RestaurantMenuScreenState extends State<RestaurantMenuScreen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  MenuCategory? _selectedCategory;
  String _searchQuery = "";
  bool _showFilters = false;
  bool _onlyVegetarian = false;
  bool _onlySpicy = false;
  DietaryPreference? _selectedDietaryPref;
  DietaryPreference get selectedDietaryPref => _selectedDietaryPref ??= DietaryPreference.all;
  RangeValues? _priceRangeValues;
  RangeValues get priceRangeValues => _priceRangeValues ??= const RangeValues(0, 100000);
  List<FoodItem>? _recentlyViewedItems;
  List<FoodItem> get recentlyViewedItems => _recentlyViewedItems ??= [];
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _searchFocusNode = FocusNode();
  late final _DebouncedSearch _searchDebouncer;
  double _scrollOffset = 0.0;
  Timer? _pollingTimer;

  bool _isGridView = true;

  void _onPriceRangeChanged(RangeValues values) {
    setState(() {
      _priceRangeValues = values;
    });
  }

  @override
  void initState() {
    super.initState();
    _searchDebouncer = _DebouncedSearch(
      onSearch: (query) {
        if (mounted) {
          setState(() {
            _searchQuery = query;
          });
        }
      },
    );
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

    // Poll the backend every 5 seconds for database changes
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted) {
        AppStateProvider.of(context).fetchMenu(showLoadingSpinner: false);
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _searchDebouncer.dispose();
    _searchFocusNode.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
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
      final matchesPrice = item.price >= priceRangeValues.start && item.price <= priceRangeValues.end;
      bool matchesDietary = true;
      if (selectedDietaryPref == DietaryPreference.vegetarian) matchesDietary = item.isVegetarian;
      if (selectedDietaryPref == DietaryPreference.vegan) matchesDietary = item.isVegetarian;
      if (selectedDietaryPref == DietaryPreference.spicy) matchesDietary = item.isSpicy;

      return matchesCategory && matchesSearch && matchesVegetarian && matchesSpicy && matchesPrice && matchesDietary;
    }).toList();

    final recommendedItems = filteredMenu.isNotEmpty
        ? filteredMenu.take(5).toList()
        : state.menu.take(5).toList();

    return Semantics(
      label: 'Restaurant Menu',
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              RefreshIndicator(
                color: const Color(0xFF10B981),
                backgroundColor: Colors.white,
                onRefresh: () async {
                  await state.fetchMenu(showLoadingSpinner: false);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Menu refreshed!'),
                        duration: Duration(seconds: 1),
                        backgroundColor: Color(0xFF10B981),
                      ),
                    );
                  }
                },
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  slivers: [
                    // ===== 1. MODERN HEADER =====
                    SliverToBoxAdapter(
                      child: _buildModernHeader(context, state),
                    ),

                    // ===== 2. SEARCH BAR =====
                    SliverToBoxAdapter(
                      child: _buildModernSearchBar(),
                    ),

                    // ===== 3. HORIZONTAL RECOMMENDED PROMOTIONAL PACKAGES (UNAFFECTED BY MENU CATEGORIES) =====
                    if (!state.isLoadingMenu && _searchQuery.isEmpty)
                      SliverToBoxAdapter(
                        child: _buildModernRecommendedDishSection(state),
                      ),



                    // ===== 4. EXPANDABLE FILTER PANEL (IF OPEN) =====
                    if (_showFilters)
                      SliverToBoxAdapter(
                        child: _buildEnhancedFilterPanel(),
                      ),

                    // ===== 5. CATEGORY MENU CHIPS =====
                    SliverToBoxAdapter(
                      child: _buildModernCategorySection(state),
                    ),

                    // ===== 6. LOADING SHIMMER =====
                    if (state.isLoadingMenu)
                      SliverToBoxAdapter(
                        child: _buildMenuShimmer(),
                      ),

                    // ===== 7. SECTION TITLE =====
                    if (!state.isLoadingMenu)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
                          child: Row(
                            children: const [
                              Icon(Icons.restaurant_menu_rounded, size: 22, color: Color(0xFF10B981)),
                              SizedBox(width: 8),
                              Text(
                                "Gourmet Menu Items",
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1F2937),
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // ===== 8. EMPTY STATE OR LIST VIEW ONLY (NO GRID TOGGLE) =====
                    if (filteredMenu.isEmpty && !state.isLoadingMenu)
                      SliverToBoxAdapter(
                        child: _buildEmptyState("No gourmet dishes found.", "🍽️", state),
                      )
                    else
                      _buildModernListView(filteredMenu, state),
                  ],

                ),
              ),

              // FLOATING CART BAR
              if (state.cartCount > 0)
                Positioned(
                  bottom: 110,
                  left: 16,
                  right: 16,
                  child: _buildEnhancedCartBar(state),
                ),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildModernHeader(BuildContext context, AppState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                "SEYEYA DINING",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF10B981),
                  letterSpacing: 1.2,
                ),
              ),
              SizedBox(height: 2),
              Text(
                "Fine Dining & Cuisine",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
          Row(
            children: [
              // Notification Bell Icon
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  _showNotificationsSheet(context);
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(
                        Icons.notifications_none_rounded,
                        color: Color(0xFF0F172A),
                        size: 20,
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEF4444),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Cart Button
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const FoodCartScreen()),
                  );
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.12),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(
                        Icons.shopping_bag_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                      if (state.cartCount > 0)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Color(0xFF10B981),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${state.cartCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModernSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: Row(
        children: [
          // Search Field
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: Color(0xFF94A3B8), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) => _searchDebouncer(val),
                      style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14),
                      decoration: const InputDecoration(
                        hintText: "Search gourmet dishes, drinks...",
                        hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        setState(() => _searchQuery = "");
                      },
                      child: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8), size: 18),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Filter Button
          GestureDetector(
            onTap: () => setState(() => _showFilters = !_showFilters),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _showFilters ? const Color(0xFF10B981) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _showFilters ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.tune_rounded,
                color: _showFilters ? Colors.white : const Color(0xFF0F172A),
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernCategorySection(AppState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            // "All" Category Pill
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => setState(() => _selectedCategory = null),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: _selectedCategory == null ? const Color(0xFF0F172A) : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _selectedCategory == null ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Text(
                    "All Menu",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: _selectedCategory == null ? FontWeight.bold : FontWeight.w500,
                      color: _selectedCategory == null ? Colors.white : const Color(0xFF64748B),
                    ),
                  ),
                ),
              ),
            ),
            ...state.categories.map((cat) {
              final isSelected = _selectedCategory?.id == cat.id;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => setState(() => _selectedCategory = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF0F172A) : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Text(
                      cat.name,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? Colors.white : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }


  Widget _buildViewToggleButton(IconData icon, bool isGrid) {
    return GestureDetector(
      onTap: () => setState(() => _isGridView = isGrid),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: _isGridView == isGrid ? const Color(0xFF0F172A) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: _isGridView == isGrid ? Colors.white : const Color(0xFF94A3B8),
          size: 18,
        ),
      ),
    );
  }

  Widget _buildModernRecommendedDishSection(AppState state) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: const [
                Icon(Icons.auto_awesome_rounded, size: 20, color: Color(0xFF10B981)),
                SizedBox(width: 8),
                Text(
                  "Recommended Packages",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F2937),
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 250,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _promotionalPackages.length,
              itemBuilder: (context, index) {
                final promo = _promotionalPackages[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _buildModernPackageCard(promo, state),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernPackageCard(PromotionalPackage package, AppState state) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        _showPackageDetailModal(context, package, state);
      },
      child: Container(
        width: 260,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  child: Image.network(
                    package.imageUrl,
                    height: 130,
                    width: 260,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 130,
                      width: 260,
                      color: const Color(0xFFE5E7EB),
                      child: const Icon(Icons.restaurant, color: Colors.grey, size: 36),
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome, color: Colors.white, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          package.tag,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    package.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1F2937),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    package.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF6B7280), fontSize: 11),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        package.priceText,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF10B981),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          "View Offer",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPackageDetailModal(BuildContext context, PromotionalPackage package, AppState state) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                package.imageUrl,
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                package.tag,
                style: const TextStyle(
                  color: Color(0xFF10B981),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    package.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                Text(
                  package.priceText,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF10B981),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              package.subtitle,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              package.description,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF334155),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              "Package Highlights:",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: package.highlights.map((h) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF10B981)),
                    const SizedBox(width: 4),
                    Text(
                      h,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF334155), fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              )).toList(),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  HapticFeedback.mediumImpact();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Reservation request sent for ${package.title}!'),
                      backgroundColor: const Color(0xFF10B981),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  "RESERVE THIS PACKAGE",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }



  Widget _buildModernFeaturedFoodCard(FoodItem item, AppState state) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        _trackRecentlyViewed(item);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => FoodDetailScreen(foodItem: item)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: -4,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  child: Image.network(
                    item.imageUrl.isNotEmpty
                        ? item.imageUrl
                        : "https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=800&q=80",
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 200,
                      color: const Color(0xFFE5E7EB),
                      child: const Icon(Icons.restaurant, color: Colors.grey, size: 40),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.star_rounded, color: Colors.white, size: 12),
                        SizedBox(width: 4),
                        Text(
                          "Chef's Choice",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.65),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 14),
                        const SizedBox(width: 4),
                        Text(
                          item.rating.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1F2937),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        state.formatPrice(item.price),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13, height: 1.3),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          if (item.isVegetarian) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                "Vegetarian",
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF166534)),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (item.isSpicy) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                "Spicy",
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF991B1B)),
                              ),
                            ),
                          ],
                        ],
                      ),
                      ElevatedButton.icon(
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          state.addToCart(item);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Added ${item.name} to cart!'),
                              backgroundColor: const Color(0xFF10B981),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                        icon: const Icon(Icons.add_shopping_cart_rounded, size: 14, color: Colors.white),
                        label: const Text(
                          "Add to Cart",
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernGridView(List<FoodItem> items, AppState state) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 100),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 0.64,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = items[index];
            return _buildModernGridCard(item, state);
          },
          childCount: items.length,
        ),
      ),
    );
  }

  Widget _buildModernGridCard(FoodItem item, AppState state) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        _trackRecentlyViewed(item);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => FoodDetailScreen(foodItem: item)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: Stack(
                children: [
                  Image.network(
                    item.imageUrl.isNotEmpty
                        ? item.imageUrl
                        : "https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=600&q=80",
                    height: 115,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 115,
                      color: const Color(0xFFE5E7EB),
                      child: const Icon(Icons.restaurant, color: Colors.grey, size: 32),
                    ),
                  ),
                  if (item.isVegetarian || item.isSpicy)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.isVegetarian ? "Veg" : "Spicy",
                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1F2937),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF6B7280), fontSize: 10, height: 1.2),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          state.formatPrice(item.price),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF10B981),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.mediumImpact();
                          state.addToCart(item);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Added ${item.name} to cart!'),
                              backgroundColor: const Color(0xFF10B981),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            "+ Add",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernListView(List<FoodItem> items, AppState state) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 160),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = items[index];
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: _buildModernListCard(item, state),
            );
          },
          childCount: items.length,
        ),
      ),
    );
  }


  Widget _buildModernListCard(FoodItem item, AppState state) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        _trackRecentlyViewed(item);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => FoodDetailScreen(foodItem: item)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
              child: Image.network(
                item.imageUrl.isNotEmpty
                    ? item.imageUrl
                    : "https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=600&q=80",
                height: 120,
                width: 120,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 120,
                  width: 120,
                  color: const Color(0xFFE5E7EB),
                  child: const Icon(Icons.restaurant, color: Colors.grey, size: 32),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1F2937),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          state.formatPrice(item.price),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF10B981),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12, height: 1.2),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            if (item.isVegetarian)
                              const Padding(
                                padding: EdgeInsets.only(right: 6),
                                child: Text("🌱 Veg", style: TextStyle(fontSize: 11, color: Color(0xFF166534))),
                              ),
                            if (item.isSpicy)
                              const Text("🌶️ Spicy", style: TextStyle(fontSize: 11, color: Color(0xFF991B1B))),
                          ],
                        ),
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.mediumImpact();
                            state.addToCart(item);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Added ${item.name} to cart!'),
                                backgroundColor: const Color(0xFF10B981),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              "+ Add",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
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
        ),
      ),
    );
  }

  void _showNotificationsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        maxChildSize: 0.85,
        minChildSize: 0.4,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Color(0xFF0F172A),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Center(
                child: SizedBox(
                  width: 40,
                  height: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 16),
              Text(
                "Notifications",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.restaurant_menu, color: Color(0xFF10B981)),
                title: Text("Chef's Special Ready!", style: TextStyle(color: Colors.white, fontSize: 14)),
                subtitle: Text("Your order is prepared and ready.", style: TextStyle(color: Colors.white60, fontSize: 12)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImmersiveHero(BuildContext context, AppState state) {

    final topInset = MediaQuery.of(context).padding.top;

    return SizedBox(
      height: 380,
      width: double.infinity,
      child: Stack(
        children: [
          // 1. Background Image with Parallax Scale
          AnimatedBuilder(
            animation: _scrollController,
            builder: (context, child) {
              return Transform.scale(
                scale: 1 + (_scrollOffset / 1000).clamp(0.0, 0.3),
                child: child,
              );
            },
            child: Image.network(
              "https://images.unsplash.com/photo-1600565193348-f74bd3c7ccdf",
              fit: BoxFit.cover,
              height: 380,
              width: double.infinity,
              errorBuilder: (context, error, stackTrace) => Container(
                height: 380,
                color: Colors.grey[900],
                child: const Icon(Icons.restaurant, color: Colors.amber, size: 64),
              ),
            ),
          ),

          // 2. Dark Gradient Overlay for Maximum Legibility
          Container(
            height: 380,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withOpacity(0.90),
                  Colors.black.withOpacity(0.35),
                  Colors.black.withOpacity(0.80),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),

          // 3. Header Controls, Status & Embedded Search Bar
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.only(
                top: topInset + 12,
                left: 20,
                right: 20,
                bottom: 20,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Row 1: Logo (Left), User Profile Avatar & Notification Bell (Right)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Image.asset(
                        'assets/images/logo_no_tagline.png',
                        height: 42,
                        fit: BoxFit.contain,
                      ),

                      Row(
                        children: [
                          // User Profile Avatar
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => const ProfileScreen()),
                              );
                            },
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white.withOpacity(0.9), width: 1.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: Image.network(
                                  state.userProfile.profilePicUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => Container(
                                    color: Colors.white24,
                                    child: const Icon(Icons.person, color: Colors.white, size: 22),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 10),

                          // Notification Bell Icon
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (context) => DraggableScrollableSheet(
                                  initialChildSize: 0.65,
                                  maxChildSize: 0.85,
                                  minChildSize: 0.4,
                                  builder: (context, scrollController) => Container(
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF0F172A),
                                      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                                    ),
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: const [
                                        Center(
                                          child: SizedBox(
                                            width: 40,
                                            height: 4,
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                color: Colors.white24,
                                                borderRadius: BorderRadius.all(Radius.circular(2)),
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(height: 16),
                                        Text(
                                          "Notifications",
                                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                                        ),
                                        SizedBox(height: 12),
                                        ListTile(
                                          leading: Icon(Icons.restaurant_menu, color: Colors.amber),
                                          title: Text("Chef's Special Ready!", style: TextStyle(color: Colors.white, fontSize: 14)),
                                          subtitle: Text("Your order is prepared and ready.", style: TextStyle(color: Colors.white60, fontSize: 12)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.20),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.white.withOpacity(0.25), width: 1),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  const Icon(
                                    Icons.notifications_none_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                  Positioned(
                                    top: 8,
                                    right: 9,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFEF4444),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const Spacer(),

                  // Row 2: Live Kitchen Status & Wait Times Badge (No large text words)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF10B981).withOpacity(0.6), width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF10B981),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          "Kitchen Open",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(width: 4, height: 4, decoration: const BoxDecoration(color: Colors.white38, shape: BoxShape.circle)),
                        const SizedBox(width: 8),
                        const Icon(Icons.access_time_rounded, size: 14, color: Colors.white70),
                        const SizedBox(width: 4),
                        const Text(
                          "Est. 10-15 min wait",
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Row 3: Embedded Premium Search Bar with Filter Toggle
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.25),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.search_rounded,
                          color: Color(0xFF10B981),
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Focus(
                            focusNode: _searchFocusNode,
                            child: TextField(
                              controller: _searchController,
                              style: const TextStyle(color: Color(0xFF1F2937), fontSize: 14),
                              decoration: const InputDecoration(
                                hintText: "Search gourmet dishes, beverages...",
                                hintStyle: TextStyle(
                                  color: Color(0xFF9CA3AF),
                                  fontSize: 13,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                              ),
                              onChanged: (val) {
                                _searchDebouncer(val);
                              },
                            ),
                          ),
                        ),
                        if (_searchQuery.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = "";
                              });
                            },
                            child: const Icon(Icons.close_rounded, color: Colors.grey, size: 18),
                          ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            setState(() {
                              _showFilters = !_showFilters;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: _showFilters ? const Color(0xFF10B981) : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.tune_rounded,
                              color: _showFilters ? Colors.white : const Color(0xFF10B981),
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingElement(IconData icon, Color color) {
    return TweenAnimationBuilder(
      duration: const Duration(seconds: 3),
      tween: Tween<double>(begin: 0, end: 1),
      builder: (context, double value, child) {
        return Transform.translate(
          offset: Offset(0, -20 * value),
          child: Opacity(
            opacity: 0.5 + (0.5 * value),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeroContent() {
    return Column(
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
              "4.9 • Gourmet & Safari Dining",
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
          "Fine Dining • African Fusion • Breakfast, Lunch & Dinner",
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Colors.white.withOpacity(0.8),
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
    );
  }

  // ================= 2. LIVE KITCHEN STATUS =================
  Widget _buildLiveKitchenStatus() {
    final isOpen = true;
    final waitTime = "10-15 min";

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HotelTheme.backgroundCards,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isOpen ? Colors.green : Colors.red, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isOpen ? Colors.green : Colors.red,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            isOpen ? "🟢 Kitchen Open" : "🔴 Kitchen Closed",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const Spacer(),
          Icon(Icons.access_time, size: 16, color: HotelTheme.textSecondary),
          const SizedBox(width: 4),
          Text(
            "Est. $waitTime",
            style: TextStyle(color: HotelTheme.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // ================= 3. ENHANCED FILTER PANEL =================
  Widget _buildEnhancedFilterPanel() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: _showFilters ? 250 : 0,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildFilterChip(
                    '🌱 Vegetarian',
                    _onlyVegetarian,
                    () => setState(() => _onlyVegetarian = !_onlyVegetarian),
                    Colors.green,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildFilterChip(
                    '🌶 Spicy',
                    _onlySpicy,
                    () => setState(() => _onlySpicy = !_onlySpicy),
                    Colors.red,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildFilterChip(
                    '⭐ Popular',
                    false,
                    () {},
                    Colors.amber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Dietary Preferences',
              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            _DietaryFilterChips(
              selected: selectedDietaryPref,
              onChanged: (pref) {
                setState(() {
                  _selectedDietaryPref = pref;
                  if (pref == DietaryPreference.vegetarian) {
                    _onlyVegetarian = true;
                  } else if (pref == DietaryPreference.spicy) {
                    _onlySpicy = true;
                  } else {
                    _onlyVegetarian = false;
                    _onlySpicy = false;
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Price Range (UGX)',
              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            _PriceRangeFilter(
              onChanged: _onPriceRangeChanged,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap, Color color) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.2) : HotelTheme.backgroundCards,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : Colors.white.withOpacity(0.1),
            width: 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? color : HotelTheme.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  // ================= 4. DINING EXPERIENCES CAROUSEL =================
  Widget _buildDiningExperienceCarousel() {
    final experiences = [
      {
        'title': 'Romantic Candlelight Dinner',
        'image': 'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4',
        'price': 'UGX 150,000',
      },
      {
        'title': 'Family Safari Feast',
        'image': 'https://images.unsplash.com/photo-1555396273-367ea4eb4db5',
        'price': 'UGX 280,000',
      },
      {
        'title': 'Executive Business Lunch',
        'image': 'https://images.unsplash.com/photo-1414235077428-338989a2e8c0',
        'price': 'UGX 95,000',
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            "🌟 Book your Dining Experience",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 190,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: experiences.length,
            itemBuilder: (context, index) {
              final exp = experiences[index];
              return Container(
                width: 270,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  image: DecorationImage(
                    image: NetworkImage(exp['image']!),
                    fit: BoxFit.cover,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withOpacity(0.8),
                        Colors.black.withOpacity(0.2),
                        Colors.transparent,
                      ],
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        exp['title']!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            exp['price']!,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () => _showBookTableDialog(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: HotelTheme.primaryGold,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            child: const Text(
                              'Book Now',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ================= 5. POPULAR DISHES GRID =================
  Widget _buildPopularDishesGrid(AppState state) {
    final popularItems = state.menu
        .where((item) => item.rating >= 4.5)
        .take(4)
        .toList();

    if (popularItems.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "🔥 Popular Dishes",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: () {},
                child: const Text("See All"),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 205,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: popularItems.length,
            itemBuilder: (context, index) {
              final item = popularItems[index];
              return Container(
                width: 160,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  color: HotelTheme.backgroundCards,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.05)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(20),
                          ),
                          child: Image.network(
                            item.imageUrl,
                            height: 110,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Container(
                              height: 110,
                              color: Colors.grey[800],
                              child: const Icon(Icons.restaurant, color: Colors.amber),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.star,
                                  color: Colors.amber,
                                  size: 12,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  item.rating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            state.formatPrice(item.price),
                            style: TextStyle(
                              color: HotelTheme.primaryGold,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ================= 6. INTERACTIVE CATEGORY CAROUSEL =================
  Widget _buildEnhancedCategoryCarousel(AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Explore Categories",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: () {},
                child: const Text("View All"),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 115,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: state.categories.length,
            itemBuilder: (context, index) {
              final category = state.categories[index];
              final isSelected = _selectedCategory?.id == category.id;
              final color = _getCategoryColor(index);

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _logMenuEvent('category_select', {
                    'category': category.name,
                    'category_id': category.id,
                  });
                  setState(() {
                    _selectedCategory = category;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.only(right: 12),
                  width: 95,
                  height: 115,
                  decoration: BoxDecoration(
                    gradient: isSelected
                        ? LinearGradient(
                            colors: [color, color.withOpacity(0.7)],
                          )
                        : null,
                    color: isSelected ? null : Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected ? color : Colors.white.withOpacity(0.1),
                      width: isSelected ? 2 : 1,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: color.withOpacity(0.3),
                              blurRadius: 15,
                              offset: const Offset(0, 5),
                            ),
                          ]
                        : [],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TweenAnimationBuilder(
                        duration: const Duration(milliseconds: 300),
                        tween: Tween<double>(
                          begin: 1,
                          end: isSelected ? 1.2 : 1,
                        ),
                        builder: (context, double scale, child) {
                          return Transform.scale(
                            scale: scale,
                            child: Text(
                              _getCategoryEmoji(category.name),
                              style: const TextStyle(fontSize: 28),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        category.name,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isSelected ? Colors.white : HotelTheme.textSecondary,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (isSelected) ...[
                        const SizedBox(height: 4),
                        Container(
                          width: 18,
                          height: 2,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ================= 7. ENHANCED DISH CARDS =================
  Widget _buildEnhancedFoodCard(FoodItem item, AppState state) {
    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.1),
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.red),
      ),
      confirmDismiss: (direction) async {
        return await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text("Remove Item?"),
            content: Text("Remove ${item.name} from display?"),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Cancel"),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text("Remove"),
              ),
            ],
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: HotelTheme.backgroundCards,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            _trackRecentlyViewed(item);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => FoodDetailScreen(foodItem: item)),
            );
          },
          onLongPress: () => _showQuickActions(item),
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Hero(
                  tag: 'food_${item.id}',
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.network(
                        item.imageUrl,
                        height: 100,
                        width: 100,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          height: 100,
                          width: 100,
                          color: Colors.grey[800],
                          child: Icon(Icons.restaurant, color: HotelTheme.primaryGold),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: HotelTheme.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (item.isVegetarian)
                            _buildAnimatedBadge('🌱', Colors.green),
                          if (item.isSpicy)
                            _buildAnimatedBadge('🌶', Colors.red),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          ...List.generate(5, (index) {
                            return TweenAnimationBuilder(
                              duration: Duration(milliseconds: 200 + (index * 100)),
                              tween: Tween<double>(begin: 0, end: 1),
                              builder: (context, double value, child) {
                                return Opacity(
                                  opacity: value,
                                  child: Transform.scale(
                                    scale: value,
                                    child: Icon(
                                      index < item.rating.floor()
                                          ? Icons.star
                                          : index < item.rating.ceil()
                                              ? Icons.star_half
                                              : Icons.star_border,
                                      color: Colors.amber,
                                      size: 13,
                                    ),
                                  ),
                                );
                              },
                            );
                          }),
                          const SizedBox(width: 6),
                          Text(
                            "${item.rating.toStringAsFixed(1)} (${_getReviewCount(item)})",
                            style: TextStyle(
                              color: HotelTheme.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _buildTag(Icons.access_time, item.prepTime),
                          _buildTag(Icons.local_dining, _getCuisineType(item)),
                          _buildTag(Icons.attach_money, state.formatPrice(item.price)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildAnimatedAddButton(item, state),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedAddButton(FoodItem item, AppState state) {
    return StatefulBuilder(
      builder: (context, setStateBtn) {
        final isInCart = state.isInCart(item);
        return TweenAnimationBuilder(
          duration: const Duration(milliseconds: 300),
          tween: Tween<double>(begin: 1, end: isInCart ? 1.1 : 1),
          builder: (context, double scale, child) {
            return Transform.scale(
              scale: scale,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  state.addToCart(item);
                  setStateBtn(() {});
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: isInCart
                        ? const LinearGradient(
                            colors: [Colors.green, Colors.teal],
                          )
                        : HotelTheme.goldGradient,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: HotelTheme.primaryGold.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: isInCart
                        ? const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 20,
                          )
                        : const Icon(
                            Icons.add_rounded,
                            color: Colors.black,
                            size: 24,
                          ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ================= 8. ENHANCED CART BAR =================
  Widget _buildEnhancedCartBar(AppState state) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.15), width: 0.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: GlassCard(
          blur: 20,
          radius: 24,
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Badge(
                        label: Text('${state.cartCount}'),
                        backgroundColor: HotelTheme.primaryGold,
                        child: const Icon(
                          Icons.shopping_bag_outlined,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${state.cartCount} items in cart",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            "${state.cartItems.length} unique dishes",
                            style: TextStyle(
                              color: HotelTheme.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  ElevatedButton(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => FoodCartScreen()),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: HotelTheme.primaryGold,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    ),
                    child: Text(
                      'View Cart • ${state.formatPrice(state.cartTotal)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (state.cartTotal / 30000).clamp(0.0, 1.0),
                        backgroundColor: Colors.white.withOpacity(0.1),
                        valueColor: AlwaysStoppedAnimation(HotelTheme.primaryGold),
                        minHeight: 4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'UGX ${(30000 - state.cartTotal).clamp(0, 30000).toStringAsFixed(0)} min',
                    style: TextStyle(
                      color: HotelTheme.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ================= 9. MENU LOADING SHIMMER & EMPTY STATE =================
  Widget _buildMenuShimmer() {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 4,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              Container(
                height: 90,
                width: 90,
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 16, width: 130, color: Colors.white10),
                    const SizedBox(height: 8),
                    Container(height: 12, width: 90, color: Colors.white10),
                    const SizedBox(height: 8),
                    Container(height: 14, width: 70, color: Colors.white10),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 64, color: Colors.red[400]),
          const SizedBox(height: 16),
          Text(
            'Oops! Something went wrong',
            style: TextStyle(
              color: HotelTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: TextStyle(color: HotelTheme.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              final state = AppStateProvider.of(context);
              state.fetchMenu();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: HotelTheme.primaryGold,
              foregroundColor: Colors.black,
            ),
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message, String emoji, AppState state) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            emoji,
            style: const TextStyle(fontSize: 64),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              color: HotelTheme.textSecondary,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try adjusting your filters or search',
            style: TextStyle(
              color: HotelTheme.textSecondary.withOpacity(0.6),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _searchQuery = '';
                _searchController.clear();
                _onlyVegetarian = false;
                _onlySpicy = false;
                _selectedDietaryPref = DietaryPreference.all;
                _priceRangeValues = const RangeValues(0, 100000);
                if (state.categories.isNotEmpty) {
                  _selectedCategory = state.categories.first;
                }
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: HotelTheme.primaryGold,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: const Text('Reset Filters'),
          ),
        ],
      ),
    );
  }

  void _showAddToCartSnackbar(FoodItem item, AppState state) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF10B981)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Added to Cart!',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  Text(
                    '${item.name} • ${state.formatPrice(item.price)}',
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => FoodCartScreen()),
                );
              },
              child: const Text('VIEW CART', style: TextStyle(color: Color(0xFFFBBF24), fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
        backgroundColor: const Color(0xFF1F2937),
      ),
    );
  }

  void _showQuickViewModal(FoodItem item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        builder: (context, scrollController) {
          final state = AppStateProvider.of(context);
          return Container(
            decoration: BoxDecoration(
              color: HotelTheme.backgroundCards,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(20),
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.network(
                          item.imageUrl,
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            height: 200,
                            color: Colors.white10,
                            child: const Icon(Icons.restaurant, size: 48, color: Colors.amber),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            state.formatPrice(item.price),
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: HotelTheme.primaryGold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.description,
                        style: TextStyle(
                          color: HotelTheme.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: HotelTheme.primaryGold,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () {
                            state.addToCart(item);
                            Navigator.pop(context);
                            _showAddToCartSnackbar(item, state);
                          },
                          child: const Text(
                            'Add to Cart',
                            style: TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => FoodDetailScreen(foodItem: item),
                            ),
                          );
                        },
                        child: const Text('View Full Details →', style: TextStyle(color: Colors.amber)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ================= 10. QUICK ACTIONS BOTTOM SHEET =================
  void _showQuickActions(FoodItem item) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      backgroundColor: HotelTheme.backgroundCards,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.info_outline, color: Colors.amber),
              title: const Text('View Details'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => FoodDetailScreen(foodItem: item)),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.favorite_outline, color: Colors.red),
              title: const Text('Add to Favorites'),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("${item.name} added to favorites! ❤️"),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.share, color: Colors.blue),
              title: const Text('Share with Friends'),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("Shared link for ${item.name}!"),
                    backgroundColor: Colors.blueAccent,
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.flash_on, color: Colors.purple),
              title: const Text('Quick View'),
              onTap: () {
                Navigator.pop(context);
                _showQuickViewModal(item);
              },
            ),
            ListTile(
              leading: const Icon(Icons.repeat, color: Colors.green),
              title: const Text('Order Again'),
              onTap: () {
                Navigator.pop(context);
                AppStateProvider.of(context).addToCart(item);
                _showAddToCartSnackbar(item, AppStateProvider.of(context));
              },
            ),
          ],
        ),
      ),
    );
  }

  void _trackRecentlyViewed(FoodItem item) {
    if (!recentlyViewedItems.any((e) => e.id == item.id)) {
      setState(() {
        recentlyViewedItems.insert(0, item);
        if (recentlyViewedItems.length > 5) {
          recentlyViewedItems.removeLast();
        }
      });
    }
  }

  // ================= HELPER UTILITIES =================
  void _logMenuEvent(String eventName, Map<String, dynamic> params) {
    debugPrint("[Analytics Log] $eventName: $params");
  }

  int _getReviewCount(FoodItem item) {
    return (item.rating * 12).toInt() + 5;
  }

  String _getCuisineType(FoodItem item) {
    if (item.isVegetarian) return "Healthy Veg";
    if (item.isSpicy) return "Spicy Grill";
    return "African Fusion";
  }

  String _getCategoryEmoji(String name) {
    final lower = name.toLowerCase();
    if (lower.contains("breakfast")) return "🍳";
    if (lower.contains("dinner") || lower.contains("main") || lower.contains("grill")) return "🍖";
    if (lower.contains("dessert") || lower.contains("sweet")) return "🍰";
    if (lower.contains("drink") || lower.contains("beverage") || lower.contains("wine")) return "🍹";
    if (lower.contains("salad") || lower.contains("veg")) return "🥗";
    return "🍽️";
  }

  Color _getCategoryColor(int index) {
    final colors = [
      Colors.orange,
      Colors.teal,
      Colors.purple,
      Colors.amber,
      Colors.redAccent,
      Colors.blueAccent,
    ];
    return colors[index % colors.length];
  }

  Widget _buildAnimatedBadge(String emoji, Color bg) {
    return Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: bg.withOpacity(0.2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(emoji, style: const TextStyle(fontSize: 10)),
    );
  }

  Widget _buildTag(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: HotelTheme.textSecondary),
          const SizedBox(width: 3),
          Text(
            text,
            style: TextStyle(fontSize: 9, color: HotelTheme.textSecondary),
          ),
        ],
      ),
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
                      builder: (context) => FoodCartScreen(),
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
                    Hero(
                      tag: 'food_${widget.foodItem.id}',
                      child: SizedBox(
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

// ================= 4. PRICE RANGE FILTER =================
class _PriceRangeFilter extends StatefulWidget {
  final Function(RangeValues) onChanged;
  const _PriceRangeFilter({required this.onChanged});

  @override
  State<_PriceRangeFilter> createState() => _PriceRangeFilterState();
}

class _PriceRangeFilterState extends State<_PriceRangeFilter> {
  RangeValues _values = const RangeValues(0, 100000);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'UGX ${_values.start.toStringAsFixed(0)}',
              style: TextStyle(color: HotelTheme.textPrimary, fontSize: 12),
            ),
            Text(
              'UGX ${_values.end.toStringAsFixed(0)}',
              style: TextStyle(color: HotelTheme.textPrimary, fontSize: 12),
            ),
          ],
        ),
        RangeSlider(
          values: _values,
          min: 0,
          max: 100000,
          divisions: 20,
          activeColor: HotelTheme.primaryGold,
          inactiveColor: Colors.white24,
          labels: RangeLabels(
            'UGX ${_values.start.toStringAsFixed(0)}',
            'UGX ${_values.end.toStringAsFixed(0)}',
          ),
          onChanged: (values) {
            setState(() => _values = values);
            widget.onChanged(values);
          },
        ),
      ],
    );
  }
}

// ================= 5. RECENTLY VIEWED DISHES =================
class _RecentlyViewed extends StatelessWidget {
  final List<FoodItem> items;
  const _RecentlyViewed({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Icon(Icons.history, size: 16, color: HotelTheme.primaryGold),
              const SizedBox(width: 8),
              const Text(
                'Recently Viewed',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 80,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.take(5).length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Container(
                width: 70,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  color: HotelTheme.backgroundCards,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withOpacity(0.05)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        item.imageUrl,
                        height: 40,
                        width: 40,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          height: 40,
                          width: 40,
                          color: Colors.white10,
                          child: const Icon(Icons.restaurant, size: 16, color: Colors.amber),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.name,
                      style: TextStyle(
                        fontSize: 8,
                        color: HotelTheme.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ================= 6. DIETARY FILTER CHIPS =================
class _DietaryFilterChips extends StatelessWidget {
  final DietaryPreference selected;
  final Function(DietaryPreference) onChanged;
  const _DietaryFilterChips({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final preferences = {
      DietaryPreference.all: '🍽️ All',
      DietaryPreference.vegetarian: '🌱 Veg',
      DietaryPreference.vegan: '🌿 Vegan',
      DietaryPreference.glutenFree: '🥖 GF',
      DietaryPreference.keto: '🥩 Keto',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: preferences.entries.map((entry) {
          final isSelected = selected == entry.key;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(entry.value),
              selected: isSelected,
              onSelected: (_) => onChanged(entry.key),
              selectedColor: HotelTheme.primaryGold.withOpacity(0.3),
              backgroundColor: HotelTheme.backgroundCards,
              labelStyle: TextStyle(
                color: isSelected ? HotelTheme.primaryGold : HotelTheme.textSecondary,
                fontSize: 11,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isSelected ? HotelTheme.primaryGold : Colors.white.withOpacity(0.1),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ================= 9. ANIMATED CART BUTTON =================
class AnimatedCartButton extends StatefulWidget {
  final VoidCallback onPressed;
  final bool isInCart;
  const AnimatedCartButton({super.key, required this.onPressed, required this.isInCart});

  @override
  State<AnimatedCartButton> createState() => _AnimatedCartButtonState();
}

class _AnimatedCartButtonState extends State<AnimatedCartButton> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1, end: 1.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
  }

  @override
  void didUpdateWidget(AnimatedCartButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isInCart != oldWidget.isInCart) {
      _controller.forward(from: 0);
      _controller.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _controller.reverse();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            gradient: widget.isInCart
                ? const LinearGradient(colors: [Colors.green, Colors.teal])
                : HotelTheme.goldGradient,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: HotelTheme.primaryGold.withOpacity(0.3),
                blurRadius: 8,
              ),
            ],
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: widget.isInCart
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                : const Icon(Icons.add_rounded, color: Colors.black, size: 24),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}