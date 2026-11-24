import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/auth_palette.dart';

class HeaderCapsule extends StatelessWidget {
  final String logoAsset;
  final String logoUrl;
  final String weatherLabel;
  final VoidCallback onConciergeTap;

  const HeaderCapsule({
    super.key,
    this.logoAsset = 'assets/images/logo.png',
    this.logoUrl =
        'https://seyeyacourts.com/wp-content/uploads/2026/05/LOGO-2048x1276.png',
    this.weatherLabel = '3,850M • 14°C',
    required this.onConciergeTap,
  });

  @override
  // Widget build(BuildContext context) {
  //   const capsuleRadius = BorderRadius.all(Radius.circular(36));

  //   // Outer container provides the drop shadow so ClipRRect doesn't clip it
  //   return Container(
  //     decoration: BoxDecoration(
  //       borderRadius: capsuleRadius,
  //       boxShadow: [
  //         BoxShadow(
  //           color: Colors.black.withValues(alpha: 0.25),
  //           blurRadius: 18,
  //           offset: const Offset(0, 4),
  //         ),
  //       ],
  //     ),
  //     child: ClipRRect(
  //       borderRadius: capsuleRadius,
  //       child: BackdropFilter(
  //         filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
  //         child: Container(
  //           padding: const EdgeInsets.only(
  //             left: 6,
  //             right: 12,
  //             top: 6,
  //             bottom: 6,
  //           ),
  //           decoration: BoxDecoration(
  //             color: Colors.black.withValues(alpha: 0.28),
  //             borderRadius: capsuleRadius,
  //             border: Border.all(
  //               color: Colors.white.withValues(alpha: 0.22),
  //               width: 1,
  //             ),
  //           ),
  //           child: Row(
  //             children: [
  //               _buildLogo(),
  //               const Spacer(),
  //               _buildWeatherChip(),
  //               const SizedBox(width: 8),
  //               _buildConciergeButton(),
  //             ],
  //           ),
  //         ),
  //       ),
  //     ),
  //   );
  // }
  Widget build(BuildContext context) {
  const capsuleRadius = BorderRadius.all(Radius.circular(36));

  return ClipRRect(
      borderRadius: capsuleRadius,
      child: Row(
            children: [
              _buildLogo(),
              const Spacer(),
              _buildWeatherChip(),
              const SizedBox(width: 8),
              _buildConciergeButton(),
            ],
          ),
    );
  }

  Widget _buildLogo() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2),
      // decoration: BoxDecoration(
      //   borderRadius: BorderRadius.circular(16),
      //   gradient: RadialGradient(
      //     center: Alignment.centerLeft,
      //     radius: 1.2,
      //     colors: [
      //       Colors.white.withValues(alpha: 0.18),
      //       Colors.transparent,
      //     ],
      //   ),
      // ),
      child: SizedBox(
        height: 65,
        child: Image.asset(
          logoAsset,
          fit: BoxFit.contain,
          alignment: Alignment.centerLeft,
          filterQuality: FilterQuality.high,
          semanticLabel: 'Seyeya Courts Logo',
          errorBuilder: (context, error, stackTrace) => Image.network(
            logoUrl,
            fit: BoxFit.contain,
            alignment: Alignment.centerLeft,
            filterQuality: FilterQuality.high,
            semanticLabel: 'Seyeya Courts Logo',
            errorBuilder: (context, error, stackTrace) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.hotel_rounded,
                  size: 18,
                  color: AuthPalette.gold,
                ),
                const SizedBox(width: 6),
                Text(
                  'SEYEYA COURTS',
                  style: AuthType.capsuleTagline.copyWith(
                    fontSize: 12,
                    letterSpacing: 1.2,
                    color: AuthPalette.ivory,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
//   Widget _buildLogo() {
//   return Container(
//     padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
//     decoration: BoxDecoration(
//       color: Colors.white.withValues(alpha: 0.88),
//       borderRadius: BorderRadius.circular(14),
//     ),
//     child: SizedBox(
//       height: 54,
//       child: Image.network( // or Image.asset
//         logoUrl,
//         fit: BoxFit.contain,
//         filterQuality: FilterQuality.high,
//         errorBuilder: (c, e, s) => const Icon(
//           Icons.hotel_rounded, color: AuthPalette.gold, size: 22,
//         ),
//       ),
//     ),
//   );
// }

  Widget _buildWeatherChip() {
    return Semantics(
      label: 'Weather: $weatherLabel',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.40),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AuthPalette.gold.withValues(alpha: 0.5),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_outlined,
              color: AuthPalette.gold,
              size: 13,
            ),
            const SizedBox(width: 5),
            Text(weatherLabel, style: AuthType.capsuleWeather),
          ],
        ),
      ),
    );
  }

  Widget _buildConciergeButton() {
    return Semantics(
      button: true,
      label: 'Contact concierge',
      child: SizedBox(
        width: 36,
        height: 36,
        child: Material(
          color: Colors.black.withValues(alpha: 0.40),
          shape: CircleBorder(
            side: BorderSide(
              color: AuthPalette.gold.withValues(alpha: 0.5),
              width: 0.8,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onConciergeTap,
            child: const Center(
              child: Icon(
                Icons.headset_mic_outlined,
                size: 16,
                color: AuthPalette.gold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}