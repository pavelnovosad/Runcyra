import 'package:flutter/material.dart';

class CommandDeckMetric {
  const CommandDeckMetric({
    required this.label,
    required this.value,
    required this.unit,
    required this.status,
    required this.progress,
    required this.accent,
  });

  final String label;
  final String value;
  final String unit;
  final String status;
  final double progress;
  final Color accent;
}

class CommandDeckActionCard {
  const CommandDeckActionCard({
    required this.id,
    required this.title,
    required this.headline,
    required this.summary,
    required this.priorityLabel,
    required this.progressLabel,
    required this.progress,
    required this.icon,
    required this.accent,
  });

  final String id;
  final String title;
  final String headline;
  final String summary;
  final String priorityLabel;
  final String progressLabel;
  final double progress;
  final IconData icon;
  final Color accent;
}

class CommandDeckSnapshot {
  const CommandDeckSnapshot({
    required this.deckScore,
    required this.deckLabel,
    required this.deckSummary,
    required this.metrics,
    required this.priorityCards,
  });

  final int deckScore;
  final String deckLabel;
  final String deckSummary;
  final List<CommandDeckMetric> metrics;
  final List<CommandDeckActionCard> priorityCards;

  factory CommandDeckSnapshot.fallback() {
    return const CommandDeckSnapshot(
      deckScore: 86,
      deckLabel: 'Systém připraven',
      deckSummary:
          'Všechny diagnostické podsystémy jsou aktivní a synchronizované.',
      metrics: [
        CommandDeckMetric(
          label: 'Regenerace',
          value: '84',
          unit: '%',
          status: 'Optimální',
          progress: 0.84,
          accent: Color(0xFF30D158),
        ),
        CommandDeckMetric(
          label: 'Zásoba glykogenu',
          value: '78',
          unit: '%',
          status: 'Připraveno',
          progress: 0.78,
          accent: Color(0xFFFF9F0A),
        ),
        CommandDeckMetric(
          label: 'Nervový systém (CNS)',
          value: '91',
          unit: '%',
          status: 'Stabilní',
          progress: 0.91,
          accent: Color(0xFF0A84FF),
        ),
        CommandDeckMetric(
          label: 'Kardiovaskulární stav',
          value: '88',
          unit: '%',
          status: 'Vrcholová forma',
          progress: 0.88,
          accent: Color(0xFFBF5AF2),
        ),
      ],
      priorityCards: [
        CommandDeckActionCard(
          id: 'trainingPlan',
          title: 'Tréninkový plán',
          headline: 'Dnešní tempový blok',
          summary:
              'Doporučený 45min běh v zóně 3-4 pro rozvoj laktátového prahu.',
          priorityLabel: 'Priorita dne',
          progressLabel: 'Cíl: 45 min',
          progress: 0.0,
          icon: Icons.fitness_center_rounded,
          accent: Color(0xFFFF5E3A),
        ),
        CommandDeckActionCard(
          id: 'nutrition',
          title: 'Výživový autopilot',
          headline: 'Předtréninková sacharidová suplementace',
          summary: 'Doplň 40g sacharidů 60 minut před zahájením výkonu.',
          priorityLabel: 'Metabolismus',
          progressLabel: 'Zbývá 1 450 kcal',
          progress: 0.65,
          icon: Icons.restaurant_rounded,
          accent: Color(0xFF30D158),
        ),
        CommandDeckActionCard(
          id: 'sleep',
          title: 'Spánkový biorytmus',
          headline: 'Cirkadiánní okno večerky',
          summary:
              'Zahaj večerní rutinu ve 22:15 pro optimalizaci hlubokého spánku.',
          priorityLabel: 'Zotavení',
          progressLabel: 'Spánkový dluh: 0m',
          progress: 0.95,
          icon: Icons.bedtime_rounded,
          accent: Color(0xFF0A84FF),
        ),
      ],
    );
  }
}
