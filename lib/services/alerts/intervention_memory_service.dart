import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/intervention_memory_models.dart';
import '../../models/pressure_relief_proof_models.dart';
import '../../models/intervention_queue_models.dart';
import '../../models/user_profile.dart';
import '../aws/aws_backup_service.dart';
import 'intervention_queue_service.dart';
import 'pressure_relief_proof_service.dart';

class InterventionMemoryService {
  InterventionMemoryService({
    PressureReliefProofService? pressureReliefProofService,
    InterventionQueueService? interventionQueueService,
  }) : _pressureReliefProofService =
           pressureReliefProofService ?? PressureReliefProofService(),
       _interventionQueueService =
           interventionQueueService ?? InterventionQueueService();

  static const String _memoryKey = 'intervention_memory_events_v1';

  final PressureReliefProofService _pressureReliefProofService;
  final InterventionQueueService _interventionQueueService;

  Future<InterventionMemorySnapshot> build({
    required UserProfile profile,
  }) async {
    final proof = await _pressureReliefProofService.build(profile: profile);
    final queue = await _interventionQueueService.build(profile: profile);
    await _captureTodayIfNeeded(proof: proof, queue: queue);

    final events = await _loadEvents();
    final grouped = <String, List<_MemoryEvent>>{};
    for (final event in events) {
      grouped.putIfAbsent(event.title, () => <_MemoryEvent>[]).add(event);
    }

    final cards =
        grouped.entries
            .map((entry) {
              final samples = entry.value
                ..sort((a, b) => b.date.compareTo(a.date));
              final sampleCount = samples.length;
              final wins = samples
                  .where((item) => item.reliefScore >= 70)
                  .length;
              final avgRelief =
                  samples
                      .map((item) => item.reliefScore)
                      .reduce((a, b) => a + b) /
                  sampleCount;
              final avgClosure =
                  samples
                      .map((item) => item.closureScore)
                      .reduce((a, b) => a + b) /
                  sampleCount;
              final dominantRouteLabel = _dominantRoute(samples);
              final winRate = sampleCount == 0 ? 0.0 : wins / sampleCount;
              final lastSeen = samples.first.date;
              final progress =
                  ((avgRelief / 100) * 0.65 + (winRate.clamp(0.0, 1.0)) * 0.35)
                      .clamp(0.0, 1.0);

              return InterventionMemoryCard(
                title: entry.key,
                dominantRouteLabel: dominantRouteLabel,
                sampleCount: sampleCount,
                winRateLabel: '${(winRate * 100).round()}% relief hit rate',
                averageReliefLabel: '${avgRelief.round()}/100 average relief',
                averageClosureLabel:
                    '${avgClosure.round()}/100 average closure',
                lastSeenLabel: DateFormat('d MMM').format(lastSeen),
                whyItMatters:
                    'This memory matters because the product should learn from interventions that repeatedly reduced pressure, not just from whichever option was available today.',
                evidenceLabel:
                    'Built from saved pressure-relief proofs, closure carry, and synced truth-gated snapshots.',
                accent: progress >= 0.72
                    ? const Color(0xFF22C55E)
                    : progress >= 0.56
                    ? const Color(0xFF06B6D4)
                    : const Color(0xFFF97316),
                progress: progress,
              );
            })
            .toList(growable: false)
          ..sort((a, b) => b.progress.compareTo(a.progress));

    final sampleTotal = events.length;
    final strongest = cards.isNotEmpty ? cards.first.progress : 0.0;
    final reusableCount = cards.where((item) => item.progress >= 0.65).length;
    final score =
        ((strongest * 100 * 0.42) +
                ((reusableCount / (cards.isEmpty ? 1 : cards.length)).clamp(
                      0.0,
                      1.0,
                    ) *
                    100 *
                    0.28) +
                ((sampleTotal.clamp(0, 12) / 12) * 100 * 0.30))
            .round()
            .clamp(0, 100);

    return InterventionMemorySnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Memory Locked'
          : score >= 68
          ? 'Memory Learning'
          : 'Memory Forming',
      commandSummary:
          'This layer is stronger than a normal history tab because it remembers which interventions repeatedly led to pressure relief and uses only proof-backed observations.',
      metrics: <InterventionMemoryMetric>[
        InterventionMemoryMetric(
          label: 'Proof samples',
          value: '$sampleTotal',
          unit: 'events',
          status: sampleTotal >= 6 ? 'Useful' : 'Early',
          summary:
              'Memory becomes valuable only after enough relief-proof events accumulate from real days.',
          progress: (sampleTotal.clamp(0, 12) / 12).clamp(0.0, 1.0),
          accent: const Color(0xFF06B6D4),
        ),
        InterventionMemoryMetric(
          label: 'Reusable winners',
          value: '$reusableCount',
          unit: '/${cards.length}',
          status: reusableCount >= 2 ? 'Patterns forming' : 'Exploring',
          summary:
              'These are interventions that seem to repeat with enough success to deserve more trust in future routing.',
          progress: cards.isEmpty ? 0.0 : reusableCount / cards.length,
          accent: const Color(0xFF22C55E),
        ),
        InterventionMemoryMetric(
          label: 'Best memory',
          value: '${(strongest * 100).round()}',
          unit: '/100',
          status: strongest >= 0.72
              ? 'Reliable'
              : strongest >= 0.56
              ? 'Promising'
              : 'Fragile',
          summary:
              'The top intervention memory should feel earned by repeated relief, not by one lucky day.',
          progress: strongest,
          accent: const Color(0xFFF97316),
        ),
      ],
      memories: cards.take(6).toList(growable: false),
    );
  }

  Future<void> _captureTodayIfNeeded({
    required PressureReliefProofSnapshot proof,
    required InterventionQueueSnapshot queue,
  }) async {
    if (proof.proofs.isEmpty) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final events = await _loadEvents();
    final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final topQueue = queue.queue.isNotEmpty ? queue.queue.first : null;

    for (final card in proof.proofs) {
      final exists = events.any(
        (event) => event.dayKey == todayKey && event.title == card.title,
      );
      if (exists) {
        continue;
      }
      events.add(
        _MemoryEvent(
          title: topQueue?.title ?? card.title,
          dayKey: todayKey,
          date: DateTime.now(),
          reliefScore: (card.progress * 100).round(),
          closureScore: (card.progress * 100).round(),
          evidenceLabel: card.evidenceLabel,
          routeLabel: topQueue?.routeLabel ?? 'Unknown',
        ),
      );
    }

    await prefs.setString(
      _memoryKey,
      jsonEncode(events.map((event) => event.toJson()).toList()),
    );
    AwsBackupService.instance.scheduleSync();
  }

  Future<List<_MemoryEvent>> _loadEvents() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_memoryKey);
    if (raw == null || raw.isEmpty) {
      return <_MemoryEvent>[];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => _MemoryEvent.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <_MemoryEvent>[];
    }
  }

  String _dominantRoute(List<_MemoryEvent> events) {
    final counts = <String, int>{};
    for (final event in events) {
      counts.update(event.routeLabel, (value) => value + 1, ifAbsent: () => 1);
    }
    if (counts.isEmpty) {
      return 'Unknown';
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.first.key;
  }
}

class _MemoryEvent {
  const _MemoryEvent({
    required this.title,
    required this.dayKey,
    required this.date,
    required this.reliefScore,
    required this.closureScore,
    required this.evidenceLabel,
    required this.routeLabel,
  });

  final String title;
  final String dayKey;
  final DateTime date;
  final int reliefScore;
  final int closureScore;
  final String evidenceLabel;
  final String routeLabel;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'title': title,
      'dayKey': dayKey,
      'date': date.toIso8601String(),
      'reliefScore': reliefScore,
      'closureScore': closureScore,
      'evidenceLabel': evidenceLabel,
      'routeLabel': routeLabel,
    };
  }

  factory _MemoryEvent.fromJson(Map<String, dynamic> json) {
    return _MemoryEvent(
      title: json['title']?.toString() ?? '',
      dayKey: json['dayKey']?.toString() ?? '',
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      reliefScore: (json['reliefScore'] as num?)?.toInt() ?? 0,
      closureScore: (json['closureScore'] as num?)?.toInt() ?? 0,
      evidenceLabel: json['evidenceLabel']?.toString() ?? '',
      routeLabel: json['routeLabel']?.toString() ?? 'Unknown',
    );
  }
}
