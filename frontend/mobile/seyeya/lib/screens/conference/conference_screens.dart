import 'package:flutter/material.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/booking_success_dialog.dart';
import '../../widgets/checkout_payment_sheet.dart';
import '../../state/app_state.dart';
import '../../models/conference_room.dart';
import '../main_navigation.dart';
import '../profile/profile_screen.dart';
import '../bookings/bookings_history_screen.dart';

// ==========================================
// 1. CONFERENCE LIST SCREEN
// ==========================================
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

  @override
  void dispose() {
    _searchController.dispose();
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
      backgroundColor: const Color(0xFFF8FAFC),
      body: RefreshIndicator(
        onRefresh: () => state.fetchConferenceData(showLoadingSpinner: false),
        color: const Color(0xFF10B981),
        child: Column(
          children: [
            _buildFilterBar(),
            Expanded(
              child: state.isLoadingConference && state.conferenceRooms.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(color: Color(0xFF10B981)),
                    )
                  : filteredRooms.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  Icon(Icons.meeting_room_outlined, size: 48, color: Color(0xFF94A3B8)),
                                  SizedBox(height: 12),
                                  Text(
                                    "No conference halls match your search.",
                                    style: TextStyle(fontSize: 14, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                          padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 110),
                          itemCount: filteredRooms.length,
                          itemBuilder: (context, index) {
                            final room = filteredRooms[index];
                            return _buildConferenceCard(context, state, room);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.search, size: 18, color: Color(0xFF10B981)),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                      });
                    },
                    style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
                    decoration: const InputDecoration(
                      hintText: "Search conference halls...",
                      hintStyle: TextStyle(color: Color(0xFF94A3B8)),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(Icons.clear, size: 18, color: Color(0xFF64748B)),
                    onPressed: () {
                      setState(() {
                        _searchController.clear();
                        _searchQuery = "";
                      });
                    },
                  ),
                const SizedBox(width: 8),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    Icons.tune,
                    size: 18,
                    color: _showFilters ? const Color(0xFF10B981) : const Color(0xFF64748B),
                  ),
                  onPressed: () {
                    setState(() {
                      _showFilters = !_showFilters;
                    });
                  },
                ),
              ],
            ),
            AnimatedCrossFade(
              firstChild: Column(
                children: [
                  const Divider(color: Color(0xFFE2E8F0), height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Min Capacity: ${_minCapacity.toInt()} Pax",
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      Expanded(
                        child: Slider(
                          value: _minCapacity,
                          min: 10,
                          max: 500,
                          activeColor: const Color(0xFF10B981),
                          inactiveColor: const Color(0xFFE2E8F0),
                          onChanged: (val) {
                            setState(() {
                              _minCapacity = val;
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
      ),
    );
  }

  Widget _buildConferenceCard(BuildContext context, AppState state, ConferenceRoom room) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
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
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  child: Image.network(
                    room.imageUrl,
                    height: 170,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 170,
                        width: double.infinity,
                        color: const Color(0xFFF1F5F9),
                        child: const Center(
                          child: Icon(
                            Icons.business_outlined,
                            color: Color(0xFF94A3B8),
                            size: 48,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A).withOpacity(0.8),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 14),
                        const SizedBox(width: 4),
                        Text(
                          "${room.rating}",
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ],
                    ),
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          room.name,
                          style: const TextStyle(
                            fontSize: 16, 
                            fontWeight: FontWeight.bold, 
                            color: Color(0xFF0F172A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    room.description,
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, height: 1.4),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.groups_outlined, color: Color(0xFF10B981), size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  "Up to ${room.capacity} Pax",
                                  style: const TextStyle(color: Color(0xFF047857), fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.square_foot, color: Color(0xFF64748B), size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  "${room.sizeSqM} m²",
                                  style: const TextStyle(color: Color(0xFF475569), fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            state.formatPrice(room.hourlyRate),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF10B981)),
                          ),
                          const Text("/ hour", style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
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
}

// ==========================================
// 2. CONFERENCE DETAIL & BOOKING SCREEN
// ==========================================
class ConferenceDetailScreen extends StatefulWidget {
  final ConferenceRoom room;

  const ConferenceDetailScreen({super.key, required this.room});

  @override
  State<ConferenceDetailScreen> createState() => _ConferenceDetailScreenState();
}

class _ConferenceDetailScreenState extends State<ConferenceDetailScreen> {
  late String _selectedLayout;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 2));
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0); // 9:00 AM
  int _durationHours = 4;
  final List<String> _selectedAmenities = [];

  // Backend selectable add-on resources and meal package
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
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked != null) {
      setState(() {
        _startTime = picked;
      });
    }
  }

  void _toggleAmenity(String amenity) {
    setState(() {
      if (_selectedAmenities.contains(amenity)) {
        _selectedAmenities.remove(amenity);
      } else {
        _selectedAmenities.add(amenity);
      }
    });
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

  IconData _getLayoutIcon(String layout) {
    switch (layout.toLowerCase()) {
      case "boardroom":
        return Icons.table_restaurant_outlined;
      case "theater":
        return Icons.chair_alt;
      case "banquet":
        return Icons.wine_bar;
      case "classroom":
        return Icons.school_outlined;
      default:
        return Icons.grid_view;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final roomCharge = widget.room.hourlyRate * _durationHours;
    
    // Calculate resource charges
    double resourceCharge = 0.0;
    for (var res in state.conferenceResources) {
      if (_selectedResourceIds.contains(res.resourceId)) {
        resourceCharge += res.dailyRate;
      }
    }

    // Calculate meal package charges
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

    final amenityCharge = _selectedAmenities.length * 15.0 * _durationHours;
    final grandTotal = roomCharge + resourceCharge + mealCharge + amenityCharge;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
        ),
        title: const Text(
          "Reserve Meeting Space",
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Info Card
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                        child: Image.network(
                          widget.room.imageUrl,
                          height: 170,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              height: 170,
                              width: double.infinity,
                              color: const Color(0xFFF1F5F9),
                              child: const Center(
                                child: Icon(
                                  Icons.business_outlined,
                                  color: Color(0xFF94A3B8),
                                  size: 48,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.room.name, 
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF0F172A)),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.room.description, 
                              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, height: 1.4),
                            ),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Layout Style Selector
                const Text(
                  "Seating Configuration", 
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 8),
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
                            color: isSel ? const Color(0xFF10B981) : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSel ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                _getLayoutIcon(layout),
                                color: isSel ? Colors.white : const Color(0xFF64748B),
                                size: 20,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                layout,
                                style: TextStyle(
                                  color: isSel ? Colors.white : const Color(0xFF334155),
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

                // Date & Time pickers
                const Text(
                  "Schedule Slot", 
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _selectDate(context),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Select Date", style: TextStyle(color: Color(0xFF64748B), fontSize: 10)),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today_rounded, size: 14, color: Color(0xFF10B981)),
                                  const SizedBox(width: 6),
                                  Text(
                                    "${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}",
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F172A)),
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
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Starting Time", style: TextStyle(color: Color(0xFF64748B), fontSize: 10)),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.access_time_rounded, size: 14, color: Color(0xFF10B981)),
                                  const SizedBox(width: 6),
                                  Text(
                                    _startTime.format(context),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F172A)),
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
                    const Text(
                      "Rental Duration", 
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      "$_durationHours hours",
                      style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ],
                ),
                Slider(
                  value: _durationHours.toDouble(),
                  min: 1,
                  max: 12,
                  divisions: 11,
                  activeColor: const Color(0xFF10B981),
                  inactiveColor: const Color(0xFFE2E8F0),
                  onChanged: (val) {
                    setState(() {
                      _durationHours = val.toInt();
                    });
                  },
                ),
                const SizedBox(height: 20),

                // BACKEND RESOURCES (PA System, Laser Projector, Smart Whiteboard, etc.)
                if (state.conferenceResources.isNotEmpty) ...[
                  const Text(
                    "Equipment & AV Resources", 
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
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
                            color: isSel ? const Color(0xFFECFDF5) : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSel ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isSel ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                color: isSel ? const Color(0xFF10B981) : const Color(0xFF94A3B8),
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  res.resourceName,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              Text(
                                "+${state.formatPrice(res.dailyRate)}/day",
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF10B981)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 24),
                ],

                // BACKEND MEAL PACKAGES (Catering, Coffee break, etc.)
                if (state.conferenceMealPackages.isNotEmpty) ...[
                  const Text(
                    "Catering & Meal Packages", 
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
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
                            color: isSel ? const Color(0xFFECFDF5) : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSel ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isSel ? Icons.restaurant_rounded : Icons.flatware_rounded,
                                    color: isSel ? const Color(0xFF10B981) : const Color(0xFF94A3B8),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      meal.packageName,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
                                        color: const Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    "${state.formatPrice(meal.pricePerPerson)}/person",
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF10B981)),
                                  ),
                                ],
                              ),
                              if (meal.description.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  meal.description,
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 24),
                ],

                // Add-on Amenities checklist
                Text(
                  "Extra Amenities (+${state.formatPrice(15.0)}/hr each)", 
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 10),
                ...widget.room.amenities.map((amenity) {
                  final hasAmenity = _selectedAmenities.contains(amenity);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _toggleAmenity(amenity),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: hasAmenity ? const Color(0xFFECFDF5) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: hasAmenity ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              hasAmenity ? Icons.check_box : Icons.check_box_outline_blank,
                              color: hasAmenity ? const Color(0xFF10B981) : const Color(0xFF94A3B8),
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                amenity, 
                                style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 24),

                // Invoice summary
                const Text(
                  "Billing Details", 
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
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
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("Space rent (${state.formatPrice(widget.room.hourlyRate)} x $_durationHours hrs)", style: const TextStyle(color: Color(0xFF64748B))),
                          Text(state.formatPrice(roomCharge), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                        ],
                      ),
                      if (resourceCharge > 0) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("AV Equipment & Resources (${_selectedResourceIds.length} item${_selectedResourceIds.length > 1 ? 's' : ''})", style: const TextStyle(color: Color(0xFF64748B))),
                            Text(state.formatPrice(resourceCharge), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                          ],
                        ),
                      ],
                      if (mealCharge > 0) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("Catering Package ($_mealParticipants participants)", style: const TextStyle(color: Color(0xFF64748B))),
                            Text(state.formatPrice(mealCharge), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                          ],
                        ),
                      ],
                      if (_selectedAmenities.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("Extra Amenities (${_selectedAmenities.length} x ${state.formatPrice(15.0)} x $_durationHours hrs)", style: const TextStyle(color: Color(0xFF64748B))),
                            Text(state.formatPrice(amenityCharge), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                          ],
                        ),
                      ],
                      const Divider(color: Color(0xFFE2E8F0), height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Hall Booking Total", style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 15)),
                          Text(
                            state.formatPrice(grandTotal),
                            style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 18),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Bottom Checkout Button
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          "Total Charge",
                          style: TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          state.formatPrice(grandTotal),
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        ),
                      ],
                    ),
                    const Spacer(),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) {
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
                                  // Construct payload for backend resources & meals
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

                                  // Save Reservation in backend / global state
                                  final reservation = await state.bookConference(
                                    widget.room,
                                    _selectedDate,
                                    _startTime,
                                    _durationHours,
                                    _selectedLayout,
                                    _selectedAmenities,
                                    selectedResources: resPayload,
                                    selectedMeals: mealPayload,
                                    totalPriceOverride: grandTotal,
                                    eventName: "Conference Booking by $ordererName",
                                  );

                                  if (!mounted) return;

                                  // Open Success overlay modal
                                  showDialog(
                                    context: context,
                                    barrierDismissible: false,
                                    builder: (context) {
                                      return BookingSuccessDialog(
                                        title: "Venue Reserved!",
                                        subtitle: "Your conference hall is booked and confirmed.",
                                        bookingType: 'conference',
                                        details: {
                                          "Orderer": "$ordererName ($ordererPhone)",
                                          "Hall Name": reservation.conferenceRoom.name,
                                          "Reserved Date": "${reservation.date.day}/${reservation.date.month}/${reservation.date.year}",
                                          "Start Time": reservation.startTime.format(context),
                                          "Duration": "${reservation.durationHours} hours",
                                          "Seating Layout": reservation.setupLayout,
                                          "Booking Ref": reservation.bookingReference,
                                          "Payment": paymentMethod.toUpperCase(),
                                          "Total Charges": state.formatPrice(reservation.totalPrice),
                                        },
                                        onViewBookings: () {
                                          Navigator.of(context).pushAndRemoveUntil(
                                            MaterialPageRoute(builder: (context) => const MainNavigation(initialTab: 0)),
                                            (route) => false,
                                          );
                                          Navigator.of(context).push(
                                            MaterialPageRoute(builder: (context) => const ProfileScreen()),
                                          );
                                          Navigator.of(context).push(
                                            MaterialPageRoute(builder: (context) => const BookingsHistoryScreen()),
                                          );
                                        },
                                      );
                                    },
                                  );
                                },
                              );
                            },
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                        ),
                        child: const Row(
                          children: [
                            Text(
                              "BOOK HALL NOW",
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                            ),
                            SizedBox(width: 6),
                            Icon(Icons.arrow_forward_rounded, size: 16),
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
}