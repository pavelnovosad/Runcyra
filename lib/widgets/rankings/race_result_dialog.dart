import 'package:flutter/material.dart';
import '../cyra/modal_semantics_scope.dart';
import '../../models/game_mode_athlete.dart';
import '../../localization/app_strings.dart';
import '../effects/effects.dart';

class RaceResultDialog extends StatelessWidget {
  const RaceResultDialog({
    super.key,
    required this.result,
    required this.placement,
  });

  final GameRaceResult result;
  final int placement;

  static const Color _gmNavy = Color(0xFF081A3C);
  static const Color _gmBlue = Color(0xFF2155F5);
  static const Color _gmGold = Color(0xFFFFB703);

  @override
  Widget build(BuildContext context) {
    final medalColor = placement == 1
        ? _gmGold
        : placement == 2
        ? const Color(0xFFC0C7D3)
        : placement == 3
        ? const Color(0xFFD39163)
        : _gmBlue;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      contentPadding: EdgeInsets.zero,
      content: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            colors: <Color>[_gmNavy, _gmBlue],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: medalColor.withValues(alpha: 0.18),
                border: Border.all(color: medalColor, width: 2),
              ),
              child: Icon(
                placement <= 3 ? Icons.emoji_events : Icons.flag,
                color: medalColor,
                size: 38,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              result.meetName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Place #{place} • {event}'.trWith({
                'place': placement,
                'event': result.event,
              }),
              style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              result.performance,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 28,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              result.summary,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, height: 1.4),
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(
                  child: _buildDialogMetric(
                    label: 'Prestige',
                    value: '+${result.prestigeChange}',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildDialogMetric(
                    label: 'Fans',
                    value: '+${result.fansChange}',
                  ),
                ),
              ],
            ),
            if (placement <= 3) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _show3DPodiumModal(context),
                  icon: const Icon(Icons.view_in_ar, color: _gmGold, size: 18),
                  label: Text(
                    '3D Podium Ceremony'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: _gmGold, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gmGold,
                  foregroundColor: _gmNavy,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text('Continue Season'.tr()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _show3DPodiumModal(BuildContext context) {
    showCyraModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF070B18),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          '3D PODIUM CEREMONY'.tr(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Spatial3DPodium(
                  height: 340,
                  first: PodiumPlace(
                    rank: 1,
                    athleteName: placement == 1 ? 'You (Gold)' : 'Champion',
                    performanceTime: placement == 1
                        ? result.performance
                        : '10.02s',
                    avatarInitials: placement == 1 ? 'YOU' : 'CH',
                  ),
                  second: PodiumPlace(
                    rank: 2,
                    athleteName: placement == 2 ? 'You (Silver)' : 'Runner-Up',
                    performanceTime: placement == 2
                        ? result.performance
                        : '10.15s',
                    avatarInitials: placement == 2 ? 'YOU' : 'RU',
                  ),
                  third: PodiumPlace(
                    rank: 3,
                    athleteName: placement == 3
                        ? 'You (Bronze)'
                        : 'Bronze Medalist',
                    performanceTime: placement == 3
                        ? result.performance
                        : '10.28s',
                    avatarInitials: placement == 3 ? 'YOU' : 'BM',
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDialogMetric({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withValues(alpha: 0.10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}
