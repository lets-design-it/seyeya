import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_notification.dart';
import '../state/app_state.dart';
import '../theme/hotel_theme.dart';

/// Modal bottom sheet displaying the interactive Resort Notification Center
class NotificationCenterSheet extends StatefulWidget {
  final Function(int tabIndex)? onNavigateToTab;

  const NotificationCenterSheet({
    super.key,
    this.onNavigateToTab,
  });

  /// Static helper to open the notification center from anywhere
  static void show(BuildContext context, {Function(int tabIndex)? onNavigateToTab}) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => NotificationCenterSheet(onNavigateToTab: onNavigateToTab),
    );
  }

  @override
  State<NotificationCenterSheet> createState() => _NotificationCenterSheetState();
}

class _NotificationCenterSheetState extends State<NotificationCenterSheet> {
  String _selectedFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = AppStateProvider.of(context);
      state.fetchNotifications();
    });
  }

  List<AppNotification> _filterNotifications(List<AppNotification> list) {
    if (_selectedFilter == 'ALL') return list;
    if (_selectedFilter == 'DINING') {
      return list.where((n) => n.category.contains('DINING') || n.category.contains('ORDER') || n.category.contains('RESTAURANT')).toList();
    }
    if (_selectedFilter == 'RESIDENCE') {
      return list.where((n) => n.category.contains('ROOM') || n.category.contains('BOOKING') || n.category.contains('SUITE')).toList();
    }
    if (_selectedFilter == 'CONFERENCE') {
      return list.where((n) => n.category.contains('CONFERENCE') || n.category.contains('MEETING')).toList();
    }
    if (_selectedFilter == 'PRIVILEGES') {
      return list.where((n) => n.category.contains('OFFER') || n.category.contains('PROMO') || n.category.contains('SPA')).toList();
    }
    return list;
  }

  void _showNotificationDetail(BuildContext context, AppNotification notif, AppState state) {
    // Mark as read immediately
    if (!notif.isRead) {
      state.markNotificationAsRead(notif.id);
    }

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: LuxuryTheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(22.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: notif.categoryColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: notif.categoryColor.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          Icon(notif.icon, size: 14, color: notif.categoryColor),
                          const SizedBox(width: 6),
                          Text(
                            notif.displayCategory.toUpperCase(),
                            style: TextStyle(
                              color: notif.categoryColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      notif.timeAgo,
                      style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  notif.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  notif.message,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                const Divider(color: Colors.white12, height: 1),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text("Dismiss", style: TextStyle(color: LuxuryTheme.textMuted)),
                    ),
                    if (notif.referenceType != null && widget.onNavigateToTab != null) ...[
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: LuxuryTheme.primaryGold,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          Navigator.of(context).pop(); // Close sheet too
                          if (notif.category.contains('DINING') || notif.category.contains('ORDER')) {
                            widget.onNavigateToTab!(2); // Restaurant tab
                          } else if (notif.category.contains('ROOM') || notif.category.contains('BOOKING')) {
                            widget.onNavigateToTab!(1); // Rooms tab
                          } else if (notif.category.contains('CONFERENCE')) {
                            widget.onNavigateToTab!(4); // Conference tab
                          }
                        },
                        child: const Text("View Details", style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final allNotifs = state.notifications;
    final filtered = _filterNotifications(allNotifs);
    final unreadCount = state.unreadNotificationsCount;
    final maxHeight = MediaQuery.of(context).size.height * 0.85;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          const SizedBox(height: 12),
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
          const SizedBox(height: 16),

          // Header Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: LuxuryTheme.primaryGold.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.notifications_active_rounded,
                        color: LuxuryTheme.primaryGold,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      "Resort Notifications",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
                if (unreadCount > 0)
                  InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      state.markAllNotificationsAsRead();
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: LuxuryTheme.primaryGold.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: LuxuryTheme.primaryGold.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.done_all_rounded, size: 13, color: LuxuryTheme.primaryGold),
                          const SizedBox(width: 4),
                          Text(
                            "$unreadCount UNREAD • Mark all",
                            style: const TextStyle(
                              color: LuxuryTheme.primaryGold,
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: LuxuryTheme.accentEmerald.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.check_circle_rounded, size: 12, color: LuxuryTheme.accentEmerald),
                        SizedBox(width: 4),
                        Text(
                          "ALL CAUGHT UP",
                          style: TextStyle(
                            color: LuxuryTheme.accentEmerald,
                            fontWeight: FontWeight.bold,
                            fontSize: 9,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Horizontal Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                _buildFilterChip('ALL', 'All (${allNotifs.length})'),
                _buildFilterChip('DINING', 'Dining & Orders'),
                _buildFilterChip('RESIDENCE', 'Suites & Stays'),
                _buildFilterChip('CONFERENCE', 'Conferences'),
                _buildFilterChip('PRIVILEGES', 'Privileges & Offers'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white10, height: 1),

          // Notifications List
          Flexible(
            child: filtered.isEmpty
                ? _buildEmptyState()
                : ListView.separated(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return Dismissible(
                        key: ValueKey('notif_item_${item.id}'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
                        ),
                        onDismissed: (_) {
                          HapticFeedback.lightImpact();
                          state.deleteNotification(item.id);
                        },
                        child: _buildNotificationCard(context, item, state),
                      );
                    },
                  ),
          ),

          // Push Notifications Quick Status Banner at bottom
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: LuxuryTheme.background,
              border: const Border(top: BorderSide(color: Colors.white10, width: 1)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      state.pushNotificationsEnabled ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
                      color: state.pushNotificationsEnabled ? LuxuryTheme.primaryGold : LuxuryTheme.textMuted,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.pushNotificationsEnabled ? "Push Notifications Active" : "Push Notifications Silenced",
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          "Instant alerts for order status & room keys",
                          style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 10),
                        ),
                      ],
                    ),
                  ],
                ),
                Switch.adaptive(
                  value: state.pushNotificationsEnabled,
                  activeColor: LuxuryTheme.primaryGold,
                  onChanged: (v) {
                    HapticFeedback.lightImpact();
                    state.togglePushNotifications(v);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _selectedFilter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _selectedFilter = key;
          });
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? LuxuryTheme.primaryGold.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? LuxuryTheme.primaryGold : Colors.white12,
              width: 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? LuxuryTheme.primaryGold : Colors.white70,
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationCard(BuildContext context, AppNotification item, AppState state) {
    return InkWell(
      onTap: () => _showNotificationDetail(context, item, state),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: LuxuryTheme.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: !item.isRead ? LuxuryTheme.primaryGold.withValues(alpha: 0.45) : LuxuryTheme.borderLight,
            width: !item.isRead ? 1.3 : 1.0,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category Icon Badge
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: item.categoryColor.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(color: item.categoryColor.withValues(alpha: 0.4)),
              ),
              child: Icon(item.icon, color: item.categoryColor, size: 20),
            ),
            const SizedBox(width: 12),
            // Text Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                item.title,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: !item.isRead ? FontWeight.bold : FontWeight.w600,
                                  fontSize: 13,
                                  letterSpacing: -0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!item.isRead) ...[
                              const SizedBox(width: 6),
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: LuxuryTheme.primaryGold,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Text(
                        item.timeAgo,
                        style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 10),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              color: LuxuryTheme.textMuted,
              size: 38,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            "No Notifications Found",
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            "You are all caught up with your resort privileges, room reservations, and culinary updates.",
            textAlign: TextAlign.center,
            style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}
