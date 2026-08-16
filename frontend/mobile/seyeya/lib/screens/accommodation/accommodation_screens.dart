import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/booking_success_dialog.dart';
import '../../widgets/checkout_payment_sheet.dart';
import '../../state/app_state.dart';
import '../../models/room.dart';
import '../main_navigation.dart';
import '../profile/profile_screen.dart';
import '../bookings/bookings_history_screen.dart';

// ==========================================
// 1. MODERN ROOMS LIST SCREEN
// ==========================================
class RoomsListScreen extends StatefulWidget {
  const RoomsListScreen({super.key});

  @override
  State<RoomsListScreen> createState() => _RoomsListScreenState();
}

class _RoomsListScreenState extends State<RoomsListScreen> with SingleTickerProviderStateMixin {
  // ===== ORIGINAL STATE VARIABLES (PRESERVED) =====
  double _maxPrice = 1300.0;
  String _searchQuery = "";
  bool _showFilters = false;
  String? _selectedCategory;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  double _scrollOffset = 0.0;

  // ===== NEW MODERN STATE VARIABLES =====
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  bool _isGridView = true;
  int _selectedSortIndex = 0;
  RangeValues _priceRange = const RangeValues(200, 1300);
  final List<String> _sortOptions = ['Popular', 'Price: Low to High', 'Price: High to Low', 'Rating'];

  // ===== ORIGINAL INITSTATE (PRESERVED) =====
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

