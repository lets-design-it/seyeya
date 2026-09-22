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
// 1. SINGLE CONFERENCE HALL SCREEN
// ============================================================================
class ConferenceListScreen extends StatefulWidget {
  const ConferenceListScreen({super.key});

  @override
  State<ConferenceListScreen> createState() => _ConferenceListScreenState();
}

class _ConferenceListScreenState extends State<ConferenceListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppStateProvider.of(context).fetchConferenceData(showLoadingSpinner: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    if (state.isLoadingConference && state.conferenceRooms.isEmpty) {
      return Scaffold(
        backgroundColor: LuxuryTheme.background,
        appBar: AppBar(
          backgroundColor: LuxuryTheme.background,
          elevation: 0,
          automaticallyImplyLeading: false,
          title: const Text("Conference Hall", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white)),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: LuxuryTheme.primaryGold),
        ),
      );
    }

    if (state.conferenceRooms.isEmpty) {
      return Scaffold(
        backgroundColor: LuxuryTheme.background,
        appBar: AppBar(
          backgroundColor: LuxuryTheme.background,
          elevation: 0,
          automaticallyImplyLeading: false,
          title: const Text("Conference Hall", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white)),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.business_center_outlined, size: 48, color: LuxuryTheme.textMuted),
              const SizedBox(height: 16),
              const Text(
                "No conference hall details available.",
                style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 14, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => state.fetchConferenceData(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text("Refresh Hall Data"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: LuxuryTheme.primaryGold,
                  foregroundColor: Colors.black,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final hall = state.conferenceRooms.first;
    return ConferenceDetailScreen(room: hall, isTab: true);
  }
}

// ============================================================================
// 2. CONFERENCE DETAIL & BOOKING SCREEN
// ============================================================================
class ConferenceDetailScreen extends StatefulWidget {
  final ConferenceRoom room;
  final bool isTab;

  const ConferenceDetailScreen({super.key, required this.room, this.isTab = false});

  @override
  State<ConferenceDetailScreen> createState() => _ConferenceDetailScreenState();
}

class _ConferenceDetailScreenState extends State<ConferenceDetailScreen> {
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 2));
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  final List<String> _selectedAmenities = [];

  final Set<int> _selectedResourceIds = {};
  int? _selectedMealPackageId;
  int _mealParticipants = 20;
  late TextEditingController _participantsController;

  @override
  void initState() {
    super.initState();
    _mealParticipants = widget.room.capacity > 0 ? widget.room.capacity : 20;
    _participantsController = TextEditingController(text: '$_mealParticipants');
  }

  @override
  void dispose() {
    _participantsController.dispose();
    super.dispose();
  }

  void _updateParticipants(int newCount) {
    if (newCount < 1) return;
    setState(() {
      _mealParticipants = newCount;
      _participantsController.text = '$_mealParticipants';
    });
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

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    
    final double roomCharge = (widget.room.standardPrice != null && widget.room.standardPrice! > 0)
        ? widget.room.standardPrice!
        : (widget.room.hourlyRate > 0 ? widget.room.hourlyRate : 0.0);
    const String rateLabel = "Standard Hall Price";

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
        automaticallyImplyLeading: !widget.isTab,
        leading: widget.isTab
            ? null
            : IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              ),
        title: Text(
          widget.isTab ? "Conference Hall" : "Reserve Meeting Space",
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        actions: widget.isTab
            ? [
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
              ]
            : null,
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
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: LuxuryTheme.accentEmerald.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.groups_outlined, color: LuxuryTheme.accentEmerald, size: 14),
                                      const SizedBox(width: 4),
                                      Text(
                                        "Capacity: ${widget.room.capacity} Pax",
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: LuxuryTheme.accentEmerald,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: LuxuryTheme.primaryGold.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.5)),
                                  ),
                                  child: Text(
                                    "Standard Price: ${state.formatPrice(roomCharge)}",
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: LuxuryTheme.primaryGold,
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

                // Number of Participants (People) Counter Card
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Number of Participants", style: LuxuryTheme.titleMedium),
                    if (widget.room.capacity > 0)
                      Text(
                        "Max Capacity: ${widget.room.capacity} Pax",
                        style: const TextStyle(fontSize: 11, color: LuxuryTheme.textMuted, fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: LuxuryTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: LuxuryTheme.borderLight),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: LuxuryTheme.primaryGold.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.groups_outlined, color: LuxuryTheme.primaryGold, size: 22),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Expected Headcount",
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            SizedBox(height: 2),
                            Text(
                              "Applied to catering & per-person services",
                              style: TextStyle(fontSize: 11, color: LuxuryTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _mealParticipants > 1 ? () => _updateParticipants(_mealParticipants - 1) : null,
                        icon: Icon(
                          Icons.remove_circle_outline_rounded,
                          color: _mealParticipants > 1 ? LuxuryTheme.primaryGold : Colors.white24,
                          size: 24,
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: TextField(
                          controller: _participantsController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 4),
                            border: InputBorder.none,
                          ),
                          onChanged: (val) {
                            final parsed = int.tryParse(val);
                            if (parsed != null && parsed >= 1) {
                              setState(() {
                                _mealParticipants = parsed;
                              });
                            }
                          },
                        ),
                      ),
                      IconButton(
                        onPressed: () => _updateParticipants(_mealParticipants + 1),
                        icon: const Icon(
                          Icons.add_circle_outline_rounded,
                          color: LuxuryTheme.primaryGold,
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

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
                    final totalMealCost = meal.pricePerPerson * _mealParticipants;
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
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          meal.packageName,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                        if (isSel) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            "Subtotal: ${state.formatPrice(totalMealCost)} (${state.formatPrice(meal.pricePerPerson)} × $_mealParticipants Pax)",
                                            style: const TextStyle(fontSize: 11, color: LuxuryTheme.accentEmerald, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ],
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
                const Text("Hall Amenities", style: LuxuryTheme.titleMedium),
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
                                      1,
                                      "Standard",
                                      compiledAmenities,
                                      selectedResources: resPayload,
                                      selectedMeals: mealPayload,
                                      totalPriceOverride: grandTotal,
                                      eventName: eventNameStr,
                                      numParticipants: _mealParticipants,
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