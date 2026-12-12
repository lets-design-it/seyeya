import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/booking_success_dialog.dart';
import '../../widgets/card_selection_section.dart';
import '../../widgets/checkout_payment_sheet.dart';
import '../../widgets/gateway_payment_dialogs.dart';
import '../../widgets/guest_auth_sheet.dart';
import '../../state/app_state.dart';
import '../../models/room.dart';
import '../../models/payment_gateway.dart';
import '../main_navigation.dart';
import '../profile/profile_screen.dart';
import '../bookings/bookings_history_screen.dart';
import '../../widgets/luxury_notification_button.dart';



// ============================================================================
// 1. MODERN LUXURY ROOMS LIST SCREEN
// ============================================================================
class RoomsListScreen extends StatefulWidget {
  const RoomsListScreen({super.key});

  @override
  State<RoomsListScreen> createState() => _RoomsListScreenState();
}

class _RoomsListScreenState extends State<RoomsListScreen> with SingleTickerProviderStateMixin {
  double _maxPrice = 5000000.0;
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
      if (!mounted) return;
      final state = AppStateProvider.of(context);
      state.fetchRooms(showLoadingSpinner: state.rooms.isEmpty);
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

    // Build accommodation categories list for booking from backend
    final List<Room> categoryRooms = state.rooms.isNotEmpty
        ? state.rooms
        : state.roomCategories.map((cat) => Room(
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

    final filteredCategories = categoryRooms.where((cat) {
      final matchesPrice = _maxPrice >= 5000000.0 || cat.pricePerNight <= _maxPrice;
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
          padding: const EdgeInsets.only(right: 6),
          child: CircleAvatar(
            backgroundColor: Colors.black.withOpacity(0.4),
            child: IconButton(
              icon: const Icon(Icons.person_outline_rounded, color: Colors.white, size: 20),
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ProfileScreen()),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: LuxuryNotificationButton(
            size: 40,
            iconSize: 20,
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
              value: _maxPrice.clamp(0.0, 5000000.0),
              min: 0.0,
              max: 5000000.0,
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
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Hero Image with Gradient Vignette & Overlaid Specs Row
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                        child: Image.network(
                          room.imageUrl.isNotEmpty
                              ? room.imageUrl
                              : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=800&q=80",
                          height: 210,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            height: 210,
                            color: LuxuryTheme.surfaceLight,
                            child: const Center(
                              child: Icon(Icons.meeting_room_outlined, color: LuxuryTheme.textMuted, size: 36),
                            ),
                          ),
                        ),
                      ),
                      // Dark gradient over image for contrast
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.black.withOpacity(0.55), Colors.transparent, Colors.black.withOpacity(0.75)],
                            ),
                          ),
                        ),
                      ),
                      // Top-Left: Recommendation Badge
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: LuxuryTheme.primaryGold,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 6),
                            ],
                          ),
                          child: const Text(
                            "TOP RECOMMENDATION",
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black, letterSpacing: 0.5),
                          ),
                        ),
                      ),
                      // Top-Right: Rating Badge
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.65),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withOpacity(0.12)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded, color: LuxuryTheme.primaryGold, size: 13),
                              const SizedBox(width: 3),
                              Text(
                                room.rating.toStringAsFixed(1),
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Overlaid Specs Row right below Recommendation Badge
                      Positioned(
                        bottom: 12,
                        left: 12,
                        right: 12,
                        child: Row(
                          children: [
                            _buildSpotlightSpec(Icons.people_alt_outlined, "${room.capacity} Guests"),
                            const SizedBox(width: 8),
                            if (room.size.isNotEmpty) ...[
                              _buildSpotlightSpec(Icons.square_foot_rounded, room.size),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: _buildSpotlightSpec(Icons.king_bed_outlined, room.bedType.isNotEmpty ? room.bedType : "1 King Bed"),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // 2. Card Body Content
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    room.name,
                                    style: LuxuryTheme.titleMedium.copyWith(fontSize: 17),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    room.cleanDescriptionText.isNotEmpty ? room.cleanDescriptionText : room.categoryName,
                                    style: LuxuryTheme.bodySmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Divider(color: Colors.white10, height: 1),
                        const SizedBox(height: 14),

                        // Price and Action Button
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  state.formatPrice(room.pricePerNight),
                                  style: const TextStyle(
                                    color: LuxuryTheme.primaryGold,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Text(
                                  "per night (excl. taxes)",
                                  style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: LuxuryTheme.primaryGold,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                "Reserve Suite →",
                                style: TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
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
          ),
        ],
      ),
    );
  }

  Widget _buildSpotlightSpec(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.65),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: LuxuryTheme.primaryGold),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // Widget _buildSliverGrid(List<Room> rooms, AppState state) {
  //   return SliverPadding(
  //     padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
  //     sliver: SliverGrid(
  //       gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
  //         crossAxisCount: 2,
  //         mainAxisSpacing: 14,
  //         crossAxisSpacing: 14,
  //         childAspectRatio: 0.85,
  //       ),
  //       delegate: SliverChildBuilderDelegate(
  //         (context, index) {
  //           final room = rooms[index];
  //           return _buildGridCard(room, state);
  //         },
  //         childCount: rooms.length,
  //       ),
  //     ),
  //   );
  // }

  // Widget _buildGridCard(Room room, AppState state) {
  //   return GestureDetector(
  //     onTap: () {
  //       HapticFeedback.lightImpact();
  //       Navigator.push(
  //         context,
  //         MaterialPageRoute(builder: (_) => RoomDetailScreen(room: room)),
  //       );
  //     },
  //     child: Container(
  //       decoration: BoxDecoration(
  //         color: LuxuryTheme.surface,
  //         borderRadius: BorderRadius.circular(16),
  //         border: Border.all(color: LuxuryTheme.borderLight),
  //       ),
  //       child: Column(
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           Stack(
  //             children: [
  //               ClipRRect(
  //                 borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
  //                 child: Image.network(
  //                   room.imageUrl.isNotEmpty
  //                       ? room.imageUrl
  //                       : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=600&q=80",
  //                   height: 110,
  //                   width: double.infinity,
  //                   fit: BoxFit.cover,
  //                 ),
  //               ),
  //               Positioned(
  //                 top: 8,
  //                 left: 8,
  //                 child: Container(
  //                   padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
  //                   decoration: BoxDecoration(
  //                     color: Colors.black.withOpacity(0.65),
  //                     borderRadius: BorderRadius.circular(8),
  //                   ),
  //                   child: Text(
  //                     "${room.capacity} Guests",
  //                     style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
  //                   ),
  //                 ),
  //               ),
  //               Positioned(
  //                 top: 8,
  //                 right: 8,
  //                 child: Container(
  //                   padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
  //                   decoration: BoxDecoration(
  //                     color: Colors.black.withOpacity(0.65),
  //                     borderRadius: BorderRadius.circular(8),
  //                   ),
  //                   child: Row(
  //                     mainAxisSize: MainAxisSize.min,
  //                     children: [
  //                       const Icon(Icons.star_rounded, color: LuxuryTheme.primaryGold, size: 11),
  //                       const SizedBox(width: 2),
  //                       Text(
  //                         "${room.rating}",
  //                         style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
  //                       ),
  //                     ],
  //                   ),
  //                 ),
  //               ),
  //             ],
  //           ),
  //           Padding(
  //             padding: const EdgeInsets.all(10),
  //             child: Column(
  //               crossAxisAlignment: CrossAxisAlignment.start,
  //               children: [
  //                 Text(
  //                   room.name,
  //                   style: const TextStyle(color: LuxuryTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
  //                   maxLines: 1,
  //                   overflow: TextOverflow.ellipsis,
  //                 ),
  //                 const SizedBox(height: 2),
  //                 Text(
  //                   room.description.isNotEmpty ? room.description : room.categoryName,
  //                   style: LuxuryTheme.bodySmall,
  //                   maxLines: 1,
  //                   overflow: TextOverflow.ellipsis,
  //                 ),
  //                 const SizedBox(height: 6),
  //                 RichText(
  //                   text: TextSpan(
  //                     children: [
  //                       TextSpan(
  //                         text: state.formatPrice(room.pricePerNight),
  //                         style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 13, fontWeight: FontWeight.bold),
  //                       ),
  //                       const TextSpan(
  //                         text: " /night",
  //                         style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10),
  //                       ),
  //                     ],
  //                   ),
  //                 ),
  //               ],
  //             ),
  //           ),
  //         ],
  //       ),
  //     ),
  //   );
  // }
  Widget _buildSliverGrid(List<Room> rooms, AppState state) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 0.68, // Optimal height-to-width ratio preventing pixel overflow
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
    final bool isAvailable = room.isAvailable;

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
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: LuxuryTheme.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Image Header with Multi-Badge Overlay
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                  child: Image.network(
                    room.imageUrl.isNotEmpty
                        ? room.imageUrl
                        : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=600&q=80",
                    height: 115,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 115,
                      color: LuxuryTheme.surfaceLight,
                      child: const Center(
                        child: Icon(Icons.meeting_room_outlined, color: LuxuryTheme.textMuted, size: 28),
                      ),
                    ),
                  ),
                ),
                
                // Top-Left: Availability / Capacity Pill
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: isAvailable ? Colors.black.withOpacity(0.65) : const Color(0xFFEF4444).withOpacity(0.85),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white.withOpacity(0.12)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isAvailable ? Icons.people_alt_rounded : Icons.lock_clock_rounded,
                          color: isAvailable ? LuxuryTheme.primaryGold : Colors.white,
                          size: 10,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          isAvailable ? "${room.capacity} Guests" : "Sold Out",
                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),

                // Top-Right: Rating Badge
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.65),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white.withOpacity(0.12)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded, color: LuxuryTheme.primaryGold, size: 12),
                        const SizedBox(width: 2),
                        Text(
                          room.rating.toStringAsFixed(1),
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // 2. Card Body Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Title & Description
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.name,
                          style: const TextStyle(
                            color: LuxuryTheme.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          room.cleanDescriptionText.isNotEmpty ? room.cleanDescriptionText : room.categoryName,
                          style: LuxuryTheme.bodySmall.copyWith(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),

                    // Quick Specs (Bed & Size)
                    Row(
                      children: [
                        if (room.size.isNotEmpty) ...[
                          Icon(Icons.square_foot_rounded, size: 12, color: LuxuryTheme.textMuted.withOpacity(0.8)),
                          const SizedBox(width: 3),
                          Text(
                            room.size,
                            style: TextStyle(color: LuxuryTheme.textMuted.withOpacity(0.9), fontSize: 10),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Row(
                            children: [
                              Icon(Icons.king_bed_outlined, size: 12, color: LuxuryTheme.textMuted.withOpacity(0.8)),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  room.bedType.isNotEmpty ? room.bedType : "1 King Bed",
                                  style: TextStyle(color: LuxuryTheme.textMuted.withOpacity(0.9), fontSize: 10),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // Bottom Row: Price & Mini Book Action
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Price
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  state.formatPrice(room.pricePerNight),
                                  style: const TextStyle(
                                    color: LuxuryTheme.primaryGold,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Text(
                                  "/ night",
                                  style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 9),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),

                        // Mini CTA Button
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: isAvailable ? LuxuryTheme.primaryGold : Colors.white12,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isAvailable ? "Book" : "Full",
                            style: TextStyle(
                              color: isAvailable ? Colors.black : Colors.white38,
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
            ),
          ],
        ),
      ),
    );
  }

  // Widget _buildSliverList(List<Room> rooms, AppState state) {
  //   return SliverPadding(
  //     padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
  //     sliver: SliverList(
  //       delegate: SliverChildBuilderDelegate(
  //         (context, index) {
  //           final room = rooms[index];
  //           return Padding(
  //             padding: const EdgeInsets.only(bottom: 12),
  //             child: _buildListCard(room, state),
  //           );
  //         },
  //         childCount: rooms.length,
  //       ),
  //     ),
  //   );
  // }

  // Widget _buildListCard(Room room, AppState state) {
  //   return GestureDetector(
  //     onTap: () {
  //       HapticFeedback.lightImpact();
  //       Navigator.push(
  //         context,
  //         MaterialPageRoute(builder: (_) => RoomDetailScreen(room: room)),
  //       );
  //     },
  //     child: Container(
  //       decoration: BoxDecoration(
  //         color: LuxuryTheme.surface,
  //         borderRadius: BorderRadius.circular(16),
  //         border: Border.all(color: LuxuryTheme.borderLight),
  //       ),
  //       child: Row(
  //         children: [
  //           ClipRRect(
  //             borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
  //             child: Image.network(
  //               room.imageUrl.isNotEmpty
  //                   ? room.imageUrl
  //                   : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=400&q=80",
  //               height: 100,
  //               width: 100,
  //               fit: BoxFit.cover,
  //             ),
  //           ),
  //           Expanded(
  //             child: Padding(
  //               padding: const EdgeInsets.all(12),
  //               child: Column(
  //                 crossAxisAlignment: CrossAxisAlignment.start,
  //                 children: [
  //                   Text(
  //                     room.name,
  //                     style: const TextStyle(color: LuxuryTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 14),
  //                     maxLines: 1,
  //                     overflow: TextOverflow.ellipsis,
  //                   ),
  //                   const SizedBox(height: 2),
  //                   Text("${room.capacity} Guests • ${room.size}", style: LuxuryTheme.bodySmall),
  //                   const SizedBox(height: 8),
  //                   Text(
  //                     state.formatPrice(room.pricePerNight),
  //                     style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 14),
  //                   ),
  //                 ],
  //               ),
  //             ),
  //           ),
  //         ],
  //       ),
  //     ),
  //   );
  // }
  Widget _buildSliverList(List<Room> rooms, AppState state) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final room = rooms[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _buildListCard(room, state),
            );
          },
          childCount: rooms.length,
        ),
      ),
    );
  }

  Widget _buildListCard(Room room, AppState state) {
    final bool isAvailable = room.isAvailable;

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
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: LuxuryTheme.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Image with overlay badges
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(18)),
                  child: Image.network(
                    room.imageUrl.isNotEmpty
                        ? room.imageUrl
                        : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=400&q=80",
                    height: 125,
                    width: 120,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 125,
                      width: 120,
                      color: LuxuryTheme.surfaceLight,
                      child: const Icon(Icons.meeting_room_outlined, color: LuxuryTheme.textMuted, size: 28),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.65),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded, color: LuxuryTheme.primaryGold, size: 12),
                        const SizedBox(width: 2),
                        Text(
                          room.rating.toStringAsFixed(1),
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // 2. Info details & actions
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Title & category
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                room.name,
                                style: const TextStyle(
                                  color: LuxuryTheme.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  letterSpacing: -0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!isAvailable)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444).withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  "Sold Out",
                                  style: TextStyle(color: Color(0xFFF87171), fontSize: 9, fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          room.description.isNotEmpty ? room.description : room.categoryName,
                          style: LuxuryTheme.bodySmall.copyWith(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    // Quick specs (pax, bed, size)
                    Row(
                      children: [
                        Icon(Icons.people_alt_outlined, size: 12, color: LuxuryTheme.textMuted.withOpacity(0.8)),
                        const SizedBox(width: 3),
                        Text(
                          "${room.capacity} Guests",
                          style: TextStyle(color: LuxuryTheme.textMuted.withOpacity(0.9), fontSize: 10),
                        ),
                        const SizedBox(width: 8),
                        if (room.size.isNotEmpty) ...[
                          Icon(Icons.square_foot_rounded, size: 12, color: LuxuryTheme.textMuted.withOpacity(0.8)),
                          const SizedBox(width: 3),
                          Text(
                            room.size,
                            style: TextStyle(color: LuxuryTheme.textMuted.withOpacity(0.9), fontSize: 10),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            room.bedType.isNotEmpty ? room.bedType : "1 King Bed",
                            style: TextStyle(color: LuxuryTheme.textMuted.withOpacity(0.9), fontSize: 10),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Price & Action Button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: state.formatPrice(room.pricePerNight),
                                    style: const TextStyle(
                                      color: LuxuryTheme.primaryGold,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const TextSpan(
                                    text: " / night",
                                    style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isAvailable ? LuxuryTheme.primaryGold : Colors.white12,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isAvailable ? "Reserve" : "Sold Out",
                            style: TextStyle(
                              color: isAvailable ? Colors.black : Colors.white38,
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
  int? _selectedRateIndex;
  int _currentImageIndex = 0;
  bool _isWishlisted = false;
  bool _isDescriptionExpanded = false;
  int _expandedFaqIndex = -1;
  final PageController _pageController = PageController();

  List<Map<String, dynamic>> get _availableRates {
    final rawRates = widget.room.availableRates;
    final rates = <Map<String, dynamic>>[];
    final seenNames = <String>{};
    for (var r in rawRates) {
      final name = (r['rate_name'] ?? r['name'] ?? r['rate_id'] ?? '').toString().trim().toLowerCase();
      if (name.isNotEmpty) {
        if (!seenNames.contains(name)) {
          seenNames.add(name);
          rates.add(r);
        }
      } else {
        rates.add(r);
      }
    }
    return rates;
  }

  double _getRatePrice(Map<String, dynamic> rate, double baseRate) {
    if (rate['price'] is num) {
      return (rate['price'] as num).toDouble();
    }
    if (rate['price'] != null) {
      final parsed = double.tryParse(rate['price'].toString());
      if (parsed != null && parsed > 0) return parsed;
    }
    if (rate['rate_amount'] is num) {
      return (rate['rate_amount'] as num).toDouble();
    }
    if (rate['rate_amount'] != null) {
      final parsed = double.tryParse(rate['rate_amount'].toString());
      if (parsed != null && parsed > 0) return parsed;
    }
    return baseRate;
  }

  List<String> get _galleryImages {
    final List<String> list = [];
    if (widget.room.galleryImages.isNotEmpty) {
      list.addAll(widget.room.galleryImages);
    } else if (widget.room.imageUrl.isNotEmpty) {
      list.add(widget.room.imageUrl);
    }
    return list;
  }

  String get _roomViewType {
    final lowerName = widget.room.name.toLowerCase();
    final lowerDesc = widget.room.description.toLowerCase();
    if (lowerName.contains("river") || lowerDesc.contains("river") || lowerName.contains("nile") || lowerDesc.contains("nile")) return "Nile River View";
    if (lowerName.contains("garden") || lowerDesc.contains("garden")) return "Garden View";
    if (lowerName.contains("pool") || lowerDesc.contains("pool")) return "Poolside View";
    if (lowerName.contains("ocean") || lowerDesc.contains("ocean")) return "Ocean View";
    return "Resort View";
  }

  IconData _getIconForName(String title, [String? iconKey]) {
    final lower = (title + " " + (iconKey ?? "")).toLowerCase();
    if (lower.contains("shower") || lower.contains("bath") || lower.contains("tub") || lower.contains("toilet")) return Icons.bathtub_outlined;
    if (lower.contains("wifi") || lower.contains("internet") || lower.contains("net")) return Icons.wifi_rounded;
    if (lower.contains("tv") || lower.contains("screen") || lower.contains("media")) return Icons.tv_rounded;
    if (lower.contains("ac") || lower.contains("air") || lower.contains("climate") || lower.contains("fan")) return Icons.ac_unit_rounded;
    if (lower.contains("coffee") || lower.contains("tea") || lower.contains("nespresso") || lower.contains("bar") || lower.contains("drink")) return Icons.coffee_maker_outlined;
    if (lower.contains("bed") || lower.contains("pillow") || lower.contains("linen")) return Icons.king_bed_outlined;
    if (lower.contains("safe") || lower.contains("lock") || lower.contains("vault")) return Icons.lock_outline;
    if (lower.contains("balcony") || lower.contains("terrace") || lower.contains("view") || lower.contains("window")) return Icons.landscape_outlined;
    if (lower.contains("water") || lower.contains("bottle")) return Icons.water_drop_outlined;
    if (lower.contains("desk") || lower.contains("work")) return Icons.desk_rounded;
    return Icons.check_circle_outline_rounded;
  }

  Map<String, List<Map<String, dynamic>>> get _categorizedAmenities {
    final Map<String, List<Map<String, dynamic>>> result = {};

    if (widget.room.rawAmenitiesGrouped.isNotEmpty) {
      for (var group in widget.room.rawAmenitiesGrouped) {
        final catName = group['category_name']?.toString() ?? "General Amenities";
        final ams = group['amenities'] is List ? (group['amenities'] as List) : [];
        final List<Map<String, dynamic>> items = [];
        for (var am in ams) {
          if (am is Map) {
            final title = am['name']?.toString() ?? "Amenity";
            final desc = am['description']?.toString() ?? "Complimentary amenity feature";
            final iconStr = am['icon']?.toString();
            items.add({
              "icon": _getIconForName(title, iconStr),
              "title": title,
              "subtitle": desc,
            });
          }
        }
        if (items.isNotEmpty) {
          result[catName] = items;
        }
      }
    }

    if (result.isEmpty && widget.room.amenities.isNotEmpty) {
      final List<Map<String, dynamic>> items = [];
      for (var item in widget.room.amenities) {
        final title = item.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
        if (title.isNotEmpty) {
          items.add({
            "icon": _getIconForName(title),
            "title": title,
            "subtitle": "Complimentary feature",
          });
        }
      }
      if (items.isNotEmpty) {
        result["Room Amenities & Features"] = items;
      }
    }

    return result;
  }

  void _openImageLightbox(BuildContext context, int initialIndex) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.92),
      builder: (_) {
        int currentIndex = initialIndex;
        return StatefulBuilder(
          builder: (context, setLightboxState) {
            final images = _galleryImages;
            return Stack(
              children: [
                PageView.builder(
                  controller: PageController(initialPage: initialIndex),
                  onPageChanged: (i) => setLightboxState(() => currentIndex = i),
                  itemCount: images.length,
                  itemBuilder: (context, index) {
                    return InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 3.5,
                      child: Center(
                        child: Image.network(
                          images[index],
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 60),
                        ),
                      ),
                    );
                  },
                ),
                Positioned(
                  top: 44,
                  right: 20,
                  child: CircleAvatar(
                    backgroundColor: Colors.white24,
                    child: IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 30,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Text(
                        "${currentIndex + 1} of ${images.length}",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final images = _galleryImages;
    final baseRate = widget.room.pricePerNight;
    final rates = _availableRates;
    final double effectivePrice = (_selectedRateIndex != null && _selectedRateIndex! >= 0 && _selectedRateIndex! < rates.length)
        ? _getRatePrice(rates[_selectedRateIndex!], baseRate)
        : baseRate;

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
                // 1. HERO GALLERY CAROUSEL WITH THUMBNAIL STRIP
                _buildHeroGallery(images),

                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 2. HOTEL BADGE & LOCATION HEADER
                      //_buildHotelHeader(),
                      //const SizedBox(height: 12),

                      // 3. ROOM TITLE & PRICE ROW
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(widget.room.name, style: LuxuryTheme.titleLarge.copyWith(fontSize: 23)),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                state.formatPrice(effectivePrice),
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: LuxuryTheme.primaryGold,
                                ),
                              ),
                              const Text(
                                "per night (excl. tax)",
                                style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Description
                      _buildDescriptionSection(),
                      const SizedBox(height: 20),

                      // 4. EXPANDED KEY SPECIFICATIONS GRID (KEY FACTS)
                      _buildKeySpecificationsGrid(),
                      const SizedBox(height: 20),

                      // 5. HOSPITALITY TRUST BADGES (HEALTH & POLICIES)
                      //_buildTrustBadgesRow(),
                      //const SizedBox(height: 24),

                      // 6. CATEGORIZED ROOM AMENITIES
                      _buildCategorizedAmenitiesSection(),
                      const SizedBox(height: 24),

                      // 7. RATE OPTIONS & MEAL PACKAGES
                      _buildRateOptionsSection(state, baseRate),
                      const SizedBox(height: 24),

                      // 8. GUEST RATINGS & REVIEWS BREAKDOWN
                      // _buildGuestReviewsSection(state),
                      // const SizedBox(height: 24),

                      // 9. HOTEL POLICIES & STAY RULES
                      _buildHotelPoliciesSection(),
                      const SizedBox(height: 24),

                      // 10. LOCATION & NEARBY ATTRACTIONS
                      // _buildLocationSection(),
                      // const SizedBox(height: 24),

                      // 11. FREQUENTLY ASKED QUESTIONS (FAQ)
                      //_buildFaqSection(),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 12. BOTTOM BOOKING DOCK
          _buildBottomBookingDock(state, effectivePrice),
        ],
      ),
    );
  }

  // --- 1. HERO GALLERY CAROUSEL ---
  Widget _buildHeroGallery(List<String> images) {
    return Stack(
      children: [
        SizedBox(
          height: 320,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (i) => setState(() => _currentImageIndex = i),
            itemCount: images.length,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () => _openImageLightbox(context, index),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      images[index],
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: LuxuryTheme.surface,
                        child: const Center(
                          child: Icon(Icons.meeting_room_outlined, color: LuxuryTheme.textMuted, size: 48),
                        ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withOpacity(0.5),
                            Colors.transparent,
                            Colors.black.withOpacity(0.7),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),

        // Navigation Header Buttons (Back, Wishlist, Share)
        Positioned(
          top: 44,
          left: 16,
          right: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CircleAvatar(
                backgroundColor: Colors.black.withOpacity(0.55),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.black.withOpacity(0.55),
                    child: IconButton(
                      icon: Icon(
                        _isWishlisted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: _isWishlisted ? Colors.redAccent : Colors.white,
                        size: 20,
                      ),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        setState(() => _isWishlisted = !_isWishlisted);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(_isWishlisted ? "Saved to your wishlisted suites!" : "Removed from wishlists"),
                            duration: const Duration(seconds: 2),
                            backgroundColor: LuxuryTheme.surface,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: Colors.black.withOpacity(0.55),
                    child: IconButton(
                      icon: const Icon(Icons.share_outlined, color: Colors.white, size: 20),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("Room details link copied to clipboard!"),
                            duration: Duration(seconds: 2),
                            backgroundColor: LuxuryTheme.surface,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Photo Counter Badge
        Positioned(
          bottom: 48,
          right: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.65),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.photo_library_outlined, color: Colors.white70, size: 12),
                const SizedBox(width: 5),
                Text(
                  "${_currentImageIndex + 1} / ${images.length}",
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),

        // Thumbnail Strip Slider at Hero Bottom
        Positioned(
          bottom: 10,
          left: 16,
          right: 80,
          child: SizedBox(
            height: 34,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              itemBuilder: (context, idx) {
                final active = idx == _currentImageIndex;
                return GestureDetector(
                  onTap: () {
                    _pageController.animateToPage(idx, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    width: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: active ? LuxuryTheme.primaryGold : Colors.transparent,
                        width: 2,
                      ),
                      image: DecorationImage(
                        image: NetworkImage(images[idx]),
                        fit: BoxFit.cover,
                        onError: (_, __) {},
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  // --- 2. HOTEL HEADER & RATING ---
  // Widget _buildHotelHeader() {
  //   final rating = widget.room.rating > 0 ? widget.room.rating : 4.9;
  //   final reviews = widget.room.reviewsCount > 0 ? widget.room.reviewsCount : 128;

  //   return Row(
  //     mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //     children: [
  //       Expanded(
  //         child: Column(
  //           crossAxisAlignment: CrossAxisAlignment.start,
  //           children: [
  //             Row(
  //               children: [
  //                 Container(
  //                   padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  //                   decoration: BoxDecoration(
  //                     color: LuxuryTheme.primaryGold.withOpacity(0.15),
  //                     borderRadius: BorderRadius.circular(6),
  //                     border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.4)),
  //                   ),
  //                   child: const Text(
  //                     "5-STAR LUXURY RESORT",
  //                     style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 0.5),
  //                   ),
  //                 ),
  //                 const SizedBox(width: 8),
  //                 Text(
  //                   widget.room.safeCategoryName,
  //                   style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 12, fontWeight: FontWeight.w500),
  //                 ),
  //               ],
  //             ),
  //             const SizedBox(height: 4),
  //             // Row(
  //             //   children: const [
  //             //     Icon(Icons.location_on_outlined, color: LuxuryTheme.primaryGold, size: 14),
  //             //     SizedBox(width: 3),
  //             //     Expanded(
  //             //       child: Text(
  //             //         "Seyeya Grand Resort • Boulevard de la Paix, City Center",
  //             //         style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
  //             //         maxLines: 1,
  //             //         overflow: TextOverflow.ellipsis,
  //             //       ),
  //             //     ),
  //             //   ],
  //             // ),
  //           ],
  //         ),
  //       ),
  //       Container(
  //         padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  //         decoration: BoxDecoration(
  //           color: LuxuryTheme.surface,
  //           borderRadius: BorderRadius.circular(12),
  //           border: Border.all(color: LuxuryTheme.borderLight),
  //         ),
  //         child: Column(
  //           children: [
  //             Row(
  //               mainAxisSize: MainAxisSize.min,
  //               children: [
  //                 const Icon(Icons.star_rounded, color: LuxuryTheme.primaryGold, size: 16),
  //                 const SizedBox(width: 4),
  //                 Text(
  //                   rating.toStringAsFixed(1),
  //                   style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
  //                 ),
  //               ],
  //             ),
  //             Text(
  //               "$reviews reviews",
  //               style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 9),
  //             ),
  //           ],
  //         ),
  //       ),
  //     ],
  //   );
  // }

  // --- 3.5 SUITE DESCRIPTION OVERVIEW ---
  Widget _buildDescriptionSection() {
    String descText = widget.room.cleanDescriptionText;
    if (descText.isEmpty) {
      return const SizedBox.shrink();
    }

    // Clean up description if technical specs or keys were bundled into paragraph text
    descText = descText.replaceAll(RegExp(r'(Capacity|Bedding|View|Size):[^\n]*\n?'), '').trim();

    final isLong = descText.length > 180;
    final displayText = (_isDescriptionExpanded || !isLong) ? descText : "${descText.substring(0, 180)}...";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // const Text("Suite Overview", style: LuxuryTheme.titleMedium),
        // const SizedBox(height: 6),
        Text(
          displayText,
          style: LuxuryTheme.bodySmall.copyWith(fontSize: 13, height: 1.5, color: Colors.white70),
        ),
        if (isLong)
          GestureDetector(
            onTap: () => setState(() => _isDescriptionExpanded = !_isDescriptionExpanded),
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _isDescriptionExpanded ? "Show Less" : "Read Full Description",
                style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ),
      ],
    );
  }

  // --- 4. EXPANDED KEY SPECIFICATIONS GRID ---
  Widget _buildKeySpecificationsGrid() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxuryTheme.borderLight),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _buildSpecCell(Icons.people_alt_outlined, "Capacity", "${widget.room.capacity} Guests"),
              _buildSpecCell(Icons.square_foot_rounded, "Room Area", widget.room.size.isNotEmpty ? widget.room.size : "Standard"),
            ],
          ),
          const Divider(color: Colors.white10, height: 16),
          Row(
            children: [
              _buildSpecCell(Icons.king_bed_outlined, "Bedding", widget.room.bedType.isNotEmpty ? widget.room.bedType : "Standard Bed"),
              _buildSpecCell(Icons.landscape_outlined, "View", _roomViewType),
            ],
          )
    
        ],
      ),
    );
  }

  Widget _buildSpecCell(IconData icon, String label, String value) {
    return Expanded(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: LuxuryTheme.primaryGold.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: LuxuryTheme.primaryGold, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 10)),
                Text(
                  value,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- 5. TRUST BADGES ROW ---
  Widget _buildTrustBadgesRow() {
    final badges = [
      {"icon": Icons.verified_user_outlined, "label": "Sanitized Suite"},
      {"icon": Icons.event_available_outlined, "label": "Free 24h Cancel"},
      {"icon": Icons.flash_on_rounded, "label": "Instant Confirmation"},
      {"icon": Icons.room_service_outlined, "label": "24/7 Dining"},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: badges.map((b) {
          return Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Row(
              children: [
                Icon(b['icon'] as IconData, color: LuxuryTheme.accentEmerald, size: 14),
                const SizedBox(width: 6),
                Text(
                  b['label'] as String,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // --- 6. CATEGORIZED AMENITIES SECTION ---
  Widget _buildCategorizedAmenitiesSection() {
    final categories = _categorizedAmenities;
    final List<Map<String, dynamic>> allAmenities = [];
    final seenTitles = <String>{};

    for (var items in categories.values) {
      for (var item in items) {
        final title = (item['title'] as String).trim();
        if (title.isNotEmpty && !seenTitles.contains(title.toLowerCase())) {
          seenTitles.add(title.toLowerCase());
          allAmenities.add(item);
        }
      }
    }

    if (allAmenities.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Room Amenities & Features", style: LuxuryTheme.titleMedium),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxuryTheme.borderLight),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 14,
                children: allAmenities.map((item) {
                  final subtitleStr = item['subtitle']?.toString() ?? "";
                  return SizedBox(
                    width: itemWidth,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: LuxuryTheme.primaryGold.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(item['icon'] as IconData, color: LuxuryTheme.primaryGold, size: 16),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['title'] as String,
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (subtitleStr.isNotEmpty && subtitleStr != "Complimentary feature")
                                Text(
                                  subtitleStr,
                                  style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 10),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
      ],
    );
  }

  // --- 7. RATE OPTIONS SECTION ---
  Widget _buildRateOptionsSection(AppState state, double baseRate) {
    final rates = _availableRates;
    if (rates.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Select Rate Option", style: LuxuryTheme.titleMedium),
          const SizedBox(height: 4),
          const Text("Choose the rate package that best fits your stay schedule.", style: LuxuryTheme.bodySmall),
          const SizedBox(height: 12),
          ...List.generate(rates.length, (index) {
            final rate = rates[index];
            final title = rate['rate_name']?.toString() ?? rate['name']?.toString() ?? "Standard Rate";
            final priceVal = _getRatePrice(rate, baseRate);
            final desc = rate['description']?.toString() ?? rate['cancellation_policy']?.toString() ?? "Included amenities & flex options";
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildRateOption(index, title, state.formatPrice(priceVal), desc),
            );
          }),
        ],
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildRateOption(int index, String title, String price, String subtitle) {
    final isSelected = _selectedRateIndex == index;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() {
          if (isSelected) {
            _selectedRateIndex = null;
          } else {
            _selectedRateIndex = index;
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.12) : LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight, width: isSelected ? 1.5 : 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.textMuted,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(title, style: TextStyle(color: isSelected ? LuxuryTheme.primaryGold : Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(left: 26),
                    child: Text(subtitle, style: LuxuryTheme.bodySmall.copyWith(fontSize: 11)),
                  ),
                ],
              ),
            ),
            Text(price, style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 14)),
          ],
        ),
      ),
    );
  }

  // --- 8. GUEST REVIEWS SECTION ---
  Widget _buildGuestReviewsSection(AppState state) {
    final reviews = [
      {
        "name": "Elena Rostova",
        "country": "Germany",
        "tripType": "Couple Stay • 3 Nights",
        "date": "August 2026",
        "rating": 5.0,
        "title": "Unbelievable suite experience! Pure luxury.",
        "comment": "The room was immaculately clean and the bed felt like sleeping on a cloud. The marble rain shower and Nespresso machine were wonderful additions."
      },
      {
        "name": "David K. Sterling",
        "country": "United Kingdom",
        "tripType": "Business Traveler • 2 Nights",
        "date": "July 2026",
        "rating": 4.9,
        "title": "Flawless stay for work and relaxation.",
        "comment": "Lightning-fast Wi-Fi, ultra-quiet soundproof windows, and excellent 24-hour room service. Will definitely book again."
      },
      {
        "name": "Sophie & Marcus Chen",
        "country": "Canada",
        "tripType": "Family Vacation • 4 Nights",
        "date": "June 2026",
        "rating": 5.0,
        "title": "Spacious, tranquil, and gorgeous views.",
        "comment": "The balcony view at sunset was breathtaking. Plenty of room for our luggage and the turndown service with chocolates was delightful."
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text("Guest Ratings", style: LuxuryTheme.titleMedium),
            Text("Verified Stays", style: TextStyle(color: LuxuryTheme.accentEmerald, fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 12),

        // Rating Overview Card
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
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: LuxuryTheme.primaryGold.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: const [
                        Text("4.9", style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 24, fontWeight: FontWeight.bold)),
                        Text("OUT OF 5", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 8, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      children: [
                        _buildRatingBar("Cleanliness", 0.98),
                        const SizedBox(height: 4),
                        _buildRatingBar("Comfort & Bed Quality", 0.96),
                        const SizedBox(height: 4),
                        _buildRatingBar("Staff & Hospitality", 0.99),
                        const SizedBox(height: 4),
                        _buildRatingBar("Wi-Fi & Entertainment", 0.95),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Reviews List
        // ...reviews.map((r) {
        //   return Container(
        //     margin: const EdgeInsets.only(bottom: 10),
        //     padding: const EdgeInsets.all(14),
        //     decoration: BoxDecoration(
        //       color: LuxuryTheme.surface,
        //       borderRadius: BorderRadius.circular(14),
        //       border: Border.all(color: LuxuryTheme.borderLight),
        //     ),
        //     child: Column(
        //       crossAxisAlignment: CrossAxisAlignment.start,
        //       children: [
        //         Row(
        //           mainAxisAlignment: MainAxisAlignment.spaceBetween,
        //           children: [
        //             Row(
        //               children: [
        //                 CircleAvatar(
        //                   radius: 16,
        //                   backgroundColor: LuxuryTheme.primaryGold,
        //                   child: Text(
        //                     (r['name'] as String).substring(0, 1),
        //                     style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13),
        //                   ),
        //                 ),
        //                 const SizedBox(width: 10),
        //                 Column(
        //                   crossAxisAlignment: CrossAxisAlignment.start,
        //                   children: [
        //                     Text(r['name'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
        //                     Text("${r['country']} • ${r['tripType']}", style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 10)),
        //                   ],
        //                 ),
        //               ],
        //             ),
        //             Container(
        //               padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        //               decoration: BoxDecoration(
        //                 color: LuxuryTheme.primaryGold.withOpacity(0.2),
        //                 borderRadius: BorderRadius.circular(6),
        //               ),
        //               child: Row(
        //                 children: [
        //                   const Icon(Icons.star_rounded, color: LuxuryTheme.primaryGold, size: 12),
        //                   const SizedBox(width: 2),
        //                   Text("${r['rating']}", style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
        //                 ],
        //               ),
        //             ),
        //           ],
        //         ),
        //         const SizedBox(height: 8),
        //         Text(r['title'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
        //         const SizedBox(height: 4),
        //         Text(r['comment'] as String, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11, height: 1.35)),
        //       ],
        //     ),
        //   );
        // }).toList(),
      ],
    );
  }

  Widget _buildRatingBar(String label, double val) {
    return Row(
      children: [
        SizedBox(
          width: 110,
          child: Text(label, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 10)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: val,
              minHeight: 4,
              backgroundColor: Colors.white10,
              color: LuxuryTheme.primaryGold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHotelPoliciesSection() {
    List<Map<String, String>> policies = [];
    if (widget.room.policies.isNotEmpty) {
      final seenTitles = <String>{};
      for (var p in widget.room.policies) {
        final polObj = p['policy'] is Map ? p['policy'] as Map<String, dynamic> : null;
        
        final title = (polObj != null && polObj['title'] != null && polObj['title'].toString().isNotEmpty)
            ? polObj['title'].toString()
            : (polObj != null && polObj['policy_type'] != null && polObj['policy_type'].toString().isNotEmpty)
                ? polObj['policy_type'].toString()
                : (p['title'] != null && p['title'].toString().isNotEmpty)
                    ? p['title'].toString()
                    : (p['policy_type'] != null && p['policy_type'].toString().isNotEmpty)
                        ? p['policy_type'].toString()
                        : "Resort Policy";

        String desc = (polObj != null && polObj['description'] != null && polObj['description'].toString().isNotEmpty)
            ? polObj['description'].toString()
            : (p['description'] != null && p['description'].toString().isNotEmpty)
                ? p['description'].toString()
                : (p['value'] != null && p['value'].toString().isNotEmpty && p['value'] != "Standard Policy")
                    ? p['value'].toString()
                    : "";

        if (desc.isEmpty && p['value'] != null && p['value'].toString().isNotEmpty) {
          desc = p['value'].toString();
        }
        if (desc.isEmpty) {
          desc = "Standard resort policy applies to this stay.";
        }

        if (!seenTitles.contains(title.toLowerCase())) {
          seenTitles.add(title.toLowerCase());
          policies.add({"title": title, "desc": desc});
        }
      }
    }

    if (policies.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Hotel Policies & Stay Rules", style: LuxuryTheme.titleMedium),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxuryTheme.borderLight),
          ),
          child: Column(
            children: policies.map((p) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, color: LuxuryTheme.primaryGold, size: 16),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p['title']!, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 2),
                          Text(p['desc']!, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11, height: 1.3)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // --- 10. LOCATION SECTION ---
  Widget _buildLocationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Location & Neighborhood", style: LuxuryTheme.titleMedium),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxuryTheme.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: LuxuryTheme.primaryGold.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.map_rounded, color: LuxuryTheme.primaryGold, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text("Seyeya Grand Luxury Resort & Spa", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                        Text("Plot 42 Boulevard de la Paix, City Center", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildDistanceChip(Icons.flight_takeoff_rounded, "15 min drive", "International Airport"),
                  _buildDistanceChip(Icons.directions_walk_rounded, "3 min walk", "City Promenade"),
                  _buildDistanceChip(Icons.shopping_bag_outlined, "5 min walk", "Luxury Galleria"),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDistanceChip(IconData icon, String dist, String place) {
    return Column(
      children: [
        Icon(icon, color: LuxuryTheme.primaryGold, size: 16),
        const SizedBox(height: 4),
        Text(dist, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
        Text(place, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 9)),
      ],
    );
  }

  // --- 11. FAQ SECTION ---
  Widget _buildFaqSection() {
    final faqs = [
      {
        "q": "Is breakfast included with this room?",
        "a": "Gourmet buffet breakfast is included when selecting the Gourmet Breakfast Package rate option. For standard rates, breakfast can be added upon arrival."
      },
      {
        "q": "Can I request early check-in or late check-out?",
        "a": "Yes! Early check-in and late check-out can be requested free of charge in the special requests section during checkout, subject to room availability."
      },
      {
        "q": "Is airport transfer service available?",
        "a": "Chauffeur driven airport pick-up and drop-off is available 24/7 through our concierge team."
      },
      {
        "q": "What is the cancellation policy?",
        "a": "Free cancellation is granted up to 24 hours prior to check-in. If cancelled within 24 hours, one night rate will apply."
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Frequently Asked Questions", style: LuxuryTheme.titleMedium),
        const SizedBox(height: 12),
        ...faqs.asMap().entries.map((entry) {
          final idx = entry.key;
          final item = entry.value;

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: ExpansionTile(
              key: Key("faq_$idx"),
              iconColor: LuxuryTheme.primaryGold,
              collapsedIconColor: LuxuryTheme.textMuted,
              title: Text(item['q']!, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Text(item['a']!, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11, height: 1.35)),
                ),
              ],
            ),
          );
        }).toList(),
      ],
    );
  }

  // --- 12. BOTTOM BOOKING DOCK ---
  Widget _buildBottomBookingDock(AppState state, double effectivePrice) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        decoration: BoxDecoration(
          color: LuxuryTheme.background,
          border: const Border(top: BorderSide(color: LuxuryTheme.borderLight)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: 20,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.formatPrice(effectivePrice),
                      style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const Text(
                      "per night • Instant Confirmation",
                      style: TextStyle(color: LuxuryTheme.accentEmerald, fontSize: 10, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              ElevatedButton(
                onPressed: () async {
                  HapticFeedback.mediumImpact();
                  if (!widget.room.isAvailable) {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: LuxuryTheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: LuxuryTheme.borderLight),
                        ),
                        title: const Row(
                          children: [
                            Icon(Icons.event_busy_rounded, color: Colors.redAccent),
                            SizedBox(width: 8),
                            Text("Suite Fully Booked", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        content: const Text(
                          "Sorry, there are no available rooms remaining for this suite category at the moment. Please select a different suite or stay dates.",
                          style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 13, height: 1.4),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text("OK", style: TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );
                    return;
                  }
                  if (!state.isLoggedIn) {
                    final authed = await GuestAuthSheet.show(
                      context,
                      title: "Sign In to Reserve Suite",
                      message: "Please log in or create an account to reserve ${widget.room.name}.",
                    );
                    if (!authed && !state.isLoggedIn) return;
                  }
                  if (!mounted) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RoomBookingScreen(room: widget.room, customNightlyRate: effectivePrice),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.room.isAvailable ? LuxuryTheme.primaryGold : LuxuryTheme.surfaceLight,
                  foregroundColor: widget.room.isAvailable ? Colors.black : LuxuryTheme.textMuted,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.room.isAvailable ? "Reserve Suite" : "Fully Booked",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(width: 6),
                    Icon(widget.room.isAvailable ? Icons.arrow_forward_rounded : Icons.block_rounded, size: 16),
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

// ============================================================================
// 3. MODERN LUXURY ROOM BOOKING SCREEN (MULTI-STEP & ENHANCED)
// ============================================================================
class RoomBookingScreen extends StatefulWidget {
  final Room room;
  final double? customNightlyRate;
  const RoomBookingScreen({super.key, required this.room, this.customNightlyRate});

  @override
  State<RoomBookingScreen> createState() => _RoomBookingScreenState();
}

class _AdditionalGuestControllers {
  final int guestNumber;
  final bool isChild;
  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController idNumberController = TextEditingController();
  final TextEditingController nationalityController = TextEditingController(text: "Ugandan");
  bool isForeign = false;
  String? idDocumentFileName;

  _AdditionalGuestControllers({required this.guestNumber, required this.isChild});

  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    phoneController.dispose();
    idNumberController.dispose();
    nationalityController.dispose();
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
  String _selectedBedPreference = "1 King Bed";
  String _estimatedArrivalTime = "3:00 PM - 5:00 PM";

  // Identification & Residency
  bool _isForeignGuest = false;
  String? _primaryGuestIdDoc;

  // Special Request Toggles
  bool _reqHighFloor = false;
  bool _reqQuietRoom = false;
  bool _reqHoneymoon = false;
  bool _reqAirportShuttle = false;

  // Promo Code
  final TextEditingController _promoController = TextEditingController();
  bool _promoApplied = false;
  double _discountAmount = 0.0;

  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _nationalIdController;
  late TextEditingController _passportController;
  late TextEditingController _nationalityController;
  late TextEditingController _countryOfOriginController;
  late TextEditingController _purposeOfStayController;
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
    _nationalIdController = TextEditingController();
    _passportController = TextEditingController();
    _nationalityController = TextEditingController();
    _countryOfOriginController = TextEditingController();
    _purposeOfStayController = TextEditingController();
    _syncAdditionalGuestControllers();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = AppStateProvider.of(context);
      final profile = state.userProfile;
      final names = profile.name.split(" ");
      if (names.isNotEmpty) _firstNameController.text = names[0];
      if (names.length > 1) _lastNameController.text = names.sublist(1).join(" ");
      _emailController.text = profile.email;
      _phoneController.text = profile.phone;
    });
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _nationalIdController.dispose();
    _passportController.dispose();
    _nationalityController.dispose();
    _countryOfOriginController.dispose();
    _purposeOfStayController.dispose();
    _specialRequestsController.dispose();
    _promoController.dispose();
    for (final c in _additionalGuestControllers) {
      c.dispose();
    }
    super.dispose();
  }

  String _formatDateShort(DateTime date) {
    final months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    final days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    return "${days[date.weekday % 7]}, ${months[date.month - 1]} ${date.day}";
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final nightlyRate = widget.customNightlyRate ?? widget.room.pricePerNight;
    final basePrice = nightlyRate * _nightsCount * _roomsCount;
    final totalPrice = (basePrice - _discountAmount).clamp(0.0, double.infinity);

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      appBar: AppBar(
        backgroundColor: LuxuryTheme.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
          onPressed: () {
            if (_currentStep > 0) {
              setState(() => _currentStep--);
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: const Text("Complete Reservation", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18)),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 1. Room Summary Header Banner
          _buildRoomHeaderCard(state),

          // 2. Step Stepper Header
          _buildStepperHeader(),

          // 3. Step Form Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _currentStep == 0
                    ? _buildStayDetailsStep(state)
                    : _currentStep == 1
                        ? _buildGuestDetailsStep()
                        : _buildReviewStep(state, basePrice, totalPrice),
              ),
            ),
          ),

          // 4. Sticky Bottom Action Bar
          _buildStickyBottomDock(state, totalPrice),
        ],
      ),
    );
  }

  // --- ROOM HEADER SUMMARY ---
  Widget _buildRoomHeaderCard(AppState state) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxuryTheme.borderLight),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              widget.room.imageUrl.isNotEmpty
                  ? widget.room.imageUrl
                  : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=400&q=80",
              width: 72,
              height: 72,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 72,
                height: 72,
                color: LuxuryTheme.surfaceLight,
                child: const Icon(Icons.hotel_rounded, color: LuxuryTheme.textMuted),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: LuxuryTheme.primaryGold.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        widget.room.safeCategoryName.toUpperCase(),
                        style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded, color: LuxuryTheme.primaryGold, size: 14),
                        const SizedBox(width: 2),
                        Text(
                          widget.room.rating > 0 ? widget.room.rating.toStringAsFixed(1) : "4.9",
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  widget.room.name,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  "Seyeya Grand Resort & Spa • ${state.formatPrice(widget.customNightlyRate ?? widget.room.pricePerNight)}/night",
                  style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- STEPPER HEADER ---
  Widget _buildStepperHeader() {
    final steps = [
      {"num": "1", "title": "Stay Dates"},
      {"num": "2", "title": "Guest Info"},
      {"num": "3", "title": "Review & Pay"},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: const BoxDecoration(
        color: LuxuryTheme.surface,
        border: Border(
          bottom: BorderSide(color: LuxuryTheme.borderLight),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(steps.length, (idx) {
          final active = _currentStep == idx;
          final completed = _currentStep > idx;

          return Expanded(
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    if (completed) setState(() => _currentStep = idx);
                  },
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: active
                              ? LuxuryTheme.primaryGold
                              : completed
                                  ? LuxuryTheme.accentEmerald
                                  : LuxuryTheme.surfaceLight,
                          border: Border.all(
                            color: active ? LuxuryTheme.primaryGold : Colors.transparent,
                          ),
                        ),
                        child: Center(
                          child: completed
                              ? const Icon(Icons.check_rounded, color: Colors.black, size: 16)
                              : Text(
                                  steps[idx]["num"]!,
                                  style: TextStyle(
                                    color: active ? Colors.black : Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        steps[idx]["title"]!,
                        style: TextStyle(
                          color: active ? LuxuryTheme.primaryGold : completed ? Colors.white : LuxuryTheme.textMuted,
                          fontWeight: active ? FontWeight.bold : FontWeight.w500,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (idx < steps.length - 1)
                  Expanded(
                    child: Container(
                      height: 2,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: completed ? LuxuryTheme.accentEmerald : Colors.white10,
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // --- STEP 1: STAY DATES & OCCUPANCY ---
  Widget _buildStayDetailsStep(AppState state) {
    return Column(
      key: const ValueKey("step_0"),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("1. Select Stay Dates & Rooms", style: LuxuryTheme.titleMedium),
        const SizedBox(height: 4),
        const Text("Choose your check-in & check-out schedule for this suite", style: LuxuryTheme.bodySmall),
        const SizedBox(height: 14),

        // Check-in / Check-out Interactive Card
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
                children: [
                  Expanded(
                    child: _buildDateSelectorTile("CHECK-IN DATE", _checkInDate, () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _checkInDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() {
                          _checkInDate = picked;
                          if (_checkOutDate.isBefore(_checkInDate.add(const Duration(days: 1)))) {
                            _checkOutDate = _checkInDate.add(const Duration(days: 1));
                          }
                        });
                      }
                    }),
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: LuxuryTheme.primaryGold.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.3)),
                    ),
                    child: Text(
                      "$_nightsCount ${_nightsCount == 1 ? 'Night' : 'Nights'}",
                      style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(
                    child: _buildDateSelectorTile("CHECK-OUT DATE", _checkOutDate, () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _checkOutDate,
                        firstDate: _checkInDate.add(const Duration(days: 1)),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() => _checkOutDate = picked);
                      }
                    }),
                  ),
                ],
              ),
              const Divider(color: Colors.white10, height: 28),
              
              // Rooms Counter
              _buildCounterRow("Rooms Reserved", "$_roomsCount Room", _roomsCount > 1, true, () {
                setState(() => _roomsCount--);
              }, () {
                setState(() => _roomsCount++);
              }),
              const SizedBox(height: 12),

              // Adults Counter
              _buildCounterRow("Adults (Age 13+)", "$_adults Adults", _adults > 1, true, () {
                setState(() {
                  _adults--;
                  _syncAdditionalGuestControllers();
                });
              }, () {
                setState(() {
                  _adults++;
                  _syncAdditionalGuestControllers();
                });
              }),
              const SizedBox(height: 12),

              // Children Counter
              _buildCounterRow("Child (Age 0-12)", "$_children Children", _children > 0, true, () {
                setState(() {
                  _children--;
                  _syncAdditionalGuestControllers();
                });
              }, () {
                setState(() {
                  _children++;
                  _syncAdditionalGuestControllers();
                });
              }),
            ],
          ),
        ),
        if (_adults > widget.room.capacity) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.redAccent.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Room maximum capacity is ${widget.room.capacity} guests. You cannot add $_adults adults.",
                    style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (!state.isRoomCategoryAvailableForDates(widget.room, _checkInDate, _checkOutDate)) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.redAccent.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "No available rooms remaining for ${widget.room.name} on your chosen check-in & check-out dates (${_formatDateShort(_checkInDate)} to ${_formatDateShort(_checkOutDate)}). Please select another stay date or suite category.",
                    style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),

        // Bed & Check-in Preferences Card
        const Text("Preferences & Arrival", style: LuxuryTheme.titleMedium),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxuryTheme.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Bed Configuration", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  _buildChipOption("1 King Bed", _selectedBedPreference == "1 King Bed", () {
                    setState(() => _selectedBedPreference = "1 King Bed");
                  }),
                  const SizedBox(width: 8),
                  _buildChipOption("2 Twin Beds", _selectedBedPreference == "2 Twin Beds", () {
                    setState(() => _selectedBedPreference = "2 Twin Beds");
                  }),
                ],
              ),
              const Divider(color: Colors.white10, height: 24),
              const Text("Estimated Arrival Time", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  "3:00 PM - 5:00 PM",
                  "5:00 PM - 8:00 PM",
                  "Late Check-in (After 8 PM)",
                ].map((time) {
                  return _buildChipOption(time, _estimatedArrivalTime == time, () {
                    setState(() => _estimatedArrivalTime = time);
                  });
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDateSelectorTile(String label, DateTime date, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: LuxuryTheme.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: LuxuryTheme.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
              _formatDateShort(date),
              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCounterRow(String title, String valStr, bool canDecrement, bool canIncrement, VoidCallback onDec, VoidCallback onInc) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
        Row(
          children: [
            IconButton(
              icon: Icon(Icons.remove_circle_outline, color: canDecrement ? Colors.white70 : Colors.white24, size: 20),
              onPressed: canDecrement ? onDec : null,
              constraints: const BoxConstraints(),
              padding: EdgeInsets.zero,
            ),
            const SizedBox(width: 10),
            Text(valStr, style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(width: 10),
            IconButton(
              icon: const Icon(Icons.add_circle_outline, color: LuxuryTheme.primaryGold, size: 20),
              onPressed: canIncrement ? onInc : null,
              constraints: const BoxConstraints(),
              padding: EdgeInsets.zero,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildChipOption(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.18) : LuxuryTheme.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? LuxuryTheme.primaryGold : Colors.white70,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 11,
          ),
        ),
      ),
    );
  }

  // --- STEP 2: GUEST DETAILS & MULTI-GUEST ---
  Widget _buildGuestDetailsStep() {
    return Column(
      key: const ValueKey("step_1"),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("2. Primary Guest Information", style: LuxuryTheme.titleMedium),
        const SizedBox(height: 4),
        const Text("Please fill in official identification & contact details for check-in verification", style: LuxuryTheme.bodySmall),
        const SizedBox(height: 14),

        // Primary Guest Form Card
        Container(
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
                children: [
                  Expanded(child: _buildLuxuryInput("First Name *", _firstNameController, Icons.person_outline_rounded)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildLuxuryInput("Last Name *", _lastNameController, Icons.person_outline_rounded)),
                ],
              ),
              const SizedBox(height: 12),
              _buildLuxuryInput("Email Address *", _emailController, Icons.email_outlined, keyboard: TextInputType.emailAddress),
              const SizedBox(height: 12),
              _buildLuxuryInput("Phone Number *", _phoneController, Icons.phone_outlined, keyboard: TextInputType.phone),
              const SizedBox(height: 16),

              const Text("Residency & Identification Status", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),

              // Residency Checkbox Selector Tiles
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _isForeignGuest = false),
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: !_isForeignGuest ? LuxuryTheme.primaryGold.withOpacity(0.18) : LuxuryTheme.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: !_isForeignGuest ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
                            width: !_isForeignGuest ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              height: 24,
                              width: 24,
                              child: Checkbox(
                                value: !_isForeignGuest,
                                activeColor: LuxuryTheme.primaryGold,
                                checkColor: Colors.black,
                                onChanged: (val) {
                                  if (val == true) setState(() => _isForeignGuest = false);
                                },
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                "National Resident",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _isForeignGuest = true),
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: _isForeignGuest ? LuxuryTheme.primaryGold.withOpacity(0.18) : LuxuryTheme.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _isForeignGuest ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
                            width: _isForeignGuest ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              height: 24,
                              width: 24,
                              child: Checkbox(
                                value: _isForeignGuest,
                                activeColor: LuxuryTheme.primaryGold,
                                checkColor: Colors.black,
                                onChanged: (val) {
                                  if (val == true) setState(() => _isForeignGuest = true);
                                },
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                "Foreign Guest",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Dynamic Identification Fields (Activated / Enabled based on Checkbox)
              if (!_isForeignGuest) ...[
                _buildLuxuryInput("National ID Number (NIN) *", _nationalIdController, Icons.credit_card_outlined, enabled: true),
                const SizedBox(height: 12),
                _buildLuxuryInput("Nationality / Country of Citizenship", _nationalityController, Icons.flag_outlined, enabled: true),
              ] else ...[
                _buildLuxuryInput("Passport Number *", _passportController, Icons.card_travel_outlined, enabled: true),
                const SizedBox(height: 12),
                _buildLuxuryInput("Country of Origin / Travelled From *", _countryOfOriginController, Icons.public_outlined, enabled: true),
                const SizedBox(height: 12),
                _buildLuxuryInput("Nationality / Citizenship *", _nationalityController, Icons.flag_outlined, enabled: true),
              ],
              const SizedBox(height: 14),

              // Primary Guest Document Upload Tile
              _buildDocumentUploadTile(
                label: !_isForeignGuest ? "Upload National ID Photo / Scan" : "Upload Passport Photo / Scan",
                subtitle: !_isForeignGuest
                    ? "Attach front side of National ID card (JPG, PNG, PDF)"
                    : "Attach main bio-data page of Passport",
                uploadedFileName: _primaryGuestIdDoc,
                onUploadTap: () => _showDocumentSourceSheet(
                  isForeign: _isForeignGuest,
                  onSelected: (filename) {
                    setState(() => _primaryGuestIdDoc = filename);
                  },
                ),
                onRemoveTap: () => setState(() => _primaryGuestIdDoc = null),
              ),
              const SizedBox(height: 16),

              _buildLuxuryInput("Purpose of Stay (e.g. Vacation, Business, Holiday, Conference)", _purposeOfStayController, Icons.work_outline_rounded),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Additional Guests Cards
        if (_additionalGuestControllers.isNotEmpty) ...[
          Text("Additional Guests (${_additionalGuestControllers.length})", style: LuxuryTheme.titleMedium),
          const SizedBox(height: 10),
          ..._additionalGuestControllers.map((gController) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: LuxuryTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: LuxuryTheme.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Guest #${gController.guestNumber} (${gController.isChild ? 'Child' : 'Adult'})",
                        style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      Row(
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                height: 24,
                                width: 24,
                                child: Checkbox(
                                  value: !gController.isForeign,
                                  activeColor: LuxuryTheme.primaryGold,
                                  checkColor: Colors.black,
                                  onChanged: (v) {
                                    if (v == true) setState(() => gController.isForeign = false);
                                  },
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Text("National", style: TextStyle(color: Colors.white70, fontSize: 11)),
                            ],
                          ),
                          const SizedBox(width: 10),
                          Row(
                            children: [
                              SizedBox(
                                height: 24,
                                width: 24,
                                child: Checkbox(
                                  value: gController.isForeign,
                                  activeColor: LuxuryTheme.primaryGold,
                                  checkColor: Colors.black,
                                  onChanged: (v) {
                                    if (v == true) setState(() => gController.isForeign = true);
                                  },
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Text("Foreign", style: TextStyle(color: Colors.white70, fontSize: 11)),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _buildLuxuryInput("First Name", gController.firstNameController, Icons.person_outline)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildLuxuryInput("Last Name", gController.lastNameController, Icons.person_outline)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildLuxuryInput(
                          gController.isForeign ? "Passport Number" : "National ID (NIN)",
                          gController.idNumberController,
                          gController.isForeign ? Icons.card_travel_outlined : Icons.credit_card_outlined,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildLuxuryInput("Nationality", gController.nationalityController, Icons.flag_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Additional Guest Document Upload Tile
                  _buildDocumentUploadTile(
                    label: gController.isForeign ? "Guest Passport Scan" : "Guest National ID Scan",
                    subtitle: "Attach ID or Passport document for Guest #${gController.guestNumber}",
                    uploadedFileName: gController.idDocumentFileName,
                    onUploadTap: () => _showDocumentSourceSheet(
                      isForeign: gController.isForeign,
                      onSelected: (filename) {
                        setState(() => gController.idDocumentFileName = filename);
                      },
                    ),
                    onRemoveTap: () => setState(() => gController.idDocumentFileName = null),
                  ),
                ],
              ),
            );
          }).toList(),
          const SizedBox(height: 14),
        ],

        // Special Requests & Add-ons
        const Text("Special Requests", style: LuxuryTheme.titleMedium),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxuryTheme.borderLight),
          ),
          child: Column(
            children: [
              // _buildRequestCheckbox("High Floor Suite", _reqHighFloor, (v) => setState(() => _reqHighFloor = v ?? false)),
              // _buildRequestCheckbox("Quiet Room Away from Elevator", _reqQuietRoom, (v) => setState(() => _reqQuietRoom = v ?? false)),
              // _buildRequestCheckbox("Honeymoon / Anniversary Setup", _reqHoneymoon, (v) => setState(() => _reqHoneymoon = v ?? false)),
              // _buildRequestCheckbox("Airport Chauffeur Pick-up", _reqAirportShuttle, (v) => setState(() => _reqAirportShuttle = v ?? false)),
              // const Divider(color: Colors.white10, height: 16),
              _buildLuxuryInput("Additional Requests / Notes to Front Desk", _specialRequestsController, Icons.note_alt_outlined, maxLines: 2),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLuxuryInput(
    String label,
    TextEditingController controller,
    IconData icon, {
    TextInputType keyboard = TextInputType.text,
    int maxLines = 1,
    bool enabled = true,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: enabled ? LuxuryTheme.background : LuxuryTheme.background.withOpacity(0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: enabled ? LuxuryTheme.borderLight : LuxuryTheme.borderLight.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: enabled ? LuxuryTheme.textMuted : Colors.white24, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              keyboardType: keyboard,
              maxLines: maxLines,
              style: TextStyle(color: enabled ? Colors.white : Colors.white38, fontSize: 13),
              decoration: InputDecoration(
                labelText: label,
                labelStyle: TextStyle(
                  color: enabled ? LuxuryTheme.textMuted : Colors.white24,
                  fontSize: 11,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentUploadTile({
    required String label,
    required String subtitle,
    required String? uploadedFileName,
    required VoidCallback onUploadTap,
    required VoidCallback onRemoveTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.file_present_rounded, color: LuxuryTheme.primaryGold, size: 15),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 2),
        Text(subtitle, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 10)),
        const SizedBox(height: 8),
        if (uploadedFileName == null)
          InkWell(
            onTap: onUploadTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              decoration: BoxDecoration(
                color: LuxuryTheme.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.5), width: 1.2),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: LuxuryTheme.primaryGold.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.add_a_photo_outlined, color: LuxuryTheme.primaryGold, size: 16),
                  ),
                  const SizedBox(width: 10),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Upload Photo or PDF Document", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      Text("Tap to capture camera photo or select file", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10)),
                    ],
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: LuxuryTheme.accentEmerald.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LuxuryTheme.accentEmerald.withOpacity(0.5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: LuxuryTheme.accentEmerald, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        uploadedFileName,
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Text("Attached & verified for check-in", style: TextStyle(color: LuxuryTheme.accentEmerald, fontSize: 10)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white60, size: 18),
                  onPressed: onRemoveTap,
                  constraints: const BoxConstraints(),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _showDocumentSourceSheet({required bool isForeign, required Function(String) onSelected}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isForeign ? "Upload Passport Document" : "Upload National ID Document",
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text("Select upload source for identification document", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12)),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(color: LuxuryTheme.background, shape: BoxShape.circle),
                  child: const Icon(Icons.camera_alt_outlined, color: LuxuryTheme.primaryGold, size: 20),
                ),
                title: const Text("Take Photo with Camera", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text("Use phone camera to capture document", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11)),
                onTap: () {
                  Navigator.pop(ctx);
                  onSelected(isForeign ? "Passport_Camera_Capture.jpg" : "National_ID_Camera_Capture.jpg");
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(isForeign ? 'Passport photo captured & attached!' : 'National ID photo captured & attached!'),
                      backgroundColor: LuxuryTheme.accentEmerald,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(color: LuxuryTheme.background, shape: BoxShape.circle),
                  child: const Icon(Icons.photo_library_outlined, color: LuxuryTheme.primaryGold, size: 20),
                ),
                title: const Text("Choose from Photo Gallery", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text("Select image file from device storage", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11)),
                onTap: () {
                  Navigator.pop(ctx);
                  onSelected(isForeign ? "Passport_Scan_BioData.jpg" : "National_ID_Front_Scan.png");
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(isForeign ? 'Passport scan selected from gallery!' : 'National ID scan selected from gallery!'),
                      backgroundColor: LuxuryTheme.accentEmerald,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(color: LuxuryTheme.background, shape: BoxShape.circle),
                  child: const Icon(Icons.picture_as_pdf_outlined, color: LuxuryTheme.primaryGold, size: 20),
                ),
                title: const Text("Upload PDF File", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text("Select PDF document from file manager", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11)),
                onTap: () {
                  Navigator.pop(ctx);
                  onSelected(isForeign ? "Passport_Document.pdf" : "National_ID_Copy.pdf");
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(isForeign ? 'Passport PDF attached!' : 'National ID PDF attached!'),
                      backgroundColor: LuxuryTheme.accentEmerald,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRequestCheckbox(String label, bool value, ValueChanged<bool?> onChanged) {
    return Row(
      children: [
        SizedBox(
          height: 32,
          width: 32,
          child: Checkbox(
            value: value,
            activeColor: LuxuryTheme.primaryGold,
            checkColor: Colors.black,
            onChanged: onChanged,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      ],
    );
  }

  // --- STEP 3: REVIEW & PAYMENT PREPARATION ---
  Widget _buildReviewStep(AppState state, double base, double total) {
    return Column(
      key: const ValueKey("step_2"),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("3. Review Reservation & Fare Summary", style: LuxuryTheme.titleMedium),
        const SizedBox(height: 4),
        const Text("Verify your reservation dates, guest names, and rate summary before payment", style: LuxuryTheme.bodySmall),
        const SizedBox(height: 14),

        // Detailed Stay Summary Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxuryTheme.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("RESERVATION DETAILS", style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 11, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              _buildReviewRow("Suite", widget.room.name),
              const SizedBox(height: 6),
              _buildReviewRow("Check-In", _formatDateShort(_checkInDate)),
              const SizedBox(height: 6),
              _buildReviewRow("Check-Out", _formatDateShort(_checkOutDate)),
              const SizedBox(height: 6),
              _buildReviewRow("Duration", "$_nightsCount ${_nightsCount == 1 ? 'Night' : 'Nights'} (${_roomsCount} Suite)"),
              const SizedBox(height: 6),
              _buildReviewRow("Primary Guest", "${_firstNameController.text} ${_lastNameController.text}"),
              const SizedBox(height: 6),
              _buildReviewRow(
                !_isForeignGuest ? "National ID (NIN)" : "Passport No.",
                !_isForeignGuest
                    ? (_nationalIdController.text.trim().isNotEmpty ? _nationalIdController.text.trim() : "Not provided")
                    : (_passportController.text.trim().isNotEmpty ? _passportController.text.trim() : "Not provided"),
              ),
              if (_primaryGuestIdDoc != null) ...[
                const SizedBox(height: 6),
                _buildReviewRow("ID/Passport Document", _primaryGuestIdDoc!),
              ],
              const SizedBox(height: 6),
              _buildReviewRow("Bed Setup", _selectedBedPreference),
              const SizedBox(height: 6),
              _buildReviewRow("Arrival Window", _estimatedArrivalTime),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Voucher Promo Code Box
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: LuxuryTheme.borderLight),
          ),
          child: Row(
            children: [
              const Icon(Icons.confirmation_number_outlined, color: LuxuryTheme.primaryGold, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _promoController,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                    hintText: "Enter promo code (e.g. LUXURY10)",
                    hintStyle: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  final code = _promoController.text.trim().toUpperCase();
                  if (code == "LUXURY10" || code == "SEYEYA") {
                    setState(() {
                      _promoApplied = true;
                      _discountAmount = base * 0.10;
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Promo applied! 10% discount subtracted."), backgroundColor: LuxuryTheme.accentEmerald),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Invalid promo code."), backgroundColor: Colors.redAccent),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: LuxuryTheme.primaryGold,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(_promoApplied ? "APPLIED" : "APPLY", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Price Calculation Breakdown
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxuryTheme.borderLight),
          ),
          child: Column(
            children: [
              _buildPriceLine("Room Rate ($_nightsCount Nights × $_roomsCount Rooms)", state.formatPrice(base)),
              if (_promoApplied) ...[
                const SizedBox(height: 8),
                _buildPriceLine("Promo Voucher Discount (10%)", "-${state.formatPrice(_discountAmount)}", isDiscount: true),
              ],
              const Divider(color: Colors.white10, height: 24),
              _buildPriceLine("Total Amount Payable", state.formatPrice(total), isTotal: true),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Terms & Free Cancellation Box
        // Container(
        //   padding: const EdgeInsets.all(12),
        //   decoration: BoxDecoration(
        //     color: LuxuryTheme.accentEmerald.withOpacity(0.12),
        //     borderRadius: BorderRadius.circular(14),
        //     border: Border.all(color: LuxuryTheme.accentEmerald.withOpacity(0.3)),
        //   ),
        //   child: Row(
        //     children: const [
        //       Icon(Icons.verified_user_outlined, color: LuxuryTheme.accentEmerald, size: 20),
        //       SizedBox(width: 10),
        //       Expanded(
        //         child: Text(
        //           "Free cancellation up to 24h prior to check-in. Instant confirmation voucher issued.",
        //           style: TextStyle(color: Colors.white, fontSize: 11, height: 1.3),
        //         ),
        //       ),
        //     ],
        //   ),
        // ),
        // const SizedBox(height: 14),

        // Terms Checkbox
        Row(
          children: [
            Checkbox(
              value: _agreeTerms,
              activeColor: LuxuryTheme.primaryGold,
              checkColor: Colors.black,
              onChanged: (v) => setState(() => _agreeTerms = v ?? false),
            ),
            const Expanded(
              child: Text(
                "I confirm that I have reviewed the stay details and agree to the resort booking terms.",
                style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReviewRow(String label, String val) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 12)),
        Text(val, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
      ],
    );
  }

  Widget _buildPriceLine(String title, String amount, {bool isTotal = false, bool isDiscount = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            color: isTotal ? Colors.white : (isDiscount ? LuxuryTheme.accentEmerald : LuxuryTheme.textMuted),
            fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
            fontSize: isTotal ? 14 : 12,
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            color: isTotal ? LuxuryTheme.primaryGold : (isDiscount ? LuxuryTheme.accentEmerald : Colors.white),
            fontWeight: FontWeight.bold,
            fontSize: isTotal ? 18 : 13,
          ),
        ),
      ],
    );
  }

  // --- STICKY BOTTOM ACTION BAR ---
  Widget _buildStickyBottomDock(AppState state, double totalPrice) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        border: const Border(top: BorderSide(color: LuxuryTheme.borderLight)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Total Payable", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10)),
                Text(
                  state.formatPrice(totalPrice),
                  style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _currentStep == 2 && !_agreeTerms
                      ? null
                      : () => _handleStepProgression(state, totalPrice),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LuxuryTheme.primaryGold,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: LuxuryTheme.surfaceLight,
                    disabledForegroundColor: LuxuryTheme.textMuted,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 2,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _currentStep == 0 ? "CONTINUE" : _currentStep == 1 ? "CONTINUE" : "PROCEED TO PAY",
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 0.5),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_rounded, size: 16),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleStepProgression(AppState state, double totalPrice) {
    HapticFeedback.mediumImpact();
    if (_currentStep == 0) {
      if (_adults > widget.room.capacity) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Room maximum capacity is ${widget.room.capacity} guests. You cannot add $_adults adults."),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      final bool isAvailable = state.isRoomCategoryAvailableForDates(widget.room, _checkInDate, _checkOutDate);
      if (!isAvailable) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("No available rooms remaining for ${widget.room.name} on your chosen check-in & check-out dates (${_formatDateShort(_checkInDate)} to ${_formatDateShort(_checkOutDate)}). Please select another stay date or suite category."),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
    }

    if (_currentStep < 2) {
      setState(() => _currentStep++);
    } else {
      final List<String> notesParts = [];
      if (_purposeOfStayController.text.trim().isNotEmpty) {
        notesParts.add("Purpose of Stay: ${_purposeOfStayController.text.trim()}");
      }
      if (_isForeignGuest && _countryOfOriginController.text.trim().isNotEmpty) {
        notesParts.add("Travelled From: ${_countryOfOriginController.text.trim()}");
      }
      if (_specialRequestsController.text.trim().isNotEmpty) {
        notesParts.add(_specialRequestsController.text.trim());
      }
      final compiledSpecialRequests = notesParts.join(" • ");

      final primaryNationality = _nationalityController.text.trim().isNotEmpty
          ? _nationalityController.text.trim()
          : (_isForeignGuest ? _countryOfOriginController.text.trim() : "");

      final primaryFullName = "${_firstNameController.text.trim()} ${_lastNameController.text.trim()}".trim();
      final primaryGuestName = primaryFullName.isNotEmpty ? primaryFullName : (state.userProfile.name.isNotEmpty ? state.userProfile.name : "Primary Guest");

      final compiledGuests = [
        <String, dynamic>{
          'guest_name': primaryGuestName,
          'phone_number': _phoneController.text.trim(),
          'nationality': primaryNationality,
          if (!_isForeignGuest && _nationalIdController.text.trim().isNotEmpty)
            'nin': _nationalIdController.text.trim(),
          if (_isForeignGuest && _passportController.text.trim().isNotEmpty)
            'passport_number': _passportController.text.trim(),
          'is_primary': true,
          'is_child': false,
        },
        for (int idx = 0; idx < _additionalGuestControllers.length; idx++) ...[
          () {
            final g = _additionalGuestControllers[idx];
            final fname = g.firstNameController.text.trim();
            final lname = g.lastNameController.text.trim();
            final fullName = "$fname $lname".trim();
            final guestName = fullName.isNotEmpty ? fullName : "Guest #${idx + 2} (${g.isChild ? 'Child' : 'Adult'})";
            return <String, dynamic>{
              'guest_name': guestName,
              'phone_number': g.phoneController.text.trim(),
              'nationality': g.nationalityController.text.trim().isNotEmpty ? g.nationalityController.text.trim() : "",
              if (!g.isForeign && g.idNumberController.text.trim().isNotEmpty)
                'nin': g.idNumberController.text.trim(),
              if (g.isForeign && g.idNumberController.text.trim().isNotEmpty)
                'passport_number': g.idNumberController.text.trim(),
              'is_primary': false,
              'is_child': g.isChild,
            };
          }()
        ]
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
            specialRequests: compiledSpecialRequests,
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
  int _selectedMethodIndex = 0; // 0: Gateway Mobile Money, 1: Gateway Card Collections, 2: Pay at Hotel
  bool _isProcessing = false;
  bool _hasRequestedGatewayMethods = false;
  String _selectedMobileCode = 'mtn_ug';

  late final TextEditingController _phoneController;
  late final TextEditingController _billingCityController;
  late final TextEditingController _billingStateController;
  late final TextEditingController _billingCountryController;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(text: widget.phone);
    _billingCityController = TextEditingController(text: 'Kampala');
    _billingStateController = TextEditingController(text: 'Central');
    _billingCountryController = TextEditingController(text: 'UG');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    if (!_hasRequestedGatewayMethods) {
      _hasRequestedGatewayMethods = true;
      if (state.gatewayPaymentMethods.isEmpty && !state.isLoadingGatewayMethods) {
        state.fetchGatewayPaymentMethods(showLoadingSpinner: true);
      }
    }
    final mobileMethods = state.gatewayMobileMoneyMethods;
    if (mobileMethods.isNotEmpty &&
        !mobileMethods.any((m) => m.code == _selectedMobileCode)) {
      _selectedMobileCode = mobileMethods.first.code;
    }
    if (state.userProfile.nationality != null &&
        state.userProfile.nationality!.trim().isNotEmpty &&
        _billingCountryController.text == 'UG') {
      _billingCountryController.text = state.userProfile.nationality!.trim();
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _billingCityController.dispose();
    _billingStateController.dispose();
    _billingCountryController.dispose();
    super.dispose();
  }

  String get _selectedMethodName {
    switch (_selectedMethodIndex) {
      case 0:
        final meta = PaymentGatewayMethod.fromProviderCode(_selectedMobileCode);
        return "${meta.displayName} (${normalizeUgandaPhone(_phoneController.text.trim())})";
      case 1:
        return "Credit / Debit Card";
      case 2:
        return "Pay at Hotel Front Desk";
      default:
        return "";
    }
  }

  void _handlePaymentSubmission(AppState state) async {
    if (widget.adults > widget.room.capacity) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Room maximum capacity is ${widget.room.capacity} guests. You cannot add ${widget.adults} adults."), backgroundColor: Colors.redAccent),
      );
      return;
    }

    if (!widget.room.isAvailable || !state.isRoomCategoryAvailableForDates(widget.room, widget.checkInDate, widget.checkOutDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No available rooms remaining for this category on your chosen check-in & check-out dates. Please select another stay date or suite category."), backgroundColor: Colors.redAccent),
      );
      return;
    }

    if (_selectedMethodIndex == 0) {
      if (state.gatewayMobileMoneyMethods.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Mobile Money gateway methods are currently unavailable. Please refresh or choose another method."), backgroundColor: Colors.redAccent),
        );
        return;
      }
      if (!isValidUgandaMobileMoneyPhone(_phoneController.text.trim())) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please enter a valid Ugandan Mobile Money number (e.g. 0771234567 or 256771234567)."), backgroundColor: Colors.redAccent),
        );
        return;
      }
    } else if (_selectedMethodIndex == 1) {
      if (state.gatewayCardMethod == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Card gateway method is currently unavailable. Please refresh or choose another method."), backgroundColor: Colors.redAccent),
        );
        return;
      }
      final billingError = validateHostedCardBillingInputs(
        billingCity: _billingCityController.text,
        billingState: _billingStateController.text,
        billingCountry: _billingCountryController.text,
      );
      if (billingError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(billingError), backgroundColor: Colors.redAccent),
        );
        return;
      }
    }

    if (!state.isLoggedIn) {
      final authed = await GuestAuthSheet.show(
        context,
        title: "Sign In to Confirm Reservation",
        message: "Please log in or create an account to finalize your booking.",
      );
      if (!authed && !state.isLoggedIn) return;
    }

    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    try {
      GatewayCollectResult? gatewayResult;
      if (_selectedMethodIndex == 0 || _selectedMethodIndex == 1) {
        final String providerCode = _selectedMethodIndex == 1
            ? 'card_collections'
            : _selectedMobileCode;
        final int amountUgx = widget.totalPrice.round() > 0 ? widget.totalPrice.round() : 1;
        final String fallbackFullName = "${widget.firstName.trim()} ${widget.lastName.trim()}".trim();
        final String holderSource =
            fallbackFullName.isNotEmpty ? fallbackFullName : state.userProfile.name;
        final (firstName, secondName) = splitCustomerFullName(holderSource);

        final initialGatewayResult = await state.collectPaymentWithGateway(
          providerCode: providerCode,
          amount: amountUgx,
          externalId: generateGatewayExternalId(
            _selectedMethodIndex == 1 ? 'ROOM-CARD' : 'ROOM',
          ),
          customerPhone: _selectedMethodIndex == 0
              ? _phoneController.text.trim()
              : (widget.phone.trim().isNotEmpty ? widget.phone.trim() : _phoneController.text.trim()),
          customerEmail: widget.email.trim().isNotEmpty ? widget.email.trim() : state.userProfile.email,
          customerFirstName: firstName,
          customerSecondName: secondName,
          customerCity: _billingCityController.text.trim(),
          customerState: _billingStateController.text.trim(),
          customerCountry: _billingCountryController.text.trim(),
          currency: 'UGX',
          description: 'Suite reservation for ${widget.room.name}',
        );

        gatewayResult = initialGatewayResult;
        if (mounted &&
            (initialGatewayResult.hasActionUrl ||
                (initialGatewayResult.isPending && initialGatewayResult.paymentId != null))) {
          final checked = await GatewayPaymentStatusDialog.show(
            context,
            initialResult: initialGatewayResult,
          );
          if (!mounted) return;
          if (checked == null) {
            setState(() => _isProcessing = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Payment was not confirmed. Your reservation was not submitted."),
                backgroundColor: Colors.redAccent,
              ),
            );
            return;
          }
          gatewayResult = checked;
        }

        if (!gatewayResult.isSuccess) {
          throw Exception(
            gatewayResult.isFailed
                ? (gatewayResult.message ?? "Payment transaction failed. Your reservation was not submitted.")
                : "Payment has not been completed yet. Your reservation was not submitted.",
          );
        }
      }

      final bool paidOnline =
          (_selectedMethodIndex == 0 || _selectedMethodIndex == 1) &&
          gatewayResult?.isSuccess == true;

      final reservation = await state.bookRoom(
        widget.room,
        widget.checkInDate,
        widget.checkOutDate,
        widget.adults,
        numChildren: widget.children,
        specialRequests: widget.specialRequests,
        guestDetails: widget.guestDetails,
        totalPrice: widget.totalPrice,
        paidOnline: paidOnline,
        amountPaid: paidOnline ? widget.totalPrice : 0.0,
        paymentMethod: _selectedMethodName,
        gatewayPaymentId: gatewayResult?.paymentId,
      );

      if (!mounted) return;
      setState(() => _isProcessing = false);

      if (gatewayResult != null && gatewayResult.hasActionUrl && !gatewayResult.isSuccess) {
        await GatewayActionUrlDialog.show(context, gatewayResult);
        if (!mounted) return;
      }

      final String guestFullName = "${widget.firstName.trim()} ${widget.lastName.trim()}".trim();
      final double resolvedTotal =
          reservation.totalPrice > 0 ? reservation.totalPrice : widget.totalPrice;
      final double resolvedPaid = paidOnline
          ? (reservation.amountPaid > 0 ? reservation.amountPaid : resolvedTotal)
          : 0.0;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => RoomBookingConfirmationScreen(
            room: widget.room,
            checkInDate: reservation.checkIn,
            checkOutDate: reservation.checkOut,
            adults: widget.adults,
            children: widget.children,
            totalPrice: resolvedTotal,
            amountPaid: resolvedPaid,
            paymentStatus: paidOnline ? reservation.paymentStatus : 'Pending (Pay at Front Desk)',
            guestName: guestFullName.isNotEmpty ? guestFullName : "Guest User",
            paymentMethod: _selectedMethodName,
            phoneNumber: _selectedMethodIndex == 0 ? normalizeUgandaPhone(_phoneController.text) : null,
            bookingReference: reservation.bookingReference,
            gatewayPaymentId: gatewayResult?.paymentId,
            gatewayStatus: gatewayResult?.status,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      final String rawMsg = e.toString().replaceAll("Exception: ", "").trim();
      final String msg = rawMsg.isNotEmpty ? rawMsg : "Failed to complete payment or reservation. Please try again.";
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final mobileMethods = state.gatewayMobileMoneyMethods;
    final hasMobileMoney = mobileMethods.isNotEmpty;
    final hasCardGateway = state.gatewayCardMethod != null;

    if (hasMobileMoney && !mobileMethods.any((m) => m.code == _selectedMobileCode)) {
      _selectedMobileCode = mobileMethods.first.code;
    }
    if (_selectedMethodIndex == 0 && !hasMobileMoney && !state.isLoadingGatewayMethods) {
      _selectedMethodIndex = hasCardGateway ? 1 : 2;
    } else if (_selectedMethodIndex == 1 && !hasCardGateway && !state.isLoadingGatewayMethods) {
      _selectedMethodIndex = hasMobileMoney ? 0 : 2;
    }

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      appBar: AppBar(
        backgroundColor: LuxuryTheme.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text("Payment Settlement", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Total Payable Banner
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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Total Payable Amount", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12)),
                      const SizedBox(height: 2),
                      Text("${widget.roomsCount} Suite • ${_nightsCount} Nights", style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ),
                  Text(state.formatPrice(widget.totalPrice), style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 22, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Select Payment Method", style: LuxuryTheme.titleMedium),
                if (state.isLoadingGatewayMethods)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: LuxuryTheme.primaryGold),
                  )
                else
                  TextButton.icon(
                    onPressed: () => state.fetchGatewayPaymentMethods(showLoadingSpinner: true),
                    icon: const Icon(Icons.refresh_rounded, size: 14, color: LuxuryTheme.primaryGold),
                    label: Text(
                      state.gatewayPaymentMethods.isEmpty ? "Retry" : "Refresh",
                      style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 11),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
            if (state.gatewayMethodsError != null && state.gatewayPaymentMethods.isEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.withOpacity(0.35)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.amber, size: 16),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "Gateway payment methods could not be loaded. Tap Retry or choose Pay at Hotel Front Desk.",
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (hasMobileMoney) ...[
              _buildMethodOption(
                0,
                "Mobile Money (${mobileMethods.map((m) => m.code == 'mtn_ug' ? 'MTN' : (m.code == 'airtel_ug' ? 'Airtel' : m.displayName)).join(' / ')})",
                Icons.phone_android_rounded,
              ),
              const SizedBox(height: 8),
            ],
            if (hasCardGateway) ...[
              _buildMethodOption(1, state.gatewayCardMethod!.displayName, Icons.credit_card_rounded),
              const SizedBox(height: 8),
            ],
            _buildMethodOption(2, "Pay at Hotel Front Desk", Icons.hotel_rounded),
            
            // Dynamic Payment Inputs
            _buildPaymentDetailsForm(state),

            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isProcessing ? null : () => _handlePaymentSubmission(state),
                style: ElevatedButton.styleFrom(
                  backgroundColor: LuxuryTheme.primaryGold,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
                child: _isProcessing
                    ? const CircularProgressIndicator(color: Colors.black)
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.lock_outline_rounded, size: 18),
                          SizedBox(width: 8),
                          Text("CONFIRM & BOOK RESERVATION", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.5)),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  int get _nightsCount {
    final diff = widget.checkOutDate.difference(widget.checkInDate).inDays;
    return diff > 0 ? diff : 1;
  }

  Widget _buildMethodOption(int idx, String title, IconData icon) {
    final isSelected = _selectedMethodIndex == idx;
    return GestureDetector(
      onTap: () => setState(() => _selectedMethodIndex = idx),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.15) : LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.textMuted,
              size: 20,
            ),
            const SizedBox(width: 12),
            Icon(icon, color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.textMuted, size: 20),
            const SizedBox(width: 10),
            Text(title, style: TextStyle(color: isSelected ? LuxuryTheme.primaryGold : Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentDetailsForm(AppState state) {
    switch (_selectedMethodIndex) {
      case 0:
        return state.gatewayMobileMoneyMethods.isNotEmpty
            ? _buildMobileMoneyDetails(state)
            : const SizedBox.shrink();
      case 1:
        return state.gatewayCardMethod != null
            ? _buildCardDetails(state)
            : const SizedBox.shrink();
      case 2:
        return _buildPayAtHotelDetails();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildMobileMoneyDetails(AppState state) {
    final mobileMethods = state.gatewayMobileMoneyMethods;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Mobile Money Payment Details", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          const Text("Select Operator Network", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11)),
          const SizedBox(height: 8),
          Row(
            children: [
              for (int i = 0; i < mobileMethods.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _buildOperatorChip(
                    mobileMethods[i].displayName,
                    _selectedMobileCode == mobileMethods[i].code,
                    () => setState(() => _selectedMobileCode = mobileMethods[i].code),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          _buildPaymentInputField(
            label: "Mobile Money Phone Number",
            hint: "e.g. 0771234567 or 256771234567",
            controller: _phoneController,
            icon: Icons.phone_android_rounded,
            keyboard: TextInputType.phone,
          ),
          const SizedBox(height: 10),
          Row(
            children: const [
              Icon(Icons.info_outline_rounded, color: LuxuryTheme.primaryGold, size: 14),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  "A USSD push notification will be sent to your phone to authorize the transaction via PIN.",
                  style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11, height: 1.3),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCardDetails(AppState state) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text("Hosted Card Checkout", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              Icon(Icons.lock_rounded, color: LuxuryTheme.accentEmerald, size: 16),
            ],
          ),
          const SizedBox(height: 12),
          HostedCardCheckoutSection(
            billingCityController: _billingCityController,
            billingStateController: _billingStateController,
            billingCountryController: _billingCountryController,
            enableFormValidation: false,
          ),
        ],
      ),
    );
  }

  Widget _buildPayAtHotelDetails() {
    return Container(
      margin: const EdgeInsets.only(top: 16),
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
            children: const [
              Icon(Icons.hotel_rounded, color: LuxuryTheme.primaryGold, size: 18),
              SizedBox(width: 8),
              Text("Pay at Front Desk", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            "You may settle your total bill during check-in using Cash, Credit Card, or Mobile Money at the resort reception.",
            style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: LuxuryTheme.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Row(
              children: const [
                Icon(Icons.badge_outlined, color: LuxuryTheme.primaryGold, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "Valid national photo ID or Passport required at check-in.",
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentInputField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    TextInputType keyboard = TextInputType.text,
    bool obscure = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: LuxuryTheme.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LuxuryTheme.borderLight),
      ),
      child: Row(
        children: [
          Icon(icon, color: LuxuryTheme.textMuted, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: keyboard,
              obscureText: obscure,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: label,
                labelStyle: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                hintText: hint,
                hintStyle: const TextStyle(color: Colors.white24, fontSize: 11),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOperatorChip(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.18) : LuxuryTheme.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? LuxuryTheme.primaryGold : Colors.white70,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              fontSize: 11,
            ),
          ),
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
  final double amountPaid;
  final String paymentStatus;
  final String guestName;
  final String? paymentMethod;
  final String? phoneNumber;
  final String? bookingReference;
  final String? gatewayPaymentId;
  final String? gatewayStatus;

  const RoomBookingConfirmationScreen({
    super.key,
    required this.room,
    required this.checkInDate,
    required this.checkOutDate,
    required this.adults,
    required this.children,
    required this.totalPrice,
    this.amountPaid = 0.0,
    this.paymentStatus = 'Pending',
    required this.guestName,
    this.paymentMethod,
    this.phoneNumber,
    this.bookingReference,
    this.gatewayPaymentId,
    this.gatewayStatus,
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
                    if (paymentMethod != null && paymentMethod!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _buildRow("Payment Method", paymentMethod!),
                    ],
                    if (gatewayPaymentId != null && gatewayPaymentId!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _buildRow("Gateway Ref", gatewayPaymentId!),
                    ],
                    if (gatewayStatus != null && gatewayStatus!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _buildRow("Gateway Status", gatewayStatus!.toUpperCase()),
                    ],
                    const SizedBox(height: 8),
                    _buildRow("Payment Status", paymentStatus),
                    const SizedBox(height: 8),
                    _buildRow("Total Amount", state.formatPrice(totalPrice), highlight: amountPaid <= 0),
                    const SizedBox(height: 8),
                    _buildRow("Amount Paid", state.formatPrice(amountPaid), highlight: amountPaid > 0),
                    if ((totalPrice - amountPaid) > 0.01) ...[
                      const SizedBox(height: 8),
                      _buildRow("Balance Due", state.formatPrice((totalPrice - amountPaid).clamp(0.0, double.infinity))),
                    ],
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