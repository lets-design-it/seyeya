import 'dart:ui';
import 'package:flutter/material.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../state/app_state.dart';
import '../../models/room.dart';
import '../../models/food_item.dart';
import '../accommodation/accommodation_screens.dart';
import '../restaurant/restaurant_screens.dart';
import '../bookings/bookings_history_screen.dart';

// ============== STYLE CONSTANTS ==============
class HomeStyles {
  static final TextStyle sectionTitle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.5,
    color: HotelTheme.textPrimary,
  );

  static final TextStyle seeAllButton = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
    color: HotelTheme.primaryGold,
  );

  static final TextStyle subtitleText = TextStyle(
    color: HotelTheme.textSecondary.withOpacity(0.7),
    fontSize: 12,
    fontWeight: FontWeight.w500,
  );
}

// ============== ENHANCED GLASS CARD ==============
class EnhancedGlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsets padding;
  final Gradient? gradient;

  const EnhancedGlassCard({
    super.key,
    required this.child,
    this.radius = 22,
    this.blur = 20,
    this.padding = const EdgeInsets.all(16),
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: gradient ??
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.08),
                Colors.white.withOpacity(0.03),
              ],
            ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withOpacity(0.12),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: child,
        ),
      ),
    );
  }
}

// ============== ANIMATED CARD WRAPPER ==============
class AnimatedCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const AnimatedCard({super.key, required this.child, this.onTap});

  @override
  State<AnimatedCard> createState() => _AnimatedCardState();
}

class _AnimatedCardState extends State<AnimatedCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) {
        _controller.reverse();
        widget.onTap?.call();
      },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }
}

// ============== MAIN HOME SCREEN ==============
class HomeScreen extends StatelessWidget {
  final Function(int) onNavigateToTab;
  final VoidCallback? onNotificationsTap;

