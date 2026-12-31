import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/athlete_academy_models.dart';
import '../models/athlete_identity_profile.dart';
import '../models/game_mode_athlete.dart';
import '../models/training_session.dart';
import '../models/user_profile.dart';
import '../services/athlete_academy_service.dart';
import '../services/game_mode_service.dart';
import '../services/haptic_service.dart';
import '../services/setup/athlete_identity_service.dart';
import '../services/training/training_service.dart';
import '../widgets/cyra/cyra.dart';
import '../widgets/effects/glow_effect.dart';
import '../widgets/three_d_progress_ring.dart';
import '../localization/app_strings.dart';

class AthleteAcademyScreen extends StatefulWidget {
  const AthleteAcademyScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<AthleteAcademyScreen> createState() => _AthleteAcademyScreenState();
}

class _AthleteAcademyScreenState extends State<AthleteAcademyScreen> {
  final AthleteAcademyService _academyService = AthleteAcademyService();
  final AthleteIdentityService _identityService = AthleteIdentityService();
  final GameModeService _gameModeService = GameModeService();
  final TrainingService _trainingService = TrainingService();

  AthleteIdentityProfile? _identity;
  GameModeAthlete? _athlete;
  AthleteAcademySnapshot? _snapshot;
  List<TrainingSession> _sessions = const <TrainingSession>[];
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
    });
    final identityFuture = _identityService.load(
      fallbackName: widget.profile.name,
    );
    final athleteFuture = _gameModeService.getAthlete(
      profileName: widget.profile.name,
    );
    final sessionsFuture = _trainingService.getAllTrainingSessions();

    final identity = await identityFuture;
    final athlete = await athleteFuture;
    final sessions = await sessionsFuture;
    final snapshot = await _academyService.build(
      profile: widget.profile,
      identity: identity,
      athlete: athlete,
      sessions: sessions,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _identity = identity;
      _athlete = athlete;
      _sessions = sessions;
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  Future<void> _markLessonCompleted(String lessonId) async {
    if (_isSaving) {
      return;
    }
    setState(() {
      _isSaving = true;
    });
    try {
      await _academyService.markLessonCompleted(lessonId);
      HapticService.success();
      await _load();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Academy lesson marked as mastered.'.tr())),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    if (_isLoading || snapshot == null) {
      return const CyraScaffold(
        body: SafeArea(child: CyraSkeletonList(count: 5)),
      );
    }

    final focusEvent =
        _athlete?.focusEvent ?? _identity?.focusEvent ?? 'Academy';

    return CyraScaffold(
      routeTitle: 'Athlete Academy',
      onRefresh: _load,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Athlete Academy'.tr(),
            eyebrow: 'ACADEMY MASTERY'.tr(),
            accent: const Color(0xFFFFB703),
            onRefresh: _load,
            actions: [
              CyraBadge(
                label: focusEvent,
                variant: CyraBadgeVariant.glow,
                accent: const Color(0xFFFFB703),
              ),
            ],
          ),
          CupertinoSliverRefreshControl(onRefresh: _load),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              40 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildHero(snapshot),
                const SizedBox(height: 18),
                if (snapshot.featuredLesson != null)
                  _buildFeaturedLesson(snapshot.featuredLesson!),
                const SizedBox(height: 18),
                _buildLessonBoard(snapshot),
                const SizedBox(height: 18),
                _buildSupportSignals(snapshot),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero(AthleteAcademySnapshot snapshot) {
    return GlowingBorder(
      borderRadius: BorderRadius.circular(28),
      borderWidth: 1.5,
      colors: [
        const Color(0xFFFFB703),
        const Color(0xFFFFB703).withValues(alpha: 0.35),
        const Color(0xFFFF31E3),
        const Color(0xFFFFB703),
      ],
      child: _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Semantics(
                        header: true,
                        headingLevel: 1,
                        child: Text(
                          snapshot.academyName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        snapshot.academySummary,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.74),
                          height: 1.42,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                _scoreBadge(snapshot),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _pill(snapshot.phaseLabel),
                _pill(
                  'Focus {event}'.trWith({'event': snapshot.focusEventLabel}),
                ),
                _pill(
                  '{completed}/{total} mastered'.trWith({
                    'completed': snapshot.completedLessons,
                    'total': snapshot.totalLessons,
                  }),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: snapshot.nextMilestoneProgress,
                minHeight: 9,
                backgroundColor: AppTheme.progressTrack,
                color: const Color(0xFFF59E0B),
                semanticsLabel: snapshot.nextMilestoneLabel,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              snapshot.nextMilestoneLabel,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.80),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              snapshot.returnHook,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.68),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeaturedLesson(AthleteAcademyLesson lesson) {
    final accent = _lessonAccent(lesson.domain);
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Featured lesson'.tr(),
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _lessonIcon(lesson.domain),
                  color: accent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      lesson.priorityLabel,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      lesson.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '{n} min'.trWith({'n': lesson.minutes}),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            lesson.summary,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            lesson.whyNow,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          _promptCard(
            title: 'Drill now'.tr(),
            body: lesson.drill,
            icon: Icons.playlist_add_check_rounded,
            accent: accent,
          ),
          const SizedBox(height: 10),
          _promptCard(
            title: 'Mastery check'.tr(),
            body: lesson.masteryCheck,
            icon: Icons.quiz_rounded,
            accent: accent,
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: lesson.completed || _isSaving
                  ? null
                  : () {
                      HapticService.selection();
                      _markLessonCompleted(lesson.id);
                    },
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: AppTheme.onSurfaceForBackground(accent),
                iconColor: AppTheme.onSurfaceForBackground(accent),
              ),
              icon: Icon(
                lesson.completed
                    ? Icons.check_circle_rounded
                    : Icons.school_rounded,
              ),
              label: Text(
                lesson.completed
                    ? 'Lesson mastered'.tr()
                    : 'Mark mastered'.tr(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLessonBoard(AthleteAcademySnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SemanticHeading(
          level: 2,
          child: Text(
            'Lesson board'.tr(),
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'The academy should turn technique, pacing, fuel timing and recovery into repeatable defaults, not passive reading.'
              .tr(),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.72),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        ...snapshot.lessons.map(
          (lesson) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _lessonCard(lesson),
          ),
        ),
      ],
    );
  }

  Widget _buildSupportSignals(AthleteAcademySnapshot snapshot) {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SemanticHeading(
            level: 2,
            child: Text(
              'Support signals'.tr(),
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Academy progress should stay tied to real-world evidence instead of drifting into theory.'
                .tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: snapshot.supportSignals
                .map((signal) => _pill(signal))
                .toList(growable: false),
          ),
          const SizedBox(height: 14),
          Text(
            '{n} recent session is currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.|{n} recent sessions are currently feeding this academy state.'
                .trPlural(_sessions.length),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.66),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _lessonCard(AthleteAcademyLesson lesson) {
    final accent = _lessonAccent(lesson.domain);
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _lessonIcon(lesson.domain),
                  color: accent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      lesson.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${lesson.priorityLabel} • ${lesson.minutes} min',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (lesson.completed)
                const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF22C55E),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            lesson.summary,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.74),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Why now: {reason}'.trWith({'reason': lesson.whyNow}),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.64),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: lesson.completed || _isSaving
                    ? null
                    : () {
                        HapticService.selection();
                        _markLessonCompleted(lesson.id);
                      },
                icon: Icon(
                  lesson.completed
                      ? Icons.check_circle_rounded
                      : Icons.school_rounded,
                ),
                label: Text(
                  lesson.completed ? 'Mastered'.tr() : 'Mark mastered'.tr(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _promptCard({
    required String title,
    required String body,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.38,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel({required Widget child}) {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 28,
      padding: const EdgeInsets.all(20),
      child: child,
    );
  }

  Widget _scoreBadge(AthleteAcademySnapshot snapshot) {
    final double progress = (snapshot.academyScore / 100.0).clamp(0.0, 1.0);
    const Color accent = Color(0xFFF59E0B);
    return ThreeDProgressRing(
      progress: progress,
      size: 92,
      accentColor: accent,
      strokeWidth: 8,
      showTicks: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${snapshot.academyScore}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1.0,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              snapshot.academyLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontWeight: FontWeight.w700,
                fontSize: 9,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          fontFeatures: [ui.FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Color _lessonAccent(AthleteAcademyLessonDomain domain) {
    switch (domain) {
      case AthleteAcademyLessonDomain.technique:
        return const Color(0xFF38BDF8);
      case AthleteAcademyLessonDomain.pacing:
        return const Color(0xFF8B5CF6);
      case AthleteAcademyLessonDomain.taper:
        return const Color(0xFFF97316);
      case AthleteAcademyLessonDomain.nutritionTiming:
        return const Color(0xFF22C55E);
      case AthleteAcademyLessonDomain.recovery:
        return const Color(0xFF14B8A6);
      case AthleteAcademyLessonDomain.accountability:
        return const Color(0xFFF43F5E);
    }
  }

  IconData _lessonIcon(AthleteAcademyLessonDomain domain) {
    switch (domain) {
      case AthleteAcademyLessonDomain.technique:
        return Icons.directions_run_rounded;
      case AthleteAcademyLessonDomain.pacing:
        return Icons.speed_rounded;
      case AthleteAcademyLessonDomain.taper:
        return Icons.timeline_rounded;
      case AthleteAcademyLessonDomain.nutritionTiming:
        return Icons.restaurant_rounded;
      case AthleteAcademyLessonDomain.recovery:
        return Icons.hotel_rounded;
      case AthleteAcademyLessonDomain.accountability:
        return Icons.groups_rounded;
    }
  }
}
