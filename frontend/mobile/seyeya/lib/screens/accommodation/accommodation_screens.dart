import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/booking_success_dialog.dart';
import '../../widgets/checkout_payment_sheet.dart';
import '../../state/app_state.dart';
import '../../models/room.dart';
import '../main_navigation.dart';
import '../profile/profile_screen.dart';
import '../bookings/bookings_history_screen.dart';

// ============================================================================
// LUXURY DESIGN TOKENS
// ============================================================================
class LuxuryTheme {
  static const Color background = Color(0xFF0F172A); // Deep Obsidian
  static const Color surface = Color(0xFF1E293B);    // Elevated Slate
  static const Color surfaceLight = Color(0xFF334155);
  static const Color primaryGold = Color(0xFFD4AF37); // Luxury Warm Gold
  static const Color accentEmerald = Color(0xFF10B981);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color borderLight = Color(0x1AFFFFFF);

  static const TextStyle titleLarge = TextStyle(
    color: textPrimary,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
  );

  static const TextStyle titleMedium = TextStyle(
    color: textPrimary,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
  );

  static const TextStyle bodySmall = TextStyle(
    color: textMuted,
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );
}

// ============================================================================
// 1. MODERN LUXURY ROOMS LIST SCREEN
// ============================================================================
class RoomsListScreen extends StatefulWidget {
  const RoomsListScreen({super.key});

  @override
  State<RoomsListScreen> createState() => _RoomsListScreenState();
}

