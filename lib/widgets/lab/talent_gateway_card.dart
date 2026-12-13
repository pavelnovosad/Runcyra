import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../localization/czech_plurals.dart';

/// Entry point from the gene lab into the talent nexus.
///
/// It pulses only while there are points to spend — an idle card should not
/// compete for attention with the genome the athlete came here for.
class TalentGatewayCard extends StatelessWidget {
  const TalentGatewayCard({
    super.key,
    required this.talentPoints,
    required this.ambient,
    required this.onOpen,
  });

  static const Color accent = Color(0xFFFFB703);

  final int talentPoints;
  final Animation<double> ambient;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final bool hasPoints = talentPoints > 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: AnimatedBuilder(
          animation: ambient,
          builder: (BuildContext context, Widget? child) {
            final double pulse =
                0.5 + 0.5 * math.sin(ambient.value * 2 * math.pi);
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    accent.withValues(alpha: 0.16),
                    const Color(0xFFF97316).withValues(alpha: 0.05),
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: accent.withValues(
                    alpha: hasPoints ? 0.30 + 0.35 * pulse : 0.25,
                  ),
                  width: 1.4,
                ),
                boxShadow: hasPoints
                    ? <BoxShadow>[
                        BoxShadow(
                          color: accent.withValues(alpha: 0.14 * pulse),
                          blurRadius: 20,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: child,
            );
          },
          child: Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.account_tree_rounded,
                  color: accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'TALENTOVÝ NEXUS AKADEMIE',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hasPoints
                          ? 'Máš ${pointsWord(talentPoints)} k rozdělení do tří konstelací.'
                          : 'Prohlédni si konstelace a naplánuj další hodnosti.',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasPoints)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: accent.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    '$talentPoints',
                    style: const TextStyle(
                      color: accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: accent,
                size: 15,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
