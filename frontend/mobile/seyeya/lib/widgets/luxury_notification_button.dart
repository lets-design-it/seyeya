import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/app_state.dart';
import '../theme/hotel_theme.dart';
import 'notification_center_sheet.dart';

/// Reusable Luxury Notification Bell Button with live unread badge count
class LuxuryNotificationButton extends StatelessWidget {
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? backgroundColor;
  final Color? iconColor;
  final Border? border;
  final Function(int tabIndex)? onNavigateToTab;

  const LuxuryNotificationButton({
    super.key,
    this.onTap,
    this.size = 36,
    this.iconSize = 18,
    this.backgroundColor,
    this.iconColor,
    this.border,
    this.onNavigateToTab,
  });

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final unreadCount = state.unreadNotificationsCount;

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        if (onTap != null) {
          onTap!();
        } else {
          NotificationCenterSheet.show(context, onNavigateToTab: onNavigateToTab);
        }
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor ?? Colors.black.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(size * 0.3),
          border: border ?? Border.all(color: LuxuryTheme.borderLight),
        ),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Icon(
              unreadCount > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
              color: unreadCount > 0 ? LuxuryTheme.primaryGold : (iconColor ?? Colors.white),
              size: iconSize,
            ),
            if (unreadCount > 0)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444), // Crimson badge
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: LuxuryTheme.background, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.5),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    unreadCount > 9 ? '9+' : '$unreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8.5,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