class _RoomsListScreenState extends State<RoomsListScreen> with SingleTickerProviderStateMixin {
  double _maxPrice = 1300.0;
  String _searchQuery = "";
  bool _showFilters = false;
  String? _selectedCategory;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isGridView = true;
  int _selectedSortIndex = 0;
  final List<String> _sortOptions = ['Popular', 'Price: Low to High', 'Price: High to Low', 'Rating'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppStateProvider.of(context).fetchRooms();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<Room> _sortRooms(List<Room> rooms) {
    final sorted = List<Room>.from(rooms);
    switch (_selectedSortIndex) {
      case 0:
        return sorted..sort((a, b) => b.reviewsCount.compareTo(a.reviewsCount));
      case 1:
        return sorted..sort((a, b) => a.pricePerNight.compareTo(b.pricePerNight));
      case 2:
        return sorted..sort((a, b) => b.pricePerNight.compareTo(a.pricePerNight));
      case 3:
        return sorted..sort((a, b) => b.rating.compareTo(a.rating));
      default:
        return sorted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    // Build accommodation categories list for booking
    final List<Room> categoryRooms = [];
    if (state.roomCategories.isNotEmpty) {
      for (var cat in state.roomCategories) {
        categoryRooms.add(
          Room(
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
          ),
        );
      }
    } else {
      final Map<String, Room> uniqueCategories = {};
      for (var r in state.rooms) {
        final cName = r.safeCategoryName;
        if (!uniqueCategories.containsKey(cName)) {
          uniqueCategories[cName] = r;
        }
      }
      categoryRooms.addAll(uniqueCategories.values);
    }

    final filteredCategories = categoryRooms.where((cat) {
      final matchesPrice = cat.pricePerNight <= _maxPrice;
      final matchesSearch = cat.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          cat.description.toLowerCase().contains(_searchQuery.toLowerCase());

      bool matchesCategory = true;
      if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
        matchesCategory = cat.safeCategoryName.toLowerCase().contains(_selectedCategory!.toLowerCase()) ||
            cat.name.toLowerCase().contains(_selectedCategory!.toLowerCase());
      }

      return matchesPrice && matchesSearch && matchesCategory;
    }).toList();

    final recommendedCategory = filteredCategories.isNotEmpty
        ? filteredCategories.first
        : (categoryRooms.isNotEmpty ? categoryRooms.first : null);

    final sortedRooms = _sortRooms(filteredCategories);

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      body: RefreshIndicator(
        color: LuxuryTheme.primaryGold,
        backgroundColor: LuxuryTheme.surface,
        onRefresh: () async => await state.fetchRooms(),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            // 1. Luxury Parallax Hero Sliver App Bar
            _buildSliverAppBar(context),

            // 2. Search & Filter Bar
            SliverToBoxAdapter(
              child: _buildSearchBar(),
            ),

            // 3. Expandable Filter Drawer
            if (_showFilters)
              SliverToBoxAdapter(
                child: _buildFilterDrawer(state),
              ),

            // 4. View Mode & Sorting Control Bar
            SliverToBoxAdapter(
              child: _buildControlsBar(),
            ),

            // 5. Featured / Recommended Room Spotlight
            if (recommendedCategory != null && !state.isLoadingRooms && _searchQuery.isEmpty)
              SliverToBoxAdapter(
                child: _buildRecommendedSpotlight(recommendedCategory, state),
              ),

            // 6. Section Title
            if (!state.isLoadingRooms)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Row(
                    children: const [
                      Icon(Icons.king_bed_rounded, color: LuxuryTheme.primaryGold, size: 20),
                      SizedBox(width: 8),
                      Text("Available Accommodations", style: LuxuryTheme.titleMedium),
                    ],
                  ),
                ),
              ),

            // 7. Loading Shimmer
            if (state.isLoadingRooms)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(color: LuxuryTheme.primaryGold),
                  ),
                ),
              ),

            // 8. Empty State or Room Layout
            if (sortedRooms.isEmpty && !state.isLoadingRooms)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(40.0),
                  child: Center(
                    child: Text(
                      "No residences match your search criteria.",
                      style: TextStyle(color: LuxuryTheme.textMuted),
                    ),
                  ),
                ),
              )
            else if (!state.isLoadingRooms)
              _isGridView
                  ? _buildSliverGrid(sortedRooms, state)
                  : _buildSliverList(sortedRooms, state),

            const SliverToBoxAdapter(child: SizedBox(height: 80)),
          ],
        ),
      ),
    );
  }

  // --- Hero Parallax Sliver App Bar ---
  Widget _buildSliverAppBar(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 180,
      pinned: true,
      elevation: 0,
      automaticallyImplyLeading: false,
      backgroundColor: LuxuryTheme.background,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: CircleAvatar(
            backgroundColor: Colors.black.withOpacity(0.4),
            child: IconButton(
              icon: const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 20),
              onPressed: () {},
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        title: const Text(
          "Luxury Residences",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              "https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?auto=format&fit=crop&w=1200&q=80",
              fit: BoxFit.cover,
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.35),
                    LuxuryTheme.background.withOpacity(0.85),
                    LuxuryTheme.background,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: LuxuryTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: LuxuryTheme.borderLight),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: LuxuryTheme.textMuted, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) => setState(() => _searchQuery = val),
                      style: const TextStyle(color: LuxuryTheme.textPrimary, fontSize: 13),
                      decoration: const InputDecoration(
                        hintText: "Search suites, villas, views...",
                        hintStyle: TextStyle(color: LuxuryTheme.textMuted, fontSize: 13),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        setState(() => _searchQuery = "");
                      },
                      child: const Icon(Icons.close_rounded, color: LuxuryTheme.textMuted, size: 18),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() => _showFilters = !_showFilters);
            },
            child: Container(
              height: 48,
              width: 48,
              decoration: BoxDecoration(
                color: _showFilters ? LuxuryTheme.primaryGold : LuxuryTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _showFilters ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
                ),
              ),
              child: Icon(
                Icons.tune_rounded,
                color: _showFilters ? Colors.black : LuxuryTheme.textMuted,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterDrawer(AppState state) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxuryTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Price Range Ceiling",
                style: TextStyle(color: LuxuryTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
              ),
              Text(
                state.formatPrice(_maxPrice),
                style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 3,
              activeTrackColor: LuxuryTheme.primaryGold,
              inactiveTrackColor: Colors.white12,
              thumbColor: LuxuryTheme.primaryGold,
              overlayColor: LuxuryTheme.primaryGold.withOpacity(0.12),
            ),
            child: Slider(
              value: _maxPrice,
              min: 200,
              max: 2000,
              onChanged: (val) => setState(() => _maxPrice = val),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Sort Dropdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: DropdownButton<int>(
              value: _selectedSortIndex,
              dropdownColor: LuxuryTheme.surface,
              underline: const SizedBox(),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: LuxuryTheme.textMuted, size: 18),
              onChanged: (val) => setState(() => _selectedSortIndex = val!),
              items: _sortOptions.map((opt) {
                return DropdownMenuItem<int>(
                  value: _sortOptions.indexOf(opt),
                  child: Text(
                    opt,
                    style: const TextStyle(color: LuxuryTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                );
              }).toList(),
            ),
          ),
          // View Toggle
          Container(
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Row(
              children: [
                _buildToggleButton(Icons.grid_view_rounded, true),
                _buildToggleButton(Icons.view_list_rounded, false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleButton(IconData icon, bool isGrid) {
    final active = _isGridView == isGrid;
    return GestureDetector(
      onTap: () => setState(() => _isGridView = isGrid),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: active ? LuxuryTheme.primaryGold : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: active ? Colors.black : LuxuryTheme.textMuted,
          size: 18,
        ),
      ),
    );
  }

  Widget _buildRecommendedSpotlight(Room room, AppState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.star_rounded, size: 18, color: LuxuryTheme.primaryGold),
              SizedBox(width: 6),
              Text("Featured Spotlight", style: LuxuryTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => RoomDetailScreen(room: room)),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                color: LuxuryTheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: LuxuryTheme.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                        child: Image.network(
                          room.imageUrl.isNotEmpty
                              ? room.imageUrl
                              : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=800&q=80",
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: LuxuryTheme.primaryGold,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            "TOP RECOMMENDATION",
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(room.name, style: LuxuryTheme.titleMedium),
                              const SizedBox(height: 4),
                              Text("${room.capacity} Guests • ${room.size}", style: LuxuryTheme.bodySmall),
                            ],
                          ),
                        ),
                        Text(
                          state.formatPrice(room.pricePerNight),
                          style: const TextStyle(
                            color: LuxuryTheme.primaryGold,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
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

  Widget _buildSliverGrid(List<Room> rooms, AppState state) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 0.68,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final room = rooms[index];
            return _buildGridCard(room, state);
          },
          childCount: rooms.length,
        ),
      ),
    );
  }

  Widget _buildGridCard(Room room, AppState state) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => RoomDetailScreen(room: room)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: LuxuryTheme.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                  child: Image.network(
                    room.imageUrl.isNotEmpty
                        ? room.imageUrl
                        : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=600&q=80",
                    height: 110,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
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
                      "${room.capacity} Guests",
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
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
                    room.name,
                    style: const TextStyle(color: LuxuryTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    room.size,
                    style: LuxuryTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    state.formatPrice(room.pricePerNight),
                    style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverList(List<Room> rooms, AppState state) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final room = rooms[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildListCard(room, state),
            );
          },
          childCount: rooms.length,
        ),
      ),
    );
  }

  Widget _buildListCard(Room room, AppState state) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => RoomDetailScreen(room: room)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: LuxuryTheme.borderLight),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
              child: Image.network(
                room.imageUrl.isNotEmpty
                    ? room.imageUrl
                    : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=400&q=80",
                height: 100,
                width: 100,
                fit: BoxFit.cover,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.name,
                      style: const TextStyle(color: LuxuryTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text("${room.capacity} Guests • ${room.size}", style: LuxuryTheme.bodySmall),
                    const SizedBox(height: 8),
                    Text(
                      state.formatPrice(room.pricePerNight),
                      style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 14),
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
}

// ============================================================================
// 2. MODERN ROOM DETAIL SCREEN
// ============================================================================
class RoomDetailScreen extends StatefulWidget {
  final Room room;
  const RoomDetailScreen({super.key, required this.room});

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  int _selectedRateIndex = 0;
  int _currentImageIndex = 0;
  final PageController _pageController = PageController();

  List<String> get _galleryImages {
    if (widget.room.galleryImages.isNotEmpty) return widget.room.galleryImages;
    if (widget.room.imageUrl.isNotEmpty) return [widget.room.imageUrl];
    return ["https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=800&q=80"];
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final images = _galleryImages;
    final baseRate = widget.room.pricePerNight;
    final effectivePrice = baseRate * (_selectedRateIndex == 2 ? 0.85 : (_selectedRateIndex == 1 ? 1.15 : 1.0));

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Hero Gallery
                Stack(
                  children: [
                    SizedBox(
                      height: 300,
                      child: PageView.builder(
                        controller: _pageController,
                        onPageChanged: (i) => setState(() => _currentImageIndex = i),
                        itemCount: images.length,
                        itemBuilder: (context, index) {
                          return Image.network(images[index], fit: BoxFit.cover, width: double.infinity);
                        },
                      ),
                    ),
                    Positioned(
                      top: 44,
                      left: 16,
                      child: CircleAvatar(
                        backgroundColor: Colors.black.withOpacity(0.5),
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(widget.room.name, style: LuxuryTheme.titleLarge),
                          ),
                          Text(
                            state.formatPrice(effectivePrice),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: LuxuryTheme.primaryGold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(widget.room.description, style: LuxuryTheme.bodySmall),
                      const SizedBox(height: 20),

                      // Key Facts Grid
                      Row(
                        children: [
                          _buildFactTile(Icons.people_alt_outlined, "${widget.room.capacity} Guests"),
                          const SizedBox(width: 8),
                          _buildFactTile(Icons.square_foot_rounded, widget.room.size),
                          const SizedBox(width: 8),
                          _buildFactTile(Icons.king_bed_outlined, widget.room.bedType),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Rate Options
                      const Text("Select Rate Option", style: LuxuryTheme.titleMedium),
                      const SizedBox(height: 10),
                      _buildRateOption(0, "Standard Flex Rate", state.formatPrice(baseRate), "Free cancellation up to 24h before stay"),
                      const SizedBox(height: 8),
                      _buildRateOption(1, "Gourmet Breakfast Package", state.formatPrice(baseRate * 1.15), "Buffet breakfast included for all guests"),
                      const SizedBox(height: 8),
                      _buildRateOption(2, "Non-Refundable Saver", state.formatPrice(baseRate * 0.85), "Save 15% on immediate booking"),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Bottom Booking Dock
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              color: LuxuryTheme.background,
              child: SafeArea(
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RoomBookingScreen(room: widget.room),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: LuxuryTheme.primaryGold,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      "Reserve Suite • ${state.formatPrice(effectivePrice)} / night",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFactTile(IconData icon, String text) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: LuxuryTheme.borderLight),
        ),
        child: Column(
          children: [
            Icon(icon, color: LuxuryTheme.primaryGold, size: 18),
            const SizedBox(height: 4),
            Text(text, style: const TextStyle(color: LuxuryTheme.textPrimary, fontSize: 11, fontWeight: FontWeight.bold), maxLines: 1),
          ],
        ),
      ),
    );
  }

  Widget _buildRateOption(int index, String title, String price, String subtitle) {
    final isSelected = _selectedRateIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedRateIndex = index),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.15) : LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: isSelected ? LuxuryTheme.primaryGold : Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: LuxuryTheme.bodySmall),
                ],
              ),
            ),
            Text(price, style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 3. MODERN ROOM BOOKING SCREEN (MULTI-STEP & MULTI-GUEST)
// ============================================================================
class RoomBookingScreen extends StatefulWidget {
  final Room room;
  const RoomBookingScreen({super.key, required this.room});

  @override
  State<RoomBookingScreen> createState() => _RoomBookingScreenState();
}

class _AdditionalGuestControllers {
  final int guestNumber;
  final bool isChild;
  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();

  _AdditionalGuestControllers({required this.guestNumber, required this.isChild});

  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    phoneController.dispose();
  }
}

