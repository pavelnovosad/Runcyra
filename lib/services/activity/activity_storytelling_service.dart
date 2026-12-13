import '../../models/training_session.dart';
import 'race_analysis_service.dart';

class ActivityStorytellingService {
  const ActivityStorytellingService();

  ActivityStorytellingSummary build(TrainingSession session) {
    final raceAnalysis = RaceAnalysisService.analyzeSession(session);
    final loadScore = _loadScore(session);
    final needsProtection = session.isRace || loadScore >= 75;
    final needsAbsorption =
        !needsProtection && (loadScore >= 58 || _isLongEndurance(session));

    if (session.isRace && raceAnalysis != null) {
      return _buildRaceSummary(
        session: session,
        raceAnalysis: raceAnalysis,
        loadScore: loadScore,
        needsProtection: needsProtection,
        needsAbsorption: needsAbsorption,
      );
    }

    if (_isLongEndurance(session)) {
      return ActivityStorytellingSummary(
        label: 'Aerobic deposit',
        meaningHeadline: 'This session moved the floor of your season.',
        meaningBody:
            'Long controlled volume like this does not just add distance. It builds durability, mechanical rhythm and the ability to arrive fresher deeper into the block.',
        tomorrowHeadline: needsProtection
            ? 'Tomorrow needs softness, not more ambition.'
            : 'Tomorrow should absorb the volume before you stack again.',
        tomorrowBody: needsProtection
            ? 'Keep the next day easy, fuel early and protect lower-leg tension so this aerobic work actually lands.'
            : 'A short easy session or full recovery day is enough. The win now is absorbing the long work, not trying to re-prove fitness.',
        carryoverLabel: 'Endurance carryover',
        recoveryLabel: needsProtection ? 'Protect freshness' : 'Absorb volume',
        keySignals: <String>[
          'Distance and time were high enough to count as real season-building work.',
          if (session.averageHeartRate != null)
            'Heart rate stayed honest, so the session looks repeatable rather than chaotic.',
          'Tomorrow should bias recovery so the load becomes usable fitness.',
        ],
        raceAnalysis: raceAnalysis,
      );
    }

    if (_isHighIntent(session)) {
      return ActivityStorytellingSummary(
        label: 'Quality signal',
        meaningHeadline: 'This was a high-intent session, not filler.',
        meaningBody:
            'The value here is precision under load. Sessions like this move confidence because they ask for focus and execution, not just more minutes.',
        tomorrowHeadline: needsProtection
            ? 'Tomorrow needs a reset window.'
            : 'Tomorrow should stay simple.',
        tomorrowBody: needsProtection
            ? 'Go easy, reduce impact and use the next day to protect quality for the rest of the week.'
            : 'Keep the next session low-friction so this effort stays a useful quality marker instead of becoming noise.',
        carryoverLabel: 'Quality carryover',
        recoveryLabel: needsProtection ? 'Protect quality' : 'Reset rhythm',
        keySignals: <String>[
          'RPE was high enough that the session asked for genuine concentration.',
          if (session.averagePace != null)
            'Speed stayed relevant, so the work was not just hard, it was productive.',
          'The next 24 hours should protect adaptation, not chase another peak.',
        ],
        raceAnalysis: raceAnalysis,
      );
    }

    if (session.activityType.isCyclingLike) {
      return ActivityStorytellingSummary(
        label: 'Low-noise endurance',
        meaningHeadline: 'This ride built capacity without wasting freshness.',
        meaningBody:
            'Good bike volume can expand aerobic support with less mechanical cost. That makes it a useful bridge session, especially if the rest of the week needs stability.',
        tomorrowHeadline: needsAbsorption
            ? 'Tomorrow should let the volume settle.'
            : 'Tomorrow can keep momentum moving.',
        tomorrowBody: needsAbsorption
            ? 'Keep the next day easy or technique-focused. You already got the carryover; do not bury it under extra fatigue.'
            : 'You can progress tomorrow, but keep the next step precise so this ride stays a clean support session.',
        carryoverLabel: 'Support volume',
        recoveryLabel: needsAbsorption ? 'Absorb the ride' : 'Stay rolling',
        keySignals: <String>[
          if (session.avgSpeed != null)
            'Average speed suggests the ride had enough structure to matter.',
          'The main value is aerobic support with limited impact cost.',
          'Use tomorrow to decide whether this was a bridge or a build day.',
        ],
        raceAnalysis: raceAnalysis,
      );
    }

    return ActivityStorytellingSummary(
      label: 'Consistency deposit',
      meaningHeadline: 'This session keeps momentum compounding.',
      meaningBody:
          'Not every workout needs to be dramatic. Sessions like this keep the chain alive, reinforce identity and make the bigger days easier to absorb.',
      tomorrowHeadline: needsAbsorption
          ? 'Tomorrow should stay measured.'
          : 'Tomorrow can build from this base.',
      tomorrowBody: needsAbsorption
          ? 'Keep the next day honest and light enough that consistency stays intact.'
          : 'If readiness is good, you can progress tomorrow. If not, let this stay a clean deposit instead of forcing extra strain.',
      carryoverLabel: 'Momentum',
      recoveryLabel: needsAbsorption ? 'Stay measured' : 'Ready to build',
      keySignals: <String>[
        'The session reinforces routine instead of depending on one-off heroics.',
        if (session.perceivedExertion <= 4)
          'Low strain means it can support tomorrow rather than compete with it.',
        'The chain matters more than a single highlight workout here.',
      ],
      raceAnalysis: raceAnalysis,
    );
  }

