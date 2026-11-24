import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/error_dialog.dart';
import '../../state/app_state.dart';
import '../bookings/bookings_history_screen.dart';
import 'settings_screen.dart';
import 'payment_methods_screen.dart';
import 'terms_conditions_screen.dart';
import '../auth/login_screen.dart';
import '../auth/widgets/sign_in_sheet.dart';
import '../../widgets/guest_auth_sheet.dart';
import '../main_navigation.dart';
import '../../widgets/notification_center_sheet.dart';



// ============================================================================
// PROFILE SCREEN
// ============================================================================
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _showUpdateProfileBottomSheet(BuildContext context, AppState state) {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: state.userProfile.name);
    final emailController = TextEditingController(text: state.userProfile.email);
    final phoneController = TextEditingController(text: state.userProfile.phone);
    final picController = TextEditingController(text: state.userProfile.profilePicUrl);
    final genderController = TextEditingController(text: state.userProfile.gender ?? "");
    final dobController = TextEditingController(text: state.userProfile.dateOfBirth ?? "");
    final nationalityController = TextEditingController(text: state.userProfile.nationality ?? "");
    final addressController = TextEditingController(text: state.userProfile.address ?? "");
    final ninController = TextEditingController(text: state.userProfile.nin ?? "");
    final passportController = TextEditingController(text: state.userProfile.passportNumber ?? "");

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Form(
                key: formKey,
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
                          "Update Profile Details",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Icon(Icons.badge_outlined, color: LuxuryTheme.primaryGold, size: 22),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      "Keep your stay identification details accurate",
                      style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    const Divider(color: Colors.white10),
                    const SizedBox(height: 8),

                    // Inputs
                    _buildModalTextField("FULL NAME", nameController, isRequired: true),
                    const SizedBox(height: 12),
                    _buildModalTextField("EMAIL ADDRESS", emailController, isRequired: true, keyboard: TextInputType.emailAddress),
                    const SizedBox(height: 12),
                    _buildModalTextField("PHONE NUMBER", phoneController, isRequired: true, keyboard: TextInputType.phone),
                    const SizedBox(height: 12),
                    _buildModalTextField("GENDER", genderController),
                    const SizedBox(height: 12),
                    _buildModalTextField("DATE OF BIRTH (YYYY-MM-DD)", dobController, hint: "YYYY-MM-DD", isDate: true),
                    const SizedBox(height: 12),
                    _buildModalTextField("NATIONALITY", nationalityController),
                    const SizedBox(height: 12),
                    _buildModalTextField("ADDRESS", addressController),
                    const SizedBox(height: 12),
                    _buildModalTextField("NATIONAL ID (NIN)", ninController),
                    const SizedBox(height: 12),
                    _buildModalTextField("PASSPORT NUMBER", passportController),
                    const SizedBox(height: 12),
                    _buildModalTextField("AVATAR IMAGE URL", picController),
                    const SizedBox(height: 24),

                    // Submit Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (formKey.currentState!.validate()) {
                            showDialog(
                              context: context,
                              barrierDismissible: false,
                              builder: (context) => const Center(
                                child: CircularProgressIndicator(color: LuxuryTheme.primaryGold),
                              ),
                            );

                            try {
                              await state.updateProfile(
                                name: nameController.text,
                                email: emailController.text,
                                phone: phoneController.text,
                                profilePicUrl: picController.text.isNotEmpty ? picController.text : null,
                                gender: genderController.text.isNotEmpty ? genderController.text : null,
                                dateOfBirth: dobController.text.isNotEmpty ? dobController.text : null,
                                nationality: nationalityController.text.isNotEmpty ? nationalityController.text : null,
                                address: addressController.text.isNotEmpty ? addressController.text : null,
                                nin: ninController.text.isNotEmpty ? ninController.text : null,
                                passportNumber: passportController.text.isNotEmpty ? passportController.text : null,
                              );
                              if (context.mounted) {
                                Navigator.of(context).pop(); // Dismiss loading
                                Navigator.of(context).pop(); // Dismiss sheet
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text("Profile updated successfully!"),
                                    backgroundColor: LuxuryTheme.accentEmerald,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                Navigator.of(context).pop(); // Dismiss loading
                                ErrorDialog.show(
                                  context,
                                  e.toString().replaceAll('Exception: ', ''),
                                  title: "Update Failed",
                                );
                              }
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: LuxuryTheme.primaryGold,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text("SAVE CHANGES", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static Widget _buildModalTextField(
    String label,
    TextEditingController controller, {
    bool isRequired = false,
    bool isDate = false,
    String? hint,
    TextInputType keyboard = TextInputType.text,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: LuxuryTheme.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LuxuryTheme.borderLight),
      ),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
          labelStyle: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 10, fontWeight: FontWeight.bold),
          border: InputBorder.none,
        ),
        validator: (val) {
          if (isRequired && (val == null || val.isEmpty)) {
            return "This field is required";
          }
          if (isDate && val != null && val.isNotEmpty) {
            if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(val)) {
              return 'Format must be YYYY-MM-DD';
            }
          }
          return null;
        },
      ),
    );
  }

  void _showLogoutDialog(BuildContext context, AppState state) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.logout_rounded, color: Color(0xFFEF4444), size: 36),
                ),
                const SizedBox(height: 16),
                const Text(
                  "Log Out of Account?",
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Are you sure you want to log out of Seyeya Resort & Courts?",
                  style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.white24),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text("CANCEL", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          state.logout();
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (context) => const LoginScreen()),
                            (route) => false,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEF4444),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text("LOG OUT", style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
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
    final user = state.userProfile;
    final loyaltyPoints = user.loyaltyPoints ?? 0;
    final completedStays = state.roomReservations.where((res) {
      final s = res.status.toUpperCase();
      return s == 'CHECKED_OUT' || s == 'CHECKED OUT' || s == 'COMPLETED';
    }).length;
    final staysCount = !state.isLoggedIn
        ? 0
        : ((user.visitCount != null && user.visitCount! > 0)
            ? user.visitCount!
            : completedStays);
    final membershipTier = user.customerTier ?? (
      loyaltyPoints >= 1000 ? "Platinum VIP" :
      loyaltyPoints >= 500 ? "Gold VIP" :
      loyaltyPoints >= 100 ? "Silver VIP" :
      (state.isLoggedIn ? "Classic Member" : "Guest")
    );

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      extendBody: true,
      appBar: AppBar(
        backgroundColor: LuxuryTheme.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.15)),
            ),
            child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 16),
          ),
          tooltip: "Back",
          onPressed: () {
            HapticFeedback.lightImpact();
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const MainNavigation(initialTab: 0)),
              );
            }
          },
        ),
        title: const Text(
          "Guest Membership & Account",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.15)),
              ),
              child: const Icon(Icons.home_outlined, color: LuxuryTheme.primaryGold, size: 18),
            ),
            tooltip: "Home",
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const MainNavigation(initialTab: 0)),
                (route) => false,
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: _buildLuxuryFloatingNavBar(context, state),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
        children: [
          // 1. VIP MEMBERSHIP OR GUEST AUTH CARD
          if (!state.isLoggedIn)
            _buildGuestProfileCard(context)
          else
            _buildMemberProfileCard(context, state, user, membershipTier, loyaltyPoints, staysCount),
          const SizedBox(height: 24),

          // 2. ACCOUNT & RESERVATIONS GROUP
          const Text(
            "RESERVATIONS & SERVICES",
            style: TextStyle(
              color: LuxuryTheme.primaryGold,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Column(
              children: [
                _buildActionTile(
                  icon: Icons.event_note_rounded,
                  title: "My Bookings & Orders",
                  subtitle: state.isLoggedIn 
                      ? "View room, gastronomy & conference reservations"
                      : "Sign in to view your reservations & order history",
                  onTap: () {
                    if (!state.isLoggedIn) {
                      GuestAuthSheet.show(
                        context,
                        title: "Sign In to View Bookings",
                        message: "Please log in or create an account to view and manage your reservation history.",
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BookingsHistoryScreen()),
                    );
                  },
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildActionTile(
                  icon: Icons.payment_rounded,
                  title: "Saved Payment Methods",
                  subtitle: state.isLoggedIn
                      ? "Manage credit cards & mobile money handles"
                      : "Sign in to save cards for instant booking",
                  onTap: () {
                    if (!state.isLoggedIn) {
                      GuestAuthSheet.show(
                        context,
                        title: "Sign In to Manage Cards",
                        message: "Please log in or create an account to save and manage payment methods.",
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PaymentMethodsScreen()),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 3. PREFERENCES & SECURITY GROUP
          const Text(
            "PREFERENCES & SETTINGS",
            style: TextStyle(
              color: LuxuryTheme.primaryGold,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Column(
              children: [
                _buildActionTile(
                  icon: Icons.notifications_active_outlined,
                  title: "Resort Notification Center",
                  subtitle: "Suite alerts, kitchen progress & privileges",
                  trailing: state.unreadNotificationsCount > 0
                      ? Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            "${state.unreadNotificationsCount} NEW",
                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        )
                      : null,
                  onTap: () => NotificationCenterSheet.show(context),
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildActionTile(
                  icon: Icons.tune_rounded,
                  title: "App Settings & Notifications",
                  subtitle: "Language, currency, and push alerts",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SettingsScreen()),
                    );
                  },
                ),
                const Divider(color: Colors.white10, height: 1),
                _buildActionTile(
                  icon: Icons.description_outlined,
                  title: "Terms & Guest Policies",
                  subtitle: "Resort house rules and cancellation policy",
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TermsConditionsScreen()),
                    );
                  },
                ),
                const Divider(color: Colors.white10, height: 1),
                if (!state.isLoggedIn)
                  _buildActionTile(
                    icon: Icons.login_rounded,
                    title: "Sign In / Register",
                    subtitle: "Connect your Seyeya Courts guest account",
                    onTap: () => SignInSheet.show(context, navigateHomeOnSuccess: false),
                  )
                else
                  _buildActionTile(
                    icon: Icons.logout_rounded,
                    title: "Log Out",
                    subtitle: "Disconnect from this active session",
                    isDestructive: true,
                    onTap: () => _showLogoutDialog(context, state),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestProfileCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.4), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      LuxuryTheme.primaryGold.withOpacity(0.25),
                      Colors.transparent,
                    ],
                  ),
                  border: Border.all(color: LuxuryTheme.primaryGold, width: 2),
                ),
                child: const Center(
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: LuxuryTheme.primaryGold,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      "Welcome, Guest",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      "Sign in or register to manage stays & earn VIP perks",
                      style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Action Buttons: Login and Register
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: HotelTheme.goldGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ElevatedButton(
                    onPressed: () {
                      SignInSheet.show(
                        context,
                        mode: AuthMode.signIn,
                        navigateHomeOnSuccess: false,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: const Color(0xFF070E0A),
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      padding: EdgeInsets.zero,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.login_rounded, size: 16),
                        SizedBox(width: 6),
                        Text(
                          "Log In",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () {
                      SignInSheet.show(
                        context,
                        mode: AuthMode.register,
                        navigateHomeOnSuccess: false,
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: LuxuryTheme.primaryGold,
                      side: BorderSide(color: LuxuryTheme.primaryGold.withOpacity(0.85), width: 1.2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      padding: EdgeInsets.zero,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.person_add_alt_1_outlined, size: 16),
                        SizedBox(width: 6),
                        Text(
                          "Register",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Divider(color: Colors.white10, height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatusMetric("MEMBERSHIP", "Guest"),
              Container(width: 1, height: 24, color: Colors.white10),
              _buildStatusMetric("LOYALTY STATUS", "Register to Earn"),
              Container(width: 1, height: 24, color: Colors.white10),
              _buildStatusMetric("PRIVILEGES", "Browse Mode"),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMemberProfileCard(
    BuildContext context,
    AppState state,
    UserProfile user,
    String membershipTier,
    int loyaltyPoints,
    int staysCount,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: LuxuryTheme.primaryGold, width: 2),
                ),
                child: ClipOval(
                  child: (user.profilePicUrl.isNotEmpty && user.profilePicUrl.startsWith('http'))
                      ? Image.network(
                          user.profilePicUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _buildAvatarFallback(user.name),
                        )
                      : _buildAvatarFallback(user.name),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name.isNotEmpty ? user.name : "Valued Guest",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      user.email.isNotEmpty ? user.email : "No email linked",
                      style: LuxuryTheme.bodySmall,
                    ),
                    if (user.phone.isNotEmpty)
                      Text(user.phone, style: LuxuryTheme.bodySmall),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_note_rounded, color: LuxuryTheme.primaryGold, size: 26),
                onPressed: () => _showUpdateProfileBottomSheet(context, state),
              ),
            ],
          ),
          const Divider(color: Colors.white10, height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatusMetric("MEMBERSHIP", membershipTier),
              Container(width: 1, height: 24, color: Colors.white10),
              _buildStatusMetric("REWARD POINTS", "$loyaltyPoints pts"),
              Container(width: 1, height: 24, color: Colors.white10),
              _buildStatusMetric("STAYS COMPLETED", "$staysCount ${staysCount == 1 ? 'Stay' : 'Stays'}"),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusMetric(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.5),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isDestructive = false,
    Widget? trailing,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDestructive
                    ? const Color(0xFFEF4444).withOpacity(0.12)
                    : LuxuryTheme.primaryGold.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: isDestructive ? const Color(0xFFEF4444) : LuxuryTheme.primaryGold,
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isDestructive ? const Color(0xFFEF4444) : Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: LuxuryTheme.bodySmall),
                ],
              ),
            ),
            if (trailing != null) trailing,
            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white24, size: 14),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarFallback(String name) {
    final initials = name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).map((s) => s[0]).take(2).join().toUpperCase();
    return Container(
      decoration: BoxDecoration(
        color: LuxuryTheme.surfaceLight,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            LuxuryTheme.primaryGold.withOpacity(0.25),
            LuxuryTheme.surfaceLight,
          ],
        ),
      ),
      child: Center(
        child: initials.isNotEmpty
            ? Text(
                initials,
                style: const TextStyle(
                  color: LuxuryTheme.primaryGold,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              )
            : const Icon(Icons.person, color: LuxuryTheme.primaryGold, size: 32),
      ),
    );
  }

  Widget _buildLuxuryFloatingNavBar(BuildContext context, AppState state) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, right: 10, bottom: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(36),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 70,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface.withOpacity(0.85),
              borderRadius: BorderRadius.circular(36),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.4),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(context, 0, Icons.home_outlined, "Home"),
                _buildNavItem(context, 1, Icons.king_bed_outlined, "Suites"),
                _buildNavItem(context, 2, Icons.restaurant_outlined, "Dining", badgeCount: state.cartCount),
                _buildNavItem(context, 3, Icons.event_available_outlined, "Events"),
                _buildNavItem(context, 4, Icons.business_center_outlined, "Conference"),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(BuildContext context, int index, IconData icon, String label, {int badgeCount = 0}) {
    const color = LuxuryTheme.textMuted;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => MainNavigation(initialTab: index)),
          (route) => false,
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8.0),
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, color: color, size: 22),
                if (badgeCount > 0)
                  Positioned(
                    right: -6,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: LuxuryTheme.accentEmerald,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        badgeCount > 9 ? '9+' : '$badgeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}