class _RoomBookingScreenState extends State<RoomBookingScreen> {
  DateTime _checkInDate = DateTime.now().add(const Duration(days: 1));
  DateTime _checkOutDate = DateTime.now().add(const Duration(days: 3));
  int _adults = 2;
  int _children = 0;
  int _roomsCount = 1;
  int _currentStep = 0;
  bool _agreeTerms = false;

  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _specialRequestsController;
  final List<_AdditionalGuestControllers> _additionalGuestControllers = [];

  int get _nightsCount {
    final diff = _checkOutDate.difference(_checkInDate).inDays;
    return diff > 0 ? diff : 1;
  }

  int get _totalGuests => _adults + _children;

  void _syncAdditionalGuestControllers() {
    final int extraCount = _totalGuests > 1 ? _totalGuests - 1 : 0;
    while (_additionalGuestControllers.length < extraCount) {
      final guestNum = _additionalGuestControllers.length + 2;
      final isChild = (guestNum - 1) > _adults;
      _additionalGuestControllers.add(_AdditionalGuestControllers(guestNumber: guestNum, isChild: isChild));
    }
    while (_additionalGuestControllers.length > extraCount) {
      final removed = _additionalGuestControllers.removeLast();
      removed.dispose();
    }
  }

  @override
  void initState() {
    super.initState();
    _specialRequestsController = TextEditingController();
    _firstNameController = TextEditingController();
    _lastNameController = TextEditingController();
    _emailController = TextEditingController();
    _phoneController = TextEditingController();
    _syncAdditionalGuestControllers();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = AppStateProvider.of(context);
      if (state.userProfile != null) {
        final names = state.userProfile!.name.split(" ");
        if (names.isNotEmpty) _firstNameController.text = names[0];
        if (names.length > 1) _lastNameController.text = names.sublist(1).join(" ");
        _emailController.text = state.userProfile!.email;
        _phoneController.text = state.userProfile!.phone;
      }
    });
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _specialRequestsController.dispose();
    for (final c in _additionalGuestControllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final basePrice = widget.room.pricePerNight * _nightsCount * _roomsCount;
    final taxPrice = basePrice * 0.12;
    final serviceFee = 25.0 * _roomsCount;
    final totalPrice = basePrice + taxPrice + serviceFee;

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      appBar: AppBar(
        backgroundColor: LuxuryTheme.background,
        elevation: 0,
        title: const Text("Complete Reservation", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            if (_currentStep > 0) {
              setState(() => _currentStep--);
            } else {
              Navigator.pop(context);
            }
          },
        ),
      ),
      body: Column(
        children: [
          // Step Progress
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            color: LuxuryTheme.surface,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStepPill(0, "Dates & Rooms"),
                _buildStepPill(1, "Guest Details"),
                _buildStepPill(2, "Review & Pay"),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: _currentStep == 0
                  ? _buildDatesAndStayStep(state)
                  : _currentStep == 1
                      ? _buildGuestDetailsStep()
                      : _buildSummaryStep(state, basePrice, taxPrice, serviceFee, totalPrice),
            ),
          ),
          // Bottom CTA
          Container(
            padding: const EdgeInsets.all(16),
            color: LuxuryTheme.background,
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _currentStep == 2 && !_agreeTerms
                      ? null
                      : () => _handleStepProgression(state, totalPrice),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LuxuryTheme.primaryGold,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    _currentStep == 2 ? "PROCEED TO PAYMENT" : "CONTINUE",
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepPill(int step, String label) {
    final active = _currentStep == step;
    final passed = _currentStep > step;
    return Text(
      label,
      style: TextStyle(
        color: active ? LuxuryTheme.primaryGold : (passed ? LuxuryTheme.accentEmerald : LuxuryTheme.textMuted),
        fontWeight: active ? FontWeight.bold : FontWeight.w500,
        fontSize: 12,
      ),
    );
  }

  Widget _buildDatesAndStayStep(AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxuryTheme.borderLight),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildDateBlock("CHECK-IN", _checkInDate, () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _checkInDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => _checkInDate = picked);
                  }),
                  _buildDateBlock("CHECK-OUT", _checkOutDate, () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _checkOutDate,
                      firstDate: _checkInDate.add(const Duration(days: 1)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => _checkOutDate = picked);
                  }),
                ],
              ),
              const Divider(color: Colors.white10, height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Rooms Reserved", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline, color: Colors.white60),
                        onPressed: _roomsCount > 1 ? () => setState(() => _roomsCount--) : null,
                      ),
                      Text("$_roomsCount", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline, color: LuxuryTheme.primaryGold),
                        onPressed: () => setState(() => _roomsCount++),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDateBlock(String label, DateTime date, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 11, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text("${date.day}/${date.month}/${date.year}", style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildGuestDetailsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTextField("First Name", _firstNameController),
        const SizedBox(height: 10),
        _buildTextField("Last Name", _lastNameController),
        const SizedBox(height: 10),
        _buildTextField("Email", _emailController, keyboard: TextInputType.emailAddress),
        const SizedBox(height: 10),
        _buildTextField("Phone", _phoneController, keyboard: TextInputType.phone),
        const SizedBox(height: 14),
        _buildTextField("Special Requests / Arrival Notes", _specialRequestsController, maxLines: 2),
      ],
    );
  }

  Widget _buildSummaryStep(AppState state, double base, double tax, double fee, double total) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxuryTheme.borderLight),
          ),
          child: Column(
            children: [
              _buildPriceRow("Room Base Charge", state.formatPrice(base)),
              const SizedBox(height: 8),
              _buildPriceRow("Taxes & Hospitality Surcharge (12%)", state.formatPrice(tax)),
              const SizedBox(height: 8),
              _buildPriceRow("Resort & Service Fee", state.formatPrice(fee)),
              const Divider(color: Colors.white10, height: 24),
              _buildPriceRow("Total Amount", state.formatPrice(total), isBold: true),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Checkbox(
              value: _agreeTerms,
              activeColor: LuxuryTheme.primaryGold,
              onChanged: (v) => setState(() => _agreeTerms = v ?? false),
            ),
            const Expanded(
              child: Text(
                "I agree to the hotel booking policies and cancellation terms.",
                style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, {TextInputType keyboard = TextInputType.text, int maxLines = 1}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LuxuryTheme.borderLight),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(labelText: label, labelStyle: const TextStyle(color: LuxuryTheme.textMuted), border: InputBorder.none),
      ),
    );
  }

  Widget _buildPriceRow(String title, String val, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: TextStyle(color: isBold ? Colors.white : LuxuryTheme.textMuted, fontWeight: isBold ? FontWeight.bold : FontWeight.w500)),
        Text(val, style: TextStyle(color: isBold ? LuxuryTheme.primaryGold : Colors.white, fontWeight: FontWeight.bold, fontSize: isBold ? 16 : 13)),
      ],
    );
  }

  void _handleStepProgression(AppState state, double totalPrice) {
    HapticFeedback.mediumImpact();
    if (_currentStep < 2) {
      setState(() => _currentStep++);
    } else {
      final compiledGuests = [
        {
          'guest_name': "${_firstNameController.text.trim()} ${_lastNameController.text.trim()}".trim(),
          'phone_number': _phoneController.text.trim(),
          'is_primary': true,
          'is_child': false,
        },
        for (var g in _additionalGuestControllers)
          {
            'guest_name': "${g.firstNameController.text.trim()} ${g.lastNameController.text.trim()}".trim(),
            'phone_number': g.phoneController.text.trim(),
            'is_primary': false,
            'is_child': g.isChild,
          }
      ];

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RoomPaymentScreen(
            room: widget.room,
            checkInDate: _checkInDate,
            checkOutDate: _checkOutDate,
            adults: _adults,
            children: _children,
            roomsCount: _roomsCount,
            firstName: _firstNameController.text,
            lastName: _lastNameController.text,
            email: _emailController.text,
            phone: _phoneController.text,
            specialRequests: _specialRequestsController.text,
            totalPrice: totalPrice,
            guestDetails: compiledGuests,
          ),
        ),
      );
    }
  }
}

