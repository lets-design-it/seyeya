import 'package:flutter/material.dart';
import '../theme/auth_palette.dart';

class CenterShowcase extends StatelessWidget {
  final String tagline;

  const CenterShowcase({
    super.key,
    this.tagline =
        'ALPINE SUITES  •  RWENZORI VISTAS  •  RESTAURANT',
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.32),
            border: Border.all(
              color: AuthPalette.gold.withValues(alpha: 0.4),
              width: 1,
            ),
          ),
          child: Center(
            child: Icon(
              Icons.auto_awesome,
              size: 20,
              color: AuthPalette.gold.withValues(alpha: 0.85),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: Colors.black.withValues(alpha: 0.28),
            border: Border.all(color: AuthPalette.hairline, width: 0.8),
          ),
          child: Text(tagline, style: AuthType.capsuleTagline),
        ),
      ],
    );
  }
}