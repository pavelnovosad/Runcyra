import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../models/training_session.dart';
import '../cyra/cyra.dart';

class TodayFuelingCoachWidget extends StatefulWidget {
  final List<TrainingSession> sessions;

  const TodayFuelingCoachWidget({super.key, required this.sessions});

  @override
  State<TodayFuelingCoachWidget> createState() =>
      _TodayFuelingCoachWidgetState();
}

class _TodayFuelingCoachWidgetState extends State<TodayFuelingCoachWidget> {
  bool _preChecked = false;
  bool _intraChecked = false;
  bool _postChecked = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Determine the primary training activity today (if any)
    TrainingSession? todayWorkout;
    final now = DateTime.now();
    for (final session in widget.sessions) {
      if (session.dateTime.year == now.year &&
          session.dateTime.month == now.month &&
          session.dateTime.day == now.day) {
        todayWorkout = session;
        break;
      }
    }

    final hasWorkout = todayWorkout != null;
    final String workoutName =
        todayWorkout?.resolvedActivityLabel ?? 'Training session'.tr();
    final double distance = todayWorkout?.distance ?? 0.0;

    // Formulate fueling strategies based on workout type and load
    String preFuelTitle = 'Pre-Workout Carb Load'.tr();
    String preFuelDesc =
        'Eat 60-80g complex carbs (oatmeal, banana, honey) 2 hours before running.'
            .tr();
    String intraFuelTitle = 'Intra-Workout Hydration'.tr();
    String intraFuelDesc =
        'Drink 500-700ml water/hour. Take 1 carb gel if workout exceeds 60 mins.'
            .tr();
    String postFuelTitle = 'Post-Workout Recovery'.tr();
    String postFuelDesc =
        'Consume 3:1 Carb-to-Protein recovery meal within 45 mins (chocolate milk, rice/chicken).'
            .tr();

    if (hasWorkout) {
      if (todayWorkout.activityType == ActivityType.strengthTraining ||
          todayWorkout.activityType == ActivityType.yoga) {
        preFuelTitle = 'Protein Priming'.tr();
        preFuelDesc =
            'Focus on light amino acids/protein (whey or BCAA + apple) 1 hour prior.'
                .tr();
        intraFuelTitle = 'Hydration & Electrolytes'.tr();
        intraFuelDesc =
            'Sip water with key electrolytes to maintain cellular balance during strength drills.'
                .tr();
        postFuelTitle = 'Protein Synthesis & Rebuild'.tr();
        postFuelDesc =
            '30g high-quality protein (whey isolate or plant protein) + 20g carbs for muscle repair.'
                .tr();
      } else if (todayWorkout.distance > 15.0 ||
          todayWorkout.duration.inMinutes > 90) {
        // High endurance workout
        preFuelTitle = 'Deep Carb Saturation'.tr();
        preFuelDesc =
            '100g complex carbs + low fiber/fat. E.g. large bowl of white rice or pasta 3-4 hours prior.'
                .tr();
        intraFuelTitle = 'Endurance Fuel Plan'.tr();
        intraFuelDesc =
            '60-90g carbs/hour (isotonic drink + gels). Drink 150ml fluid every 15-20 minutes.'
                .tr();
        postFuelTitle = 'Glycogen Replenishment'.tr();
        postFuelDesc =
            'Immediate recovery shake (50g carbs, 20g protein) followed by standard balanced meal.'
                .tr();
      } else if (todayWorkout.heartRateZone >= 4) {
        // High intensity workout
        preFuelTitle = 'High-Glycemic Boost'.tr();
        preFuelDesc =
            'Quick digesting carbs (toast with jam, dates, or energy bar) 45-60 mins prior.'
                .tr();
        intraFuelTitle = 'Fast Carbs & Cramp Defense'.tr();
        intraFuelDesc =
            'Water + electrolyte tablet. Sip frequently to defend against lactic-acid buildup.'
                .tr();
        postFuelTitle = 'Anti-Inflammatory Recovery'.tr();
        postFuelDesc =
            'Carbs + protein + antioxidants (berries, cherry juice, magnesium-rich foods).'
                .tr();
      }
    }

    const accentColor = Color(0xFF15803D);

    return TopLitSurface(
      borderRadius: 22,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const IconlySquircleBadge(
                    glyph: IconlyGlyph.bolt,
                    style: IconlyStyle.bulk,
                    color: accentColor,
                    size: 32,
                    iconSize: 16,
                    radius: 10,
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI Fueling Coach'.tr(),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1C1C1E),
                        ),
                      ),
                      Text(
                        hasWorkout
                            ? 'Targeting: $workoutName (${distance > 0 ? "${distance.toStringAsFixed(1)} km" : "${todayWorkout.duration.inMinutes} mins"})'
                                  .tr()
                            : 'Active Recovery Protocol'.tr(),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF52525B),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: const Color(0xFFB45309),
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${(_preChecked ? 1 : 0) + (_intraChecked ? 1 : 0) + (_postChecked ? 1 : 0)}/3',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: const Color(0xFFB45309),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _buildFuelingStep(
            context: context,
            title: preFuelTitle,
            desc: preFuelDesc,
            isChecked: _preChecked,
            timeLabel: 'PRE-WORKOUT'.tr(),
            accentColor: accentColor,
            onChanged: (val) => setState(() => _preChecked = val ?? false),
          ),
          const Divider(color: Color(0x14000000), height: 24),
          _buildFuelingStep(
            context: context,
            title: intraFuelTitle,
            desc: intraFuelDesc,
            isChecked: _intraChecked,
            timeLabel: 'INTRA-WORKOUT'.tr(),
            accentColor: accentColor,
            onChanged: (val) => setState(() => _intraChecked = val ?? false),
          ),
          const Divider(color: Color(0x14000000), height: 24),
          _buildFuelingStep(
            context: context,
            title: postFuelTitle,
            desc: postFuelDesc,
            isChecked: _postChecked,
            timeLabel: 'POST-WORKOUT'.tr(),
            accentColor: accentColor,
            onChanged: (val) => setState(() => _postChecked = val ?? false),
          ),
        ],
      ),
    );
  }

  Widget _buildFuelingStep({
    required BuildContext context,
    required String title,
    required String desc,
    required bool isChecked,
    required String timeLabel,
    required Color accentColor,
    required ValueChanged<bool?> onChanged,
  }) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      checked: isChecked,
      label: '$timeLabel $title',
      child: TactileScaleTap(
        onTap: () => onChanged(!isChecked),
        pressedScale: 0.985,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Premium custom checkbox
              Container(
                margin: const EdgeInsets.only(top: 3),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isChecked
                        ? const Color(0xFFB45309)
                        : Colors.black.withValues(alpha: 0.24),
                    width: 1.5,
                  ),
                  color: isChecked
                      ? accentColor.withValues(alpha: 0.16)
                      : Colors.transparent,
                ),
                child: isChecked
                    ? const Icon(
                        Icons.check_rounded,
                        color: Color(0xFFB45309),
                        size: 16,
                      )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            timeLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: const Color(0xFF3A3A3C),
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isChecked
                            ? const Color(0xFF52525B)
                            : const Color(0xFF1C1C1E),
                        decoration: isChecked
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      desc,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF52525B),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
