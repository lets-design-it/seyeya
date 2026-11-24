import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/hotel_theme.dart';
import '../screens/auth/widgets/sign_in_sheet.dart';

/// Luxury bottom sheet prompting guests to sign in or register
/// when attempting to access profile features or create orders/reservations.
class GuestAuthSheet extends StatelessWidget {
  final String title;
  final String message;
  final String? actionLabel;

  const GuestAuthSheet({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
  });

  static Future<bool> show(
    BuildContext context, {
    String title = "Account Required",
    String message = "Please sign in or create an account to proceed with your reservation.",
    String? actionLabel,
  }) async {
    HapticFeedback.lightImpact();
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      useSafeArea: true,
      builder: (_) => GuestAuthSheet(
        title: title,
        message: message,
        actionLabel: actionLabel,
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A).withValues(alpha: 0.96),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: LuxuryTheme.primaryGold.withValues(alpha: 0.35),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 30,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 14,
            bottom: MediaQuery.of(context).padding.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Top drag handle
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // Golden Emblem / Lock Halo
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      LuxuryTheme.primaryGold.withValues(alpha: 0.28),
                      Colors.transparent,
                    ],
                  ),
                  border: Border.all(
                    color: LuxuryTheme.primaryGold.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.lock_person_outlined,
                    color: LuxuryTheme.primaryGold,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Title
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),

              // Message
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: LuxuryTheme.textMuted,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),

              // Privilege highlights
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildPerk(Icons.schedule_rounded, "Live Status"),
                    Container(width: 1, height: 20, color: Colors.white10),
                    _buildPerk(Icons.workspace_premium_outlined, "VIP Points"),
                    Container(width: 1, height: 20, color: Colors.white10),
                    _buildPerk(Icons.receipt_long_outlined, "Invoices"),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Button 1: Log In (Gold solid)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: HotelTheme.goldGradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: LuxuryTheme.primaryGold.withValues(alpha: 0.28),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(context, false);
                      await SignInSheet.show(
                        context,
                        mode: AuthMode.signIn,
                        navigateHomeOnSuccess: false,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: const Color(0xFF070E0A),
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.login_rounded, size: 18),
                        SizedBox(width: 8),
                        Text(
                          "Log In to Existing Account",
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Button 2: Register (Gold outlined)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton(
                  onPressed: () async {
                    Navigator.pop(context, false);
                    await SignInSheet.show(
                      context,
                      mode: AuthMode.register,
                      navigateHomeOnSuccess: false,
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: LuxuryTheme.primaryGold,
                    side: BorderSide(
                      color: LuxuryTheme.primaryGold.withValues(alpha: 0.85),
                      width: 1.3,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(Icons.person_add_alt_1_outlined, size: 18),
                      SizedBox(width: 8),
                      Text(
                        "Create an Account",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              //const SizedBox(height: 8),

              // Dismiss / Continue as Guest
              // TextButton(
              //   onPressed: () => Navigator.pop(context, false),
              //   child: const Text(
              //     "Continue Browsing as Guest",
              //     style: TextStyle(
              //       color: LuxuryTheme.textMuted,
              //       fontSize: 12,
              //       fontWeight: FontWeight.w500,
              //     ),
              //   ),
              // ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPerk(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: LuxuryTheme.primaryGold, size: 15),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