    // New animation
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  // ===== ORIGINAL BUILD METHOD (PRESERVED AND ENHANCED) =====
  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    // ===== ORIGINAL DATA FETCHING LOGIC (PRESERVED) =====
    // Build unique accommodation categories list for guest booking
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
      // Group backend rooms by categoryName so guests see accommodation types
      final Map<String, Room> uniqueCategories = {};
      for (var r in state.rooms) {
        final cName = r.safeCategoryName;
        if (!uniqueCategories.containsKey(cName)) {
          uniqueCategories[cName] = r;
        }
      }
      categoryRooms.addAll(uniqueCategories.values);
    }

    // ===== ORIGINAL FILTERING LOGIC (PRESERVED AND ENHANCED) =====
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

    // ===== ORIGINAL RECOMMENDATION LOGIC (PRESERVED) =====
    final recommendedCategory = filteredCategories.isNotEmpty
        ? filteredCategories.first
        : (categoryRooms.isNotEmpty ? categoryRooms.first : null);

    // Sort rooms
    final sortedRooms = _sortRooms(filteredCategories);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: RefreshIndicator(
        color: const Color(0xFF10B981),
        backgroundColor: Colors.white,
        onRefresh: () async {
          await state.fetchRooms(); // ORIGINAL BACKEND CALL
        },
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            // ===== MODERN HEADER =====
            SliverToBoxAdapter(
              child: _buildModernHeader(),
            ),

            // ===== 1. SEARCH BAR =====
            SliverToBoxAdapter(
              child: _buildModernSearchBar(),
            ),

            // ===== 2. RECOMMENDED FOR YOU SECTION (RIGHT AFTER SEARCH) =====
            if (recommendedCategory != null && !state.isLoadingRooms && _searchQuery.isEmpty)
              SliverToBoxAdapter(
                child: _buildModernRecommendedSection(recommendedCategory, state),
              ),

            // ===== 3. FILTERS & CONTROLS (FOLLOWED AFTER RECOMMENDED) =====
            SliverToBoxAdapter(
              child: _buildModernFiltersAndControls(),
            ),

            // ===== ORIGINAL LOADING STATE =====
            if (state.isLoadingRooms)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF10B981),
                    ),
                  ),
                ),
              ),


            

            // ===== ORIGINAL AVAILABLE SECTION HEADER =====
            if (!state.isLoadingRooms)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
                  child: Row(
                    children: const [
                      Icon(Icons.hotel_rounded, size: 22, color: Color(0xFF10B981)),
                      SizedBox(width: 8),
                      Text(
                        "Available for you",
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

            // ===== ORIGINAL EMPTY STATE =====
            if (sortedRooms.isEmpty && !state.isLoadingRooms)
              const SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(40.0),
                    child: Text(
                      "No residences match your criteria.",
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                ),
              )
            else
              // ===== MODERN GRID/LIST VIEW =====
              _isGridView
                  ? _buildModernGridView(sortedRooms, state)
                  : _buildModernListView(sortedRooms, state),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // MODERN UI COMPONENTS (BACKEND-INTEGRATED)
  // ==========================================

  Widget _buildModernHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              
              Text(
                'Discover luxury accommodations',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFF64748B),
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
          // Container(
          //   decoration: BoxDecoration(
          //     color: Colors.white,
          //     shape: BoxShape.circle,
          //     boxShadow: [
          //       BoxShadow(
          //         color: Colors.black.withOpacity(0.04),
          //         blurRadius: 12,
          //         offset: const Offset(0, 4),
          //       ),
          //     ],
          //   ),
          //   child: IconButton(
          //     onPressed: () {
          //       // Navigate to profile
          //       Navigator.push(
          //         context,
          //         MaterialPageRoute(builder: (context) => const ProfileScreen()),
          //       );
          //     },
          //     icon: const Icon(
          //       Icons.person_outline_rounded,
          //       color: Color(0xFF0F172A),
          //       size: 24,
          //     ),
          //   ),
          // ),
        ],
      ),
    );
  }

  Widget _buildModernSearchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(
                  color: Colors.grey.shade200,
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  const Icon(
                    Icons.search_rounded,
                    color: Color(0xFF94A3B8),
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) {
                        setState(() {
                          _searchQuery = val;
                        });
                      },
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFF0F172A),
                      ),
                      decoration: InputDecoration(
                        hintText: "Search rooms, suites, villas...",
                        hintStyle: GoogleFonts.inter(
                          color: const Color(0xFF94A3B8),
                          fontSize: 14,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _searchController.clear();
                          _searchQuery = "";
                        });
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() {
                _showFilters = !_showFilters;
              });
            },
            child: Container(
              height: 52,
              width: 52,
              decoration: BoxDecoration(
                color: _showFilters 
                    ? const Color(0xFF0F172A) 
                    : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(
                  color: _showFilters 
                      ? const Color(0xFF0F172A)
                      : Colors.grey.shade200,
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.tune_rounded,
                color: _showFilters ? Colors.white : const Color(0xFF0F172A),
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernFiltersAndControls() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Column(
        children: [
          // Filter Drawer (Expandable Slider)
          AnimatedCrossFade(
            firstChild: Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Max Price: ${AppStateProvider.of(context).formatPrice(_maxPrice)}",
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF374151)),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderThemeData(
                          trackHeight: 3,
                          activeTrackColor: const Color(0xFF10B981),
                          inactiveTrackColor: const Color(0xFFE5E5EB),
                          thumbColor: const Color(0xFF10B981),
                          overlayColor: const Color(0xFF10B981).withOpacity(0.12),
                        ),
                        child: Slider(
                          value: _maxPrice,
                          min: 200,
                          max: 1300,
                          onChanged: (val) {
                            setState(() {
                              _maxPrice = val;
                              _priceRange = RangeValues(200, val);
                            });
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            secondChild: const SizedBox.shrink(),
            crossFadeState: _showFilters ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            duration: const Duration(milliseconds: 250),
          ),

          // Sort Dropdown & View Mode Controls
          Row(
            children: [
              // Sort Dropdown
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
                ),
                child: DropdownButton<int>(
                  value: _selectedSortIndex,
                  onChanged: (value) => setState(() => _selectedSortIndex = value!),
                  items: _sortOptions.map((option) {
                    return DropdownMenuItem(
                      value: _sortOptions.indexOf(option),
                      child: Text(
                        option,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFF0F172A),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }).toList(),
                  underline: const SizedBox(),
                  icon: const Icon(
                    Icons.sort_rounded,
                    size: 18,
                    color: Color(0xFF64748B),
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFF0F172A),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Spacer(),
              // View Toggle
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
                ),
                child: Row(
                  children: [
                    _buildViewToggleButton(Icons.grid_view_rounded, true),
                    _buildViewToggleButton(Icons.view_list_rounded, false),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }


  Widget _buildViewToggleButton(IconData icon, bool isGrid) {
    return GestureDetector(
      onTap: () => setState(() => _isGridView = isGrid),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: _isGridView == isGrid 
              ? const Color(0xFF0F172A) 
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: _isGridView == isGrid 
              ? Colors.white 
              : const Color(0xFF94A3B8),
          size: 20,
        ),
      ),
    );
  }

  // ==========================================
  // MODERN RECOMMENDED SECTION
  // ==========================================

  Widget _buildModernRecommendedSection(Room room, AppState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.thumb_up_alt_rounded, size: 18, color: Color(0xFF10B981)),
              SizedBox(width: 6),
              Text(
                "Recommended for You",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F2937),
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildModernFeaturedCard(room, state),
        ],
      ),
    );
  }

  // ==========================================
  // MODERN FEATURED CARD (BACKEND-INTEGRATED)
  // ==========================================

  Widget _buildModernFeaturedCard(Room room, AppState state) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => RoomDetailScreen(room: room),
          ),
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
                    room.imageUrl.isNotEmpty
                        ? room.imageUrl
                        : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=800&q=80",
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 200,
                        color: const Color(0xFFE5E7EB),
                        child: const Icon(Icons.meeting_room, color: Colors.grey, size: 40),
                      );
                    },
                  ),
                ),
                // Top Recommended Badge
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
                          "Top Recommended",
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
                // Rating Badge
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
                          room.rating.toStringAsFixed(1),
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
                // Favorite Heart
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.favorite_outline_rounded,
                      color: Color(0xFFEF4444),
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
            // Content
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
                          room.name,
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
                        state.formatPrice(room.pricePerNight),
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
                    room.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13, height: 1.3),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(Icons.people_outline, size: 14, color: Color(0xFF6B7280)),
                            const SizedBox(width: 4),
                            Text(
                              "${room.capacity} Guests",
                              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                            ),
                            const SizedBox(width: 10),
                            const Icon(Icons.square_foot, size: 14, color: Color(0xFF6B7280)),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                room.size,
                                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Text(
                            "View Details",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF10B981),
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF10B981)),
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
    );
  }

  // ==========================================
  // MODERN GRID VIEW (BACKEND-INTEGRATED)
  // ==========================================

  Widget _buildModernGridView(List<Room> rooms, AppState state) {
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
            final room = rooms[index];
            return AnimationConfiguration.staggeredGrid(
              position: index,
              duration: const Duration(milliseconds: 500),
              columnCount: 2,
              child: SlideAnimation(
                verticalOffset: 50.0,
                child: FadeInAnimation(
                  child: _buildModernGridCard(room, state),
                ),
              ),
            );
          },
          childCount: rooms.length,
        ),
      ),
    );
  }

  // ==========================================
  // MODERN GRID CARD (BACKEND-INTEGRATED)
  // ==========================================

  Widget _buildModernGridCard(Room room, AppState state) {
  return GestureDetector(
    onTap: () {
      HapticFeedback.lightImpact();
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => RoomDetailScreen(room: room),
        ),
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
        mainAxisSize: MainAxisSize.min, // This prevents the column from expanding
        children: [
          // Image Section - Fixed height
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: Stack(
              children: [
                Image.network(
                  room.imageUrl.isNotEmpty
                      ? room.imageUrl
                      : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=600&q=80",
                  height: 115,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      height: 115,
                      color: const Color(0xFFE5E7EB),
                      child: const Icon(Icons.meeting_room, color: Colors.grey, size: 32),
                    );
                  },
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.people_alt_rounded, size: 10, color: Colors.white),
                        const SizedBox(width: 3),
                        Text(
                          "${room.capacity} Guests",
                          style: const TextStyle(
                            color: Colors.white, 
                            fontSize: 10, 
                            fontWeight: FontWeight.w600
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Content Section
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min, // This prevents the inner column from expanding
              children: [
                // Room Name
                Text(
                  room.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F2937),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                
                // Description
                Text(
                  room.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF6B7280), 
                    fontSize: 10, 
                    height: 1.2
                  ),
                ),
                
                // Amenities
                if (room.amenities.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: room.amenities.take(2).map((amenity) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          amenity,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF4B5563),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                
                // Price and Book Button
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Price
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          state.formatPrice(room.pricePerNight),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF10B981),
                          ),
                        ),
                        const Text(
                          "/ night",
                          style: TextStyle(
                            fontSize: 9, 
                            color: Color(0xFF9CA3AF)
                          ),
                        ),
                      ],
                    ),
                    // Book Button
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        "Book",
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

  // ==========================================
  // MODERN LIST VIEW (BACKEND-INTEGRATED)
  // ==========================================

  Widget _buildModernListView(List<Room> rooms, AppState state) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 140),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final room = rooms[index];
            return AnimationConfiguration.staggeredList(
              position: index,
              duration: const Duration(milliseconds: 500),
              child: SlideAnimation(
                verticalOffset: 50.0,
                child: FadeInAnimation(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                    child: _buildModernListCard(room, state),
                  ),
                ),
              ),
            );
          },
          childCount: rooms.length,
        ),
      ),
    );
  }


  // ==========================================
  // MODERN LIST CARD (BACKEND-INTEGRATED)
  // ==========================================

  Widget _buildModernListCard(Room room, AppState state) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => RoomDetailScreen(room: room),
          ),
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
            // Image
            ClipRRect(
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
              child: Image.network(
                room.imageUrl.isNotEmpty
                    ? room.imageUrl
                    : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=600&q=80",
                height: 120,
                width: 120,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    height: 120,
                    width: 120,
                    color: const Color(0xFFE5E7EB),
                    child: const Icon(Icons.meeting_room, color: Colors.grey, size: 32),
                  );
                },
              ),
            ),
            // Content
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
                            room.name,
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
                          state.formatPrice(room.pricePerNight),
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
                      room.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12, height: 1.2),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.people_outline, size: 12, color: Color(0xFF6B7280)),
                        const SizedBox(width: 4),
                        Text(
                          "${room.capacity} Guests",
                          style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.square_foot, size: 12, color: Color(0xFF6B7280)),
                        const SizedBox(width: 4),
                        Text(
                          room.size,
                          style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (room.amenities.isNotEmpty) ...[
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: room.amenities.take(2).map((amenity) {
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF3F4F6),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  amenity,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF4B5563),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            "Book",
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
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // ORIGINAL HELPER METHODS (PRESERVED)
  // ==========================================

  IconData _getAmenityIcon(String amenity) {
    final lower = amenity.toLowerCase();
    if (lower.contains("wifi") || lower.contains("wi-fi")) return Icons.wifi_rounded;
    if (lower.contains("ac") || lower.contains("air")) return Icons.ac_unit_rounded;
    if (lower.contains("view") || lower.contains("ocean")) return Icons.landscape_rounded;
    if (lower.contains("tv") || lower.contains("smart")) return Icons.tv_rounded;
    if (lower.contains("bath") || lower.contains("jacuzzi")) return Icons.bathtub_outlined;
    if (lower.contains("bed") || lower.contains("king")) return Icons.king_bed_outlined;
    if (lower.contains("bar") || lower.contains("coffee")) return Icons.local_bar_rounded;
    return Icons.check_circle_outline_rounded;
  }

  // ==========================================
  // NEW SORTING METHOD
  // ==========================================

  List<Room> _sortRooms(List<Room> rooms) {
    final sorted = List<Room>.from(rooms);
    switch (_selectedSortIndex) {
      case 0: // Popular
        return sorted..sort((a, b) => b.reviewsCount.compareTo(a.reviewsCount));
      case 1: // Price Low to High
        return sorted..sort((a, b) => a.pricePerNight.compareTo(b.pricePerNight));
      case 2: // Price High to Low
        return sorted..sort((a, b) => b.pricePerNight.compareTo(a.pricePerNight));
      case 3: // Rating
        return sorted..sort((a, b) => b.rating.compareTo(a.rating));
      default:
        return sorted;
    }
  }

  // ==========================================
  // ORIGINAL CATEGORY CARD (PRESERVED)
  // ==========================================

  Widget _buildCategoryCard(BuildContext context, Room room) {
    final state = AppStateProvider.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => RoomDetailScreen(room: room),
            ),
          );
        },
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Category Photo Header with status badges
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  child: Image.network(
                    room.imageUrl.isNotEmpty
                        ? room.imageUrl
                        : "https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=800&q=80",
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 180,
                        color: const Color(0xFFE5E7EB),
                        child: const Icon(Icons.meeting_room, color: Colors.grey, size: 40),
                      );
                    },
                  ),
                ),

                // Available Status Badge
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.92),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.circle, color: Color(0xFF10B981), size: 8),
                        SizedBox(width: 5),
                        Text(
                          "Available",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1F2937),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Rating Badge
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
                          room.rating.toStringAsFixed(1),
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

                // Favorite Heart
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.favorite_outline_rounded,
                      color: Color(0xFFEF4444),
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),

            // 2. Category Details Content
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category Name
                  Text(
                    room.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1F2937),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Small Description
                  Text(
                    room.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Main Amenities of that Room Category
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: room.amenities.take(5).map((amenity) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _getAmenityIcon(amenity),
                              size: 12,
                              color: const Color(0xFF10B981),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              amenity,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF4B5563),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 16),
                  const Divider(height: 1, color: Color(0xFFF3F4F6)),
                  const SizedBox(height: 14),

                  // Pricing & Book Button Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.formatPrice(room.pricePerNight),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF10B981),
                            ),
                          ),
                          const Text(
                            "/ night",
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                        ],
                      ),
                      ElevatedButton(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => RoomDetailScreen(room: room),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Row(
                          children: const [
                            Text(
                              "Book Now",
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(width: 6),
                            Icon(Icons.arrow_forward_rounded, size: 14),
                          ],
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

  Widget _buildGridRoomCard(Room room) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RoomDetailScreen(room: room),
          ),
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
              offset: const Offset(0, 3),
            ),
          ],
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
                        : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=800&q=80",
                    height: 115,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 115,
                        color: const Color(0xFFE5E7EB),
                        child: const Icon(Icons.meeting_room, color: Colors.grey),
                      );
                    },
                  ),
                ),

                // Available Status Badge Top-Left
                Positioned(
                  top: 7,
                  left: 7,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.circle, color: Color(0xFF10B981), size: 5),
                        SizedBox(width: 3),
                        Text(
                          "Available",
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1F2937),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Rating Badge Bottom-Left
                Positioned(
                  bottom: 7,
                  left: 7,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFF59E0B),
                          size: 11,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          room.rating.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Favorite Heart Top-Right
                Positioned(
                  top: 7,
                  right: 7,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.favorite_outline_rounded,
                      color: Color(0xFFEF4444),
                      size: 15,
                    ),
                  ),
                ),
              ],
            ),

            // Card Content Body
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    room.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1F2937),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),

                  Row(
                    children: [
                      const Icon(Icons.people_outline, size: 11, color: Color(0xFF6B7280)),
                      const SizedBox(width: 2),
                      Text(
                        "${room.capacity} Guests",
                        style: const TextStyle(fontSize: 9, color: Color(0xFF6B7280)),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.wifi, size: 11, color: Color(0xFF6B7280)),
                      const SizedBox(width: 2),
                      const Text(
                        "Free Wi-Fi",
                        style: TextStyle(fontSize: 9, color: Color(0xFF6B7280)),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          AppStateProvider.of(context).formatPrice(room.pricePerNight),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF10B981),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          "Book Now",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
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

  Widget _buildMetaChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: HotelTheme.primaryGold),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 2. MODERN ROOM DETAIL SCREEN (BACKEND-INTEGRATED)
// ==========================================

class RoomDetailScreen extends StatefulWidget {
  final Room room;
  const RoomDetailScreen({super.key, required this.room});

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  int _currentImageIndex = 0;
  bool _isFavorite = false;
  int _selectedRateIndex = 0;
  final PageController _pageController = PageController();

  List<String> get _galleryImages {
    if (widget.room.galleryImages.isNotEmpty) {
      return widget.room.galleryImages;
    }
    if (widget.room.imageUrl.isNotEmpty) {
      return [
        widget.room.imageUrl,
        "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=800&q=80",
        "https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?auto=format&fit=crop&w=800&q=80",
        "https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=800&q=80",
      ];
    }
    return [
      "https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=800&q=80",
      "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=800&q=80",
      "https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?auto=format&fit=crop&w=800&q=80",
    ];
  }

  IconData _getAmenityIcon(String amenity) {
    final lower = amenity.toLowerCase();
    if (lower.contains("wifi") || lower.contains("wi-fi")) return Icons.wifi_rounded;
    if (lower.contains("ac") || lower.contains("air")) return Icons.ac_unit_rounded;
    if (lower.contains("view") || lower.contains("ocean")) return Icons.landscape_rounded;
    if (lower.contains("tv") || lower.contains("smart")) return Icons.tv_rounded;
    if (lower.contains("bath") || lower.contains("jacuzzi")) return Icons.bathtub_outlined;
    if (lower.contains("bed") || lower.contains("king")) return Icons.king_bed_outlined;
    if (lower.contains("bar") || lower.contains("coffee")) return Icons.local_bar_rounded;
    return Icons.check_circle_outline_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final images = _galleryImages;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          // Scrollable Content
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 120), // Increased for bottom bar
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. PHOTOS
                _buildPhotoGallery(images),

                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 2. ROOM IDENTITY
                      _buildRoomIdentity(state),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      const SizedBox(height: 20),

                      // 3. KEY FACTS
                      _buildKeyFacts(),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      const SizedBox(height: 20),

                      // 4. PRICE
                      _buildPriceSection(state),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      const SizedBox(height: 20),

                      // 5. AMENITIES
                      _buildAmenitiesSection(),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      const SizedBox(height: 20),

                      // 6. WHAT'S INCLUDED
                      _buildWhatsIncludedSection(),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      const SizedBox(height: 20),

                      // 7. RATE OPTIONS
                      _buildRateOptionsSection(state),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      const SizedBox(height: 20),

                      // 8. POLICIES
                      _buildPoliciesSection(),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      const SizedBox(height: 20),

                      // 9. REVIEWS
                      _buildReviewsSection(),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      const SizedBox(height: 20),

                      // 10. HOTEL
                      // _buildHotelSection(),
                      // const SizedBox(height: 20),
                      // const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      // const SizedBox(height: 20),

                      // 11. LOCATION
                      // _buildLocationSection(),
                      // const SizedBox(height: 20),
                      // const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      // const SizedBox(height: 20),

                      // 12. SIMILAR ROOMS
                      _buildSimilarRoomsSection(state),
                      const SizedBox(height: 20), // Added extra bottom padding
                    ],
                  ),
                ),
              ],
            ),
          ),

          // STICKY BOTTOM BOOKING BAR
          _buildBottomBookingBar(state),
        ],
      ),
    );
  }

  // 1. PHOTOS
  Widget _buildPhotoGallery(List<String> images) {
    return Stack(
      children: [
        SizedBox(
          height: 320,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (index) => setState(() => _currentImageIndex = index),
            itemCount: images.length,
            itemBuilder: (context, index) {
              return Image.network(
                images[index],
                fit: BoxFit.cover,
                width: double.infinity,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: const Color(0xFFF1F5F9),
                    child: const Icon(Icons.meeting_room, color: Colors.grey, size: 50),
                  );
                },
              );
            },
          ),
        ),
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.4),
                  Colors.transparent,
                  Colors.black.withOpacity(0.5),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
        ),
        Positioned(
          top: 48,
          left: 16,
          right: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
                ),
              ),
              Row(
                children: [
                  Container(
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: IconButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Room link copied to clipboard'),
                            behavior: SnackBarBehavior.floating,
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      icon: const Icon(Icons.share_outlined, color: Color(0xFF0F172A)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: IconButton(
                      onPressed: () {
                        setState(() => _isFavorite = !_isFavorite);
                        HapticFeedback.mediumImpact();
                      },
                      icon: Icon(
                        _isFavorite ? Icons.favorite : Icons.favorite_outline,
                        color: _isFavorite ? const Color(0xFFEF4444) : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          bottom: 16,
          left: 20,
          right: 20,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: List.generate(images.length, (index) {
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.only(right: 6),
                    width: _currentImageIndex == index ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _currentImageIndex == index 
                          ? const Color(0xFF10B981) 
                          : Colors.white.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.65),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  "${_currentImageIndex + 1} / ${images.length} Photos",
                  style: const TextStyle(
                    color: Colors.white, 
                    fontSize: 11, 
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 2. ROOM IDENTITY
  Widget _buildRoomIdentity(AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withOpacity(0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                widget.room.categoryName.isNotEmpty ? widget.room.categoryName : "Luxury Category",
                style: const TextStyle(
                  color: Color(0xFF10B981),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF3B82F6).withOpacity(0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.bolt_rounded, size: 12, color: Color(0xFF3B82F6)),
                  SizedBox(width: 3),
                  Text(
                    "Instant Confirmation",
                    style: TextStyle(
                      color: Color(0xFF3B82F6),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          widget.room.name,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0F172A),
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          "Seyeya Luxury Resort & Spa • Beachfront Sonadia",
          style: const TextStyle(
            fontSize: 13, 
            color: Color(0xFF64748B), 
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.star_rounded, color: Color(0xFFD97706), size: 16),
                  const SizedBox(width: 4),
                  Text(
                    widget.room.rating.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 13, 
                      fontWeight: FontWeight.bold, 
                      color: Color(0xFF92400E),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              "Exceptional (5 reviews)",
              style: const TextStyle(
                fontSize: 13, 
                fontWeight: FontWeight.w600, 
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 3. KEY FACTS
  Widget _buildKeyFacts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Key Room Facts",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _buildKeyFactItem(
                Icons.people_alt_outlined, 
                "Max Guests", 
                "${widget.room.capacity} Persons",
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildKeyFactItem(
                Icons.square_foot_rounded, 
                "Room Size", 
                widget.room.size.isNotEmpty ? widget.room.size : "45 sq.m",
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildKeyFactItem(
                Icons.king_bed_outlined, 
                "Bed Type", 
                widget.room.bedType.isNotEmpty ? widget.room.bedType : "1 King Bed",
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildKeyFactItem(
                Icons.landscape_rounded, 
                "View", 
                "Panoramic Ocean",
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildKeyFactItem(
                Icons.balcony_rounded, 
                "Outdoor Space", 
                "Private Balcony",
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildKeyFactItem(
                Icons.smoke_free_rounded, 
                "Smoking", 
                "Non-Smoking",
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKeyFactItem(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF10B981)),
          const SizedBox(height: 6),
          Text(
            label, 
            style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11, 
              fontWeight: FontWeight.bold, 
              color: Color(0xFF0F172A),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // 4. PRICE
  Widget _buildPriceSection(AppState state) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Nightly Rate",
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        state.formatPrice(widget.room.pricePerNight),
                        style: const TextStyle(
                          fontSize: 24, 
                          fontWeight: FontWeight.bold, 
                          color: Color(0xFF10B981),
                        ),
                      ),
                      const Text(
                        " / night",
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ],
              ),
              // Container(
              //   padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              //   decoration: BoxDecoration(
              //     color: const Color(0xFFDCFCE7),
              //     borderRadius: BorderRadius.circular(12),
              //   ),
              //   child: Row(
              //     children: const [
              //       Icon(Icons.verified_outlined, size: 14, color: Color(0xFF166534)),
              //       SizedBox(width: 4),
              //       Text(
              //         "Best Rate Guarantee",
              //         style: TextStyle(
              //           fontSize: 11, 
              //           fontWeight: FontWeight.bold, 
              //           color: Color(0xFF166534),
              //         ),
              //       ),
              //     ],
              //   ),
              // ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            "Taxes & service fees (10%) included at checkout. Free cancellation up to 24h prior to stay.",
            style: TextStyle(fontSize: 11, color: Color(0xFF64748B), height: 1.3),
          ),
        ],
      ),
    );
  }

  // 5. AMENITIES
  Widget _buildAmenitiesSection() {
    final amenityList = widget.room.amenities.isNotEmpty
        ? widget.room.amenities
        : [
            "Free High-Speed Wi-Fi",
            "Air Conditioning",
            "Ocean View Balcony",
            "Smart TV",
            "Jacuzzi Bathtub",
            "24/7 Room Service",
            "Mini Bar & Coffee",
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Amenities & Facilities",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: amenityList.map((item) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_getAmenityIcon(item), size: 15, color: const Color(0xFF10B981)),
                  const SizedBox(width: 6),
                  Text(
                    item,
                    style: const TextStyle(
                      fontSize: 12, 
                      fontWeight: FontWeight.w600, 
                      color: Color(0xFF334155),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // 6. WHAT'S INCLUDED
  Widget _buildWhatsIncludedSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "What's Included in Your Stay",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 12),
        _buildIncludedTile(
          Icons.free_breakfast_rounded,
          "Complimentary Gourmet Breakfast",
          "Daily breakfast buffet at the Oceanfront Terrace",
        ),
        const SizedBox(height: 8),
        _buildIncludedTile(
          Icons.airport_shuttle_rounded,
          "Free Airport Transfer",
          "Roundtrip luxury shuttle to and from international airport",
        ),
        const SizedBox(height: 8),
        _buildIncludedTile(
          Icons.pool_rounded,
          "Infinity Pool & Private Beach Access",
          "Unlimited access to heated pool, sun loungers & beach cabanas",
        ),
        const SizedBox(height: 8),
        _buildIncludedTile(
          Icons.wifi_rounded,
          "Ultra Fast Wi-Fi",
          "High-speed optical fiber connectivity throughout the resort",
        ),
      ],
    );
  }

  Widget _buildIncludedTile(IconData icon, String title, String desc) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: const Color(0xFF10B981)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13, 
                    fontWeight: FontWeight.bold, 
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 7. RATE OPTIONS
  Widget _buildRateOptionsSection(AppState state) {
    final basePrice = widget.room.pricePerNight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Select Rate Option",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 12),
        _buildRateOptionTile(
          0,
          "Standard Flex Rate",
          state.formatPrice(basePrice),
          "Free cancellation up to 24 hours prior to check-in. No prepayment required.",
          _selectedRateIndex == 0,
        ),
        const SizedBox(height: 10),
        _buildRateOptionTile(
          1,
          "Breakfast Included Package",
          state.formatPrice(basePrice + 25),
          "Includes gourmet breakfast buffet for all guests & late check-out privileges.",
          _selectedRateIndex == 1,
        ),
        const SizedBox(height: 10),
        _buildRateOptionTile(
          2,
          "Non-Refundable Saver (15% Off)",
          state.formatPrice(basePrice * 0.85),
          "Pay now and save 15%. Non-refundable upon confirmation.",
          _selectedRateIndex == 2,
        ),
      ],
    );
  }

  Widget _buildRateOptionTile(
    int index,
    String title,
    String priceText,
    String desc,
    bool isSelected,
  ) {
    return GestureDetector(
      onTap: () {
        setState(() => _selectedRateIndex = index);
        HapticFeedback.lightImpact();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF10B981).withOpacity(0.04) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Radio<int>(
              value: index,
              groupValue: _selectedRateIndex,
              onChanged: (val) {
                if (val != null) setState(() => _selectedRateIndex = val);
              },
              activeColor: const Color(0xFF10B981),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13, 
                          fontWeight: FontWeight.bold, 
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        priceText,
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
                    desc,
                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), height: 1.3),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 8. POLICIES
  Widget _buildPoliciesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "House Policies & Terms",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              _buildPolicyRow(
                Icons.login_rounded,
                "Check-In Time",
                "From 3:00 PM (Early check-in upon request)",
              ),
              const Divider(height: 20),
              _buildPolicyRow(
                Icons.logout_rounded,
                "Check-Out Time",
                "By 11:00 AM (Late check-out available)",
              ),
              const Divider(height: 20),
              _buildPolicyRow(
                Icons.event_available_rounded,
                "Cancellation",
                "Free cancellation up to 24h before check-in",
              ),
              const Divider(height: 20),
              _buildPolicyRow(
                Icons.child_care_rounded,
                "Children Policy",
                "Children under 6 stay free using existing beds",
              ),
              const Divider(height: 20),
              _buildPolicyRow(
                Icons.smoke_free_rounded,
                "Smoking Policy",
                "100% Smoke-Free Property",
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPolicyRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF10B981)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12, 
                  fontWeight: FontWeight.bold, 
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 9. REVIEWS
  Widget _buildReviewsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              "Guest Reviews & Ratings",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
            TextButton(
              onPressed: () {
                // Navigate to all reviews
              },
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 0),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                "View All (5)",
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF10B981)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Column(
                children: [
                  Text(
                    widget.room.rating.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 32, 
                      fontWeight: FontWeight.bold, 
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Row(
                    children: List.generate(
                      5,
                      (index) => const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFF59E0B),
                        size: 14,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "${widget.room.reviewsCount} reviews",
                    style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              const SizedBox(width: 20),
              const VerticalDivider(width: 1, color: Color(0xFFCBD5E1)),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: [
                    _buildReviewScoreBar("Cleanliness", 4.9),
                    const SizedBox(height: 4),
                    _buildReviewScoreBar("Comfort", 4.8),
                    const SizedBox(height: 4),
                    _buildReviewScoreBar("Location", 5.0),
                    const SizedBox(height: 4),
                    _buildReviewScoreBar("Service", 4.9),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        _buildGuestReviewQuote(
          "Sarah Jenkins",
          "August 2026",
          5.0,
          "An unforgettable stay! The suite was sparkling clean with stunning ocean views and top-tier hospitality.",
        ),
        const SizedBox(height: 8),
        _buildGuestReviewQuote(
          "Marcus Thorne",
          "July 2026",
          4.8,
          "The room category exceeded expectations. Comfortable bed, excellent room service, and fast Wi-Fi.",
        ),
      ],
    );
  }

  Widget _buildReviewScoreBar(String label, double score) {
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            label,
            style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: score / 5.0,
              backgroundColor: const Color(0xFFE2E8F0),
              color: const Color(0xFF10B981),
              minHeight: 5,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          score.toStringAsFixed(1),
          style: const TextStyle(
            fontSize: 10, 
            fontWeight: FontWeight.bold, 
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  Widget _buildGuestReviewQuote(String name, String date, double rating, String comment) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFF10B981).withOpacity(0.15),
                child: Text(
                  name[0],
                  style: const TextStyle(
                    color: Color(0xFF10B981),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 12, 
                        fontWeight: FontWeight.bold, 
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      date,
                      style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 14),
                  const SizedBox(width: 2),
                  Text(
                    rating.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 11, 
                      fontWeight: FontWeight.bold, 
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            comment,
            style: const TextStyle(fontSize: 11, color: Color(0xFF334155), height: 1.3),
          ),
        ],
      ),
    );
  }

  // 10. HOTEL
  Widget _buildHotelSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "About the Hotel & Resort",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.hotel_rounded,
                      color: Color(0xFF10B981),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Seyeya Luxury Resort & Spa",
                          style: TextStyle(
                            fontSize: 14, 
                            fontWeight: FontWeight.bold, 
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Row(
                          children: const [
                            Icon(Icons.star, color: Color(0xFFF59E0B), size: 12),
                            Icon(Icons.star, color: Color(0xFFF59E0B), size: 12),
                            Icon(Icons.star, color: Color(0xFFF59E0B), size: 12),
                            Icon(Icons.star, color: Color(0xFFF59E0B), size: 12),
                            Icon(Icons.star, color: Color(0xFFF59E0B), size: 12),
                            SizedBox(width: 4),
                            Text(
                              "5-Star Luxury Resort",
                              style: TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                "Seyeya Resort offers pristine oceanfront suites, world-class dining, private beach facilities, and wellness spa experiences designed for tranquil relaxation.",
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 11. LOCATION
  Widget _buildLocationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Location & Surroundings",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    color: Color(0xFF10B981),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      "Sonadia Beach Highway, Sonadia Island",
                      style: TextStyle(
                        fontSize: 13, 
                        fontWeight: FontWeight.bold, 
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                "2.5 km from City Center • 15 min drive from Airport",
                style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Image.network(
                      "https://images.unsplash.com/photo-1524661135-423995f22d0b?auto=format&fit=crop&w=600&q=80",
                      height: 120,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 120,
                        color: const Color(0xFFE2E8F0),
                      ),
                    ),
                    Container(color: Colors.black.withOpacity(0.2)),
                    ElevatedButton.icon(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Opening maps...'),
                            behavior: SnackBarBehavior.floating,
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      icon: const Icon(Icons.map_rounded, size: 16),
                      label: const Text(
                        "Open Map Directions",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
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
    );
  }

  // 12. SIMILAR ROOMS
  Widget _buildSimilarRoomsSection(AppState state) {
    final similarRooms = state.rooms.where((r) => r.id != widget.room.id).toList();
    if (similarRooms.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Similar Room Categories",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 210,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: similarRooms.length > 5 ? 5 : similarRooms.length, // Limit to 5
            itemBuilder: (context, index) {
              final room = similarRooms[index];
              return Container(
                width: 170,
                margin: const EdgeInsets.only(right: 12),
                child: _buildSimilarRoomCard(room, state),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSimilarRoomCard(Room room, AppState state) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => RoomDetailScreen(room: room)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              child: Image.network(
                room.imageUrl.isNotEmpty 
                    ? room.imageUrl 
                    : "https://images.unsplash.com/photo-1590490360182-c33d57733427?w=300",
                height: 100,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 100,
                  color: const Color(0xFFE2E8F0),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    room.name,
                    style: const TextStyle(
                      fontSize: 12, 
                      fontWeight: FontWeight.bold, 
                      color: Color(0xFF0F172A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    state.formatPrice(room.pricePerNight),
                    style: const TextStyle(
                      fontSize: 13, 
                      fontWeight: FontWeight.bold, 
                      color: Color(0xFF10B981),
                    ),
                  ),
                  const Text(
                    "/ night",
                    style: TextStyle(fontSize: 9, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // STICKY BOTTOM BOOKING BAR
  Widget _buildBottomBookingBar(AppState state) {
    final effectivePrice = widget.room.pricePerNight * 
        (_selectedRateIndex == 2 ? 0.85 : (_selectedRateIndex == 1 ? 1.15 : 1.0));

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "Selected Rate",
                      style: TextStyle(
                        fontSize: 10,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          state.formatPrice(effectivePrice),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF10B981),
                          ),
                        ),
                        const Text(
                          " / night",
                          style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 50,
                width: 140,
                child: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => RoomBookingScreen(room: widget.room),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    "Book Now",
                    style: TextStyle(
                      fontSize: 14, 
                      fontWeight: FontWeight.bold,
                    ),
                  ),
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
// 3. MODERN ROOM BOOKING SCREEN (BACKEND-INTEGRATED)
// ==========================================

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

  _AdditionalGuestControllers({
    required this.guestNumber,
    required this.isChild,
  });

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
  bool _agreeTerms = false; // Changed to false by default

  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _specialRequestsController;
  final List<_AdditionalGuestControllers> _additionalGuestControllers = [];

  void _syncAdditionalGuestControllers() {
    final int extraCount = _totalGuests > 1 ? _totalGuests - 1 : 0;
    while (_additionalGuestControllers.length < extraCount) {
      final guestNum = _additionalGuestControllers.length + 2;
      final isChild = (guestNum - 1) > _adults;
      _additionalGuestControllers.add(_AdditionalGuestControllers(
        guestNumber: guestNum,
        isChild: isChild,
      ));
    }
    while (_additionalGuestControllers.length > extraCount) {
      final removed = _additionalGuestControllers.removeLast();
      removed.dispose();
    }
  }

  final List<String> _stepLabels = ['Your Stay', 'Guest Details', 'Summary & Pay'];

  int get _nightsCount {
    final diff = _checkOutDate.difference(_checkInDate).inDays;
    return diff > 0 ? diff : 1;
  }

  int get _totalGuests => _adults + _children;

  String get _guestSummaryText {
    final a = "$_adults Adult${_adults > 1 ? 's' : ''}";
    if (_children > 0) {
      return "$a · $_children Child${_children > 1 ? 'ren' : ''}";
    }
    return a;
  }

  DateTime get _cancellationDate {
    final cancel = _checkInDate.subtract(const Duration(days: 2));
    return cancel.isBefore(DateTime.now()) ? DateTime.now() : cancel;
  }

  String _formatDayMonth(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final idx = (date.month - 1).clamp(0, 11);
    return "${date.day} ${months[idx]}";
  }

  String _formatDayOfWeek(DateTime date) {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final idx = (date.weekday - 1).clamp(0, 6);
    return days[idx];
  }

  String _formatFullDate(DateTime date) {
    const monthsFull = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    final idx = (date.month - 1).clamp(0, 11);
    return "${date.day} ${monthsFull[idx]} ${date.year}";
  }

  @override
  void initState() {
    super.initState();
    _specialRequestsController = TextEditingController();
    _firstNameController = TextEditingController(text: "");
    _lastNameController = TextEditingController(text: "");
    _emailController = TextEditingController(text: "");
    _phoneController = TextEditingController(text: "");
    _syncAdditionalGuestControllers();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = AppStateProvider.of(context);
      if (state.userProfile != null) {
        final names = state.userProfile!.name.split(" ");
        if (names.isNotEmpty && names[0].isNotEmpty) {
          _firstNameController.text = names[0];
        }
        if (names.length > 1) {
          _lastNameController.text = names.sublist(1).join(" ");
        }
        if (state.userProfile!.email.isNotEmpty) {
          _emailController.text = state.userProfile!.email;
        }
        if (state.userProfile!.phone.isNotEmpty) {
          _phoneController.text = state.userProfile!.phone;
        }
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

    return PopScope(
      canPop: _currentStep == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentStep > 0) {
          setState(() => _currentStep--);
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            onPressed: () {
              if (_currentStep > 0) {
                setState(() => _currentStep--);
              } else {
                Navigator.pop(context);
              }
            },
            icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          ),
          title: const Text(
            "Complete Booking",
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          ),
        actions: [
          IconButton(
            onPressed: () {
              // Show help or contact info
              showModalBottomSheet(
                context: context,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                builder: (context) => Container(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        "Need Help?",
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        "Contact our support team at support@seyeya.com or call +1 234 567 8900",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text("Close"),
                      ),
                    ],
                  ),
                ),
              );
            },
            icon: const Icon(Icons.help_outline_rounded, color: Color(0xFF0F172A)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Step Progress Bar - Enhanced
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: List.generate(_stepLabels.length, (index) {
                final label = _stepLabels[index];
                final isActive = index == _currentStep;
                final isCompleted = index < _currentStep;

                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _currentStep = index),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: isActive || isCompleted 
                                      ? const Color(0xFF10B981) 
                                      : const Color(0xFFE2E8F0),
                                  shape: BoxShape.circle,
                                  boxShadow: isActive ? [
                                    BoxShadow(
                                      color: const Color(0xFF10B981).withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ] : [],
                                ),
                                child: Center(
                                  child: isCompleted
                                      ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
                                      : Text(
                                          "${index + 1}",
                                          style: TextStyle(
                                            color: isActive ? Colors.white : const Color(0xFF64748B),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: isActive || isCompleted ? FontWeight.w700 : FontWeight.w500,
                                  color: isActive || isCompleted ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (index < _stepLabels.length - 1)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: 24,
                            height: 2,
                            color: isCompleted ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                            margin: const EdgeInsets.only(bottom: 20),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),

          // Main Scrollable Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ROOM THUMBNAIL CARD
                  _buildRoomThumbnailCard(),
                  const SizedBox(height: 20),

                  // STEP 1: YOUR STAY
                  if (_currentStep == 0) ...[
                    _buildYourStayCard(),
                    const SizedBox(height: 16),
                    _buildQuickGuestDetailsPreview(),
                  ],

                  // STEP 2: GUEST DETAILS
                  if (_currentStep == 1) ...[
                    _buildGuestDetailsCard(),
                    const SizedBox(height: 16),
                    _buildSpecialRequestsCard(),
                  ],

                  // STEP 3: SUMMARY & PAY
                  if (_currentStep == 2) ...[
                    _buildBookingSummaryCard(state, basePrice, taxPrice, serviceFee, totalPrice),
                    const SizedBox(height: 16),
                    _buildTermsAndCancellationCard(),
                  ],
                ],
              ),
            ),
          ),

          // STICKY BOTTOM BAR
          _buildStickyBottomBar(state, basePrice, totalPrice),
        ],
      ),
    ),
  );
  }

  // ROOM THUMBNAIL CARD
  Widget _buildRoomThumbnailCard() {
    final String sizeText = widget.room.size.isNotEmpty ? widget.room.size : '35 m²';
    final String bedText = widget.room.bedType.isNotEmpty ? widget.room.bedType : '1 King Bed';
    final String ratingText = widget.room.rating.toStringAsFixed(1);
    final String imgUrl = widget.room.imageUrl.isNotEmpty
        ? widget.room.imageUrl
        : "https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=300";

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              imgUrl,
              width: 80,
              height: 80,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 80, 
                height: 80, 
                color: const Color(0xFFE2E8F0),
                child: const Icon(Icons.hotel_rounded, color: Color(0xFF94A3B8)),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.room.name,
                  style: const TextStyle(
                    fontSize: 15, 
                    fontWeight: FontWeight.bold, 
                    color: Color(0xFF0F172A),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 14),
                    const SizedBox(width: 4),
                    Text(
                      "$ratingText",
                      style: const TextStyle(
                        fontSize: 12, 
                        fontWeight: FontWeight.w600, 
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 3,
                      height: 3,
                      decoration: const BoxDecoration(
                        color: Color(0xFF94A3B8),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      sizeText,
                      style: const TextStyle(
                        fontSize: 12, 
                        fontWeight: FontWeight.w600, 
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  "$bedText · $_totalGuests Guest${_totalGuests > 1 ? 's' : ''}",
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // YOUR STAY CARD - Enhanced with better date picker UX
  Widget _buildYourStayCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text(
                "YOUR STAY",
                style: TextStyle(
                  fontSize: 13, 
                  fontWeight: FontWeight.bold, 
                  color: Color(0xFF64748B), 
                  letterSpacing: 0.8,
                ),
              ),
              Icon(Icons.calendar_month_rounded, size: 18, color: Color(0xFF10B981)),
            ],
          ),
          const SizedBox(height: 14),

          // Date Selection
          Row(
            children: [
              Expanded(
                child: _buildDateCard(
                  label: "CHECK-IN",
                  date: _checkInDate,
                  dayOfWeek: _formatDayOfWeek(_checkInDate),
                  onTap: () => _selectCheckIn(context),
                  isStart: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildDateCard(
                  label: "CHECK-OUT",
                  date: _checkOutDate,
                  dayOfWeek: _formatDayOfWeek(_checkOutDate),
                  onTap: () => _selectCheckOut(context),
                  isStart: false,
                ),
              ),
            ],
          ),
          
          // Nights count
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.nights_stay_rounded, size: 14, color: Color(0xFF64748B)),
                const SizedBox(width: 6),
                Text(
                  "$_nightsCount Night${_nightsCount > 1 ? 's' : ''}",
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Guests Section
          const Text(
            "GUESTS",
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Color(0xFF64748B),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildGuestCounter(
                  label: "Adults",
                  count: _adults,
                  onIncrement: () => setState(() {
                    _adults++;
                    _syncAdditionalGuestControllers();
                  }),
                  onDecrement: () => setState(() {
                    if (_adults > 1) {
                      _adults--;
                      _syncAdditionalGuestControllers();
                    }
                  }),
                  minCount: 1,
                  maxCount: 8,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildGuestCounter(
                  label: "Children",
                  count: _children,
                  onIncrement: () => setState(() {
                    _children++;
                    _syncAdditionalGuestControllers();
                  }),
                  onDecrement: () => setState(() {
                    if (_children > 0) {
                      _children--;
                      _syncAdditionalGuestControllers();
                    }
                  }),
                  minCount: 0,
                  maxCount: 4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          
          // Rooms
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.meeting_room_outlined, size: 18, color: Color(0xFF0F172A)),
                  const SizedBox(width: 10),
                  Text(
                    "$_roomsCount Room${_roomsCount > 1 ? 's' : ''}",
                    style: const TextStyle(
                      fontSize: 14, 
                      fontWeight: FontWeight.w600, 
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: _roomsCount > 1 
                        ? () => setState(() => _roomsCount--) 
                        : null,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    color: _roomsCount > 1 
                        ? const Color(0xFF10B981) 
                        : const Color(0xFFE2E8F0),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    "$_roomsCount",
                    style: const TextStyle(
                      fontSize: 16, 
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    onPressed: _roomsCount < 3 
                        ? () => setState(() => _roomsCount++) 
                        : null,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    color: _roomsCount < 3 
                        ? const Color(0xFF10B981) 
                        : const Color(0xFFE2E8F0),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Date Card
  Widget _buildDateCard({
    required String label,
    required DateTime date,
    required String dayOfWeek,
    required VoidCallback onTap,
    required bool isStart,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formatDayMonth(date),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              dayOfWeek,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Guest Counter
  Widget _buildGuestCounter({
    required String label,
    required int count,
    required VoidCallback onIncrement,
    required VoidCallback onDecrement,
    required int minCount,
    required int maxCount,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: count > minCount ? onDecrement : null,
                icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
                color: count > minCount 
                    ? const Color(0xFF10B981) 
                    : const Color(0xFFE2E8F0),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 8),
              Text(
                "$count",
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: count < maxCount ? onIncrement : null,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                color: count < maxCount 
                    ? const Color(0xFF10B981) 
                    : const Color(0xFFE2E8F0),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // QUICK GUEST DETAILS PREVIEW
  Widget _buildQuickGuestDetailsPreview() {
    final hasName = _firstNameController.text.isNotEmpty || _lastNameController.text.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  color: Color(0xFF10B981),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Primary Guest",
                    style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasName 
                        ? "${_firstNameController.text} ${_lastNameController.text}"
                        : "Add guest details",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: hasName ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ],
          ),
          TextButton(
            onPressed: () => setState(() => _currentStep = 1),
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFF1F5F9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              hasName ? "Edit" : "Add",
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // GUEST DETAILS CARD
  Widget _buildGuestDetailsCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _totalGuests > 1 ? "PRIMARY GUEST (GUEST 1)" : "GUEST DETAILS",
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF64748B),
                  letterSpacing: 0.8,
                ),
              ),
              if (_totalGuests > 1)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "$_totalGuests Guests Total",
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF10B981),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _buildInputField(
            "First Name",
            _firstNameController,
            "Enter primary guest first name",
            icon: Icons.person_outline_rounded,
          ),
          const SizedBox(height: 14),
          _buildInputField(
            "Last Name",
            _lastNameController,
            "Enter primary guest last name",
            icon: Icons.person_outline_rounded,
          ),
          const SizedBox(height: 14),
          _buildInputField(
            "Email Address",
            _emailController,
            "Enter primary guest email",
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 14),
          _buildInputField(
            "Phone Number",
            _phoneController,
            "Enter primary guest phone",
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
          ),

          if (_additionalGuestControllers.isNotEmpty) ...[
            for (int i = 0; i < _additionalGuestControllers.length; i++) ...[
              const SizedBox(height: 20),
              const Divider(color: Color(0xFFE2E8F0)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(
                    _additionalGuestControllers[i].isChild ? Icons.child_care_rounded : Icons.person_rounded,
                    size: 18,
                    color: const Color(0xFF10B981),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "GUEST ${i + 2} (${_additionalGuestControllers[i].isChild ? 'CHILD' : 'ADULT'})",
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF64748B),
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildInputField(
                "First Name",
                _additionalGuestControllers[i].firstNameController,
                "Enter guest ${i + 2} first name",
                icon: Icons.person_outline_rounded,
              ),
              const SizedBox(height: 14),
              _buildInputField(
                "Last Name",
                _additionalGuestControllers[i].lastNameController,
                "Enter guest ${i + 2} last name",
                icon: Icons.person_outline_rounded,
              ),
              const SizedBox(height: 14),
              _buildInputField(
                "Phone Number (Optional)",
                _additionalGuestControllers[i].phoneController,
                "Enter guest ${i + 2} phone number",
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildInputField(
    String label,
    TextEditingController controller,
    String hint, {
    IconData? icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Color(0xFF0F172A),
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              color: Color(0xFF94A3B8),
              fontWeight: FontWeight.normal,
            ),
            prefixIcon: icon != null
                ? Icon(icon, size: 20, color: const Color(0xFF94A3B8))
                : null,
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF10B981), width: 2),
            ),
          ),
        ),
      ],
    );
  }

  // SPECIAL REQUESTS CARD
  Widget _buildSpecialRequestsCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text(
                "SPECIAL REQUESTS",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF64748B),
                  letterSpacing: 0.8,
                ),
              ),
              Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Color(0xFF10B981)),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _specialRequestsController,
            maxLines: 3,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF0F172A),
            ),
            decoration: InputDecoration(
              hintText: "Anything we should know? (e.g. quiet room, late arrival, high floor...)",
              hintStyle: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 13,
              ),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF10B981), width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // BOOKING SUMMARY CARD
  Widget _buildBookingSummaryCard(
    AppState state,
    double basePrice,
    double taxPrice,
    double serviceFee,
    double totalPrice,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text(
                "BOOKING SUMMARY",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF64748B),
                  letterSpacing: 0.8,
                ),
              ),
              Icon(Icons.receipt_long_rounded, size: 18, color: Color(0xFF10B981)),
            ],
          ),
          const SizedBox(height: 16),

          // Stay Info
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 16, color: Color(0xFF64748B)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${_formatFullDate(_checkInDate)} - ${_formatFullDate(_checkOutDate)}",
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "$_nightsCount nights · $_roomsCount room · $_totalGuests guests",
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Price breakdown
          _buildSummaryRow("Room charge (${_nightsCount} nights)", state.formatPrice(basePrice)),
          const SizedBox(height: 8),
          _buildSummaryRow("Taxes & fees (12%)", state.formatPrice(taxPrice)),
          const SizedBox(height: 8),
          _buildSummaryRow("Service fee", state.formatPrice(serviceFee)),
          const Divider(height: 24, color: Color(0xFFE2E8F0)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Total",
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              Text(
                state.formatPrice(totalPrice),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF10B981),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  // TERMS AND CANCELLATION CARD
  Widget _buildTermsAndCancellationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.event_available_rounded,
                  size: 16,
                  color: Color(0xFF059669),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Free cancellation until ${_formatFullDate(_cancellationDate)}",
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF065F46),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Transform.scale(
                scale: 1.2,
                child: Checkbox(
                  value: _agreeTerms,
                  onChanged: (val) => setState(() => _agreeTerms = val ?? false),
                  activeColor: const Color(0xFF10B981),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  "I agree to the booking terms and hotel cancellation policy.",
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF047857),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // STICKY BOTTOM BAR
  Widget _buildStickyBottomBar(AppState state, double basePrice, double totalPrice) {
    final double activePrice = _currentStep < 2 ? basePrice : totalPrice;
    final String labelText = _currentStep < 2 ? "Subtotal" : "Total";
    final String subtitleText = _currentStep < 2
        ? "$_nightsCount night${_nightsCount > 1 ? 's' : ''} (excl. taxes & fees)"
        : "$_nightsCount night${_nightsCount > 1 ? 's' : ''} · Incl. taxes & fees";

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            // Price Column
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  labelText,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  state.formatPrice(activePrice),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                Text(
                  subtitleText,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
            const Spacer(),
            if (_currentStep > 0) ...[
              OutlinedButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  setState(() => _currentStep--);
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                child: const Text(
                  "BACK",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            // Action Button
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _currentStep == 2 && !_agreeTerms 
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        if (_currentStep < 2) {
                          // Validate guest details before proceeding
                          if (_currentStep == 0) {
                            setState(() => _currentStep++);
                          } else if (_currentStep == 1) {
                            if (_firstNameController.text.trim().isEmpty ||
                                _lastNameController.text.trim().isEmpty ||
                                _emailController.text.trim().isEmpty ||
                                _phoneController.text.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Please fill in primary guest details.'),
                                  backgroundColor: Color(0xFFEF4444),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              return;
                            }
                            for (var g in _additionalGuestControllers) {
                              if (g.firstNameController.text.trim().isEmpty ||
                                  g.lastNameController.text.trim().isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Please enter first and last name for Guest ${g.guestNumber}.'),
                                    backgroundColor: const Color(0xFFEF4444),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                                return;
                              }
                            }
                            setState(() => _currentStep++);
                          }
                        } else {
                          // Proceed to payment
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
                              builder: (context) => RoomPaymentScreen(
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
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _currentStep == 2 && !_agreeTerms
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _currentStep == 2 ? "PAY NOW" : "CONTINUE",
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    if (_currentStep < 2) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_rounded, size: 16),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectCheckIn(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _checkInDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            primaryColor: const Color(0xFF10B981),
            colorScheme: const ColorScheme.light(primary: Color(0xFF10B981)),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _checkInDate = picked;
        if (_checkOutDate.isBefore(_checkInDate.add(const Duration(days: 1)))) {
          _checkOutDate = _checkInDate.add(const Duration(days: 1));
        }
      });
    }
  }

  Future<void> _selectCheckOut(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _checkOutDate,
      firstDate: _checkInDate.add(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            primaryColor: const Color(0xFF10B981),
            colorScheme: const ColorScheme.light(primary: Color(0xFF10B981)),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _checkOutDate = picked);
    }
  }
}

// ==========================================
// 4. STANDALONE ROOM PAYMENT SCREEN
// ==========================================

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
  late final TextEditingController _phoneController;
  final TextEditingController _cardNumberController = TextEditingController();
  final TextEditingController _expiryController = TextEditingController();
  final TextEditingController _cvvController = TextEditingController();
  final TextEditingController _cardHolderController = TextEditingController();
  bool _isSummaryExpanded = true;
  bool _isProcessing = false;
  bool _savePaymentMethod = false;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(
      text: widget.phone.isNotEmpty ? widget.phone : "",
    );
    _cardHolderController.text = "${widget.firstName} ${widget.lastName}";
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _cardNumberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    _cardHolderController.dispose();
    super.dispose();
  }

  String _formatDateShort(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final idx = (date.month - 1).clamp(0, 11);
    return "${date.day} ${months[idx]} ${date.year}";
  }

  int get _nightsCount {
    final diff = widget.checkOutDate.difference(widget.checkInDate).inDays;
    return diff > 0 ? diff : 1;
  }

  String get _guestSummaryText {
    final a = "${widget.adults} Adult${widget.adults > 1 ? 's' : ''}";
    if (widget.children > 0) {
      return "$a · ${widget.children} Child${widget.children > 1 ? 'ren' : ''}";
    }
    return a;
  }

  String get _selectedMethodName {
    switch (_selectedMethodIndex) {
      case 0:
        return "Mobile Money";
      case 1:
        return "Credit Card";
      case 2:
        return "Pay at Hotel";
      default:
        return "";
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final totalFormatted = state.formatPrice(widget.totalPrice);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
        ),
        title: const Text(
          "Payment",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0F172A),
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              // Show payment help
              showModalBottomSheet(
                context: context,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                builder: (context) => Container(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        "Secure Payment",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        "All transactions are encrypted and secure. We accept Mobile Money, Credit Cards, and Pay at Hotel options.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.lock_rounded, color: Color(0xFF10B981)),
                          SizedBox(width: 8),
                          Text(
                            "256-bit SSL Secure",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text("Got it"),
                      ),
                    ],
                  ),
                ),
              );
            },
            icon: const Icon(Icons.help_outline_rounded, color: Color(0xFF0F172A)),
          ),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 140),
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Amount to Pay - Prominent Display
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Amount to Pay",
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF94A3B8),
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        totalFormatted,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.nights_stay_rounded, size: 14, color: Color(0xFF34D399)),
                            const SizedBox(width: 4),
                            Text(
                              "$_nightsCount nights · ${widget.roomsCount} room${widget.roomsCount > 1 ? 's' : ''}",
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF34D399),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // BOOKING SUMMARY EXPANDABLE CARD
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      InkWell(
                        onTap: () => setState(() => _isSummaryExpanded = !_isSummaryExpanded),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.receipt_long_rounded,
                                      size: 18,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        "Booking Summary",
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      Text(
                                        widget.room.name,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Icon(
                                _isSummaryExpanded
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                color: const Color(0xFF64748B),
                                size: 24,
                              ),
                            ],
                          ),
                        ),
                      ),
                      AnimatedCrossFade(
                        firstChild: const SizedBox.shrink(),
                        secondChild: Column(
                          children: [
                            const Divider(height: 1, color: Color(0xFFE2E8F0)),
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  _buildSummaryDetailRow(
                                    "Room Category",
                                    widget.room.categoryName.isNotEmpty 
                                        ? widget.room.categoryName 
                                        : widget.room.name,
                                  ),
                                  const SizedBox(height: 8),
                                  _buildSummaryDetailRow(
                                    "Check-In",
                                    _formatDateShort(widget.checkInDate),
                                  ),
                                  const SizedBox(height: 8),
                                  _buildSummaryDetailRow(
                                    "Check-Out",
                                    _formatDateShort(widget.checkOutDate),
                                  ),
                                  const SizedBox(height: 8),
                                  _buildSummaryDetailRow(
                                    "Guests",
                                    _guestSummaryText,
                                  ),
                                  const SizedBox(height: 8),
                                  _buildSummaryDetailRow(
                                    "Rooms",
                                    "${widget.roomsCount} room${widget.roomsCount > 1 ? 's' : ''}",
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        crossFadeState: _isSummaryExpanded
                            ? CrossFadeState.showSecond
                            : CrossFadeState.showFirst,
                        duration: const Duration(milliseconds: 300),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // PAYMENT METHOD SECTION
                const Text(
                  "Select Payment Method",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 12),
                _buildPaymentMethodTile(
                  0,
                  "Mobile Money",
                  "Pay with MTN or Airtel Money",
                  Icons.phone_android_rounded,
                  _selectedMethodIndex == 0,
                ),
                const SizedBox(height: 10),
                _buildPaymentMethodTile(
                  1,
                  "Credit / Debit Card",
                  "Visa, Mastercard, Amex",
                  Icons.credit_card_rounded,
                  _selectedMethodIndex == 1,
                ),
                const SizedBox(height: 10),
                _buildPaymentMethodTile(
                  2,
                  "Pay at Hotel",
                  "Pay upon check-in",
                  Icons.hotel_rounded,
                  _selectedMethodIndex == 2,
                ),
                const SizedBox(height: 20),

                // PAYMENT DETAILS INPUT
                if (_selectedMethodIndex == 0) _buildMobileMoneyInput(),
                if (_selectedMethodIndex == 1) _buildCardInput(),
                if (_selectedMethodIndex == 2) _buildPayAtHotelInfo(),
                const SizedBox(height: 20),

                // Secure Payment Notice
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: Color(0xFF64748B),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "Your payment is secure and encrypted with 256-bit SSL.",
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // STICKY BOTTOM PAY BUTTON
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            "Total",
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            totalFormatted,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 50,
                      width: 150,
                      child: ElevatedButton(
                        onPressed: _isProcessing
                            ? null
                            : () => _handlePaymentSubmission(state),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: _isProcessing
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    "Pay",
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(Icons.arrow_forward_rounded, size: 16),
                                ],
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
    );
  }

  Widget _buildPaymentMethodTile(
    int index,
    String title,
    String subtitle,
    IconData icon,
    bool isSelected,
  ) {
    return InkWell(
      onTap: () {
        setState(() => _selectedMethodIndex = index);
        HapticFeedback.lightImpact();
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF10B981).withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF10B981).withOpacity(0.1)
                    : const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isSelected ? const Color(0xFF10B981) : const Color(0xFF64748B),
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Color(0xFF10B981),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileMoneyInput() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.phone_android_rounded, color: Color(0xFF10B981), size: 20),
              const SizedBox(width: 10),
              const Text(
                "Mobile Money Details",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            "Phone Number",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: Color(0xFF0F172A),
            ),
            decoration: InputDecoration(
              hintText: "Enter your phone number",
              hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
              prefixIcon: const Icon(Icons.phone_rounded, size: 20, color: Color(0xFF94A3B8)),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF10B981), width: 2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_rounded, size: 16, color: Color(0xFF059669)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    "You'll receive a payment request on your phone. Approve to complete booking.",
                    style: TextStyle(fontSize: 12, color: Color(0xFF065F46)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardInput() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.credit_card_rounded, color: Color(0xFF10B981), size: 20),
              const SizedBox(width: 10),
              const Text(
                "Card Details",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Card Number
          const Text(
            "Card Number",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _cardNumberController,
            keyboardType: TextInputType.number,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: Color(0xFF0F172A),
            ),
            decoration: InputDecoration(
              hintText: "1234 5678 9012 3456",
              hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
              prefixIcon: const Icon(Icons.credit_card_rounded, size: 20, color: Color(0xFF94A3B8)),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF10B981), width: 2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Expiry Date",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _expiryController,
                      keyboardType: TextInputType.datetime,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF0F172A),
                      ),
                      decoration: InputDecoration(
                        hintText: "MM/YY",
                        hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF10B981), width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "CVV",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _cvvController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF0F172A),
                      ),
                      decoration: InputDecoration(
                        hintText: "123",
                        hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF10B981), width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Card Holder
          const Text(
            "Card Holder Name",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _cardHolderController,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: Color(0xFF0F172A),
            ),
            decoration: InputDecoration(
              hintText: "Full name on card",
              hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 20, color: Color(0xFF94A3B8)),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF10B981), width: 2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                height: 24,
                width: 24,
                child: Checkbox(
                  value: _savePaymentMethod,
                  onChanged: (val) => setState(() => _savePaymentMethod = val ?? false),
                  activeColor: const Color(0xFF10B981),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                "Save payment method for future stays",
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPayAtHotelInfo() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.hotel_rounded, color: Color(0xFF10B981), size: 20),
              const SizedBox(width: 10),
              const Text(
                "Pay at Hotel",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Column(
              children: [
                const Icon(Icons.check_circle_rounded, size: 24, color: Color(0xFF059669)),
                const SizedBox(height: 8),
                const Text(
                  "No payment required now",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF065F46),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  "You'll pay upon check-in at the front desk.",
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF065F46),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_rounded, size: 16, color: Color(0xFF64748B)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    "You'll receive a confirmation email. Present it at check-in.",
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF64748B),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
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
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => RoomBookingConfirmationScreen(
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
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.05),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
      ),
    );
  }

}

