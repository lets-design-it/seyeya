import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/hotel_theme.dart';
import '../../state/app_state.dart';
import '../../models/room.dart';
import '../accommodation/accommodation_screens.dart';
import '../restaurant/restaurant_screens.dart';
import '../bookings/bookings_history_screen.dart';
import '../profile/profile_screen.dart';
import '../../widgets/luxury_notification_button.dart';



// ============================================================================
// REDESIGNED LUXURY HOME SCREEN
// ============================================================================
class HomeScreen extends StatefulWidget {
  final Function(int) onNavigateToTab;
  final VoidCallback? onNotificationsTap;

  const HomeScreen({
    super.key,
    required this.onNavigateToTab,
    this.onNotificationsTap,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  int _activeOfferIndex = 0;
  Set<String>? _bookmarkedOffers;
  Set<String>? _favoriteRooms;

  final PageController _pageController = PageController(viewportFraction: 0.88);
  final ScrollController _scrollController = ScrollController();
  Timer? _autoSlideTimer;

  AnimationController? _fadeController;
  Animation<double>? _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController!,
      curve: Curves.easeOut,
    );
    _fadeController!.forward();
    _startAutoSlideTimer();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = AppStateProvider.of(context);
      if (state.rooms.isEmpty && !state.isLoadingRooms) {
        state.fetchRooms(showLoadingSpinner: false);
      }
      if (state.menu.isEmpty && !state.isLoadingMenu) {
        state.fetchMenu(showLoadingSpinner: false);
      }
      if (state.conferenceHalls.isEmpty && !state.isLoadingConference) {
        state.fetchConferenceData(showLoadingSpinner: false);
      }
    });
  }

  void _startAutoSlideTimer() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_pageController.hasClients) {
        final nextPage = (_activeOfferIndex + 1) % 2;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _pageController.dispose();
    _scrollController.dispose();
    _fadeController?.dispose();
    super.dispose();
  }

  bool _isOfferBookmarked(String id) => _bookmarkedOffers?.contains(id) ?? false;
  bool _isRoomFavorite(String id) => _favoriteRooms?.contains(id) ?? false;

  void _toggleBookmark(String id) {
    HapticFeedback.lightImpact();
    setState(() {
      _bookmarkedOffers ??= <String>{};
      if (_bookmarkedOffers!.contains(id)) {
        _bookmarkedOffers!.remove(id);
      } else {
        _bookmarkedOffers!.add(id);
      }
    });
  }

  void _toggleFavoriteRoom(String id) {
    HapticFeedback.lightImpact();
    setState(() {
      _favoriteRooms ??= <String>{};
      if (_favoriteRooms!.contains(id)) {
        _favoriteRooms!.remove(id);
      } else {
        _favoriteRooms!.add(id);
      }
    });
  }

  void _shareContent(BuildContext context, String title, String url) {
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Shared $title! Link copied to clipboard."),
        backgroundColor: LuxuryTheme.primaryGold,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showWifiModal(BuildContext context) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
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
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: LuxuryTheme.primaryGold.withOpacity(0.15), shape: BoxShape.circle),
                  child: const Icon(Icons.wifi_rounded, color: LuxuryTheme.primaryGold, size: 22),
                ),
                const SizedBox(width: 12),
                const Text("Resort High-Speed Wi-Fi", style: LuxuryTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 16),
            _buildInfoRow("Network (SSID)", "Seyeya_Resort_Guest"),
            const SizedBox(height: 8),
            _buildInfoRow("Password", "LuxurySafari2026"),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () {
                  Clipboard.setData(const ClipboardData(text: "LuxurySafari2026"));
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Wi-Fi Password copied to clipboard!"),
                      backgroundColor: LuxuryTheme.accentEmerald,
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text("Copy Password", style: TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: LuxuryTheme.primaryGold,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 13)),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      body: RefreshIndicator(
        color: LuxuryTheme.primaryGold,
        backgroundColor: LuxuryTheme.surface,
        onRefresh: () async {
          HapticFeedback.mediumImpact();
          await Future.wait([
            state.fetchRooms(),
            state.fetchMenu(),
            state.fetchConferenceData(showLoadingSpinner: false),
          ]);
        },
        child: FadeTransition(
          opacity: _fadeAnimation!,
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: const EdgeInsets.only(bottom: 120.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. IMMERSIVE EDITORIAL HERO (NO SEARCH BAR, NO RESORT TITLE)
                _buildEditorialHero(context, state),

                // 2. CONCIERGE QUICK ACTION DOCK
                // _buildConciergeDock(context),

                // const SizedBox(height: 24),

                // 4. BESPOKE SERVICE GATEWAYS
                _buildServiceGateways(context, state),

                const SizedBox(height: 28),

                // 3. CURATED EXPERIENCES & FLASH OFFERS
                _buildExclusiveOffersSection(context),

                const SizedBox(height: 28),

                
                // 5. SIGNATURE SUITES SPOTLIGHT
                _buildSignatureSuitesSection(context, state),

                const SizedBox(height: 28),

                // 6. GOURMET DINING PREVIEW
                _buildGourmetDiningSection(context, state),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ================= 1. IMMERSIVE EDITORIAL HERO =================
  // Widget _buildEditorialHero(BuildContext context, AppState state) {
  //   final hour = DateTime.now().hour;
  //   final timeGreeting = hour < 12 ? "Good morning" : (hour < 17 ? "Good afternoon" : "Good evening");
  //   final guestName = state.isLoggedIn ? state.userProfile.name : "Valued Guest";
  //   final topInset = MediaQuery.of(context).padding.top;

  //   return SizedBox(
  //     height: 340,
  //     width: double.infinity,
  //     child: Stack(
  //       children: [
  //         // Background Imagery
  //         Positioned.fill(
  //           child: Image.network(
  //             "https://images.unsplash.com/photo-1542314831-068cd1dbfeeb?auto=format&fit=crop&w=1200&q=80",
  //             fit: BoxFit.cover,
  //           ),
  //         ),

  //         // Vignette Dark Gradient Overlay
  //         Positioned.fill(
  //           child: Container(
  //             decoration: BoxDecoration(
  //               gradient: LinearGradient(
  //                 begin: Alignment.topCenter,
  //                 end: Alignment.bottomCenter,
  //                 colors: [
  //                   Colors.black.withOpacity(0.55),
  //                   Colors.transparent,
  //                   LuxuryTheme.background.withOpacity(0.9),
  //                   LuxuryTheme.background,
  //                 ],
  //                 stops: const [0.0, 0.35, 0.8, 1.0],
  //               ),
  //             ),
  //           ),
  //         ),

  //         // Top Action Header (Logo, Profile, Notifications)
  //         Positioned(
  //           top: topInset + 10,
  //           left: 20,
  //           right: 20,
  //           child: Row(
  //             mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //             children: [
  //               // Frosted Floating Brand Emblem
  //               Container(
  //                 padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
  //                 decoration: BoxDecoration(
  //                   color: Colors.black.withOpacity(0.45),
  //                   borderRadius: BorderRadius.circular(20),
  //                   border: Border.all(color: Colors.white.withOpacity(0.15)),
  //                   boxShadow: [
  //                     BoxShadow(
  //                       color: Colors.black.withOpacity(0.2),
  //                       blurRadius: 10,
  //                       offset: const Offset(0, 2),
  //                     ),
  //                   ],
  //                 ),
  //                 child: Row(
  //                   mainAxisSize: MainAxisSize.min,
  //                   children: [
  //                     Image.asset(
  //                       'assets/images/logo_no_tagline.png',
  //                       height: 28,
  //                       fit: BoxFit.contain,
  //                       errorBuilder: (_, __, ___) => const Icon(
  //                         Icons.spa_rounded,
  //                         color: LuxuryTheme.primaryGold,
  //                         size: 22,
  //                       ),
  //                     ),
  //                     const SizedBox(width: 8),
  //                     const Text(
  //                       "SEYEYA",
  //                       style: TextStyle(
  //                         color: Colors.white,
  //                         fontSize: 13,
  //                         fontWeight: FontWeight.w800,
  //                         letterSpacing: 2.0,
  //                       ),
  //                     ),
  //                   ],
  //                 ),
  //               ),

  //               // Profile & Notification Controls
  //               Row(
  //                 children: [
  //                   GestureDetector(
  //                     onTap: () {
  //                       HapticFeedback.lightImpact();
  //                       widget.onNavigateToTab(4);
  //                     },
  //                     child: Container(
  //                       width: 38,
  //                       height: 38,
  //                       decoration: BoxDecoration(
  //                         shape: BoxShape.circle,
  //                         border: Border.all(color: LuxuryTheme.primaryGold, width: 1.5),
  //                       ),
  //                       child: ClipOval(
  //                         child: Image.network(
  //                           state.userProfile.profilePicUrl,
  //                           fit: BoxFit.cover,
  //                           errorBuilder: (_, __, ___) => Container(
  //                             color: LuxuryTheme.surface,
  //                             child: const Icon(Icons.person, color: Colors.white, size: 20),
  //                           ),
  //                         ),
  //                       ),
  //                     ),
  //                   ),
  //                   const SizedBox(width: 10),
  //                   GestureDetector(
  //                     onTap: () {
  //                       HapticFeedback.lightImpact();
  //                       if (widget.onNotificationsTap != null) widget.onNotificationsTap!();
  //                     },
  //                     child: Container(
  //                       width: 38,
  //                       height: 38,
  //                       decoration: BoxDecoration(
  //                         color: Colors.black.withOpacity(0.4),
  //                         borderRadius: BorderRadius.circular(12),
  //                         border: Border.all(color: LuxuryTheme.borderLight),
  //                       ),
  //                       child: Stack(
  //                         alignment: Alignment.center,
  //                         children: [
  //                           const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 20),
  //                           Positioned(
  //                             top: 8,
  //                             right: 8,
  //                             child: Container(
  //                               width: 6,
  //                               height: 6,
  //                               decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
  //                             ),
  //                           ),
  //                         ],
  //                       ),
  //                     ),
  //                   ),
  //                 ],
  //               ),
  //             ],
  //           ),
  //         ),

  //         // Guest Greeting & Status (Bottom of Hero)
  //         Positioned(
  //           left: 20,
  //           right: 20,
  //           bottom: 12,
  //           child: Column(
  //             crossAxisAlignment: CrossAxisAlignment.start,
  //             children: [
  //               Container(
  //                 padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  //                 decoration: BoxDecoration(
  //                   color: Colors.black.withOpacity(0.55),
  //                   borderRadius: BorderRadius.circular(12),
  //                   border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.4)),
  //                 ),
  //                 child: Row(
  //                   mainAxisSize: MainAxisSize.min,
  //                   children: const [
  //                     Icon(Icons.stars_rounded, color: LuxuryTheme.primaryGold, size: 14),
  //                     SizedBox(width: 5),
  //                     Text(
  //                       "GOLD VIP MEMBER • 580 PTS",
  //                       style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
  //                     ),
  //                   ],
  //                 ),
  //               ),
  //               const SizedBox(height: 8),
  //               Text(
  //                 "$timeGreeting,\n$guestName",
  //                 style: const TextStyle(
  //                   color: Colors.white,
  //                   fontSize: 26,
  //                   fontWeight: FontWeight.bold,
  //                   letterSpacing: -0.5,
  //                   height: 1.15,
  //                 ),
  //               ),
  //             ],
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  // }
  Widget _buildAvatarBadge(String name) {
    final initials = name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).map((s) => s[0]).take(2).join().toUpperCase();
    return Container(
      color: LuxuryTheme.surface,
      child: Center(
        child: initials.isNotEmpty
            ? Text(
                initials,
                style: const TextStyle(
                  color: LuxuryTheme.primaryGold,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              )
            : const Icon(Icons.person, color: LuxuryTheme.primaryGold, size: 16),
      ),
    );
  }

  // ================= 1. IMMERSIVE EDITORIAL HERO WITH GLASS HEADER =================
  Widget _buildEditorialHero(BuildContext context, AppState state) {
  final hour = DateTime.now().hour;
  final timeGreeting = hour < 12 ? "Good morning" : (hour < 17 ? "Good afternoon" : "Good evening");
  final guestName = state.isLoggedIn ? state.userProfile.name : "Valued Guest";
  final topInset = MediaQuery.of(context).padding.top;

  return SizedBox(
    height: 320,
    width: double.infinity,
    child: Stack(
      children: [
        // Background Imagery
        Positioned.fill(
          child: Image.network(
            "https://images.unsplash.com/photo-1542314831-068cd1dbfeeb?auto=format&fit=crop&w=1200&q=80",
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(color: LuxuryTheme.surface),
          ),
        ),

        // Vignette Dark Gradient Overlay
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.7), // Darker top for header visibility
                  Colors.transparent,
                  LuxuryTheme.background.withOpacity(0.9),
                  LuxuryTheme.background,
                ],
                stops: const [0.0, 0.3, 0.7, 1.0],
              ),
            ),
          ),
        ),

        // GLASS HEADER WITH LOGO (NEW)
        Positioned(
          top: topInset + 10,
          left: 20,
          right: 20,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.15)),
                ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // LOGO PROMINENTLY DISPLAYED
                Row(
                  children: [
                    Image.asset(
                      'assets/images/logo_no_tagline.png',
                      height: 32,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.spa_rounded, 
                        color: LuxuryTheme.primaryGold, 
                        size: 28
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      "SEYEYA COURTS",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    // Profile Avatar
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const ProfileScreen()),
                        );
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: LuxuryTheme.primaryGold, width: 1.5),
                          color: LuxuryTheme.surface,
                        ),
                        child: ClipOval(
                          child: (state.userProfile.profilePicUrl.isNotEmpty && state.userProfile.profilePicUrl.startsWith('http'))
                              ? Image.network(
                                  state.userProfile.profilePicUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => _buildAvatarBadge(guestName),
                                )
                              : _buildAvatarBadge(guestName),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Notification Button
                    LuxuryNotificationButton(
                      size: 34,
                      iconSize: 18,
                      onTap: widget.onNotificationsTap,
                      onNavigateToTab: widget.onNavigateToTab,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),

        // Guest Greeting & Status (Bottom of Hero)
        Positioned(
          left: 20,
          right: 20,
          bottom: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Container(
              //   padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              //   decoration: BoxDecoration(
              //     color: Colors.black.withOpacity(0.55),
              //     borderRadius: BorderRadius.circular(12),
              //     border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.4)),
              //   ),
              //   child: Row(
              //     mainAxisSize: MainAxisSize.min,
              //     children: const [
              //       Icon(Icons.stars_rounded, color: LuxuryTheme.primaryGold, size: 14),
              //       SizedBox(width: 5),
              //       Text(
              //         "GOLD VIP MEMBER • 580 PTS",
              //         style: TextStyle(
              //           color: LuxuryTheme.primaryGold, 
              //           fontSize: 10, 
              //           fontWeight: FontWeight.bold, 
              //           letterSpacing: 0.5
              //         ),
              //       ),
              //     ],
              //   ),
              // ),
              // const SizedBox(height: 8),
              Text(
                "$timeGreeting, $guestName",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

  // ================= 2. CONCIERGE QUICK ACTION DOCK =================
  Widget _buildConciergeDock(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: LuxuryTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildDockItem(
            icon: Icons.wifi_rounded,
            label: "Wi-Fi Access",
            onTap: () => _showWifiModal(context),
          ),
          _buildDockItem(
            icon: Icons.key_rounded,
            label: "Digital Key",
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BookingsHistoryScreen()),
              );
            },
          ),
          _buildDockItem(
            icon: Icons.room_service_rounded,
            label: "In-Room Dining",
            onTap: () => widget.onNavigateToTab(2),
          ),
          _buildDockItem(
            icon: Icons.support_agent_rounded,
            label: "Concierge",
            onTap: () {
              HapticFeedback.lightImpact();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Front Desk Concierge: Dial 0 from your suite phone or visit reception."),
                  backgroundColor: LuxuryTheme.surfaceLight,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDockItem({required IconData icon, required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: LuxuryTheme.primaryGold.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: LuxuryTheme.primaryGold, size: 20),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  // ================= 3. SPECIAL OFFERS CAROUSEL =================
  Widget _buildExclusiveOffersSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 155,
          child: PageView(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (idx) => setState(() => _activeOfferIndex = idx),
            children: [
              _buildOfferCard(
                id: "offer_1",
                title: "Weekend Savannah Safari",
                discount: "40% OFF",
                expiry: "Valid till Dec 31",
                imageUrl: "https://images.unsplash.com/photo-1516426122078-c23e76319801?auto=format&fit=crop&w=800&q=80",
                description: "Enjoy 40% off weekend luxury suite stays paired with guided savannah excursions at Seyeya Courts.",
                ctaLabel: "Explore Residences",
                onTap: () => widget.onNavigateToTab(1),
              ),
              _buildOfferCard(
                id: "offer_2",
                title: "5-Course Gourmet Wine Pairing",
                discount: "25% OFF",
                expiry: "Valid till Nov 15",
                imageUrl: "https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=800&q=80",
                description: "Savor our chef's signature 5-course tasting menu with curated wine pairings at 25% off.",
                ctaLabel: "Explore Dining Menu",
                onTap: () => widget.onNavigateToTab(2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(2, (index) {
            final active = _activeOfferIndex == index;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 16 : 6,
              height: 4,
              decoration: BoxDecoration(
                color: active ? LuxuryTheme.primaryGold : Colors.white24,
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        ),
      ],
    );
  }

  void _showOfferDetailsSheet({
    required String title,
    required String discount,
    required String expiry,
    required String description,
    required String ctaLabel,
    required VoidCallback onExplore,
  }) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: LuxuryTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: LuxuryTheme.primaryGold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      discount,
                      style: const TextStyle(
                        color: LuxuryTheme.primaryGold,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    expiry,
                    style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(title, style: LuxuryTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                description,
                style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.45),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    onExplore();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LuxuryTheme.primaryGold,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(ctaLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOfferCard({
    required String id,
    required String title,
    required String discount,
    required String expiry,
    required String imageUrl,
    required String description,
    required String ctaLabel,
    required VoidCallback onTap,
  }) {
    final isBookmarked = _isOfferBookmarked(id);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showOfferDetailsSheet(
        title: title,
        discount: discount,
        expiry: expiry,
        description: description,
        ctaLabel: ctaLabel,
        onExplore: onTap,
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: LuxuryTheme.surface,
          image: DecorationImage(
            image: NetworkImage(imageUrl),
            fit: BoxFit.cover,
            onError: (_, __) {},
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Colors.black.withOpacity(0.9),
                Colors.black.withOpacity(0.4),
                Colors.transparent,
              ],
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CountdownTimerBadge(initialDuration: Duration(hours: 4, minutes: 45, seconds: 10)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          expiry,
                          style: const TextStyle(color: Colors.white70, fontSize: 9),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                  Text(discount, style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 22, fontWeight: FontWeight.w900)),
                ],
              ),
              Positioned(
                top: 0,
                right: 0,
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => _shareContent(context, title, "https://seyeya.com/offer/$id"),
                      child: Container(
                        width: 28,
                        height: 28,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(color: Colors.black.withOpacity(0.4), shape: BoxShape.circle),
                        child: const Icon(Icons.share_outlined, color: Colors.white, size: 14),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _toggleBookmark(id),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(color: Colors.black.withOpacity(0.4), shape: BoxShape.circle),
                        child: Icon(
                          isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                          color: isBookmarked ? LuxuryTheme.primaryGold : Colors.white,
                          size: 15,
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
    );
  }

  // ================= 4. BESPOKE SERVICE GATEWAYS =================
  Widget _buildServiceGateways(BuildContext context, AppState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Explore the Resort", style: LuxuryTheme.titleMedium),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildGatewayTile(
                  title: "Residences",
                  subtitle: "Luxury suites & villas",
                  icon: Icons.king_bed_rounded,
                  onTap: () => widget.onNavigateToTab(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildGatewayTile(
                  title: "Dining",
                  subtitle: "Fine cuisine & wine",
                  icon: Icons.restaurant_rounded,
                  onTap: () => widget.onNavigateToTab(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildGatewayTile(
                  title: "Resort Events",
                  subtitle: "Concerts & Festivals",
                  icon: Icons.event_available_rounded,
                  onTap: () => widget.onNavigateToTab(3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildGatewayTile(
                  title: "Conferences",
                  subtitle: "Halls & Boardrooms",
                  icon: Icons.business_center_rounded,
                  onTap: () => widget.onNavigateToTab(4),
                ),
              ),
            ],
          ),
          // const SizedBox(height: 10),
          // Row(
          //   children: [
          //     Expanded(
          //       child: _buildGatewayTile(
          //         title: "My Itinerary",
          //         subtitle: "Active bookings",
          //         icon: Icons.event_note_rounded,
          //         onTap: () {
          //           Navigator.push(
          //             context,
          //             MaterialPageRoute(builder: (_) => const BookingsHistoryScreen()),
          //           );
          //         },
          //       ),
          //     ),
          //   ],
          // ),
        ],
      ),
    );
  }

  Widget _buildGatewayTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: LuxuryTheme.borderLight),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: LuxuryTheme.primaryGold.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: LuxuryTheme.primaryGold, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: LuxuryTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= 5. SIGNATURE SUITES SPOTLIGHT =================
  Widget _buildSignatureSuitesSection(BuildContext context, AppState state) {
    final rooms = state.rooms.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Recommended Suites", style: LuxuryTheme.titleMedium),
              GestureDetector(
                onTap: () => widget.onNavigateToTab(1),
                child: const Text("View All →", style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 220,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: rooms.length,
            itemBuilder: (context, index) {
              final room = rooms[index];
              return _buildRoomCard(room, state);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRoomCard(Room room, AppState state) {
    final isFav = _isRoomFavorite(room.id);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => RoomDetailScreen(room: room)),
        );
      },
      child: Container(
        width: 220,
        margin: const EdgeInsets.symmetric(horizontal: 4),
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
                    room.imageUrl.startsWith('http')
                        ? room.imageUrl
                        : "https://images.unsplash.com/photo-1590490360182-c33d57733427?auto=format&fit=crop&w=400&q=80",
                    height: 120,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 120,
                      width: double.infinity,
                      color: LuxuryTheme.surface,
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.king_bed_rounded,
                        color: LuxuryTheme.primaryGold,
                        size: 32,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: () => _toggleFavoriteRoom(room.id),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(color: Colors.black.withOpacity(0.5), shape: BoxShape.circle),
                      child: Icon(
                        isFav ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
                        color: isFav ? const Color(0xFFEF4444) : Colors.white,
                        size: 16,
                      ),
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
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text("Max Occupancy: ${room.capacity} Persons", style: LuxuryTheme.bodySmall),
                  const SizedBox(height: 6),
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

  // ================= 6. GOURMET DINING PREVIEW =================
  Widget _buildGourmetDiningSection(BuildContext context, AppState state) {
    final menuItems = state.menu.take(3).toList();
    if (menuItems.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Signature Dishes", style: LuxuryTheme.titleMedium),
              GestureDetector(
                onTap: () => widget.onNavigateToTab(2),
                child: const Text("Full Menu →", style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 215,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: menuItems.length,
            itemBuilder: (context, index) {
              final item = menuItems[index];
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => FoodDetailScreen(foodItem: item)),
                  );
                },
                child: Container(
                  width: 170,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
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
                            child: item.imageUrl.startsWith('http')
                                ? Image.network(
                                    item.imageUrl,
                                    height: 115,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => Container(
                                      height: 115,
                                      width: double.infinity,
                                      color: LuxuryTheme.surfaceLight,
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.restaurant_rounded,
                                        color: LuxuryTheme.primaryGold,
                                        size: 32,
                                      ),
                                    ),
                                  )
                                : Container(
                                    height: 115,
                                    width: double.infinity,
                                    color: LuxuryTheme.surfaceLight,
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.restaurant_rounded,
                                      color: LuxuryTheme.primaryGold,
                                      size: 32,
                                    ),
                                  ),
                          ),
                          Positioned(
                            bottom: 8,
                            right: 8,
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                state.addToCart(item);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text("Added ${item.name} to cart!"),
                                    backgroundColor: LuxuryTheme.primaryGold,
                                    duration: const Duration(seconds: 1),
                                  ),
                                );
                              },
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: const BoxDecoration(
                                  color: LuxuryTheme.primaryGold,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black38,
                                      blurRadius: 4,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(Icons.add_shopping_cart_rounded, color: Colors.black, size: 15),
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
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.description,
                              style: LuxuryTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              state.formatPrice(item.price),
                              style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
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
}

// ============================================================================
// ISOLATED COUNTDOWN TIMER WIDGET
// ============================================================================
class CountdownTimerBadge extends StatefulWidget {
  final Duration initialDuration;
  const CountdownTimerBadge({super.key, required this.initialDuration});

  @override
  State<CountdownTimerBadge> createState() => _CountdownTimerBadgeState();
}

class _CountdownTimerBadgeState extends State<CountdownTimerBadge> {
  late Duration _remaining;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _remaining = widget.initialDuration;
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remaining.inSeconds > 0) {
        setState(() {
          _remaining -= const Duration(seconds: 1);
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = twoDigits(d.inHours);
    final minutes = twoDigits(d.inMinutes.remainder(60));
    final seconds = twoDigits(d.inSeconds.remainder(60));
    return "${hours}h ${minutes}m ${seconds}s";
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, color: Colors.white, size: 10),
          const SizedBox(width: 3),
          Text(
            _formatDuration(_remaining),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}