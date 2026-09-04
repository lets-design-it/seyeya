import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/hotel_theme.dart';
import '../widgets/glass_widgets.dart';
import '../state/app_state.dart';
import 'home/home_screen.dart';
import 'accommodation/accommodation_screens.dart';
import 'restaurant/restaurant_screens.dart';
import 'conference/conference_screens.dart';
import 'events/events_screen.dart';
import 'profile/profile_screen.dart';



// ============================================================================
// MAIN NAVIGATION SHELL
// ============================================================================
class MainNavigation extends StatefulWidget {
  final int initialTab;
  const MainNavigation({super.key, this.initialTab = 0});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppStateProvider.of(context).fetchMenu();
    });
  }

  void setTab(int index) {
    HapticFeedback.selectionClick();
    setState(() {
      _currentIndex = index;
    });
  }

  void _showNotificationsBottomSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: LuxuryTheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.notifications_active_rounded, color: LuxuryTheme.primaryGold, size: 22),
                        SizedBox(width: 10),
                        Text(
                          "Resort Notifications",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: LuxuryTheme.primaryGold.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        "3 UNREAD",
                        style: TextStyle(
                          color: LuxuryTheme.primaryGold,
                          fontWeight: FontWeight.bold,
                          fontSize: 9,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(color: Colors.white10, height: 1),
                const SizedBox(height: 12),
                _buildNotificationItem(
                  "Exclusive Member Privilege",
                  "Enjoy 15% off at the Royal Wellness Spa today with your current suite reservation.",
                  "Today • 10:40 AM",
                  true,
                  Icons.spa_rounded,
                ),
                const SizedBox(height: 10),
                _buildNotificationItem(
                  "Kitchen Order In Progress",
                  "Your gourmet room service selection is being prepared by our executive chef.",
                  "Today • 09:15 AM",
                  false,
                  Icons.restaurant_rounded,
                ),
                const SizedBox(height: 10),
                _buildNotificationItem(
                  "Welcome to Seyeya",
                  "We are delighted to host your stay. Reach out to the concierge desk anytime.",
                  "Yesterday • 14:20 PM",
                  false,
                  Icons.hotel_class_rounded,
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNotificationItem(String title, String desc, String time, bool isUnread, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxuryTheme.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isUnread ? LuxuryTheme.primaryGold.withOpacity(0.35) : LuxuryTheme.borderLight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isUnread ? LuxuryTheme.primaryGold.withOpacity(0.15) : Colors.white.withOpacity(0.04),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: isUnread ? LuxuryTheme.primaryGold : LuxuryTheme.textMuted, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      time,
                      style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 10),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11, height: 1.4),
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

    final screens = [
      HomeScreen(
        onNavigateToTab: setTab,
        onNotificationsTap: () => _showNotificationsBottomSheet(context),
      ),
      const RoomsListScreen(),
      const RestaurantMenuScreen(),
      const EventsScreen(),
      const ConferenceListScreen(),
      const ProfileScreen(),
    ];

    final safeIndex = (_currentIndex >= 0 && _currentIndex < screens.length) ? _currentIndex : 0;

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      extendBody: true,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        transitionBuilder: (child, animation) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: child,
          );
        },
        child: KeyedSubtree(
          key: ValueKey<int>(safeIndex),
          child: screens[safeIndex],
        ),
      ),
      bottomNavigationBar: _buildLuxuryFloatingNavBar(state),
    );
  }

  // --- FLOATING FROSTED GLASS NAVIGATION DOCK ---
  Widget _buildLuxuryFloatingNavBar(AppState state) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, right: 10, bottom: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(36),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 70,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface.withOpacity(0.85),
              borderRadius: BorderRadius.circular(36),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.4),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(0, Icons.home_outlined, Icons.home_rounded, "Home"),
                _buildNavItem(1, Icons.king_bed_outlined, Icons.king_bed_rounded, "Suites"),
                _buildNavItem(2, Icons.restaurant_outlined, Icons.restaurant_rounded, "Dining", badgeCount: state.cartCount),
                _buildNavItem(3, Icons.event_available_outlined, Icons.event_available_rounded, "Events"),
                _buildNavItem(4, Icons.business_center_outlined, Icons.business_center_rounded, "Halls"),
                _buildNavItem(5, Icons.person_outline_rounded, Icons.person_rounded, "Account"),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData outlineIcon, IconData filledIcon, String label, {int badgeCount = 0}) {
    final isSelected = _currentIndex == index;
    final activeColor = LuxuryTheme.primaryGold;
    final inactiveColor = LuxuryTheme.textMuted;

    return GestureDetector(
      onTap: () => setTab(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          vertical: 8.0,
          horizontal: isSelected ? 10.0 : 4.0,
        ),
        decoration: BoxDecoration(
          color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  isSelected ? filledIcon : outlineIcon,
                  color: isSelected ? activeColor : inactiveColor,
                  size: 22,
                ),
                if (badgeCount > 0)
                  Positioned(
                    right: -6,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: LuxuryTheme.accentEmerald,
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
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: activeColor,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}