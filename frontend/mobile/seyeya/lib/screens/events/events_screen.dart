import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/guest_auth_sheet.dart';
import '../../state/app_state.dart';
import '../../models/event.dart';
import '../profile/profile_screen.dart';
import '../../widgets/luxury_notification_button.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  String _searchQuery = "";
  String _selectedCategory = "All";
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<String> _categories = [
    "All",
    "Concerts & Music",
    "Corporate Summits",
    "Culinary & BBQ",
    "Sports & Marathons"
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppStateProvider.of(context).fetchEvents(showLoadingSpinner: false);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<LodgeEvent> _filterEvents(List<LodgeEvent> allEvents) {
    return allEvents.where((event) {
      final matchesSearch = event.eventName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          event.description.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          event.location.toLowerCase().contains(_searchQuery.toLowerCase());

      bool matchesCategory = true;
      if (_selectedCategory == "Concerts & Music") {
        matchesCategory = event.eventName.toLowerCase().contains("concert") ||
            event.eventName.toLowerCase().contains("music") ||
            event.description.toLowerCase().contains("acoustic");
      } else if (_selectedCategory == "Corporate Summits") {
        matchesCategory = event.eventName.toLowerCase().contains("summit") ||
            event.eventName.toLowerCase().contains("corporate") ||
            event.description.toLowerCase().contains("executive");
      } else if (_selectedCategory == "Culinary & BBQ") {
        matchesCategory = event.eventName.toLowerCase().contains("bbq") ||
            event.eventName.toLowerCase().contains("wine") ||
            event.description.toLowerCase().contains("tilapia");
      } else if (_selectedCategory == "Sports & Marathons") {
        matchesCategory = event.eventName.toLowerCase().contains("marathon") ||
            event.eventName.toLowerCase().contains("run") ||
            event.eventName.toLowerCase().contains("race");
      }

      return matchesSearch && matchesCategory;
    }).toList();
  }

  void _showEventTicketModal(BuildContext context, AppState state, LodgeEvent event) {
    HapticFeedback.lightImpact();
    int ticketCount = 1;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final double finalPrice = event.effectivePrice * ticketCount;

            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: const BoxDecoration(
                color: LuxuryTheme.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 48,
                            height: 5,
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(2.5),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        
                        // Event Cover Image
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Stack(
                            children: [
                              Image.network(
                                event.photoUrl,
                                height: 200,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  height: 200,
                                  color: Colors.white10,
                                  child: const Icon(Icons.event_seat_rounded, color: LuxuryTheme.primaryGold, size: 48),
                                ),
                              ),
                              Container(
                                height: 200,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withOpacity(0.85),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 14,
                                left: 16,
                                right: 16,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: LuxuryTheme.primaryGold,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        "OFFICIAL RESORT EVENT",
                                        style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 10, letterSpacing: 0.5),
                                      ),
                                    ),
                                    if (event.discount > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.redAccent,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          "SAVE ${state.formatPrice(event.discount)}",
                                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Title & Location
                        Text(event.eventName, style: LuxuryTheme.titleLarge),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.location_on_rounded, color: LuxuryTheme.primaryGold, size: 18),
                            const SizedBox(width: 6),
                            Text(event.location, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500)),
                          ],
                        ),
                        const SizedBox(height: 16),

                        const Divider(color: Colors.white10),
                        const SizedBox(height: 12),

                        // Description
                        const Text("About Event", style: LuxuryTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(
                          event.description,
                          style: LuxuryTheme.bodySmall.copyWith(fontSize: 13, height: 1.5),
                        ),
                        const SizedBox(height: 20),

                        // Event Highlights Specs
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: LuxuryTheme.background,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: LuxuryTheme.borderLight),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildSpecItem(Icons.people_alt_rounded, "Capacity", "${event.capacity} Guests"),
                              Container(width: 1, height: 36, color: Colors.white12),
                              _buildSpecItem(Icons.confirmation_number_rounded, "Pass Type", "VIP Pass"),
                              Container(width: 1, height: 36, color: Colors.white12),
                              _buildSpecItem(Icons.verified_user_rounded, "Guarantee", "Instant Ticket"),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Ticket Quantity Selector
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Select Quantity", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                                Text("Maximum 10 tickets per guest", style: LuxuryTheme.bodySmall.copyWith(fontSize: 11)),
                              ],
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: LuxuryTheme.background,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: LuxuryTheme.borderLight),
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    onPressed: ticketCount > 1
                                        ? () {
                                            HapticFeedback.lightImpact();
                                            setModalState(() => ticketCount--);
                                          }
                                        : null,
                                    icon: const Icon(Icons.remove, size: 18),
                                    color: ticketCount > 1 ? LuxuryTheme.primaryGold : Colors.white24,
                                  ),
                                  Text(
                                    "$ticketCount",
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                  IconButton(
                                    onPressed: ticketCount < 10
                                        ? () {
                                            HapticFeedback.lightImpact();
                                            setModalState(() => ticketCount++);
                                          }
                                        : null,
                                    icon: const Icon(Icons.add, size: 18),
                                    color: ticketCount < 10 ? LuxuryTheme.primaryGold : Colors.white24,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Bottom Action Dock
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      decoration: BoxDecoration(
                        color: LuxuryTheme.surface,
                        border: const Border(top: BorderSide(color: Colors.white10)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.5),
                            blurRadius: 20,
                            offset: const Offset(0, -6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text("TOTAL TICKET PRICE", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                              const SizedBox(height: 2),
                              Text(
                                state.formatPrice(finalPrice),
                                style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 18),
                              ),
                            ],
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                if (!state.isLoggedIn) {
                                  final authed = await GuestAuthSheet.show(
                                    context,
                                    title: "Sign In to Reserve Tickets",
                                    message: "Please log in or create an account to reserve tickets for ${event.eventName}.",
                                  );
                                  if (!authed && !state.isLoggedIn) return;
                                }
                                if (!context.mounted) return;
                                Navigator.pop(context);
                                HapticFeedback.mediumImpact();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: LuxuryTheme.surface,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                    content: Row(
                                      children: [
                                        const Icon(Icons.check_circle_rounded, color: LuxuryTheme.primaryGold),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            "Successfully reserved $ticketCount ticket(s) for ${event.eventName}!",
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: LuxuryTheme.primaryGold,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                elevation: 4,
                              ),
                              child: const Text("RESERVE TICKETS", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 0.5)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSpecItem(IconData icon, String title, String subtitle) {
    return Column(
      children: [
        Icon(icon, color: LuxuryTheme.primaryGold, size: 20),
        const SizedBox(height: 4),
        Text(title, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 10)),
        const SizedBox(height: 2),
        Text(subtitle, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final filtered = _filterEvents(state.lodgeEvents);

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      body: RefreshIndicator(
        onRefresh: () => state.fetchEvents(showLoadingSpinner: false),
        color: LuxuryTheme.primaryGold,
        backgroundColor: LuxuryTheme.surface,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            // 1. Hero Parallax Sliver App Bar
            _buildSliverAppBar(context, state),

            // 2. Search Bar
            SliverToBoxAdapter(
              child: _buildSearchBar(),
            ),

            // 3. Category Horizontal Pills
            SliverToBoxAdapter(
              child: _buildCategoryPills(),
            ),

            // 4. Section Header
            if (!state.isLoadingEvents)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.event_available_rounded, color: LuxuryTheme.primaryGold, size: 20),
                          SizedBox(width: 8),
                          Text("Upcoming Resort Events", style: LuxuryTheme.titleMedium),
                        ],
                      ),
                      Text(
                        "${filtered.length} Events",
                        style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),

            // 5. Loading State
            if (state.isLoadingEvents && state.lodgeEvents.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(
                    child: CircularProgressIndicator(color: LuxuryTheme.primaryGold),
                  ),
                ),
              ),

            // 6. Empty State
            if (filtered.isEmpty && !state.isLoadingEvents)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(40.0),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.event_busy_outlined, size: 52, color: LuxuryTheme.textMuted),
                        SizedBox(height: 14),
                        Text(
                          "No upcoming events match your search.",
                          style: TextStyle(fontSize: 14, color: LuxuryTheme.textMuted, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (!state.isLoadingEvents)
              // 7. Events Grid/List
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final event = filtered[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: _buildEventCard(context, state, event),
                      );
                    },
                    childCount: filtered.length,
                  ),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }

  // --- Hero Parallax Sliver App Bar ---
  Widget _buildSliverAppBar(BuildContext context, AppState state) {
    final spotlightEvent = state.lodgeEvents.isNotEmpty ? state.lodgeEvents.first : null;

    return SliverAppBar(
      expandedHeight: 220,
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
          "Resort Events & Concerts",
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
              spotlightEvent?.photoUrl ?? "https://images.unsplash.com/photo-1492684223066-81342ee5ff30?auto=format&fit=crop&w=1200&q=80",
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(color: LuxuryTheme.surface),
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.4),
                    LuxuryTheme.background.withOpacity(0.85),
                    LuxuryTheme.background,
                  ],
                ),
              ),
            ),
            if (spotlightEvent != null)
              Positioned(
                top: 45,
                left: 20,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: LuxuryTheme.primaryGold,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    "FEATURED SPOTLIGHT",
                    style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 9, letterSpacing: 0.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // --- Search Bar ---
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
      child: Container(
        decoration: BoxDecoration(
          color: LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: LuxuryTheme.borderLight),
        ),
        child: TextField(
          controller: _searchController,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          onChanged: (val) => setState(() => _searchQuery = val),
          decoration: InputDecoration(
            hintText: "Search events by title or location...",
            hintStyle: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 13),
            prefixIcon: const Icon(Icons.search_rounded, color: LuxuryTheme.primaryGold, size: 20),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded, color: Colors.white54, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = "");
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }

  // --- Category Pills ---
  Widget _buildCategoryPills() {
    return SizedBox(
      height: 42,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final cat = _categories[index];
          final isSelected = _selectedCategory == cat;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(cat),
              selected: isSelected,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                setState(() => _selectedCategory = cat);
              },
              selectedColor: LuxuryTheme.primaryGold,
              backgroundColor: LuxuryTheme.surface,
              side: BorderSide(
                color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
              ),
              labelStyle: TextStyle(
                color: isSelected ? Colors.black : Colors.white70,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 12,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
          );
        },
      ),
    );
  }

  // --- Event Card ---
  Widget _buildEventCard(BuildContext context, AppState state, LodgeEvent event) {
    return GestureDetector(
      onTap: () => _showEventTicketModal(context, state, event),
      child: Container(
        decoration: BoxDecoration(
          color: LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(22),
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
            // Cover Image with Price Tag & Badges
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              child: Stack(
                children: [
                  Image.network(
                    event.photoUrl,
                    height: 175,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 175,
                      color: Colors.white10,
                      child: const Icon(Icons.event_seat_rounded, color: LuxuryTheme.primaryGold, size: 42),
                    ),
                  ),
                  Container(
                    height: 175,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.75),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: LuxuryTheme.surface.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.6)),
                      ),
                      child: Text(
                        state.formatPrice(event.effectivePrice),
                        style: const TextStyle(
                          color: LuxuryTheme.primaryGold,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  if (event.discount > 0)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          "SAVE ${state.formatPrice(event.discount)}",
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Details Body
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.eventName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    event.description,
                    style: LuxuryTheme.bodySmall.copyWith(fontSize: 12, height: 1.4),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  const Divider(color: Colors.white10, height: 1),
                  const SizedBox(height: 12),

                  // Bottom info row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(Icons.location_on_rounded, color: LuxuryTheme.primaryGold, size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                event.location,
                                style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () => _showEventTicketModal(context, state, event),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: LuxuryTheme.primaryGold,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 2,
                        ),
                        child: const Text("GET TICKETS", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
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
}
