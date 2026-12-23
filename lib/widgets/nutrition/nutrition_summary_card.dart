import 'package:flutter/material.dart';
import 'macro_ring.dart';

/// Editorial Athletic Nutrition Summary Card.
class NutritionSummaryCard extends StatelessWidget {
  final double currentCalories;
  final double targetCalories;
  final double currentProtein;
  final double targetProtein;
  final double currentCarbs;
  final double targetCarbs;
  final double currentFat;
  final double targetFat;

  const NutritionSummaryCard({
    super.key,
    required this.currentCalories,
    required this.targetCalories,
    required this.currentProtein,
    required this.targetProtein,
    required this.currentCarbs,
    required this.targetCarbs,
    required this.currentFat,
    required this.targetFat,
  });

  @override
  Widget build(BuildContext context) {
    final remainingCalories = (targetCalories - currentCalories).clamp(
      0.0,
      targetCalories,
    );
    final consumedRatio = targetCalories <= 0
        ? 0.0
        : (currentCalories / targetCalories).clamp(0.0, 1.2);
    final percentInt = (consumedRatio * 100).round();

    final carbsRatio = targetCarbs > 0 ? (currentCarbs / targetCarbs) : 0.0;
    final proteinRatio = targetProtein > 0
        ? (currentProtein / targetProtein)
        : 0.0;

    final String fuelingStatusText;
    if (consumedRatio >= 1.0) {
      fuelingStatusText = 'Denní energetický rozpočet naplněn.';
    } else if (carbsRatio >= 0.8 && proteinRatio >= 0.8) {
      fuelingStatusText = 'Glykogen i bílkoviny jsou na úrovni pro trénink.';
    } else if (carbsRatio < 0.5) {
      fuelingStatusText =
          'Nízký příjem sacharidů. Doplň komplexní sacharidy pro svalový glykogen.';
    } else {
      fuelingStatusText =
          'Tréninkový den vyžaduje dostatek bílkovin a energie.';
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Denní příjem',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Text(
                '$percentInt %',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF6C6C70),
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    MacroRing(
                      progress: consumedRatio,
                      size: 102,
                      color: const Color(0xFFFF5E3A),
                      label: 'kcal',
                      value: currentCalories.toStringAsFixed(0),
                      strokeWidth: 8,
                      textColor: const Color(0xFF111111),
                      labelColor: const Color(0xFF6C6C70),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Zbývá ${remainingCalories.toStringAsFixed(0)} kcal',
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'z ${targetCalories.toStringAsFixed(0)} kcal',
                      style: const TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 11,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 7,
                child: Column(
                  children: [
                    _buildMacroRow(
                      label: 'Bílkoviny',
                      current: currentProtein,
                      target: targetProtein,
                      color: const Color(0xFF111111),
                    ),
                    const SizedBox(height: 14),
                    _buildMacroRow(
                      label: 'Sacharidy',
                      current: currentCarbs,
                      target: targetCarbs,
                      color: const Color(0xFFFF5E3A),
                    ),
                    const SizedBox(height: 14),
                    _buildMacroRow(
                      label: 'Tuky',
                      current: currentFat,
                      target: targetFat,
                      color: const Color(0xFF8E8E93),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
          const SizedBox(height: 12),
          Text(
            fuelingStatusText,
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMacroRow({
    required String label,
    required double current,
    required double target,
    required Color color,
  }) {
    final ratio = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF111111),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '${current.toStringAsFixed(0)} / ${target.toStringAsFixed(0)} g',
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 4,
            backgroundColor: const Color(0xFFECECEF),
            valueColor: AlwaysStoppedAnimation<Color>(color),
            semanticsLabel: label,
            semanticsValue:
                '${current.toStringAsFixed(0)}/${target.toStringAsFixed(0)} g',
          ),
        ),
      ],
    );
  }
}