  const HomeScreen({
    super.key,
    required this.onNavigateToTab,
    this.onNotificationsTap,
  });

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final discoveries = state.menu.where((item) => item.rating >= 4.0).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF9FBFD),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: const Color(0xFFC8A95B),
          onRefresh: () async {
            await state.fetchMenu();
          },
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 80.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Header Stack with Overlap (Services cards)
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildHeaderSection(context, state),
                        const SizedBox(height: 60),
                      ],
                    ),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: _buildQuickServices(context),
                    ),
                  ],
                ),
                const SizedBox(height: 12), // Rhythm spacing matching overlap depth (70px + space)

                // 2. Stay of the Week Section
                _buildStayOfTheWeekSection(context, state),
                const SizedBox(height: 32),

                // 3. Special Offers
                _buildSpecialOffersSection(),
                const SizedBox(height: 32),

                // 4. Chef Recommendations
                _buildChefRecommendationsSection(context, discoveries),
                const SizedBox(height: 32),

                // 5. Popular Rooms
                _buildPopularRoomsSection(context, state),
                const SizedBox(height: 32),

                // 6. Recent Booking (if authenticated)
                _buildRecentBookingSection(context, state),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============== HEADER SECTION (WELCOME, STATS, SEARCH) ==============
  Widget _buildHeaderSection(BuildContext context, AppState state) {

  final hour = DateTime.now().hour;

  final timeGreeting = hour < 12
      ? "Good Morning,"
      : hour < 17
          ? "Good Afternoon,"
          : "Good Evening,";


  final displayName =
      state.isLoggedIn ? state.userProfile.name : "Neil";


  return Container(
    width: double.infinity,

    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          HotelTheme.primaryGold,
          const Color(0xffA77B36),
        ],
      ),

      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(36),
        bottomRight: Radius.circular(36),
      ),
    ),


    padding: const EdgeInsets.only(
      top: 105,
      bottom: 45,
    ),


    child: Stack(
      children: [


        // Watermark
        Positioned(
          right: -40,
          top: 0,
          child: Opacity(
            opacity: .06,
            child: Image.asset(
              "assets/images/logo_no_tagline.png",
              width: 220,
            ),
          ),
        ),



        Padding(
          padding:
              const EdgeInsets.symmetric(horizontal:24),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [


              Text(
                timeGreeting,
                style: TextStyle(
                  color:
                    Colors.white.withOpacity(.75),
                  fontSize:13,
                  fontWeight:
                    FontWeight.w500,
                ),
              ),


              const SizedBox(height:4),



              Text(
                displayName,
                style: const TextStyle(
                  color:Colors.white,
                  fontSize:32,
                  fontWeight:
                    FontWeight.w700,
                  letterSpacing:-.5,
                ),
              ),



              const SizedBox(height:4),



              Text(
                "Your luxury escape awaits.",
                style: TextStyle(
                  color:
                    Colors.white.withOpacity(.85),
                  fontSize:14,
                ),
              ),



              //const SizedBox(height:22),



              // Floating search
              //_buildSearchBar(),



            ],
          ),
        ),
      ],
    ),
  );
}

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withOpacity(0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, size: 20, color: Colors.white70),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                "Search rooms...",
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                "Search",
                style: TextStyle(
                  color: HotelTheme.primaryGold,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroStatistics() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStatCard("Bookings", "12"),
          _buildStatCard("Rewards", "580 pts"),
          _buildStatCard("Offers", "3"),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: GlassCard(
          blur: 15,
          radius: 16,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          gradient: LinearGradient(
            colors: [
              Colors.white.withOpacity(0.12),
              Colors.white.withOpacity(0.04),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============== QUICK SERVICES MODULE ==============
  Widget _buildQuickServices(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Row(
        children: [
          Expanded(
            child: _buildServiceCard(
              emoji: "🛏",
              title: "Accommodation",
              onTap: () => onNavigateToTab(1),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildServiceCard(
              emoji: "🍽",
              title: "Restaurant",
              onTap: () => onNavigateToTab(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildServiceCard(
              emoji: "🎉",
              title: "Conference",
              onTap: () => onNavigateToTab(3),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildServiceCard(
              emoji: "📅",
              title: "Bookings",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const BookingsHistoryScreen()),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServiceCard({
    required String emoji,
    required String title,
    required VoidCallback onTap,
  }) {
    return AnimatedCard(
      onTap: onTap,
      child: Container(
        height: 90,
        decoration: BoxDecoration(
          color: HotelTheme.backgroundCards,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.black.withOpacity(0.06)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              emoji,
              style: const TextStyle(fontSize: 28),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: HotelTheme.textPrimary,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ============== STAY OF THE WEEK ==============
  Widget _buildStayOfTheWeekSection(BuildContext context, AppState state) {
    final rooms = state.rooms;
    if (rooms.isEmpty) return const SizedBox.shrink();
    final mainRoom = rooms.first;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Stay of the Week",
                style: HomeStyles.sectionTitle,
              ),
              InkWell(
                onTap: () => onNavigateToTab(1),
                child: const Text(
                  "See More →",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFC8A95B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildFeaturedRoomCard(context, mainRoom),
        ],
      ),
    );
  }

  Widget _buildFeaturedRoomCard(BuildContext context, Room room) {
    final state = AppStateProvider.of(context);
    return AnimatedCard(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => RoomDetailScreen(room: room)),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: HotelTheme.backgroundCards,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.black.withOpacity(0.06)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                  child: Image.network(
                    room.imageUrl,
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: HotelTheme.primaryGold,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      "Luxury Pick",
                      style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.favorite, color: HotelTheme.primaryGold, size: 16),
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
                    children: const [
                      Icon(Icons.star, color: Colors.amber, size: 14),
                      Icon(Icons.star, color: Colors.amber, size: 14),
                      Icon(Icons.star, color: Colors.amber, size: 14),
                      Icon(Icons.star, color: Colors.amber, size: 14),
                      Icon(Icons.star, color: Colors.amber, size: 14),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    room.name,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: HotelTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    room.bedType.split(" ").take(2).join(" "),
                    style: TextStyle(color: HotelTheme.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "${state.formatPrice(room.pricePerNight)} / night",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: HotelTheme.primaryGold,
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            "Book Now",
                            style: TextStyle(
                              color: HotelTheme.primaryGold,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.arrow_forward, color: HotelTheme.primaryGold, size: 16),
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

  // ============== SPECIAL OFFERS ==============
  Widget _buildSpecialOffersSection() {
    final List<Map<String, String>> offers = [
      {
        "title": "Savannah Romance",
        "desc": "15% off Couples Private Dining",
        "img": "https://images.unsplash.com/photo-1544025162-d76694265947?q=80&w=300&auto=format&fit=crop"
      },
      {
        "title": "Weekend Retreat",
        "desc": "Stay 3 Nights, Pay for 2",
        "img": "https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=300&q=80"
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Text(
            "Special Offers",
            style: HomeStyles.sectionTitle,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 140,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            itemCount: offers.length,
            itemBuilder: (context, index) {
              final offer = offers[index];
              return Container(
                width: 260,
                margin: const EdgeInsets.symmetric(horizontal: 8.0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  image: DecorationImage(
                    image: NetworkImage(offer["img"]!),
                    fit: BoxFit.cover,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withOpacity(0.75),
                        Colors.black.withOpacity(0.15),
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
                        offer["title"]!,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        offer["desc"]!,
                        style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 12),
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

  // ============== CHEF RECOMMENDATIONS (DINE DISCOVERIES) ==============
  Widget _buildChefRecommendationsSection(BuildContext context, List<FoodItem> items) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Chef Recommendations",
                    style: HomeStyles.sectionTitle,
                  ),
                  InkWell(
                    onTap: () => onNavigateToTab(2),
                    child: const Text(
                      "Explore →",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFC8A95B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                "Chef recommendations curated for you",
                style: TextStyle(
                  fontSize: 12,
                  color: HotelTheme.textSecondary.withOpacity(0.7),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 180,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            itemCount: items.length > 5 ? 5 : items.length,
            itemBuilder: (context, index) {
              final state = AppStateProvider.of(context);
              final food = items[index];
              return Container(
                width: 160,
                margin: const EdgeInsets.symmetric(horizontal: 8.0),
                child: AnimatedCard(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => FoodDetailScreen(foodItem: food)),
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Image.network(
                            food.imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: Colors.white.withOpacity(0.05),
                                child: Center(
                                  child: Icon(
                                    Icons.restaurant_menu_outlined,
                                    color: HotelTheme.primaryGold,
                                    size: 32,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.black.withOpacity(0.75),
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
                                Row(
                                  children: const [
                                    Icon(Icons.star, color: Colors.amber, size: 10),
                                    Icon(Icons.star, color: Colors.amber, size: 10),
                                    Icon(Icons.star, color: Colors.amber, size: 10),
                                    Icon(Icons.star, color: Colors.amber, size: 10),
                                    Icon(Icons.star, color: Colors.amber, size: 10),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  food.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  state.formatPrice(food.price),
                                  style: TextStyle(
                                    color: HotelTheme.primaryGold,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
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

  // ============== POPULAR ROOMS ==============
  Widget _buildPopularRoomsSection(BuildContext context, AppState state) {
    final rooms = state.rooms;
    if (rooms.isEmpty) return const SizedBox.shrink();
    final List<Room> otherRooms = rooms.skip(1).take(4).toList();
    if (otherRooms.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Popular Rooms",
                    style: HomeStyles.sectionTitle,
                  ),
                  InkWell(
                    onTap: () => onNavigateToTab(1),
                    child: const Text(
                      "Explore →",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFC8A95B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                "Top-rated stays by our guests",
                style: TextStyle(
                  fontSize: 12,
                  color: HotelTheme.textSecondary.withOpacity(0.7),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 180,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            itemCount: otherRooms.length,
            itemBuilder: (context, index) {
              final room = otherRooms[index];
              return Container(
                width: 150,
                margin: const EdgeInsets.symmetric(horizontal: 8.0),
                child: AnimatedCard(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => RoomDetailScreen(room: room)),
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      image: DecorationImage(
                        image: NetworkImage(room.imageUrl),
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withOpacity(0.75),
                            Colors.black.withOpacity(0.15),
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
                          Row(
                            children: const [
                              Icon(Icons.star, color: Colors.amber, size: 10),
                              SizedBox(width: 4),
                              Text(
                                "5.0",
                                style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            room.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "${state.formatPrice(room.pricePerNight)} / night",
                            style: TextStyle(
                              color: HotelTheme.primaryGold,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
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

  // ============== RECENT BOOKING (AUTHENTICATED ONLY) ==============
  Widget _buildRecentBookingSection(BuildContext context, AppState state) {
    if (!state.isLoggedIn) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Recent Booking",
            style: HomeStyles.sectionTitle,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: HotelTheme.backgroundCards,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.black.withOpacity(0.06)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: HotelTheme.primaryGold.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.bookmark_added_outlined, color: HotelTheme.primaryGold, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Luxury Savannah Suite",
                        style: TextStyle(color: HotelTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Check-in: Tomorrow, 2:00 PM",
                        style: TextStyle(color: HotelTheme.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const BookingsHistoryScreen()),
                    );
                  },
                  child: Icon(Icons.arrow_forward_ios, color: HotelTheme.primaryGold, size: 16),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}