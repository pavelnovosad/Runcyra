import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../services/haptic_service.dart';
import '../../services/privacy/privacy_geofence_service.dart';
import 'privacy_zone_settings_sheet.dart';

/// Clean Apple-styled configuration tile for Privacy Geofencing.
///
/// Designed to sit directly inside Profile or Training Settings.
/// Features frosted glass styling (`#0C0D10`, 1px subtle border, SF Pro typography).
class PrivacyZoneConfigTile extends StatelessWidget {
  const PrivacyZoneConfigTile({super.key});

  @override
  Widget build(BuildContext context) {
    final service = PrivacyGeofenceService.instance;

    return AnimatedBuilder(
      animation: service,
      builder: (context, _) {
        final activeCount = service.activeZonesCount;
        final isConfigured = activeCount > 0;

        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticService.selection();
                  PrivacyZoneSettingsSheet.show(context);
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0C0D10).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Leading shield badge
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isConfigured
                              ? const Color(0xFF30D158).withValues(alpha: 0.16)
                              : Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isConfigured
                                ? const Color(
                                    0xFF30D158,
                                  ).withValues(alpha: 0.35)
                                : Colors.white.withValues(alpha: 0.10),
                          ),
                        ),
                        child: Icon(
                          Icons.shield_rounded,
                          color: isConfigured
                              ? const Color(0xFF30D158)
                              : Colors.white.withValues(alpha: 0.5),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Title & Subtitle
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'Bezpečnostní zóna 100 m',
                                  style: TextStyle(
                                    fontFamily: 'SF Pro Display',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (isConfigured)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF30D158,
                                      ).withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'Aktivní',
                                      style: TextStyle(
                                        fontFamily: 'SF Pro Text',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF30D158),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isConfigured
                                  ? '$activeCount ${activeCount == 1 ? "zóna chráněna" : "zóny chráněny"} • Okruh 100 m'
                                  : 'Nastavit skrytí adresy domova & práce',
                              style: TextStyle(
                                fontFamily: 'SF Pro Text',
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.5),
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Trailing chevron
                      Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white.withValues(alpha: 0.3),
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
