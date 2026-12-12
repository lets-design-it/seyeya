import 'package:flutter/material.dart';
import '../theme/hotel_theme.dart';

/// Represents an in-app and push notification within the Seyeya Courts mobile app.
class AppNotification {
  final String id;
  final String title;
  final String message;
  final String category;
  final String priority;
  final String channel;
  final String status;
  final bool isRead;
  final DateTime? readAt;
  final DateTime createdAt;
  final String? actionUrl;
  final String? referenceType;
  final String? referenceId;
  final Map<String, dynamic>? meta;

  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    this.category = 'SYSTEM',
    this.priority = 'NORMAL',
    this.channel = 'IN_APP',
    this.status = 'UNREAD',
    this.isRead = false,
    this.readAt,
    required this.createdAt,
    this.actionUrl,
    this.referenceType,
    this.referenceId,
    this.meta,
  });

  AppNotification copyWith({
    String? id,
    String? title,
    String? message,
    String? category,
    String? priority,
    String? channel,
    String? status,
    bool? isRead,
    DateTime? readAt,
    DateTime? createdAt,
    String? actionUrl,
    String? referenceType,
    String? referenceId,
    Map<String, dynamic>? meta,
  }) {
    return AppNotification(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      channel: channel ?? this.channel,
      status: status ?? this.status,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt ?? this.createdAt,
      actionUrl: actionUrl ?? this.actionUrl,
      referenceType: referenceType ?? this.referenceType,
      referenceId: referenceId ?? this.referenceId,
      meta: meta ?? this.meta,
    );
  }

  /// Strips HTML documents (e.g. `<!DOCTYPE html>`, `<style>`, `<script>`, tags)
  /// and decodes common HTML entities into clean readable plain text.
  static String sanitizeText(String raw) {
    if (raw.isEmpty) return '';
    final looksLikeHtml = RegExp(
      r'<!doctype\s+html|<html\b|<head\b|<body\b|<style\b|<script\b|<div\b|<p\b|<br\b|<table\b|<span\b|<h[1-6]\b',
      caseSensitive: false,
    ).hasMatch(raw);

    if (!looksLikeHtml && !raw.contains('&')) {
      return raw.trim();
    }

    String text = raw;
    // Remove DOCTYPE, comments, head, style, and script blocks completely
    text = text.replaceAll(RegExp(r'<!DOCTYPE[^>]*>', caseSensitive: false), '');
    text = text.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    text = text.replaceAll(RegExp(r'<head\b[^>]*>[\s\S]*?</head>', caseSensitive: false), '');
    text = text.replaceAll(RegExp(r'<style\b[^>]*>[\s\S]*?</style>', caseSensitive: false), '');
    text = text.replaceAll(RegExp(r'<script\b[^>]*>[\s\S]*?</script>', caseSensitive: false), '');

    // Preserve logical breaks before removing remaining tags
    text = text.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    text = text.replaceAll(
      RegExp(r'</(p|div|tr|li|h[1-6]|section|article|header|footer|table)>', caseSensitive: false),
      '\n',
    );
    text = text.replaceAll(RegExp(r'</(td|th)>', caseSensitive: false), ' ');
    text = text.replaceAll(RegExp(r'<[^>]+>'), '');

    // Decode common HTML entities
    const namedEntities = {
      '&nbsp;': ' ',
      '&amp;': '&',
      '&lt;': '<',
      '&gt;': '>',
      '&quot;': '"',
      '&#39;': "'",
      '&apos;': "'",
      '&mdash;': '—',
      '&ndash;': '–',
      '&bull;': '•',
      '&copy;': '©',
    };
    namedEntities.forEach((entity, replacement) {
      text = text.replaceAll(entity, replacement);
    });
    text = text.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '');
      return code != null ? String.fromCharCode(code) : m.group(0)!;
    });
    text = text.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '', radix: 16);
      return code != null ? String.fromCharCode(code) : m.group(0)!;
    });

    // Collapse whitespace cleanly while preserving single line breaks
    final lines = text
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'[ \t\r]+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .toList();

    return lines.join('\n').trim();
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) {
      if (val is String && val.isNotEmpty) {
        try {
          return DateTime.parse(val);
        } catch (_) {}
      }
      return DateTime.now();
    }

    final rawIsRead = json['is_read'] ?? json['isRead'];
    final bool readBool = rawIsRead is bool
        ? rawIsRead
        : (json['status'] == 'READ');

    final cleanedTitle = sanitizeText(json['title']?.toString() ?? 'Notification');
    final cleanedMessage = sanitizeText(json['message']?.toString() ?? '');

    return AppNotification(
      id: json['id']?.toString() ?? UniqueKey().toString(),
      title: cleanedTitle.isNotEmpty ? cleanedTitle : 'Notification',
      message: cleanedMessage,
      category: (json['category'] ?? json['notification_type'] ?? 'SYSTEM').toString().toUpperCase(),
      priority: (json['priority'] ?? 'NORMAL').toString().toUpperCase(),
      channel: (json['channel'] ?? 'IN_APP').toString().toUpperCase(),
      status: (json['status'] ?? (readBool ? 'READ' : 'UNREAD')).toString().toUpperCase(),
      isRead: readBool,
      readAt: json['read_at'] != null ? parseDate(json['read_at']) : null,
      createdAt: parseDate(json['created_at'] ?? json['createdAt']),
      actionUrl: json['action_url']?.toString() ?? json['actionUrl']?.toString(),
      referenceType: json['reference_type']?.toString() ?? json['referenceType']?.toString(),
      referenceId: json['reference_id']?.toString() ?? json['referenceId']?.toString(),
      meta: json['meta'] is Map<String, dynamic> ? json['meta'] as Map<String, dynamic> : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'category': category,
      'priority': priority,
      'channel': channel,
      'status': status,
      'is_read': isRead,
      'read_at': readAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'action_url': actionUrl,
      'reference_type': referenceType,
      'reference_id': referenceId,
      'meta': meta,
    };
  }

  /// Corresponding icon for category
  IconData get icon {
    final cat = category.toUpperCase();
    if (cat.contains('DINING') || cat.contains('RESTAURANT') || cat.contains('FOOD') || cat.contains('KITCHEN') || cat.contains('ORDER')) {
      return Icons.restaurant_rounded;
    }
    if (cat.contains('ROOM') || cat.contains('ACCOMMODATION') || cat.contains('SUITE') || cat.contains('BOOKING')) {
      return Icons.hotel_class_rounded;
    }
    if (cat.contains('CONFERENCE') || cat.contains('MEETING') || cat.contains('HALL')) {
      return Icons.meeting_room_rounded;
    }
    if (cat.contains('EVENT') || cat.contains('CONCERT')) {
      return Icons.celebration_rounded;
    }
    if (cat.contains('PAYMENT') || cat.contains('TRANSACTION') || cat.contains('USSD') || cat.contains('BILL')) {
      return Icons.receipt_long_rounded;
    }
    if (cat.contains('SPA') || cat.contains('WELLNESS')) {
      return Icons.spa_rounded;
    }
    if (cat.contains('OFFER') || cat.contains('PROMO') || cat.contains('PRIVILEGE') || cat.contains('DISCOUNT')) {
      return Icons.local_offer_rounded;
    }
    return Icons.notifications_active_rounded;
  }

  /// Theme accent color for category badge
  Color get categoryColor {
    final cat = category.toUpperCase();
    if (cat.contains('DINING') || cat.contains('RESTAURANT') || cat.contains('FOOD') || cat.contains('ORDER')) {
      return const Color(0xFFF59E0B); // Amber
    }
    if (cat.contains('ROOM') || cat.contains('ACCOMMODATION') || cat.contains('SUITE') || cat.contains('BOOKING')) {
      return LuxuryTheme.primaryGold;
    }
    if (cat.contains('CONFERENCE') || cat.contains('MEETING')) {
      return const Color(0xFF38BDF8); // Sky blue
    }
    if (cat.contains('EVENT')) {
      return const Color(0xFFA855F7); // Purple
    }
    if (cat.contains('PAYMENT')) {
      return LuxuryTheme.accentEmerald;
    }
    if (cat.contains('OFFER') || cat.contains('PROMO')) {
      return const Color(0xFFF43F5E); // Rose
    }
    return LuxuryTheme.primaryGold;
  }

  /// Formatted relative or calendar time
  String get timeAgo {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inSeconds < 45) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
    }
  }

  /// Clean display category name
  String get displayCategory {
    final cat = category.toUpperCase();
    if (cat.contains('DINING') || cat.contains('ORDER')) return 'Dining';
    if (cat.contains('ROOM') || cat.contains('BOOKING') || cat.contains('SUITE')) return 'Residence';
    if (cat.contains('CONFERENCE')) return 'Conference';
    if (cat.contains('EVENT')) return 'Events';
    if (cat.contains('PAYMENT')) return 'Payment';
    if (cat.contains('OFFER') || cat.contains('PROMO')) return 'Privilege';
    return 'Resort';
  }
}
