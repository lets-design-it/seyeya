import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/booking_success_dialog.dart';
import '../../widgets/checkout_payment_sheet.dart';
import '../../state/app_state.dart';
import '../../models/conference_room.dart';
import '../main_navigation.dart';
import '../profile/profile_screen.dart';
import '../bookings/bookings_history_screen.dart';



// ============================================================================
// 1. CONFERENCE LIST SCREEN
// ============================================================================
class ConferenceListScreen extends StatefulWidget {
  const ConferenceListScreen({super.key});

  @override
  State<ConferenceListScreen> createState() => _ConferenceListScreenState();
}

class _ConferenceListScreenState extends State<ConferenceListScreen> {
  String _searchQuery = "";
  double _minCapacity = 10.0;
  bool _showFilters = false;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppStateProvider.of(context).fetchConferenceData(showLoadingSpinner: false);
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
    final filteredRooms = state.conferenceRooms.where((room) {
      final matchesCapacity = !_showFilters || room.capacity >= _minCapacity;
      final matchesSearch = room.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          room.description.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesCapacity && matchesSearch;
    }).toList();

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      body: RefreshIndicator(
        onRefresh: () => state.fetchConferenceData(showLoadingSpinner: false),
        color: LuxuryTheme.primaryGold,
        backgroundColor: LuxuryTheme.surface,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            // 1. Parallax Hero Sliver App Bar
            _buildSliverAppBar(context),

            // 2. Search & Filter Bar
            SliverToBoxAdapter(
              child: _buildSearchBar(),
            ),

            // 3. Expandable Capacity Filter Drawer
            if (_showFilters)
              SliverToBoxAdapter(
                child: _buildFilterDrawer(),
              ),

            // 4. Section Header
            if (!state.isLoadingConference)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                  child: Row(
                    children: const [
                      Icon(Icons.meeting_room_rounded, color: LuxuryTheme.primaryGold, size: 20),
                      SizedBox(width: 8),
                      Text("Executive Halls & Boardrooms", style: LuxuryTheme.titleMedium),
                    ],
                  ),
                ),
              ),

            // 5. Loading State
            if (state.isLoadingConference && state.conferenceRooms.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(color: LuxuryTheme.primaryGold),
                  ),
                ),
              ),

            // 6. Empty State
            if (filteredRooms.isEmpty && !state.isLoadingConference)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(40.0),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.business_center_outlined, size: 48, color: LuxuryTheme.textMuted),
                        SizedBox(height: 12),
                        Text(
                          "No conference halls match your criteria.",
                          style: TextStyle(fontSize: 14, color: LuxuryTheme.textMuted, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (!state.isLoadingConference)
              // 7. Venue List
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final room = filteredRooms[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _buildConferenceCard(context, state, room),
                      );
                    },
                    childCount: filteredRooms.length,
                  ),
                ),
              ),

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
          "Conferences & Events",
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
              "https://images.unsplash.com/photo-1511578314322-379afb476865?auto=format&fit=crop&w=1200&q=80",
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
                        hintText: "Search halls, meeting rooms, layouts...",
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

  Widget _buildFilterDrawer() {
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
                "Minimum Capacity",
                style: TextStyle(color: LuxuryTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
              ),
              Text(
                "${_minCapacity.toInt()} Guests (Pax)",
                style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 13, fontWeight: FontWeight.bold),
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
              value: _minCapacity,
              min: 10,
              max: 500,
              onChanged: (val) => setState(() => _minCapacity = val),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConferenceCard(BuildContext context, AppState state, ConferenceRoom room) {
    return Container(
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxuryTheme.borderLight),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ConferenceDetailScreen(room: room),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                  child: Image.network(
                    room.imageUrl,
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 160,
                        width: double.infinity,
                        color: LuxuryTheme.surfaceLight,
                        child: const Center(
                          child: Icon(Icons.business_outlined, color: LuxuryTheme.textMuted, size: 48),
                        ),
                      );
                    },
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.65),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded, color: Colors.amber, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          "${room.rating}",
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          room.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            "${state.formatPrice(room.hourlyRate)}/hr",
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: LuxuryTheme.primaryGold,
                            ),
                          ),
                          Text(
                            "Half: ${state.formatPrice(room.halfDayRate ?? (room.hourlyRate * 4))} • Full: ${state.formatPrice(room.fullDayRate ?? (room.hourlyRate * 8))}",
                            style: const TextStyle(
                              fontSize: 9,
                              color: LuxuryTheme.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    room.description,
                    style: LuxuryTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: LuxuryTheme.accentEmerald.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.groups_outlined, color: LuxuryTheme.accentEmerald, size: 12),
                                const SizedBox(width: 4),
                                Text(
                                  "Up to ${room.capacity} Pax",
                                  style: const TextStyle(color: LuxuryTheme.accentEmerald, fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.square_foot, color: LuxuryTheme.textMuted, size: 12),
                                const SizedBox(width: 4),
                                Text(
                                  "${room.sizeSqM} m²",
                                  style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Text(
                        "Book →",
                        style: TextStyle(
                          color: LuxuryTheme.primaryGold,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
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
}

// ============================================================================
// 2. CONFERENCE DETAIL & BOOKING SCREEN
// ============================================================================
class ConferenceDetailScreen extends StatefulWidget {
  final ConferenceRoom room;

  const ConferenceDetailScreen({super.key, required this.room});

  @override
  State<ConferenceDetailScreen> createState() => _ConferenceDetailScreenState();
}

class _ConferenceDetailScreenState extends State<ConferenceDetailScreen> {
  late String _selectedLayout;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 2));
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  int _durationHours = 4;
  int _selectedRateType = 0; // 0: Hourly Rate, 1: Half-Day, 2: Full-Day
  final List<String> _selectedAmenities = [];

  final Set<int> _selectedResourceIds = {};
  int? _selectedMealPackageId;
  int _mealParticipants = 20;

  @override
  void initState() {
    super.initState();
    _selectedLayout = widget.room.availableLayouts.first;
    _mealParticipants = widget.room.capacity > 0 ? widget.room.capacity : 20;
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked != null) setState(() => _startTime = picked);
  }

  void _toggleResource(int resourceId) {
    setState(() {
      if (_selectedResourceIds.contains(resourceId)) {
        _selectedResourceIds.remove(resourceId);
      } else {
        _selectedResourceIds.add(resourceId);
      }
    });
  }

  final Set<int> _selectedFacilityIds = {};

  void _toggleFacility(int facilityId) {
    setState(() {
      if (_selectedFacilityIds.contains(facilityId)) {
        _selectedFacilityIds.remove(facilityId);
      } else {
        _selectedFacilityIds.add(facilityId);
      }
    });
  }

  IconData _getFacilityIcon(String iconName, String category) {
    switch (iconName.toLowerCase()) {
      case 'volume2':
      case 'volume_up':
      case 'speaker':
        return Icons.volume_up_rounded;
      case 'projector':
      case 'tv':
      case 'display':
        return Icons.videocam_rounded;
      case 'wifi':
      case 'router':
      case 'internet':
        return Icons.wifi_rounded;
      case 'utensils':
      case 'coffee':
      case 'restaurant':
      case 'food':
        return Icons.restaurant_rounded;
      case 'mic':
      case 'stage':
      case 'podium':
        return Icons.mic_rounded;
      case 'zap':
      case 'light':
      case 'lighting':
        return Icons.lightbulb_rounded;
      default:
        if (category.toLowerCase().contains('audio')) return Icons.volume_up_rounded;
        if (category.toLowerCase().contains('connect')) return Icons.wifi_rounded;
        if (category.toLowerCase().contains('cater')) return Icons.restaurant_rounded;
        if (category.toLowerCase().contains('stage')) return Icons.mic_rounded;
        return Icons.auto_awesome_rounded;
    }
  }

  IconData _getLayoutIcon(String layout) {
    switch (layout.toLowerCase()) {
      case "boardroom": return Icons.table_restaurant_outlined;
      case "theater": return Icons.chair_alt;
      case "banquet": return Icons.wine_bar;
      case "classroom": return Icons.school_outlined;
      default: return Icons.grid_view;
    }
  }

  Widget _buildRatePackageOption(int idx, String title, String priceStr, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.15) : LuxuryTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                color: isSelected ? LuxuryTheme.primaryGold : Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              priceStr,
              style: TextStyle(
                color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.textMuted,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    
    double roomCharge = widget.room.hourlyRate * _durationHours;
    String rateLabel = "Hall rent (${state.formatPrice(widget.room.hourlyRate)} × $_durationHours hrs)";

    if (_selectedRateType == 1) {
      roomCharge = widget.room.halfDayRate ?? (widget.room.hourlyRate * 4);
      rateLabel = "Half-Day Package (4 hrs)";
    } else if (_selectedRateType == 2) {
      roomCharge = widget.room.fullDayRate ?? (widget.room.hourlyRate * 8);
      rateLabel = "Full-Day Package (8 hrs)";
    }

    double resourceCharge = 0.0;
    for (var res in state.conferenceResources) {
      if (_selectedResourceIds.contains(res.resourceId)) {
        resourceCharge += res.dailyRate;
      }
    }

    double mealCharge = 0.0;
    if (_selectedMealPackageId != null) {
      final pkg = state.conferenceMealPackages.firstWhere(
        (p) => p.packageId == _selectedMealPackageId,
        orElse: () => const ConferenceMealPackage(packageId: 0, packageName: '', description: '', pricePerPerson: 0, minParticipants: 0),
      );
      if (pkg.packageId != 0) {
        mealCharge = pkg.pricePerPerson * _mealParticipants;
      }
    }

    double facilityCharge = 0.0;
    for (var fac in widget.room.facilities) {
      if (_selectedFacilityIds.contains(fac.facilityId)) {
        facilityCharge += fac.price;
      }
    }

    final grandTotal = roomCharge + resourceCharge + mealCharge + facilityCharge;

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      appBar: AppBar(
        backgroundColor: LuxuryTheme.background,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        ),
        title: const Text(
          "Reserve Meeting Space",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 130),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info Card
                Container(
                  decoration: BoxDecoration(
                    color: LuxuryTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: LuxuryTheme.borderLight),
                  ),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                        child: Image.network(
                          widget.room.imageUrl,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            height: 180,
                            color: LuxuryTheme.surfaceLight,
                            child: const Icon(Icons.business_outlined, color: LuxuryTheme.textMuted, size: 48),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.room.name, style: LuxuryTheme.titleLarge),
                            const SizedBox(height: 6),
                            Text(widget.room.description, style: LuxuryTheme.bodySmall),
                            if (widget.room.standardPrice != null && widget.room.standardPrice! > 0) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: LuxuryTheme.primaryGold.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.5)),
                                ),
                                child: Text(
                                  "Standard Hall Rate: ${state.formatPrice(widget.room.standardPrice!)}",
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: LuxuryTheme.primaryGold,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Rate Package Options
                const Text("Select Rate Package", style: LuxuryTheme.titleMedium),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildRatePackageOption(
                        0,
                        "Hourly Rate",
                        "${state.formatPrice(widget.room.hourlyRate)}/hr",
                        _selectedRateType == 0,
                        () => setState(() => _selectedRateType = 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildRatePackageOption(
                        1,
                        "Half Day (4h)",
                        state.formatPrice(widget.room.halfDayRate ?? (widget.room.hourlyRate * 4)),
                        _selectedRateType == 1,
                        () => setState(() {
                          _selectedRateType = 1;
                          _durationHours = 4;
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildRatePackageOption(
                        2,
                        "Full Day (8h)",
                        state.formatPrice(widget.room.fullDayRate ?? (widget.room.hourlyRate * 8)),
                        _selectedRateType == 2,
                        () => setState(() {
                          _selectedRateType = 2;
                          _durationHours = 8;
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Seating Configuration
                const Text("Seating Configuration", style: LuxuryTheme.titleMedium),
                const SizedBox(height: 10),
                Row(
                  children: widget.room.availableLayouts.map((layout) {
                    final isSel = _selectedLayout == layout;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedLayout = layout),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                          decoration: BoxDecoration(
                            color: isSel ? LuxuryTheme.primaryGold : LuxuryTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSel ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                _getLayoutIcon(layout),
                                color: isSel ? Colors.black : LuxuryTheme.textMuted,
                                size: 20,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                layout,
                                style: TextStyle(
                                  color: isSel ? Colors.black : LuxuryTheme.textPrimary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Schedule Slot Pickers
                const Text("Schedule Slot", style: LuxuryTheme.titleMedium),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _selectDate(context),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: LuxuryTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: LuxuryTheme.borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Reserved Date", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10)),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today_rounded, size: 14, color: LuxuryTheme.primaryGold),
                                  const SizedBox(width: 6),
                                  Text(
                                    "${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}",
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white),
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
                      child: GestureDetector(
                        onTap: () => _selectTime(context),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: LuxuryTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: LuxuryTheme.borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Start Time", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10)),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.access_time_rounded, size: 14, color: LuxuryTheme.primaryGold),
                                  const SizedBox(width: 6),
                                  Text(
                                    _startTime.format(context),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white),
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
                const SizedBox(height: 24),

                // Duration Slider
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Rental Duration", style: LuxuryTheme.titleMedium),
                    Text(
                      "$_durationHours hours",
                      style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 14),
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
                    value: _durationHours.toDouble(),
                    min: 1,
                    max: 12,
                    divisions: 11,
                    onChanged: (val) => setState(() => _durationHours = val.toInt()),
                  ),
                ),
                const SizedBox(height: 20),

                // AV Equipment Resources
                if (state.conferenceResources.isNotEmpty) ...[
                  const Text("Equipment & AV Resources", style: LuxuryTheme.titleMedium),
                  const SizedBox(height: 10),
                  ...state.conferenceResources.map((res) {
                    final isSel = _selectedResourceIds.contains(res.resourceId);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _toggleResource(res.resourceId),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSel ? LuxuryTheme.primaryGold.withOpacity(0.15) : LuxuryTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isSel ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isSel ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                color: isSel ? LuxuryTheme.primaryGold : LuxuryTheme.textMuted,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  res.resourceName,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              Text(
                                "+${state.formatPrice(res.dailyRate)}/day",
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: LuxuryTheme.primaryGold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 24),
                ],

                // Catering & Meal Packages
                if (state.conferenceMealPackages.isNotEmpty) ...[
                  const Text("Catering & Meal Packages", style: LuxuryTheme.titleMedium),
                  const SizedBox(height: 10),
                  ...state.conferenceMealPackages.map((meal) {
                    final isSel = _selectedMealPackageId == meal.packageId;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          setState(() {
                            if (_selectedMealPackageId == meal.packageId) {
                              _selectedMealPackageId = null;
                            } else {
                              _selectedMealPackageId = meal.packageId;
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSel ? LuxuryTheme.primaryGold.withOpacity(0.15) : LuxuryTheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isSel ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isSel ? Icons.restaurant_rounded : Icons.flatware_rounded,
                                    color: isSel ? LuxuryTheme.primaryGold : LuxuryTheme.textMuted,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      meal.packageName,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    "${state.formatPrice(meal.pricePerPerson)}/pax",
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: LuxuryTheme.primaryGold),
                                  ),
                                ],
                              ),
                              if (meal.description.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(meal.description, style: LuxuryTheme.bodySmall),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 24),
                ],

                // Hall Amenities & Attached Pricing Display
                const Text("Hall Amenities & Attached Pricing", style: LuxuryTheme.titleMedium),
                const SizedBox(height: 10),
                if (widget.room.facilities.isNotEmpty) ...[
                  ...widget.room.facilities.map((fac) {
                    final isSelected = _selectedFacilityIds.contains(fac.facilityId) || fac.price == 0;
                    final bool isIncluded = fac.price == 0 || fac.pricingType.toUpperCase() == "INCLUDED";

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.1) : LuxuryTheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: isIncluded ? null : () => _toggleFacility(fac.facilityId),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? LuxuryTheme.primaryGold.withOpacity(0.2)
                                      : LuxuryTheme.surfaceLight,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  _getFacilityIcon(fac.iconName, fac.category),
                                  color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.textMuted,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            fac.name,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: isIncluded
                                                ? LuxuryTheme.accentEmerald.withOpacity(0.18)
                                                : LuxuryTheme.primaryGold.withOpacity(0.18),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(
                                              color: isIncluded
                                                  ? LuxuryTheme.accentEmerald
                                                  : LuxuryTheme.primaryGold,
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Text(
                                            isIncluded
                                                ? "INCLUDED"
                                                : "+${state.formatPrice(fac.price)}",
                                            style: TextStyle(
                                              color: isIncluded
                                                  ? LuxuryTheme.accentEmerald
                                                  : LuxuryTheme.primaryGold,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (fac.category.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        fac.category,
                                        style: const TextStyle(
                                          color: LuxuryTheme.textMuted,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                    if (fac.description.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        fac.description,
                                        style: LuxuryTheme.bodySmall,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ] else ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.room.amenities.map((amenity) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: LuxuryTheme.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: LuxuryTheme.borderLight),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_circle_outline_rounded, color: LuxuryTheme.accentEmerald, size: 16),
                            const SizedBox(width: 6),
                            Text(amenity, style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 24),

                // Invoice Summary
                const Text("Billing Details", style: LuxuryTheme.titleMedium),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LuxuryTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: LuxuryTheme.borderLight),
                  ),
                  child: Column(
                    children: [
                      _buildSummaryRow(rateLabel, state.formatPrice(roomCharge)),
                      if (resourceCharge > 0) ...[
                        const SizedBox(height: 8),
                        _buildSummaryRow("AV Resources (${_selectedResourceIds.length} items)", state.formatPrice(resourceCharge)),
                      ],
                      if (mealCharge > 0) ...[
                        const SizedBox(height: 8),
                        _buildSummaryRow("Catering ($_mealParticipants participants)", state.formatPrice(mealCharge)),
                      ],
                      if (facilityCharge > 0) ...[
                        const SizedBox(height: 8),
                        _buildSummaryRow("Selected Hall Amenities (${_selectedFacilityIds.length} items)", state.formatPrice(facilityCharge)),
                      ],
                      const Divider(color: Colors.white10, height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Grand Total", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                          Text(state.formatPrice(grandTotal), style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 18)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Bottom Checkout Dock
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              color: LuxuryTheme.background,
              child: SafeArea(
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text("Total Charge", style: TextStyle(fontSize: 11, color: LuxuryTheme.textMuted, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 2),
                        Text(state.formatPrice(grandTotal), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                      ],
                    ),
                    const Spacer(),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (sheetContext) {
                              return CheckoutPaymentSheet(
                                totalAmount: grandTotal,
                                bookingType: 'conference',
                                onConfirm: ({
                                  required String ordererName,
                                  required String ordererPhone,
                                  required String ordererEmail,
                                  required String paymentMethod,
                                  required Map<String, dynamic> paymentDetails,
                                }) async {
                                  BuildContext? progressCtx;
                                  showDialog(
                                    context: context,
                                    barrierDismissible: false,
                                    builder: (dialogCtx) {
                                      progressCtx = dialogCtx;
                                      return const Center(child: CircularProgressIndicator());
                                    },
                                  );

                                  try {
                                    final bool isCompany = paymentDetails['is_company'] == true || paymentMethod == 'invoice';
                                    final String companyName = paymentDetails['company_name']?.toString().trim() ?? '';
                                    final String taxId = paymentDetails['tax_id']?.toString().trim() ?? '';

                                    final List<Map<String, dynamic>> resPayload = _selectedResourceIds.map((id) => {
                                      'resource_id': id,
                                      'quantity': 1,
                                    }).toList();

                                    List<Map<String, dynamic>>? mealPayload;
                                    if (_selectedMealPackageId != null) {
                                      mealPayload = [
                                        {
                                          'package_id': _selectedMealPackageId!,
                                          'num_participants': _mealParticipants,
                                        }
                                      ];
                                    }

                                    final String eventNameStr = isCompany && companyName.isNotEmpty
                                        ? "Corporate Event: $companyName ($ordererName)"
                                        : "Conference Booking by $ordererName";

                                    final List<String> compiledAmenities = List.from(_selectedAmenities);
                                    if (isCompany) {
                                      if (companyName.isNotEmpty) {
                                        compiledAmenities.add("Client: Corporate ($companyName)");
                                      } else {
                                        compiledAmenities.add("Client: Corporate");
                                      }
                                      compiledAmenities.add("Billing: Net 30 Invoicing");
                                    } else {
                                      compiledAmenities.add("Client: Individual");
                                    }

                                    final reservation = await state.bookConference(
                                      widget.room,
                                      _selectedDate,
                                      _startTime,
                                      _durationHours,
                                      _selectedLayout,
                                      compiledAmenities,
                                      selectedResources: resPayload,
                                      selectedMeals: mealPayload,
                                      totalPriceOverride: grandTotal,
                                      eventName: eventNameStr,
                                    );

                                    // Dismiss progress spinner
                                    if (progressCtx != null && progressCtx!.mounted) {
                                      Navigator.of(progressCtx!).pop();
                                    }

                                    if (!mounted) return;

                                    showDialog(
                                      context: context,
                                      barrierDismissible: false,
                                      builder: (dialogCtx) {
                                        final Map<String, String> dialogDetails = {
                                          "Account Type": isCompany ? "CORPORATE CLIENT" : "INDIVIDUAL CLIENT",
                                        };
                                        if (isCompany && companyName.isNotEmpty) {
                                          dialogDetails["Facility / Company"] = companyName;
                                          if (taxId.isNotEmpty) dialogDetails["Tax ID / TIN"] = taxId;
                                        }
                                        dialogDetails.addAll({
                                          "Representative": "$ordererName ($ordererPhone)",
                                          "Hall Name": reservation.conferenceRoom.name,
                                          "Reserved Date": "${reservation.date.day}/${reservation.date.month}/${reservation.date.year}",
                                          "Start Time": reservation.startTime.format(dialogCtx),
                                          "Duration": "${reservation.durationHours} hours",
                                          "Seating Layout": reservation.setupLayout,
                                          "Booking Ref": reservation.bookingReference,
                                          "Payment Method": paymentMethod == 'invoice' ? "CORPORATE INVOICE (NET 30 DAYS)" : paymentMethod.toUpperCase(),
                                          "Total Charges": state.formatPrice(reservation.totalPrice),
                                        });

                                        return BookingSuccessDialog(
                                          title: isCompany ? "Corporate Venue Booking Confirmed!" : "Venue Reserved!",
                                          subtitle: paymentMethod == 'invoice'
                                              ? "Corporate invoice issued to $ordererEmail with payment due within 30 days."
                                              : "Your conference hall booking is confirmed.",
                                          bookingType: 'conference',
                                          details: dialogDetails,
                                          onViewBookings: () {
                                            Navigator.of(dialogCtx).pushAndRemoveUntil(
                                              MaterialPageRoute(builder: (context) => const MainNavigation(initialTab: 0)),
                                              (route) => false,
                                            );
                                            Navigator.of(dialogCtx).push(
                                              MaterialPageRoute(builder: (context) => const BookingsHistoryScreen()),
                                            );
                                          },
                                        );
                                      },
                                    );
                                  } catch (e) {
                                    if (progressCtx != null && progressCtx!.mounted) {
                                      Navigator.of(progressCtx!).pop();
                                    }
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text("Booking failed: ${e.toString()}"),
                                          backgroundColor: Colors.redAccent,
                                        ),
                                      );
                                    }
                                  }
                                },
                              );
                            },
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: LuxuryTheme.primaryGold,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                        ),
                        child: const Text("BOOK HALL NOW", style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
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

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 13)),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }
}