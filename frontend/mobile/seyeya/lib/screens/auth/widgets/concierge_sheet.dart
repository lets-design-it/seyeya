import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/auth_palette.dart';

class ConciergeSheet {
  const ConciergeSheet._();

  static Future<void> show(BuildContext context) {
    HapticFeedback.lightImpact();
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ConciergeSheetBody(),
    );
  }
}

class _ConciergeSheetBody extends StatelessWidget {
  const _ConciergeSheetBody();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
      decoration: BoxDecoration(
        color: AuthPalette.inkSoft,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border.all(
          color: AuthPalette.gold.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AuthPalette.gold.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AuthPalette.gold.withValues(alpha: 0.8),
                      width: 1.2,
                    ),
                  ),
                  child: const Icon(
                    Icons.headset_mic_outlined,
                    color: AuthPalette.gold,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 14),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CinzelText('SEYEYA CONCIERGE'),
                    SizedBox(height: 2),
                    _MutedText('24/7 Guest Assistance & Reservations'),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 22),
            _ContactTile(
              icon: Icons.phone_in_talk_rounded,
              iconColor: AuthPalette.gold,
              title: 'Direct Front Desk',
              subtitle: '+256 772 595 855 • Kagadi Town, Uganda',
            ),
            _ContactTile(
              icon: Icons.chat_bubble_outline_rounded,
              iconColor: AuthPalette.success,
              title: 'WhatsApp Guest Desk',
              subtitle: 'Instant chat for check-in & inquiries',
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  const _ContactTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 12,
      leading: Icon(icon, color: iconColor),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.45),
          fontSize: 11,
        ),
      ),
      onTap: () => Navigator.of(context).pop(),
    );
  }
}

class _CinzelText extends StatelessWidget {
  final String text;
  const _CinzelText(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'Cinzel',
        color: Color(0xFFF3ECE0),
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        letterSpacing: 2,
      ),
    );
  }
}

class _MutedText extends StatelessWidget {
  final String text;
  const _MutedText(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AuthPalette.mutedWarm,
        fontSize: 11,
      ),
    );
  }
}