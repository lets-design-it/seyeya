import 'package:flutter/material.dart';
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
// 1. ROOMS LIST SCREEN
// ==========================================
class RoomsListScreen extends StatefulWidget {
  const RoomsListScreen({super.key});

  @override
  State<RoomsListScreen> createState() => _RoomsListScreenState();
}

class _RoomsListScreenState extends State<RoomsListScreen> {
  double _maxPrice = 1300.0;
  String _searchQuery = "";
  bool _showFilters = false;
  String? _selectedCategory;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  double _scrollOffset = 0.0;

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
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    // Filtering logic
    final filteredRooms = state.rooms.where((room) {
      final matchesPrice = !_showFilters || room.pricePerNight <= _maxPrice;
      final matchesSearch = room.name.toLowerCase().contains(_searchQuery.toLowerCase()) || 
                            room.description.toLowerCase().contains(_searchQuery.toLowerCase());
      
      bool matchesCategory = true;
      if (_selectedCategory == "Deluxe") {
        matchesCategory = room.name.toLowerCase().contains("deluxe");
      } else if (_selectedCategory == "Luxury") {
        matchesCategory = room.name.toLowerCase().contains("royal") || room.name.toLowerCase().contains("executive") || room.pricePerNight > 400;
      } else if (_selectedCategory == "Guest") {
        matchesCategory = room.capacity <= 2 && !room.name.toLowerCase().contains("presidential");
      }
      
      return matchesPrice && matchesSearch && matchesCategory;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomScrollView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        slivers: [
          // 1. Immersive Header
          SliverToBoxAdapter(
            child: _buildImmersiveHeader(context),
          ),
          const SliverToBoxAdapter(
            child: SizedBox(height: 16),
          ),
          
          // Suites list or Empty state
          if (filteredRooms.isEmpty)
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
          else ...[
            // 2. Featured Stay (First Room)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Featured Stay",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: HotelTheme.textPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildFeaturedCard(filteredRooms[0]),
                  ],
                ),
              ),
            ),
            
