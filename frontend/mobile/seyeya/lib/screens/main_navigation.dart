import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/hotel_theme.dart';
import '../widgets/glass_widgets.dart';
import '../state/app_state.dart';
import 'home/home_screen.dart';
import 'accommodation/accommodation_screens.dart';
import 'restaurant/restaurant_screens.dart';
import 'conference/conference_screens.dart';
import 'profile/profile_screen.dart';

class MainNavigation extends StatefulWidget {
  final int initialTab;
  const MainNavigation({super.key, this.initialTab = 0});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  late int _currentIndex;
  List<Widget>? _screens;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppStateProvider.of(context).fetchMenu();
    });
  }

  void setTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _showNotificationsBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return GlassCard(
          blur: 35,
          radius: 36,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 50,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Icon(Icons.notifications, color: HotelTheme.primaryGold),
                    const SizedBox(width: 10),
                    const Text(
                      "Notifications",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  "3 unread messages",
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Divider(
                  color: Colors.white.withOpacity(.08),
                  thickness: 1,
                ),
                const SizedBox(height: 8),
                _buildNotificationItem(
                  "Exclusive Offer",
                  "Enjoy 15% off at the Royal Spa & Wellness Center today with your suite reservation.",
                  "Today • 10:40 AM",
                  true,
                ),
                const SizedBox(height: 12),
                _buildNotificationItem(
                  "Dining Order Status",
                  "Your order has been received by the kitchen and is being custom-crafted by our gourmet chef.",
                  "Today • 09:15 AM",
                  false,
                ),
                const SizedBox(height: 12),
                _buildNotificationItem(
                  "Welcome to Seyeya",
                  "We are thrilled to host you at the Seyeya Royal Grand. Let us know if we can enhance your stay.",
                  "Yesterday • 14:20 PM",
                  false,
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNotificationItem(String title, String desc, String time, bool isUnread) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(.06)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 4),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isUnread ? HotelTheme.primaryGold : Colors.transparent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    Text(
                      time,
                      style: TextStyle(color: HotelTheme.textMuted, fontSize: 10),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  desc,
                  style: TextStyle(color: HotelTheme.textSecondary, fontSize: 11, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    _screens ??= [
      HomeScreen(
        onNavigateToTab: setTab,
        onNotificationsTap: () => _showNotificationsBottomSheet(context),
      ),
      const RoomsListScreen(),
      const RestaurantMenuScreen(),
      const ConferenceListScreen(),
      const ProfileScreen(),
    ];

    return Container(
      decoration: BoxDecoration(
        gradient: HotelTheme.bgGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        appBar: (_currentIndex == 0 || _currentIndex == 1 || _currentIndex == 2 || _currentIndex == 3)
            ? null
            : AppBar(
                backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 78,
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15.0, sigmaY: 15.0),
              child: Container(
                decoration: BoxDecoration(
                  color: HotelTheme.backgroundDark.withOpacity(.45),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.white.withOpacity(.08),
                      width: 1.0,
                    ),
                  ),
                ),
              ),
            ),
          ),
          title: Image.asset(
            'assets/images/logo_no_tagline.png',
            height: 40,
            fit: BoxFit.contain,
          ),
          centerTitle: false,
          actions: [
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InteractiveCard(
                    onTap: () => _showNotificationsBottomSheet(context),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const Icon(
                          Icons.notifications_outlined,
                          color: Colors.white,
                          size: 26,
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Color(0xFFE15252),
                              shape: BoxShape.circle,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 8,
                              minHeight: 8,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  InteractiveCard(
                    onTap: () {
                      setState(() {
                        _currentIndex = 4; // Navigate to account tab
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 16),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: HotelTheme.primaryGold.withOpacity(.55), width: 1),
                      ),
                      child: ClipOval(
                        child: Image.network(
                          state.userProfile.profilePicUrl,
                          width: 42,
                          height: 42,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              width: 42,
                              height: 42,
                              color: HotelTheme.backgroundCards,
                              child: Icon(Icons.person, color: HotelTheme.primaryGold, size: 20),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          transitionBuilder: (child, animation) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(.08, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
          child: KeyedSubtree(
            key: ValueKey<int>(_currentIndex),
            child: _screens![_currentIndex],
          ),
        ),
        bottomNavigationBar: Padding(
          padding: const EdgeInsets.only(left: 18, right: 18, bottom: 22),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(35),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: 20,
                sigmaY: 20,
              ),
              child: Container(
                height: 72,
                decoration: BoxDecoration(
                  color: HotelTheme.backgroundCards.withOpacity(.75),
                  borderRadius: BorderRadius.circular(35),
                  border: Border.all(
                    color: Colors.white.withOpacity(.12),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.25),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavItem(0, Icons.home_outlined, Icons.home, "Home"),
                    _buildNavItem(1, Icons.meeting_room_outlined, Icons.meeting_room, "Rooms"),
                    _buildNavItem(2, Icons.restaurant_outlined, Icons.restaurant, "Dining", badgeCount: state.cartCount),
                    _buildNavItem(3, Icons.business_outlined, Icons.business, "Meetings"),
                    _buildNavItem(4, Icons.person_outline, Icons.person, "Account"),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData outlineIcon, IconData filledIcon, String label, {int badgeCount = 0}) {
    final isSelected = _currentIndex == index;
    final activeColor = HotelTheme.primaryGold;
    final inactiveColor = HotelTheme.textSecondary;

    return InteractiveCard(
      scaleFactor: 0.9,
      onTap: () {
        setState(() {
          _currentIndex = index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          vertical: 8.0,
          horizontal: isSelected ? 16.0 : 10.0,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? HotelTheme.primaryGold.withOpacity(.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  isSelected ? filledIcon : outlineIcon,
                  color: isSelected ? activeColor : inactiveColor,
                  size: 24,
                ),
                if (badgeCount > 0)
                  Positioned(
                    right: -6,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Color(0xFFD94F4F),
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        badgeCount > 9 ? '9+' : '$badgeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                child: Text(
                  label,
                  style: TextStyle(
                    color: activeColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}