// ==========================================
// 5. ROOM BOOKING CONFIRMATION SCREEN
// ==========================================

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

  String _formatDateShort(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final idx = (date.month - 1).clamp(0, 11);
    return "${date.day} ${months[idx]}";
  }

  String _formatFullDate(DateTime date) {
    const monthsFull = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    final idx = (date.month - 1).clamp(0, 11);
    return "${date.day} ${monthsFull[idx]} ${date.year}";
  }

  String _formatTime(DateTime date) {
    return "3:00 PM";
  }

  int get _nightsCount {
    final diff = checkOutDate.difference(checkInDate).inDays;
    return diff > 0 ? diff : 1;
  }

  String get _guestSummaryText {
    final a = "$adults Adult${adults > 1 ? 's' : ''}";
    if (children > 0) {
      return "$a · $children Child${children > 1 ? 'ren' : ''}";
    }
    return a;
  }

  String get _bookingCode {
    if (bookingReference != null && bookingReference!.isNotEmpty) {
      return bookingReference!;
    }
    final random = DateTime.now().millisecondsSinceEpoch.toString().substring(8, 12);
    final random2 = DateTime.now().millisecondsSinceEpoch.toString().substring(4, 8);
    return "HTL$random2$random";
  }


  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final totalFormatted = state.formatPrice(totalPrice);
    final bookingCode = _bookingCode;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              // Success Animation Container
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF10B981).withOpacity(0.1),
                      const Color(0xFF10B981).withOpacity(0.05),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Container(
                  margin: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Color(0xFF10B981),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFF10B981),
                        blurRadius: 30,
                        spreadRadius: 10,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 48,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Booking Confirmed Title
              const Text(
                "Booking Confirmed!",
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Your reservation is confirmed",
                style: TextStyle(
                  fontSize: 14,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 24),

              // BOOKING CODE CARD
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.confirmation_number_rounded,
                        size: 20,
                        color: Color(0xFF10B981),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Booking Reference",
                          style: TextStyle(
                            fontSize: 10,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          bookingCode,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // ROOM & HOTEL CARD
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 12,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Room Image
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        room.imageUrl.isNotEmpty
                            ? room.imageUrl
                            : "https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=400",
                        height: 120,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          height: 120,
                          color: const Color(0xFFF1F5F9),
                          child: const Icon(
                            Icons.hotel_rounded,
                            color: Color(0xFF94A3B8),
                            size: 40,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Room Name
                    Text(
                      room.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFF59E0B),
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          room.rating.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 3,
                          height: 3,
                          decoration: const BoxDecoration(
                            color: Color(0xFF94A3B8),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          room.categoryName.isNotEmpty ? room.categoryName : "Seyeya Luxury Resort",
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // STAY DETAILS CARD
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 12,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Stay Details",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildDetailRow(
                      Icons.person_outline_rounded,
                      "Primary Guest",
                      guestName.isNotEmpty ? guestName : "Guest User",
                      null,
                    ),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      Icons.calendar_today_rounded,
                      "Check-in",
                      _formatFullDate(checkInDate),
                      _formatTime(checkInDate),
                    ),

                    const SizedBox(height: 12),
                    _buildDetailRow(
                      Icons.calendar_today_rounded,
                      "Check-out",
                      _formatFullDate(checkOutDate),
                      "11:00 AM",
                    ),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      Icons.nights_stay_rounded,
                      "Duration",
                      "$_nightsCount Nights",
                      null,
                    ),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      Icons.people_alt_rounded,
                      "Guests",
                      _guestSummaryText,
                      null,
                    ),
                    if (room.bedType.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _buildDetailRow(
                        Icons.king_bed_outlined,
                        "Bed Type",
                        room.bedType,
                        null,
                      ),
                    ],
                    if (paymentMethod != null) ...[
                      const SizedBox(height: 12),
                      _buildDetailRow(
                        Icons.payment_rounded,
                        "Payment Method",
                        paymentMethod!,
                        null,
                      ),
                    ],
                    if (phoneNumber != null && phoneNumber!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _buildDetailRow(
                        Icons.phone_android_rounded,
                        "Contact",
                        phoneNumber!,
                        null,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // PAYMENT SUMMARY CARD
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Payment Summary",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Room Charges",
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        Text(
                          totalFormatted,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Taxes & Fees",
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const Text(
                          "Included",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF10B981),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: Color(0xFFE2E8F0)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Total Paid",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          totalFormatted,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF10B981),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // WHAT'S NEXT SECTION
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.info_rounded,
                            size: 16,
                            color: Color(0xFF059669),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          "What's Next?",
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildNextStep("1", "Check your email for booking confirmation and receipt"),
                    const SizedBox(height: 6),
                    _buildNextStep("2", "Present your ID at check-in with booking reference"),
                    const SizedBox(height: 6),
                    _buildNextStep("3", "Enjoy your stay at Seyeya Luxury Resort!"),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ACTION BUTTONS
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const BookingsHistoryScreen(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    "VIEW MY BOOKINGS",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // BACK TO HOME
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  icon: const Icon(Icons.home_rounded, size: 18),
                  label: const Text(
                    "BACK TO HOME",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0F172A),
                    side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Download confirmation link
              TextButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Row(
                        children: [
                          Icon(Icons.check_circle_rounded, color: Colors.white),
                          SizedBox(width: 8),
                          Text('Confirmation receipt downloaded'),
                        ],
                      ),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: Color(0xFF10B981),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.download_rounded,
                  size: 18,
                  color: Color(0xFF10B981),
                ),
                label: const Text(
                  "Download confirmation receipt",
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Help Text
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    "Need help? ",
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        builder: (context) => Container(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                "Contact Support",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                "Email: support@seyeya.com\nPhone: +1 234 567 8900\n24/7 Customer Support",
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: () => Navigator.pop(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0F172A),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text("Close"),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    child: const Text(
                      "Contact Support",
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF10B981),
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
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, String? subValue) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 16,
            color: const Color(0xFF10B981),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ),
        if (subValue != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              subValue,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildNextStep(String number, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0xFF10B981).withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Color(0xFF059669),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF065F46),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}