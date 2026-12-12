import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/hotel_theme.dart';
import '../state/app_state.dart';
import 'home/home_screen.dart';
import 'accommodation/accommodation_screens.dart';
import 'restaurant/restaurant_screens.dart';
import 'conference/conference_screens.dart';
import 'events/events_screen.dart';



import '../widgets/notification_center_sheet.dart';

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
      if (!mounted) return;
      final state = AppStateProvider.of(context);
      if (state.menu.isEmpty && !state.isLoadingMenu) {
        state.fetchMenu(showLoadingSpinner: false);
      }
    });
  }

  void setTab(int index) {
    HapticFeedback.selectionClick();
    setState(() {
      _currentIndex = index;
    });
  }

  void _showNotificationsBottomSheet(BuildContext context) {
    NotificationCenterSheet.show(context, onNavigateToTab: setTab);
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
                _buildNavItem(4, Icons.business_center_outlined, Icons.business_center_rounded, "Conference"),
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