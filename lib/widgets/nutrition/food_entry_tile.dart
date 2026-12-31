import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';
import '../../models/nutrition_models.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';

class FoodEntryTile extends StatelessWidget {
  final FoodEntry entry;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  const FoodEntryTile({
    super.key,
    required this.entry,
    required this.onDelete,
    required this.onTap,
  });

  Color _mealColor(MealType type) {
    switch (type) {
      case MealType.breakfast:
        return const Color(0xFFFF9F0A);
      case MealType.lunch:
        return const Color(0xFF34D399);
      case MealType.dinner:
        return const Color(0xFF60A5FA);
      case MealType.snack:
        return const Color(0xFFA78BFA);
      case MealType.preWorkout:
        return const Color(0xFFFF3E55);
      case MealType.postWorkout:
        return const Color(0xFF39E9FF);
    }
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text('Delete meal?'.tr(dialogContext)),
        content: Text(entry.food.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel'.tr(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFB91C1C),
            ),
            child: Text('Delete'.tr(dialogContext)),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  @override
  Widget build(BuildContext context) {
    final accent = _mealColor(entry.mealType);

    return Dismissible(
      key: Key(entry.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) {
        HapticService.medium();
        onDelete();
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFF453A).withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline_rounded, color: Colors.white, size: 20),
            SizedBox(width: 6),
            Text(
              'Smazat',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.05),
            width: 0.8,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: CyraFocusableTap(
                  useMaterialInk: true,
                  expand: true,
                  onTap: () {
                    HapticService.selection();
                    onTap();
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.25),
                            width: 0.7,
                          ),
                        ),
                        child: Icon(
                          entry.mealType.icon,
                          color: accent,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.food.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1C1C1E),
                                fontSize: 14.5,
                                letterSpacing: -0.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${entry.amount.toStringAsFixed(0)} ${entry.food.servingUnit} ${entry.food.brand != null && entry.food.brand!.isNotEmpty ? '• ${entry.food.brand}' : ''}',
                              style: const TextStyle(
                                color: Color(0xFF6C6C70),
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${entry.calories.toStringAsFixed(0)} kcal',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1C1C1E),
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildMacroPill(
                                'P',
                                entry.protein,
                                const Color(0xFFFF6B6B),
                              ),
                              const SizedBox(width: 4),
                              _buildMacroPill(
                                'S',
                                entry.carbs,
                                const Color(0xFF38BDF8),
                              ),
                              const SizedBox(width: 4),
                              _buildMacroPill(
                                'T',
                                entry.fat,
                                const Color(0xFFFBBF24),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Delete {name}'.trWith({'name': entry.food.name}),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: AppTheme.shellMuted,
                ),
                onPressed: () async {
                  if (await _confirmDelete(context)) {
                    HapticService.medium();
                    onDelete();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMacroPill(String tag, double value, Color color) {
    final fg = AppTheme.resolveLightForeground(
      color,
      AppTheme.shellBackground,
      tintAlpha: 0.10,
      minRatio: 4.5,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '$tag:${value.toStringAsFixed(0)}',
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: fg,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
