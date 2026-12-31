import 'package:flutter/material.dart';
import '../cyra/modal_semantics_scope.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/haptic_service.dart';
import '../../services/social/athlete_connection_service.dart';
import '../../screens/social/athlete_qr_scanner_screen.dart';
import '../../localization/app_strings.dart';
import '../cyra/cyra_route_title.dart';
import '../../theme/app_theme.dart';

/// Modal bottom sheet displaying the athlete's personal QR code for quick trackside linking.
class AthleteQrSheet extends StatelessWidget {
  final String userId;
  final String name;
  final String? club;
  final String? avatarUrl;

  const AthleteQrSheet({
    super.key,
    required this.userId,
    required this.name,
    this.club,
    this.avatarUrl,
  });

  static Future<void> show({
    required BuildContext context,
    required String userId,
    required String name,
    String? club,
    String? avatarUrl,
  }) {
    HapticService.selection();
    return showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Athlete QR code'.tr(context),
      isScrollControlled: true,
      enableVerticalScroll: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AthleteQrSheet(
        userId: userId,
        name: name,
        club: club,
        avatarUrl: avatarUrl,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final payload = AthleteConnectionService.instance.generateQrPayload(userId);
    final displayClub = (club != null && club!.isNotEmpty)
        ? club!
        : 'Runcyra Athletics';

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xF20C0D10), // Apple dark frosted glass
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          24,
          12,
          24,
          MediaQuery.of(context).padding.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Grab handle
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            const SizedBox(height: 20),

            // Header: Avatar, Name & Club
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: const Color(0xFF1C2230),
                  child: Text(
                    _getInitials(name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    Text(
                      displayClub,
                      style: TextStyle(
                        color: const Color(0xFFFF5A36).withValues(alpha: 0.9),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 24),

            // High-Contrast QR Code Container (optimised for bright outdoor sunlight)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: QrImageView(
                data: payload,
                version: QrVersions.auto,
                size: 210.0,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: Color(0xFF0C0D10),
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: Color(0xFF0C0D10),
                ),
              ),
            ),

            const SizedBox(height: 18),

            // Subtitle guide
            Text(
              'Show a friend at the track to connect instantly'.tr(context),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 13,
                fontWeight: FontWeight.w400,
                letterSpacing: -0.1,
              ),
            ),

            const SizedBox(height: 24),

            // Action Buttons: Share profile link & Open scanner
            Row(
              children: [
                // Open Scanner button
                Expanded(
                  flex: 1,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      HapticService.selection();
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        cyraPageRoute(
                          routeName: '/athlete_qr_scanner_screen',
                          title: 'Athlete QR Scanner',
                          builder: (_) =>
                              AthleteQrScannerScreen(currentUserId: userId),
                        ),
                      );
                    },
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                    label: Text('Scan'.tr(context)),
                    style:
                        OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ).copyWith(
                          side: AppTheme.focusableBorderSide(
                            AppTheme.controlBorder,
                          ),
                        ),
                  ),
                ),

                const SizedBox(width: 12),

                // Share link button
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      HapticService.medium();
                      SharePlus.instance.share(
                        ShareParams(
                          text:
                              'Add me on Runcyra: {name}\nID: {id}\nApp link: {link}'
                                  .tr(context)
                                  .replaceAll('{name}', name)
                                  .replaceAll('{id}', userId)
                                  .replaceAll('{link}', payload),
                          subject: '{name} runner profile on Runcyra'
                              .tr(context)
                              .replaceAll('{name}', name),
                        ),
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: Text('Share profile link'.tr(context)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF5A36),
                      foregroundColor: AppTheme.onSurfaceForBackground(
                        const Color(0xFFFF5A36),
                      ),
                      iconColor: AppTheme.onSurfaceForBackground(
                        const Color(0xFFFF5A36),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ).withDualContrastFocus(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}