  ActivityStorytellingSummary _buildRaceSummary({
    required TrainingSession session,
    required RaceAnalysisResult raceAnalysis,
    required int loadScore,
    required bool needsProtection,
    required bool needsAbsorption,
  }) {
    final meaningHeadline = raceAnalysis.startedTooFast
        ? 'The result is real, but pacing leaked speed early.'
        : raceAnalysis.fadedLate
        ? 'Fitness showed up, but late-race durability became the limiter.'
        : raceAnalysis.closedStrong
        ? 'You finished with control, which is a strong race signal.'
        : raceAnalysis.startedConservative
        ? 'There was likely more available than you used early.'
        : 'This race gave you a clean marker for the next block.';

    final meaningBody = raceAnalysis.startedTooFast
        ? 'The opening rhythm cost you later. That matters because the next gain is not raw fitness first, it is better control in the first part of the race.'
        : raceAnalysis.fadedLate
        ? 'The race held until the final segment, then the pace drifted. That usually points to finish-specific resilience rather than a missing engine.'
        : raceAnalysis.closedStrong
        ? 'Closing well means the shape was there and the execution stayed intact. That is the kind of result you can build on without rewriting everything.'
        : raceAnalysis.startedConservative
        ? 'You did not break the race, but the first part stayed safer than necessary. That suggests the next block can target earlier commitment to race rhythm.'
        : 'Use this result as a season marker. It tells you where current race shape is, and it gives the next block a concrete target.';

    final tomorrowHeadline = needsProtection
        ? 'Tomorrow needs recovery before interpretation turns into action.'
        : needsAbsorption
        ? 'Tomorrow should absorb the race, not chase it.'
        : 'Tomorrow can stay light while the lesson stays fresh.';

    final tomorrowBody = needsProtection
        ? 'Protect freshness first: easy movement or full rest, fuel early and avoid turning race emotion into extra hidden load.'
        : needsAbsorption
        ? 'Keep the next day short and easy. The useful move now is to absorb the race and log the lesson, not stack more intensity.'
        : 'A low-pressure easy session is enough. Keep space to note what the race actually taught you before planning the next harder day.';

    final keySignals = <String>[
      'Best segment found: ${raceAnalysis.headline}.',
      if (raceAnalysis.startedTooFast)
        'Pacing discipline is the clearest upside for the next race.'
      else if (raceAnalysis.startedConservative)
        'There may be room to commit earlier without breaking the race.'
      else if (raceAnalysis.closedStrong)
        'The finish stayed live, which usually means the base model is healthy.'
      else if (raceAnalysis.fadedLate)
        'Late-race resistance is the first place to sharpen.'
      else
        'The pacing profile was broadly stable enough to trust as a marker.',
      'Tomorrow should match a load score of $loadScore/100, not just emotion from race day.',
    ];

    return ActivityStorytellingSummary(
      label: 'Race readout',
      meaningHeadline: meaningHeadline,
      meaningBody: meaningBody,
      tomorrowHeadline: tomorrowHeadline,
      tomorrowBody: tomorrowBody,
      carryoverLabel: raceAnalysis.targetLabel,
      recoveryLabel: needsProtection
          ? 'Protect after race'
          : needsAbsorption
          ? 'Absorb the race'
          : 'Reset lightly',
      keySignals: keySignals,
      raceAnalysis: raceAnalysis,
    );
  }

  int _loadScore(TrainingSession session) {
    final distanceScore = session.activityType.isRunningLike
        ? (session.distance * 3.6).round()
        : session.activityType.isCyclingLike
        ? (session.distance * 1.2).round()
        : session.movingTime.inMinutes ~/ 2;
    final durationScore = session.movingTime.inMinutes ~/ 3;
    final effortScore = session.perceivedExertion * 5;
    final raceBonus = session.isRace ? 16 : 0;
    return (distanceScore + durationScore + effortScore + raceBonus).clamp(
      18,
      100,
    );
  }

  bool _isLongEndurance(TrainingSession session) {
    if (session.activityType.isRunningLike) {
      return session.distance >= 14 || session.movingTime.inMinutes >= 80;
    }
    if (session.activityType.isCyclingLike) {
      return session.distance >= 45 || session.movingTime.inMinutes >= 100;
    }
    return session.movingTime.inMinutes >= 75;
  }

  bool _isHighIntent(TrainingSession session) {
    return session.perceivedExertion >= 8 ||
        session.heartRateZone >= 4 ||
        (session.trainingTag?.toLowerCase().contains('tempo') ?? false) ||
        (session.trainingTag?.toLowerCase().contains('interval') ?? false);
  }
}

class ActivityStorytellingSummary {
  final String label;
  final String meaningHeadline;
  final String meaningBody;
  final String tomorrowHeadline;
  final String tomorrowBody;
  final String carryoverLabel;
  final String recoveryLabel;
  final List<String> keySignals;
  final RaceAnalysisResult? raceAnalysis;

  const ActivityStorytellingSummary({
    required this.label,
    required this.meaningHeadline,
    required this.meaningBody,
    required this.tomorrowHeadline,
    required this.tomorrowBody,
    required this.carryoverLabel,
    required this.recoveryLabel,
    required this.keySignals,
    required this.raceAnalysis,
  });
}
