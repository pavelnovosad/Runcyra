import '../../theme/app_theme.dart';
import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../cyra/modal_semantics_scope.dart';

/// Modal guide explaining stadium controls, World Athletics rules, and offline mechanics.
class StadiumGuideDialog extends StatelessWidget {
  const StadiumGuideDialog({super.key});

  static Future<void> show(BuildContext context) async {
    HapticService.selection();
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      builder: (context) => const StadiumGuideDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ModalSemanticsScope(
      label: 'RUNCYRA STADION',
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500, maxHeight: 660),
            decoration: BoxDecoration(
              color: const Color(0xFF161618).withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.10),
                width: 0.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 36,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Minimalist Header
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 20, 16, 16),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                            width: 0.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.stadium_rounded,
                          color: Color(0xFFFF9F0A),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              headingLevel: 2,
                              child: Text(
                                'RUNCYRA STADIUM'.tr(context),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '3D arena rules and controls'.tr(context),
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close'.tr(context),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white60,
                          size: 20,
                        ),
                        onPressed: () {
                          HapticService.light();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                ),

                // Content
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionCard(
                          icon: Icons.directions_run_rounded,
                          accentColor: const Color(0xFF38BDF8),
                          title: 'Sprints & flat races (60m – 400m)'.tr(
                            context,
                          ),
                          bullets: [
                            'Rhythmic Dual-Tap: Alternate left and right fingers to maintain optimal cadence and stride length.'
                                .tr(context),
                            'Rule TR16 (Starting blocks): Reaction times under 100 ms are automatically flagged as a false start.'
                                .tr(context),
                            'Kit aerodynamics: Speeds above 10 m/s trigger CFD air-drag and wind-gust simulation.'
                                .tr(context),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildSectionCard(
                          icon: Icons.arrow_upward_rounded,
                          accentColor: const Color(0xFFA855F7),
                          title: 'Jumping events (Long, High, Pole Vault)'.tr(
                            context,
                          ),
                          bullets: [
                            'Long & triple jump: Nail the approach without fouling the takeoff board and land smoothly in the sand.'
                                .tr(context),
                            'High jump & pole vault: 3-attempt rule at each height with realistic crossbar knock-off physics.'
                                .tr(context),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildSectionCard(
                          icon: Icons.sports_volleyball_rounded,
                          accentColor: const Color(0xFFFF9F0A),
                          title: 'Throwing events (Javelin, Shot, Discus)'.tr(
                            context,
                          ),
                          bullets: [
                            'Ballistic release: Optimal launch angle (34°–36° for javelin, 38°–40° for shot put).'
                                .tr(context),
                            'Sector validation: Landing outside the certified white sector or stepping over the ring is an immediate foul.'
                                .tr(context),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _buildSectionCard(
                          icon: Icons.offline_bolt_rounded,
                          accentColor: const Color(0xFF34C759),
                          title: '100% Offline Support'.tr(context),
                          bullets: [
                            'All personal bests (PBs), points, and spikes are saved locally on your device.'
                                .tr(context),
                            'The game works reliably without an internet connection.'
                                .tr(context),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Footer button
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: double.infinity,
                      minHeight: 46,
                    ),
                    child: ElevatedButton(
                      onPressed: () {
                        HapticService.selection();
                        Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF07090E),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ).withDualContrastFocus(),
                      child: Text(
                        'GOT IT, PLAY NOW'.tr(context),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required IconData icon,
    required Color accentColor,
    required String title,
    required List<String> bullets,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: accentColor, size: 15),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...bullets.map(
            (b) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 6, right: 8),
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.8),
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      b,
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