            // 3. Explore Residences Grid (Remaining Rooms)
            if (filteredRooms.length > 1) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16.0, 24.0, 16.0, 12.0),
                  child: Text(
                    "Explore Residences",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: HotelTheme.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.only(left: 16.0, right: 16.0, bottom: 100.0),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: 0.62,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final room = filteredRooms[index + 1];
                      return _buildGridRoomCard(room);
                    },
                    childCount: filteredRooms.length - 1,
                  ),
                ),
              ),
            ] else
              const SliverToBoxAdapter(
                child: SizedBox(height: 100),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildImmersiveHeader(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(28),
        bottomRight: Radius.circular(28),
      ),
      child: SizedBox(
        height: 360,
        width: double.infinity,
        child: Stack(
          children: [

            // Background Image
            Transform.translate(
              offset: Offset(0, -(_scrollOffset * 0.15)),
              child: SizedBox(
                height: 400,
                width: double.infinity,
                child: Image.network(
                  "https://images.unsplash.com/photo-1544644181-1484b3fdfc62?q=80&w=1200&auto=format&fit=crop",
                  fit: BoxFit.cover,
                ),
              ),
            ),


            // Gradient overlay
            Container(
              height: 360,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withOpacity(.75),
                    Colors.black.withOpacity(.15),
                    Colors.transparent,
                  ],
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                ),
              ),
            ),


            // Search bar near top
            Positioned(
              top: 125,
              left: 20,
              right: 20,
              child: _buildFilterBar(),
            ),


            // Bottom content
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  Text(
                    "Seyeya Premium Accomodation",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.5,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Row(
                    children: [
                      Row(
                        children: List.generate(
                          5,
                          (index) => Icon(
                            Icons.star,
                            size: 12,
                            color: HotelTheme.primaryGold,
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      Text(
                        "Pick your Stay",
                        style: TextStyle(
                          color: Colors.white.withOpacity(.85),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [

                        _buildCategoryTile(
                          "Deluxe",
                          _selectedCategory == "Deluxe",
                        ),

                        const SizedBox(width:10),

                        _buildCategoryTile(
                          "Luxury",
                          _selectedCategory == "Luxury",
                        ),

                        const SizedBox(width:10),

                        _buildCategoryTile(
                          "Guest",
                          _selectedCategory == "Guest",
                        ),

                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTile(String title, bool isSelected) {
    return InteractiveCard(
      scaleFactor: 0.95,
      onTap: () {
        setState(() {
          _selectedCategory = _selectedCategory == title ? null : title;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected 
              ? HotelTheme.primaryGold.withOpacity(0.9)
              : Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected 
                ? HotelTheme.primaryGold
                : Colors.white.withOpacity(0.15),
            width: 1,
          ),
        ),
        child: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: HotelTheme.backgroundCards,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.search, size: 18, color: HotelTheme.primaryGold),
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
                    hintText: "Search rooms...",
                    hintStyle: TextStyle(color: HotelTheme.textSecondary.withOpacity(0.5)),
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
                  child: Icon(Icons.clear, size: 18, color: HotelTheme.textSecondary),
                ),
              if (_searchQuery.isNotEmpty) const SizedBox(width: 8),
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
          AnimatedCrossFade(
            firstChild: Column(
              children: [
                const Divider(color: Colors.white10, height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Max Price: ${AppStateProvider.of(context).formatPrice(_maxPrice)}",
                      style: TextStyle(fontSize: 12, color: HotelTheme.textSecondary),
                    ),
                    Expanded(
                      child: Slider(
                        value: _maxPrice,
                        min: 200,
                        max: 1300,
                        activeColor: HotelTheme.primaryGold,
                        inactiveColor: Colors.white10,
                        onChanged: (val) {
                          setState(() {
                            _maxPrice = val;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
            secondChild: const SizedBox.shrink(),
            crossFadeState: _showFilters ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            duration: const Duration(milliseconds: 250),
          ),
        ],
      ),
    );
  }



  Widget _buildFeaturedCard(Room room) {
    final isPremium = room.pricePerNight > 400;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: InteractiveCard(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => RoomDetailScreen(room: room),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: HotelTheme.backgroundCards,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image Part
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(22),
                      topRight: Radius.circular(22),
                    ),
                    child: Container(
                      height: 180,
                      width: double.infinity,
                      child: FadeInImage.assetNetwork(
                        placeholder: "assets/images/logo_no_tagline.png",
                        image: room.imageUrl,
                        fit: BoxFit.cover,
                        imageErrorBuilder: (context, error, stackTrace) => Container(
                          color: Colors.white10,
                          child: Icon(Icons.hotel_outlined, color: HotelTheme.primaryGold, size: 48),
                        ),
                      ),
                    ),
                  ),
                  if (isPremium)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: GlassCard(
                        blur: 10,
                        radius: 8,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        child: Text(
                          "LUXURY PICK",
                          style: TextStyle(
                            color: HotelTheme.primaryGold,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              // Info Part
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
                              color: Colors.white,
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            Icon(Icons.star, color: HotelTheme.primaryGold, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              "${room.rating}",
                              style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      room.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: HotelTheme.textSecondary, fontSize: 12, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            _buildMetaChip(Icons.people_outline, "${room.capacity} Guests"),
                            const SizedBox(width: 8),
                            _buildMetaChip(Icons.crop_free, room.size),
                            const SizedBox(width: 8),
                            _buildMetaChip(Icons.king_bed_outlined, "King Bed"),
                          ],
                        ),
                        Text(
                          "${AppStateProvider.of(context).formatPrice(room.pricePerNight)}/night",
                          style: TextStyle(
                            color: HotelTheme.primaryGold,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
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
    );
  }

  Widget _buildGridRoomCard(Room room) {
  final isPremium = room.pricePerNight > 400;

  return InteractiveCard(
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RoomDetailScreen(room: room),
        ),
      );
    },
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.15),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [

            // IMAGE
            Positioned.fill(
              child: FadeInImage.assetNetwork(
                placeholder:
                    "assets/images/logo_no_tagline.png",
                image: room.imageUrl,
                fit: BoxFit.cover,
                imageErrorBuilder:
                    (context, error, stackTrace) {
                  return Container(
                    color: Colors.white10,
                    child: Icon(
                      Icons.hotel_outlined,
                      color: HotelTheme.primaryGold,
                      size: 40,
                    ),
                  );
                },
              ),
            ),


            // DARK GRADIENT
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(.75),
                    ],
                  ),
                ),
              ),
            ),


            // PREMIUM BADGE
            if (isPremium)
              Positioned(
                top: 14,
                right: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: HotelTheme.primaryGold,
                    borderRadius:
                        BorderRadius.circular(20),
                  ),
                  child: const Text(
                    "PREMIUM",
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),


            // RATING
            Positioned(
              top: 14,
              left: 14,
              child: GlassCard(
                blur: 12,
                radius: 18,
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.star,
                      size: 12,
                      color: HotelTheme.primaryGold,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      "${room.rating}",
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


            // ROOM DETAILS
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [

                  Text(
                    room.name,
                    maxLines: 1,
                    overflow:
                        TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight:
                          FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 5),


                  Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [

                      Row(
                        children: [
                          Icon(
                            Icons.people_outline,
                            size: 13,
                            color:
                                HotelTheme.primaryGold,
                          ),
                          const SizedBox(width:4),
                          Text(
                            "${room.capacity} guests",
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),


                      Container(
                        padding:
                            const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color:
                              HotelTheme.primaryGold,
                          borderRadius:
                              BorderRadius.circular(14),
                        ),
                        child: Text(
                          "${AppStateProvider.of(context).formatPrice(room.pricePerNight)}/night",
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 10,
                            fontWeight:
                                FontWeight.bold,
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
// 2. ROOM DETAIL SCREEN
// ==========================================
class RoomDetailScreen extends StatefulWidget {
  final Room room;
  const RoomDetailScreen({super.key, required this.room});

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  int _currentPage = 0;
  final PageController _pageController = PageController();
  bool _isFavorite = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<String> _getGalleryImages() {
    return [
      widget.room.imageUrl,
      "https://images.unsplash.com/photo-1544644181-1484b3fdfc62?q=80&w=600&auto=format&fit=crop", 
      "https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?auto=format&fit=crop&w=600&q=80", 
      "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=600&q=80", 
      "https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=600&q=80", 
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final images = _getGalleryImages();
    return Scaffold(
      body: Stack(
        children: [
          Container(decoration: BoxDecoration(gradient: HotelTheme.bgGradient)),
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(
                expandedHeight: 320,
                pinned: true,
                stretch: true,
                backgroundColor: HotelTheme.backgroundDark,
                leading: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.4),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.4),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          transitionBuilder: (Widget child, Animation<double> animation) {
                            return ScaleTransition(scale: animation, child: child);
                          },
                          child: Icon(
                            _isFavorite ? Icons.favorite : Icons.favorite_border,
                            key: ValueKey<bool>(_isFavorite),
                            color: _isFavorite ? Colors.red : Colors.white,
                            size: 20,
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _isFavorite = !_isFavorite;
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [StretchMode.zoomBackground],
                  background: Stack(
                    children: [
                      Positioned.fill(
                        child: Hero(
                          tag: "room_img_${widget.room.id}",
                          child: PageView.builder(
                            controller: _pageController,
                            onPageChanged: (idx) {
                              setState(() {
                                _currentPage = idx;
                              });
                            },
                            itemCount: images.length,
                            itemBuilder: (context, index) {
                              return FadeInImage.assetNetwork(
                                placeholder: "assets/images/logo_no_tagline.png",
                                image: images[index],
                                fit: BoxFit.cover,
                                imageErrorBuilder: (context, error, stackTrace) => Container(
                                  color: Colors.black26,
                                  child: const Icon(Icons.hotel_outlined, color: Colors.white24, size: 60),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 20,
                        right: 20,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.65),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withOpacity(0.12)),
                          ),
                          child: Text(
                            "${_currentPage + 1} / ${images.length}",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              // Floating info title block
              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -40),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: GlassCard(
                      blur: 20,
                      radius: 22,
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (widget.room.pricePerNight > 400)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    margin: const EdgeInsets.only(bottom: 6),
                                    decoration: BoxDecoration(
                                      color: HotelTheme.primaryGold.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      "LUXURY SELECTION",
                                      style: TextStyle(
                                        color: HotelTheme.primaryGold,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ),
                                Text(
                                  widget.room.name,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Row(
                                      children: List.generate(5, (index) {
                                        return Icon(
                                          index < widget.room.rating.floor() ? Icons.star : Icons.star_border,
                                          color: HotelTheme.primaryGold,
                                          size: 14,
                                        );
                                      }),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      "${widget.room.rating} (${widget.room.reviewsCount} reviews)",
                                      style: TextStyle(color: HotelTheme.textSecondary, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                state.formatPrice(widget.room.pricePerNight),
                                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: HotelTheme.primaryGold),
                              ),
                              Text("/ night", style: TextStyle(color: HotelTheme.textSecondary, fontSize: 11)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              SliverPadding(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 120),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Description
                    Text(
                      "Description",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: HotelTheme.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.room.description,
                      style: TextStyle(color: HotelTheme.textSecondary, height: 1.5, fontSize: 14),
                    ),
                    const SizedBox(height: 24),
                    
                    // Stats configuration
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildDetailStatItem(Icons.people_outline, "Max Guests", "${widget.room.capacity} Person"),
                        _buildDetailStatItem(Icons.aspect_ratio, "Room Size", widget.room.size),
                        _buildDetailStatItem(Icons.king_bed_outlined, "Bed Config", widget.room.bedType),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Amenities
                    Text(
                      "Suite Amenities",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: HotelTheme.textPrimary),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.room.amenities.map((amenity) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.04),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white.withOpacity(0.05)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle_outline, color: HotelTheme.primaryGold, size: 14),
                              const SizedBox(width: 6),
                              Text(amenity, style: TextStyle(color: HotelTheme.textPrimary, fontSize: 12)),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ]),
                ),
              ),
            ],
          ),
          
          // Bottom Booking Panel
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: GlassCard(
                  blur: 20,
                  radius: 20,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text("Est. Total", style: TextStyle(color: HotelTheme.textSecondary, fontSize: 11)),
                          Text(
                            state.formatPrice(widget.room.pricePerNight),
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: HotelTheme.textPrimary),
                          ),
                          Text("Per night", style: TextStyle(color: HotelTheme.textMuted, fontSize: 10)),
                        ],
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: GoldButton(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => RoomBookingScreen(room: widget.room),
                              ),
                            );
                          },
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text("Book Suite Now"),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailStatItem(IconData icon, String title, String subtitle) {
    return Column(
      children: [
        Icon(icon, color: HotelTheme.primaryGold, size: 24),
        const SizedBox(height: 6),
        Text(title, style: TextStyle(color: HotelTheme.textSecondary, fontSize: 10)),
        const SizedBox(height: 2),
        Text(subtitle, style: TextStyle(color: HotelTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 12)),
      ],
    );
  }
}

// ==========================================
// 3. ROOM BOOKING SCREEN
// ==========================================
class RoomBookingScreen extends StatefulWidget {
  final Room room;

  const RoomBookingScreen({super.key, required this.room});

  @override
  State<RoomBookingScreen> createState() => _RoomBookingScreenState();
}

class _RoomBookingScreenState extends State<RoomBookingScreen> {
  DateTime _checkInDate = DateTime.now().add(const Duration(days: 1));
  DateTime _checkOutDate = DateTime.now().add(const Duration(days: 3));
  int _guests = 2;
  int _activeStep = 0; // 0: Stay, 1: Guests, 2: Payment
  bool _isLoading = false;

  bool _validateBooking() {
    if (_guests > widget.room.capacity) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Guest count exceeds room capacity of ${widget.room.capacity}'),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    }
    final nowMidnight = DateUtils.dateOnly(DateTime.now());
    final checkInMidnight = DateUtils.dateOnly(_checkInDate);
    if (checkInMidnight.isBefore(nowMidnight)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Check-in date cannot be in the past'),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    }
    if (_checkOutDate.isBefore(_checkInDate) || _checkOutDate.isAtSameMomentAs(_checkInDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Check-out date must be after check-in date'),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    }
    return true;
  }

  void _showBookingConfirmation(BuildContext context, AppState state) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: HotelTheme.backgroundDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text("Confirm Reservation", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text(
          "Are you sure you want to reserve ${widget.room.name} from ${_checkInDate.day} ${_getMonthName(_checkInDate.month)} to ${_checkOutDate.day} ${_getMonthName(_checkOutDate.month)}?",
          style: TextStyle(color: HotelTheme.textSecondary, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel", style: TextStyle(color: HotelTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: HotelTheme.primaryGold,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(context); // Close confirmation dialog
              _executeBooking(state);
            },
            child: const Text("Confirm", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _executeBooking(AppState state) async {
    if (!_validateBooking()) return;

    final double rate = widget.room.pricePerNight;
    final int numNights = _checkOutDate.difference(_checkInDate).inDays;
    final double totalPrice = rate * (numNights <= 0 ? 1 : numNights);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return CheckoutPaymentSheet(
          totalAmount: totalPrice,
          bookingType: 'room',
          onConfirm: ({
            required String ordererName,
            required String ordererPhone,
            required String ordererEmail,
            required String paymentMethod,
            required Map<String, dynamic> paymentDetails,
          }) async {
            setState(() => _isLoading = true);

            try {
              final reservation = state.bookRoom(widget.room, _checkInDate, _checkOutDate, _guests);

              if (!mounted) return;

              // Open Success modal overlay
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) {
                  return BookingSuccessDialog(
                    title: "Booking Success!",
                    subtitle: "Your stay has been successfully reserved.",
                    bookingType: 'room',
                    details: {
                      "Orderer": "$ordererName ($ordererPhone)",
                      "Room Tier": reservation.room.name,
                      "Check-In": "${reservation.checkIn.day}/${reservation.checkIn.month}/${reservation.checkIn.year}",
                      "Check-Out": "${reservation.checkOut.day}/${reservation.checkOut.month}/${reservation.checkOut.year}",
                      "Guests": "${reservation.guests} pax",
                      "Booking Ref": reservation.bookingReference,
                      "Payment": paymentMethod.toUpperCase(),
                      "Total Charged": state.formatPrice(reservation.totalPrice),
                    },
                    onViewBookings: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (context) => const MainNavigation(initialTab: 4)),
                        (route) => false,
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
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Booking failed: ${e.toString()}'),
                  backgroundColor: Colors.red,
                ),
              );
            } finally {
              if (mounted) {
                setState(() => _isLoading = false);
              }
            }
          },
        );
      },
    );
  }

  Future<void> _selectCheckIn(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _checkInDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: ColorScheme.dark(
            primary: HotelTheme.primaryGold,
            surface: HotelTheme.backgroundCards,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != _checkInDate) {
      setState(() {
        _checkInDate = picked;
        if (_checkOutDate.isBefore(_checkInDate) || _checkOutDate.isAtSameMomentAs(_checkInDate)) {
          _checkOutDate = _checkInDate.add(const Duration(days: 1));
        }
      });
    }
  }

  Future<void> _selectCheckOut(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _checkOutDate,
      firstDate: _checkInDate.add(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: ColorScheme.dark(
            primary: HotelTheme.primaryGold,
            surface: HotelTheme.backgroundCards,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != _checkOutDate) {
      setState(() {
        _checkOutDate = picked;
      });
    }
  }

  Widget _buildStepIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
      child: Row(
        children: [
          _buildStepNode(0, "1 Stay"),
          _buildStepLine(0),
          _buildStepNode(1, "2 Guests"),
          _buildStepLine(1),
          _buildStepNode(2, "3 Payment"),
        ],
      ),
    );
  }

  Widget _buildStepNode(int step, String label) {
    final isCompleted = _activeStep > step;
    final isActive = _activeStep == step;
    return Expanded(
      child: InteractiveCard(
        onTap: () {
          setState(() {
            _activeStep = step;
          });
        },
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: BoxDecoration(
                color: isActive
                    ? HotelTheme.primaryGold
                    : isCompleted
                        ? HotelTheme.primaryGold.withOpacity(0.15)
                        : Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isActive ? HotelTheme.primaryGold : Colors.white.withOpacity(0.08),
                  width: 1,
                ),
              ),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: isActive || isCompleted ? Colors.white : HotelTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepLine(int step) {
    final isCompleted = _activeStep > step;
    return Container(
      width: 16,
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: isCompleted ? HotelTheme.primaryGold : Colors.white.withOpacity(0.12),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final totalDays = _checkOutDate.difference(_checkInDate).inDays;
    final finalDays = totalDays <= 0 ? 1 : totalDays;
    final basePrice = widget.room.pricePerNight * finalDays;
    final taxCharge = basePrice * 0.12;
    final serviceCharge = 25.0;
    final grandTotal = basePrice + taxCharge + serviceCharge;

    return Scaffold(
      appBar: AppBar(
        title: const Text("RESERVATION CHECKOUT"),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          Container(decoration: BoxDecoration(gradient: HotelTheme.bgGradient)),
          SafeArea(
            child: Column(
              children: [
                _buildStepIndicator(),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_activeStep == 0) _buildStayStep(),
                        if (_activeStep == 1) _buildGuestsStep(),
                        if (_activeStep == 2) _buildPaymentStep(basePrice, taxCharge, serviceCharge, grandTotal, finalDays),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom Action Pane
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: GlassCard(
                  blur: 15,
                  radius: 20,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_activeStep > 0)
                        GoldButton(
                          onTap: () {
                            if (_isLoading) return;
                            setState(() {
                              _activeStep--;
                            });
                          },
                          child: const Icon(Icons.arrow_back, size: 20),
                        )
                      else
                        const SizedBox.shrink(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GoldButton(
                          onTap: () {
                            if (_isLoading) return;
                            if (_activeStep < 2) {
                              setState(() {
                                _activeStep++;
                              });
                            } else {
                              _showBookingConfirmation(context, state);
                            }
                          },
                          child: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(_activeStep == 2 ? "Confirm Reservation" : "Continue"),
                                    const SizedBox(width: 8),
                                    const Icon(Icons.arrow_forward, size: 18),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStayStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "STEP 1 OF 3",
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: HotelTheme.primaryGold, letterSpacing: 1.5),
        ),
        const SizedBox(height: 6),
        const Text(
          "Where are you staying?",
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        const SizedBox(height: 16),
        Container(
          height: 200,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            image: DecorationImage(
              image: NetworkImage(widget.room.imageUrl),
              fit: BoxFit.cover,
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                colors: [
                  Colors.black.withOpacity(0.8),
                  Colors.transparent,
                ],
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
              ),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Row(
                  children: const [
                    Icon(Icons.star, color: Colors.amber, size: 14),
                    Icon(Icons.star, color: Colors.amber, size: 14),
                    Icon(Icons.star, color: Colors.amber, size: 14),
                    Icon(Icons.star, color: Colors.amber, size: 14),
                    Icon(Icons.star, color: Colors.amber, size: 14),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  widget.room.name,
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
        Text(
          "WHEN?",
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: HotelTheme.primaryGold, letterSpacing: 1),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: InteractiveCard(
                onTap: () => _selectCheckIn(context),
                child: GlassCard(
                  blur: 5,
                  radius: 16,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Check-In", style: TextStyle(color: HotelTheme.textSecondary, fontSize: 11)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.calendar_today, size: 14, color: HotelTheme.primaryGold),
                          const SizedBox(width: 8),
                          Text(
                            "${_checkInDate.day} ${_getMonthName(_checkInDate.month)}",
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InteractiveCard(
                onTap: () => _selectCheckOut(context),
                child: GlassCard(
                  blur: 5,
                  radius: 16,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Check-Out", style: TextStyle(color: HotelTheme.textSecondary, fontSize: 11)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.calendar_today, size: 14, color: HotelTheme.primaryGold),
                          const SizedBox(width: 8),
                          Text(
                            "${_checkOutDate.day} ${_getMonthName(_checkOutDate.month)}",
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGuestsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "STEP 2 OF 3",
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: HotelTheme.primaryGold, letterSpacing: 1.5),
        ),
        const SizedBox(height: 6),
        const Text(
          "How many guests?",
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        const SizedBox(height: 24),
        GlassCard(
          blur: 10,
          radius: 22,
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(
                "Number of Guests",
                style: TextStyle(color: HotelTheme.textSecondary, fontSize: 14),
              ),
              const SizedBox(height: 16),
              Text(
                "$_guests",
                style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w900, color: Colors.white),
              ),
              Text(
                "Capacity limit: max ${widget.room.capacity} guests",
                style: TextStyle(color: HotelTheme.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: _guests > 1 ? () => setState(() => _guests--) : null,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.04),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withOpacity(0.1)),
                      ),
                      child: Icon(Icons.remove, color: _guests > 1 ? Colors.white : Colors.white24, size: 24),
                    ),
                  ),
                  const SizedBox(width: 40),
                  GestureDetector(
                    onTap: _guests < widget.room.capacity ? () => setState(() => _guests++) : null,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: HotelTheme.primaryGold.withOpacity(0.15),
                        shape: BoxShape.circle,
                        border: Border.all(color: HotelTheme.primaryGold.withOpacity(0.3)),
                      ),
                      child: Icon(Icons.add, color: HotelTheme.primaryGold, size: 24),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentStep(double basePrice, double taxCharge, double serviceCharge, double grandTotal, int finalDays) {
    final state = AppStateProvider.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "STEP 3 OF 3",
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: HotelTheme.primaryGold, letterSpacing: 1.5),
        ),
        const SizedBox(height: 6),
        const Text(
          "Review & pay",
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        const SizedBox(height: 20),
        GlassCard(
          blur: 10,
          radius: 22,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Resort Summary Header
              const Text(
                "RESORT STAY SUMMARY",
                style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.calendar_today, size: 14, color: HotelTheme.primaryGold),
                  const SizedBox(width: 8),
                  Text(
                    "${_checkInDate.day} ${_getMonthName(_checkInDate.month)} → ${_checkOutDate.day} ${_getMonthName(_checkOutDate.month)} ($finalDays nights)",
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.people_outline, size: 14, color: HotelTheme.primaryGold),
                  const SizedBox(width: 8),
                  Text(
                    "$_guests Guests Setup",
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const Divider(color: Colors.white12, height: 28),
              
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Room (${widget.room.name}) x $finalDays nights",
                    style: TextStyle(color: HotelTheme.textSecondary, fontSize: 14),
                  ),
                  Text(state.formatPrice(basePrice), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Taxes (12% standard hotel tax)", style: TextStyle(color: HotelTheme.textSecondary, fontSize: 14)),
                  Text(state.formatPrice(taxCharge), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Service Fee & Facility Charges", style: TextStyle(color: HotelTheme.textSecondary, fontSize: 14)),
                  Text(state.formatPrice(25.0), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              const Divider(color: Colors.white12, height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "TOTAL DUE NOW",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 0.5),
                  ),
                  Text(
                    state.formatPrice(grandTotal),
                    style: TextStyle(color: HotelTheme.primaryGold, fontWeight: FontWeight.w900, fontSize: 24),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _getMonthName(int month) {
    const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    if (month >= 1 && month <= 12) {
      return months[month - 1];
    }
    return "";
  }
}