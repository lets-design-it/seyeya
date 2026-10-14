import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/hotel_theme.dart';
import '../../models/food_item.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/order_tracker_sheet.dart';
import '../../state/app_state.dart';
import '../main_navigation.dart';
import '../auth/login_screen.dart';



// ============================================================================
// BOOKINGS & ORDERS HISTORY SCREEN
// ============================================================================
class BookingsHistoryScreen extends StatefulWidget {
  const BookingsHistoryScreen({super.key});

  @override
  State<BookingsHistoryScreen> createState() => _BookingsHistoryScreenState();
}

class _BookingsHistoryScreenState extends State<BookingsHistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Timer? _pollingTimer;

  String _formatDate(DateTime? dt) {
    if (dt == null) return "N/A";
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return "${dt.day} ${months[dt.month - 1]} ${dt.year}";
  }

  String _formatTimestamp(DateTime? dt) {
    if (dt == null) return "Recently";
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return "${_formatDate(dt)} at $hour:$minute $period";
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAllData();
    });

    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        _refreshAllData(silent: true);
      }
    });

    // Background polling for live status monitoring (e.g., hall approvals & kitchen progress)
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        _refreshAllData(silent: true);
      }
    });
  }

  Future<void> _refreshAllData({bool silent = false}) async {
    final state = AppStateProvider.of(context);
    if (!state.isLoggedIn) return;

    await Future.wait([
      state.fetchRoomReservations(),
      state.fetchFoodOrders(),
      state.fetchConferenceReservations(),
    ]);
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final canPop = Navigator.canPop(context);

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      appBar: AppBar(
        backgroundColor: LuxuryTheme.background,
        elevation: 0,
        leading: canPop
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
        title: const Text(
          "Itinerary & Active Orders",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 1. FLOATING LUXURY SEGMENTED TAB BAR
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
            child: Container(
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: LuxuryTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: LuxuryTheme.borderLight),
              ),
              child: TabBar(
                controller: _tabController,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: LuxuryTheme.primaryGold,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: LuxuryTheme.primaryGold.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                labelColor: Colors.black,
                unselectedLabelColor: LuxuryTheme.textMuted,
                labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 0.5),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
                tabs: const [
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.king_bed_outlined, size: 15),
                        SizedBox(width: 6),
                        Text("STAYS"),
                      ],
                    ),
                  ),
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.restaurant_outlined, size: 15),
                        SizedBox(width: 6),
                        Text("DINING"),
                      ],
                    ),
                  ),
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.business_center_outlined, size: 15),
                        SizedBox(width: 6),
                        Text("EVENTS"),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 2. TAB VIEWS
          Expanded(
            child: TabBarView(
              controller: _tabController,
              physics: const BouncingScrollPhysics(),
              children: [
                _buildStaysTab(context, state),
                _buildDiningTab(context, state),
                _buildConferencesTab(context, state),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STAYS TAB
  // ==========================================
  Widget _buildStaysTab(BuildContext context, AppState state) {
    if (!state.isLoggedIn) return _buildLoginRequiredState(context);

    if (state.roomReservations.isEmpty) {
      return _buildEmptyState(
        context,
        Icons.king_bed_outlined,
        "No Active Room Reservations",
        "Experience bespoke savannah luxury. Reserve private cabanas, villas, and oceanfront suites.",
        "Browse Residences",
        1,
      );
    }

    return RefreshIndicator(
      onRefresh: () => _refreshAllData(),
      color: LuxuryTheme.primaryGold,
      backgroundColor: LuxuryTheme.surface,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
        itemCount: state.roomReservations.length,
        itemBuilder: (context, index) {
          final res = state.roomReservations[index];
          final nights = res.checkOut.difference(res.checkIn).inDays.clamp(1, 365);
          final guestNames = res.guestDetails.isNotEmpty
              ? res.guestDetails.map((g) => (g['guest_name'] ?? 'Guest').toString()).where((n) => n.isNotEmpty).join(' • ')
              : null;
          final occupancyText = guestNames != null && guestNames.isNotEmpty
              ? "${res.guests} Registered Guests ($guestNames)"
              : "${res.guests} Registered Guests";

          return _buildFolioCard(
            title: res.room.name,
            imageUrl: res.room.imageUrl,
            status: res.status,
            reference: res.bookingReference,
            createdAt: res.createdAt ?? res.checkIn,
            totalPrice: state.formatPrice(res.totalPrice),
            infoRows: [
              _FolioRow(
                icon: Icons.calendar_today_rounded,
                label: "Stay Dates",
                value: "${_formatDate(res.checkIn)} → ${_formatDate(res.checkOut)} ($nights nights)",
              ),
              _FolioRow(
                icon: Icons.people_outline_rounded,
                label: "Occupancy & Guests",
                value: occupancyText,
              ),
              _FolioRow(
                icon: Icons.vpn_key_outlined,
                label: "Digital Key",
                value: "Ready on Check-In Day",
              ),
            ],
          );
        },
      ),
    );
  }

  // ==========================================
  // DINING TAB
  // ==========================================
  Widget _buildDiningTab(BuildContext context, AppState state) {
    if (!state.isLoggedIn) return _buildLoginRequiredState(context);

    if (state.foodOrders.isEmpty) {
      return _buildEmptyState(
        context,
        Icons.restaurant_menu_rounded,
        "No Active Dining Orders",
        "Craving fine delicacies? Discover our gourmet à la carte menu and order directly to your suite or table.",
        "Explore Menu",
        2,
      );
    }

    return RefreshIndicator(
      onRefresh: () => _refreshAllData(),
      color: LuxuryTheme.primaryGold,
      backgroundColor: LuxuryTheme.surface,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
        itemCount: state.foodOrders.length,
        itemBuilder: (context, index) {
          final order = state.foodOrders[index];

          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: LuxuryTheme.borderLight),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header: Delivery Location & Status
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${order.deliveryMethod} • ${order.destinationDetail}",
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _formatTimestamp(order.orderTime),
                              style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _buildStatusBadge(order.status),
                          const SizedBox(height: 4),
                          _buildPaymentBadge(order.paymentStatus),
                        ],
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white10, height: 24),

                  // Item breakdown
                  ...order.items.map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: LuxuryTheme.primaryGold.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              "${item.quantity}x",
                              style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 11),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.foodItem.name,
                                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                                if (item.notes != null && item.notes!.isNotEmpty)
                                  Text(
                                    item.notes!,
                                    style: TextStyle(
                                      color: LuxuryTheme.primaryGold.withOpacity(0.8),
                                      fontSize: 11,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            state.formatPrice(item.totalPrice),
                            style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    );
                  }),

                  const Divider(color: Colors.white10, height: 20),

                  // Reference & Price
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _buildReferencePill(order.orderReference),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (order.amountPaid > 0 || order.balanceDue > 0) ...[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text("Paid: ", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10)),
                                Text(
                                  state.formatPrice(order.amountPaid),
                                  style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 11),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text("Balance: ", style: TextStyle(color: order.balanceDue > 0 ? HotelTheme.accentOrange : LuxuryTheme.textMuted, fontSize: 10)),
                                Text(
                                  state.formatPrice(order.balanceDue),
                                  style: TextStyle(
                                    color: order.balanceDue > 0 ? HotelTheme.accentOrange : Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                          ],
                          Text(
                            state.formatPrice(order.totalPrice),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15),
                          ),
                          const Text("Total Charged", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 9)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Action Buttons Row
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            OrderTrackerSheet.show(context, order);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(Icons.radar_rounded, color: LuxuryTheme.primaryGold, size: 16),
                                SizedBox(width: 6),
                                Text(
                                  "TRACKER",
                                  style: TextStyle(
                                    color: LuxuryTheme.primaryGold,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (order.balanceDue > 0 || order.paymentStatus.toLowerCase().contains("partially")) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              _showPayBalanceSheet(context, state, order);
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    HotelTheme.primaryGold,
                                    HotelTheme.accentOrange,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: HotelTheme.primaryGold.withOpacity(0.3),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.payment_rounded, color: Colors.black, size: 16),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      "PAY BAL (${state.formatPrice(order.balanceDue)})",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 10,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // CONFERENCES TAB
  // ==========================================
  Widget _buildConferencesTab(BuildContext context, AppState state) {
    if (!state.isLoggedIn) return _buildLoginRequiredState(context);

    if (state.conferenceReservations.isEmpty) {
      return _buildEmptyState(
        context,
        Icons.business_center_outlined,
        "No Event Hall Bookings",
        "Planning an executive summit, seminar, or board meeting? Reserve our dedicated venues.",
        "Browse Venues",
        3,
      );
    }

    return RefreshIndicator(
      onRefresh: () => _refreshAllData(),
      color: LuxuryTheme.primaryGold,
      backgroundColor: LuxuryTheme.surface,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
        itemCount: state.conferenceReservations.length,
        itemBuilder: (context, index) {
          final res = state.conferenceReservations[index];
          final bool isPending = res.status.toLowerCase().contains("pend");

          return _buildFolioCard(
            title: res.conferenceRoom.name,
            imageUrl: res.conferenceRoom.imageUrl,
            status: res.status,
            paymentStatus: res.paymentStatus,
            reference: res.bookingReference,
            createdAt: res.date,
            totalPrice: state.formatPrice(res.totalPrice),
            infoRows: [
              _FolioRow(
                icon: Icons.event_available_rounded,
                label: "Reserved Date",
                value: _formatDate(res.date),
              ),
              _FolioRow(
                icon: Icons.schedule_rounded,
                label: "Session Slot",
                value: "${res.startTime.format(context)} (${res.durationHours} Hours)",
              ),
              _FolioRow(
                icon: Icons.chair_alt_rounded,
                label: "Seating Setup",
                value: res.setupLayout,
              ),
              _FolioRow(
                icon: isPending ? Icons.hourglass_top_rounded : Icons.verified_outlined,
                label: "Reservation Status",
                value: res.status.toUpperCase(),
              ),
              if (res.selectedAmenities.isNotEmpty)
                _FolioRow(
                  icon: Icons.add_circle_outline_rounded,
                  label: "AV & Extras",
                  value: res.selectedAmenities.join(', '),
                ),
            ],
            extraFooter: isPending
                ? Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.3)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.hourglass_top_rounded, color: Color(0xFFF59E0B), size: 14),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "Pending Confirmation: Event venue coordinator is reviewing availability.",
                            style: TextStyle(
                              color: Color(0xFFF59E0B),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : null,
          );
        },
      ),
    );
  }

  // ==========================================
  // REUSABLE LUXURY FOLIO CARD
  // ==========================================
  Widget _buildFolioCard({
    required String title,
    required String imageUrl,
    required String status,
    String? paymentStatus,
    required String reference,
    required DateTime createdAt,
    required String totalPrice,
    required List<_FolioRow> infoRows,
    Widget? extraFooter,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: LuxuryTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top: Thumbnail + Title + Status
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    imageUrl,
                    width: 68,
                    height: 68,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 68,
                      height: 68,
                      color: LuxuryTheme.surfaceLight,
                      child: const Icon(Icons.apartment_rounded, color: LuxuryTheme.primaryGold),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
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
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.white,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (paymentStatus != null && paymentStatus.isNotEmpty) ...[
                                _buildPaymentBadge(paymentStatus),
                                const SizedBox(width: 6),
                              ],
                              _buildStatusBadge(status),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatTimestamp(createdAt),
                        style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(color: Colors.white10, height: 24),

            // Key-value metadata
            ...infoRows.map((row) => Padding(
                  padding: const EdgeInsets.only(bottom: 6.0),
                  child: Row(
                    children: [
                      Icon(row.icon, color: LuxuryTheme.primaryGold, size: 14),
                      const SizedBox(width: 8),
                      Text(
                        "${row.label}: ",
                        style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w500),
                      ),
                      Expanded(
                        child: Text(
                          row.value,
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                )),

            const Divider(color: Colors.white10, height: 20),

            // Reference & Total Charge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildReferencePill(reference),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      totalPrice,
                      style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                    const Text("Total Charge", style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 9)),
                  ],
                ),
              ],
            ),
            if (extraFooter != null) extraFooter,
          ],
        ),
      ),
    );
  }

  // --- SUB-WIDGETS ---
  Widget _buildStatusBadge(String status) {
    Color bg;
    Color fg;
    final lower = status.toLowerCase();

    if (lower.contains("confirm") || lower.contains("deliver") || lower.contains("complet")) {
      bg = LuxuryTheme.accentEmerald.withOpacity(0.15);
      fg = LuxuryTheme.accentEmerald;
    } else if (lower.contains("prep") || lower.contains("pend") || lower.contains("reserv")) {
      bg = const Color(0xFFF59E0B).withOpacity(0.15);
      fg = const Color(0xFFF59E0B);
    } else if (lower.contains("cancel") || lower.contains("declin") || lower.contains("reject")) {
      bg = const Color(0xFFEF4444).withOpacity(0.15);
      fg = const Color(0xFFEF4444);
    } else {
      bg = Colors.white.withOpacity(0.1);
      fg = LuxuryTheme.textMuted;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg.withOpacity(0.4)),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(color: fg, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.5),
      ),
    );
  }

  Widget _buildPaymentBadge(String paymentStatus) {
    Color bg;
    Color fg;
    final lower = paymentStatus.toLowerCase();

    if (lower.contains("partially")) {
      bg = LuxuryTheme.primaryGold.withOpacity(0.15);
      fg = LuxuryTheme.primaryGold;
    } else if (lower == "paid") {
      bg = LuxuryTheme.accentEmerald.withOpacity(0.15);
      fg = LuxuryTheme.accentEmerald;
    } else {
      bg = const Color(0xFFEF4444).withOpacity(0.15);
      fg = const Color(0xFFEF4444);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg.withOpacity(0.4)),
      ),
      child: Text(
        paymentStatus.toUpperCase(),
        style: TextStyle(color: fg, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.5),
      ),
    );
  }

  void _showPayBalanceSheet(BuildContext context, AppState state, FoodOrder order) {
    String selectedMethod = 'mobile_money';
    bool isProcessing = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: LuxuryTheme.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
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
                      const Icon(Icons.account_balance_wallet_rounded, color: LuxuryTheme.primaryGold, size: 22),
                      const SizedBox(width: 10),
                      const Text(
                        "Settle Order Balance",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Order Ref: ${order.orderReference}",
                    style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
                  ),
                  const Divider(color: Colors.white10, height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Total Order Price", style: TextStyle(color: Colors.white70, fontSize: 13)),
                      Text(state.formatPrice(order.totalPrice), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Deposit Already Paid", style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 13)),
                      Text(state.formatPrice(order.amountPaid), style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 13, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const Divider(color: Colors.white10, height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("REMAINING BALANCE DUE", style: TextStyle(color: HotelTheme.accentOrange, fontWeight: FontWeight.bold, fontSize: 13)),
                      Text(
                        state.formatPrice(order.balanceDue),
                        style: TextStyle(color: HotelTheme.accentOrange, fontWeight: FontWeight.w900, fontSize: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text("Payment Method", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.phone_android_rounded, color: LuxuryTheme.primaryGold),
                    title: const Text("Mobile Money (MTN / Airtel)", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                    subtitle: const Text("Instant USSD Prompt to handset", style: TextStyle(color: Colors.white54, fontSize: 11)),
                    trailing: Radio<String>(
                      value: 'mobile_money',
                      groupValue: selectedMethod,
                      activeColor: LuxuryTheme.primaryGold,
                      onChanged: (val) => setModalState(() => selectedMethod = val!),
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.credit_card_rounded, color: LuxuryTheme.primaryGold),
                    title: const Text("Saved Card / Visa", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                    subtitle: const Text("Charged directly to account", style: TextStyle(color: Colors.white54, fontSize: 11)),
                    trailing: Radio<String>(
                      value: 'card',
                      groupValue: selectedMethod,
                      activeColor: LuxuryTheme.primaryGold,
                      onChanged: (val) => setModalState(() => selectedMethod = val!),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isProcessing
                          ? null
                          : () async {
                              setModalState(() => isProcessing = true);
                              HapticFeedback.mediumImpact();
                              await state.updateFoodOrderPayment(
                                order.id,
                                order.totalPrice,
                                "Paid",
                              );
                              if (mounted) {
                                Navigator.pop(sheetCtx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: LuxuryTheme.surface,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                    content: Row(
                                      children: [
                                        Icon(Icons.check_circle_rounded, color: HotelTheme.success, size: 20),
                                        const SizedBox(width: 10),
                                        const Expanded(
                                          child: Text(
                                            "Balance Paid Successfully! Your order is now fully settled.",
                                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: LuxuryTheme.primaryGold,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: isProcessing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                            )
                          : Text(
                              "PAY ${state.formatPrice(order.balanceDue)} NOW",
                              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13),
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

  Widget _buildReferencePill(String ref) {
    return GestureDetector(
      onTap: () {
        Clipboard.setData(ClipboardData(text: ref));
        HapticFeedback.lightImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Reference $ref copied to clipboard"),
            backgroundColor: LuxuryTheme.surfaceLight,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: LuxuryTheme.background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: LuxuryTheme.borderLight),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "REF: $ref",
              style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.copy_rounded, color: LuxuryTheme.textMuted, size: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    IconData icon,
    String title,
    String description,
    String buttonText,
    int redirectTab,
  ) {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: LuxuryTheme.surface,
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Icon(icon, size: 40, color: LuxuryTheme.primaryGold),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: const TextStyle(fontSize: 12, color: LuxuryTheme.textMuted, height: 1.4),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: LuxuryTheme.primaryGold,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            onPressed: () {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => MainNavigation(initialTab: redirectTab)),
                (route) => false,
              );
            },
            child: Text(buttonText, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginRequiredState(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: LuxuryTheme.surface,
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: const Icon(Icons.lock_outline_rounded, size: 40, color: LuxuryTheme.primaryGold),
          ),
          const SizedBox(height: 16),
          const Text(
            "Authentication Required",
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 8),
          const Text(
            "Log in to view active reservations, folio statements, and live order tracking.",
            style: TextStyle(fontSize: 12, color: LuxuryTheme.textMuted, height: 1.4),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: LuxuryTheme.primaryGold,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
            child: const Text("LOG IN", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _FolioRow {
  final IconData icon;
  final String label;
  final String value;
  const _FolioRow({required this.icon, required this.label, required this.value});
}