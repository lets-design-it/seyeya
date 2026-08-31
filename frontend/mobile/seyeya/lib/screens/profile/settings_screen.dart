import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../state/app_state.dart';


// ============================================================================
// SETTINGS SCREEN
// ============================================================================
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  void _showLanguageSelector(BuildContext context, AppState state) {
    final languages = [
      {"name": "English (US)", "flag": "🇺🇸"},
      {"name": "French (FR)", "flag": "🇫🇷"},
      {"name": "German (DE)", "flag": "🇩🇪"},
      {"name": "Spanish (ES)", "flag": "🇪🇸"},
      {"name": "Swahili (KE)", "flag": "🇰🇪"},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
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
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  Text(
                    "Select App Language",
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Icon(Icons.language_rounded, color: LuxuryTheme.primaryGold, size: 22),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                "Choose your preferred language for bookings & concierges",
                style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10),
              const SizedBox(height: 8),
              ...languages.map((langMap) {
                final lang = langMap["name"]!;
                final flag = langMap["flag"]!;
                final isSelected = state.appLanguage == lang;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      state.updateLanguage(lang);
                      Navigator.of(context).pop();
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 14.0),
                      decoration: BoxDecoration(
                        color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.12) : LuxuryTheme.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text(flag, style: const TextStyle(fontSize: 18)),
                              const SizedBox(width: 12),
                              Text(
                                lang,
                                style: TextStyle(
                                  color: isSelected ? LuxuryTheme.primaryGold : Colors.white,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          if (isSelected)
                            const Icon(Icons.check_circle_rounded, color: LuxuryTheme.primaryGold, size: 20),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  void _showCurrencySelector(BuildContext context, AppState state) {
    final currencies = [
      {"code": "UGX", "name": "Ugandan Shilling", "symbol": "USh"},
      {"code": "USD", "name": "United States Dollar", "symbol": "\$"},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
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
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  Text(
                    "Display Currency",
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Icon(Icons.monetization_on_outlined, color: LuxuryTheme.primaryGold, size: 22),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                "Select default currency for rooms, dining & event pricing",
                style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10),
              const SizedBox(height: 8),
              ...currencies.map((curr) {
                final code = curr["code"]!;
                final name = curr["name"]!;
                final symbol = curr["symbol"]!;
                final isSelected = state.selectedCurrency == code;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      state.updateCurrency(code);
                      Navigator.of(context).pop();
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 14.0),
                      decoration: BoxDecoration(
                        color: isSelected ? LuxuryTheme.primaryGold.withOpacity(0.12) : LuxuryTheme.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.surfaceLight,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  symbol,
                                  style: TextStyle(
                                    color: isSelected ? Colors.black : Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    code,
                                    style: TextStyle(
                                      color: isSelected ? LuxuryTheme.primaryGold : Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(name, style: LuxuryTheme.bodySmall),
                                ],
                              ),
                            ],
                          ),
                          if (isSelected)
                            const Icon(Icons.check_circle_rounded, color: LuxuryTheme.primaryGold, size: 20),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      appBar: AppBar(
        backgroundColor: LuxuryTheme.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          "Settings & Preferences",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
        children: [
          // 1. NOTIFICATIONS & ALERTS
          _buildSectionHeader("NOTIFICATIONS & ALERTS"),
          Container(
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Column(
              children: [
                _buildSwitchTile(
                  icon: Icons.notifications_active_outlined,
                  title: "Push Notifications",
                  subtitle: "Instant suite status, kitchen progress & gate codes",
                  value: state.pushNotificationsEnabled,
                  onChanged: (v) {
                    HapticFeedback.lightImpact();
                    state.togglePushNotifications(v);
                  },
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildSwitchTile(
                  icon: Icons.mark_email_read_outlined,
                  title: "Email & Special Offers",
                  subtitle: "Curated weekend privileges, promo discounts & itineraries",
                  value: state.emailOffersEnabled,
                  onChanged: (v) {
                    HapticFeedback.lightImpact();
                    state.toggleEmailOffers(v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 2. SECURITY & AUTHENTICATION
          _buildSectionHeader("SECURITY & ACCESS"),
          Container(
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Column(
              children: [
                _buildSwitchTile(
                  icon: Icons.fingerprint_rounded,
                  title: "Biometric Sign-In",
                  subtitle: "Unlock app, digital key & folios with FaceID/TouchID",
                  value: state.biometricLoginEnabled,
                  onChanged: (v) {
                    HapticFeedback.lightImpact();
                    state.toggleBiometricLogin(v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 3. REGIONAL & DISPLAY PREFERENCES
          _buildSectionHeader("REGIONAL & SYSTEM PREFERENCES"),
          Container(
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Column(
              children: [
                _buildInteractiveTile(
                  icon: Icons.language_rounded,
                  title: "App Language",
                  subtitle: "Interface language across orders and reservations",
                  valueDisplay: state.appLanguage,
                  onTap: () => _showLanguageSelector(context, state),
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildInteractiveTile(
                  icon: Icons.currency_exchange_rounded,
                  title: "Display Currency",
                  subtitle: "Default display currency for resort services",
                  valueDisplay: state.selectedCurrency,
                  onTap: () => _showCurrencySelector(context, state),
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildSwitchTile(
                  icon: Icons.light_mode_outlined,
                  title: "Light Mode",
                  subtitle: "Switch to warm light theme instead of Deep Obsidian",
                  value: state.isLightMode,
                  onChanged: (v) {
                    HapticFeedback.lightImpact();
                    state.toggleLightMode(v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 4. ABOUT & VERSION
          _buildSectionHeader("SYSTEM INFORMATION"),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.04),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.info_outline_rounded, color: LuxuryTheme.primaryGold, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text("Application Version", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                        SizedBox(height: 2),
                        Text("Build 2026.4.1 (Production)", style: LuxuryTheme.bodySmall),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: LuxuryTheme.accentEmerald.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text("Up to date", style: TextStyle(color: LuxuryTheme.accentEmerald, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 8.0, bottom: 8.0),
      child: Text(
        title,
        style: const TextStyle(
          color: LuxuryTheme.primaryGold,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: LuxuryTheme.primaryGold.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: LuxuryTheme.primaryGold, size: 18),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: LuxuryTheme.bodySmall),
                ],
              ),
            ),
            Switch.adaptive(
              value: value,
              activeColor: LuxuryTheme.primaryGold,
              activeTrackColor: LuxuryTheme.primaryGold.withOpacity(0.35),
              inactiveThumbColor: LuxuryTheme.textMuted,
              inactiveTrackColor: Colors.white10,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractiveTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required String valueDisplay,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: LuxuryTheme.primaryGold.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: LuxuryTheme.primaryGold, size: 18),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: LuxuryTheme.bodySmall),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: LuxuryTheme.primaryGold.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    valueDisplay,
                    style: const TextStyle(
                      color: LuxuryTheme.primaryGold,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward_ios_rounded, color: LuxuryTheme.primaryGold, size: 10),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}