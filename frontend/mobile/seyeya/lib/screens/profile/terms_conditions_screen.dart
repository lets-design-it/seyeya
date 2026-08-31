import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/hotel_theme.dart';

// ============================================================================
// TERMS & CONDITIONS SCREEN
// ============================================================================
class TermsConditionsScreen extends StatelessWidget {
  const TermsConditionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
          "Terms & House Policies",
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
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 80),
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.3)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: LuxuryTheme.primaryGold.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.gavel_rounded, color: LuxuryTheme.primaryGold, size: 22),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        "Revision 2026.1",
                        style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  "Guest Agreement & Resort Terms",
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  "Effective for all accommodations, culinary dining, and venue bookings.",
                  style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Policy Sections
          _buildPolicyCard(
            index: "01",
            icon: Icons.verified_user_outlined,
            title: "Agreement to Terms",
            body:
                "By accessing the mobile portal and reserving accommodations, gastronomy experiences, or conference halls with Seyeya Resort & Spa, you express full agreement to be bound by these Terms and Conditions and all applicable hospitality regulations.",
          ),
          _buildPolicyCard(
            index: "02",
            icon: Icons.king_bed_outlined,
            title: "Residences & Check-In Policies",
            body:
                "Suites and villas are confirmed subject to availability. Standard check-in is from 3:00 PM, and check-out is by 11:00 AM local time. Requests for early check-in or late check-out privileges are accommodated upon resort availability and may incur supplemental suite charges.",
          ),
          _buildPolicyCard(
            index: "03",
            icon: Icons.event_busy_outlined,
            title: "Cancellation & Refund Policies",
            body:
                "Flexible bookings may be modified or cancelled free of charge up to 24 hours prior to scheduled check-in. Cancellations made within the 24-hour window will incur a fee equal to the first night's room rate plus service charges. Non-refundable saver rates remain non-refundable upon confirmation.",
          ),
          _buildPolicyCard(
            index: "04",
            icon: Icons.restaurant_outlined,
            title: "Gourmet Dining & Room Delivery",
            body:
                "Room service culinary orders are final once custom chef preparation has commenced. Delivery times are estimated based on live kitchen capacity. A standard 10% service and delivery charge is applied to all suite gastronomy requests.",
          ),
          _buildPolicyCard(
            index: "05",
            icon: Icons.business_center_outlined,
            title: "Conference Halls & Events",
            body:
                "Event hall reservations require a holding deposit of 30% if cancelled within 7 days of the scheduled session. Requests for dedicated audiovisual equipment or custom seating layouts must be submitted at least 48 hours in advance.",
          ),
          _buildPolicyCard(
            index: "06",
            icon: Icons.shield_outlined,
            title: "Guest Conduct & Liability",
            body:
                "Guests are expected to maintain an orderly and respectful environment. The resort reserves the right to terminate room agreements for disorderly conduct. The primary guest assumes financial responsibility for any damages to room furniture, electronic systems, or digital keys during their stay.",
          ),
          _buildPolicyCard(
            index: "07",
            icon: Icons.lock_outline_rounded,
            title: "Confidentiality & Data Security",
            body:
                "All profile details, digital keys, and saved checkout methods are encrypted using 256-bit SSL protocols. Payment credentials are tokenized and are never stored or processed in raw format on unsecured servers.",
          ),

          const SizedBox(height: 16),

          // Footer Signoff
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: Center(
              child: Column(
                children: const [
                  Text(
                    "Thank you for choosing Seyeya Resort & Spa.",
                    style: TextStyle(
                      color: LuxuryTheme.primaryGold,
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    "For assistance or policy inquiries, contact concierge@seyeya.com",
                    style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPolicyCard({
    required String index,
    required IconData icon,
    required String title,
    required String body,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: LuxuryTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: LuxuryTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: LuxuryTheme.primaryGold.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: LuxuryTheme.primaryGold, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                index,
                style: const TextStyle(
                  color: Colors.white24,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: const TextStyle(
              color: LuxuryTheme.textMuted,
              fontSize: 12,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}