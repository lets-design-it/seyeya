import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/auth_palette.dart';

class SocialLoginButton extends StatelessWidget {
  final IconData? icon;
  final String? label;
  final bool isText;
  final String semanticLabel;
  final VoidCallback onTap;

  const SocialLoginButton({
    super.key,
    this.icon,
    this.label,
    this.isText = false,
    required this.semanticLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          customBorder: const CircleBorder(),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AuthPalette.fill,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.15),
                width: 1,
              ),
            ),
            child: Center(
              child: isText
                  ? Text(
                      label ?? '',
                      style: GoogleFonts.playfairDisplay(
                        color: AuthPalette.gold,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    )
                  : Icon(icon, color: Colors.white, size: 22),
            ),
          ),
        ),
      ),
    );
  }
}