// ============================================================================
// 4. STANDALONE ROOM PAYMENT SCREEN
// ============================================================================
class RoomPaymentScreen extends StatefulWidget {
  final Room room;
  final DateTime checkInDate;
  final DateTime checkOutDate;
  final int adults;
  final int children;
  final int roomsCount;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String specialRequests;
  final double totalPrice;
  final List<Map<String, dynamic>>? guestDetails;

  const RoomPaymentScreen({
    super.key,
    required this.room,
    required this.checkInDate,
    required this.checkOutDate,
    required this.adults,
    required this.children,
    required this.roomsCount,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.specialRequests,
    required this.totalPrice,
    this.guestDetails,
  });

  @override
  State<RoomPaymentScreen> createState() => _RoomPaymentScreenState();
}

class _RoomPaymentScreenState extends State<RoomPaymentScreen> {
  int _selectedMethodIndex = 0; // 0: Mobile Money, 1: Card, 2: Pay at Hotel
  bool _isProcessing = false;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(text: widget.phone);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  String get _selectedMethodName {
    switch (_selectedMethodIndex) {
      case 0: return "Mobile Money";
      case 1: return "Credit Card";
      case 2: return "Pay at Hotel";
      default: return "";
    }
  }

  void _handlePaymentSubmission(AppState state) async {
    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    final reservation = await state.bookRoom(
      widget.room,
      widget.checkInDate,
      widget.checkOutDate,
      widget.adults,
      numChildren: widget.children,
      specialRequests: widget.specialRequests,
      guestDetails: widget.guestDetails,
      totalPrice: widget.totalPrice,
    );

    if (!mounted) return;
    setState(() => _isProcessing = false);

    final String guestFullName = "${widget.firstName.trim()} ${widget.lastName.trim()}".trim();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => RoomBookingConfirmationScreen(
          room: reservation.room,
          checkInDate: reservation.checkIn,
          checkOutDate: reservation.checkOut,
          adults: widget.adults,
          children: widget.children,
          totalPrice: reservation.totalPrice > 0 ? reservation.totalPrice : widget.totalPrice,
          guestName: guestFullName.isNotEmpty ? guestFullName : "Guest User",
          paymentMethod: _selectedMethodName,
          phoneNumber: _selectedMethodIndex == 0 ? _phoneController.text : null,
          bookingReference: reservation.bookingReference,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      appBar: AppBar(
        backgroundColor: LuxuryTheme.background,
        elevation: 0,
        title: const Text("Payment Settlement", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: LuxuryTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: LuxuryTheme.borderLight),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Total Payable", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 13)),
                  Text(state.formatPrice(widget.totalPrice), style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 22, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text("Select Method", style: LuxuryTheme.titleMedium),
            const SizedBox(height: 10),
            _buildMethodOption(0, "Mobile Money (MTN / Airtel)", Icons.phone_android_rounded),
            const SizedBox(height: 8),
            _buildMethodOption(1, "Credit / Debit Card", Icons.credit_card_rounded),
            const SizedBox(height: 8),
            _buildMethodOption(2, "Pay at Hotel Front Desk", Icons.hotel_rounded),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isProcessing ? null : () => _handlePaymentSubmission(state),
                style: ElevatedButton.styleFrom(
                  backgroundColor: LuxuryTheme.primaryGold,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _isProcessing
                    ? const CircularProgressIndicator(color: Colors.black)
                    : const Text("CONFIRM & BOOK", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMethodOption(int idx, String title, IconData icon) {
    final isSelected = _selectedMethodIndex == idx;
    return GestureDetector(
      onTap: () => setState(() => _selectedMethodIndex = idx),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.15) : LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.textMuted),
            const SizedBox(width: 12),
            Text(title, style: TextStyle(color: isSelected ? LuxuryTheme.primaryGold : Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 5. ROOM BOOKING CONFIRMATION SCREEN
// ============================================================================
class RoomBookingConfirmationScreen extends StatelessWidget {
  final Room room;
  final DateTime checkInDate;
  final DateTime checkOutDate;
  final int adults;
  final int children;
  final double totalPrice;
  final String guestName;
  final String? paymentMethod;
  final String? phoneNumber;
  final String? bookingReference;

  const RoomBookingConfirmationScreen({
    super.key,
    required this.room,
    required this.checkInDate,
    required this.checkOutDate,
    required this.adults,
    required this.children,
    required this.totalPrice,
    required this.guestName,
    this.paymentMethod,
    this.phoneNumber,
    this.bookingReference,
  });

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final ref = bookingReference ?? "HTL${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}";

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: LuxuryTheme.accentEmerald.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded, color: LuxuryTheme.accentEmerald, size: 48),
              ),
              const SizedBox(height: 16),
              const Text("Reservation Confirmed", style: LuxuryTheme.titleLarge),
              const SizedBox(height: 4),
              Text("Reference: $ref", style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: LuxuryTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: LuxuryTheme.borderLight),
                ),
                child: Column(
                  children: [
                    _buildRow("Guest", guestName),
                    const SizedBox(height: 8),
                    _buildRow("Residence", room.name),
                    const SizedBox(height: 8),
                    _buildRow("Total Paid", state.formatPrice(totalPrice), highlight: true),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const MainNavigation(initialTab: 0)),
                      (route) => false,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LuxuryTheme.primaryGold,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text("RETURN TO HOME", style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(String label, String val, {bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 13)),
        Text(val, style: TextStyle(color: highlight ? LuxuryTheme.primaryGold : Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }
}