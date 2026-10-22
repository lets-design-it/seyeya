import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_notification.dart';
import '../widgets/push_notification_banner.dart';

/// Central Notification Service managing push banners, in-app notifications,
/// periodic syncing with backend API, and notification action dispatching.
class NotificationService {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static OverlayEntry? _currentOverlayEntry;
  static Timer? _syncTimer;

  /// Show a luxury in-app push notification banner at the top of the active screen
  static void showInAppPush(
    AppNotification notification, {
    VoidCallback? onTap,
  }) {
    final overlayState = navigatorKey.currentState?.overlay;
    if (overlayState == null) return;

    // Remove existing banner if visible
    dismissCurrent();

    // Haptic feedback for push notification arrival
    HapticFeedback.mediumImpact();

    OverlayEntry? entry;
    entry = OverlayEntry(
      builder: (context) {
        return PushNotificationBanner(
          notification: notification,
          onDismiss: () {
            if (_currentOverlayEntry == entry) {
              _currentOverlayEntry?.remove();
              _currentOverlayEntry = null;
            }
          },
          onTap: () {
            if (_currentOverlayEntry == entry) {
              _currentOverlayEntry?.remove();
              _currentOverlayEntry = null;
            }
            if (onTap != null) {
              onTap();
            }
          },
        );
      },
    );

    _currentOverlayEntry = entry;
    overlayState.insert(entry);
  }

  /// Dismiss currently displayed push notification banner
  static void dismissCurrent() {
    try {
      if (_currentOverlayEntry != null) {
        _currentOverlayEntry?.remove();
        _currentOverlayEntry = null;
      }
    } catch (_) {
      _currentOverlayEntry = null;
    }
  }

  /// Start periodic sync for notifications
  static void startPeriodicSync(Future<void> Function() syncCallback, {Duration interval = const Duration(seconds: 40)}) {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(interval, (_) async {
      try {
        await syncCallback();
      } catch (e) {
        debugPrint("Background notification sync error: $e");
      }
    });
  }

  /// Stop periodic sync
  static void stopPeriodicSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }
}
