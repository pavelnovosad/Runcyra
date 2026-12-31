part of '../gym_anatomy_atlas_screen.dart';

/// Enhanced Runner Strength Training, Live Gym Progress, History & Interactive
/// Weekly Blueprint extension for [_GymAnatomyAtlasScreenState].
extension _GymStrengthSectionPart on _GymAnatomyAtlasScreenState {
  static const List<Map<String, dynamic>> _weeklyStrengthPlanDays = [
    {
      'day': 'Day 1 • After hard run',
      'focus': 'Leg strength & propulsion',
      'subtitle':
          'Maximum strength impulse for push-off and knee protection after a tempo run.',
      'exercises': [
        'Deep Squats',
        'Weighted Hip Thrust',
        'Calf Raises on Step',
      ],
      'targets': ['quadriceps', 'glutes', 'calves'],
      'preferredSide': MuscleViewSide.anterior,
    },
    {
      'day': 'Day 2 • Recovery day',
      'focus': 'Mobility & hip stability',
      'subtitle':
          'Low load without muscle damage — groin and deep core activation.',
      'exercises': ['Bird-Dog', 'Copenhagen Adductor Plank', 'Side Plank'],
      'targets': ['core', 'adductors', 'glutes'],
      'preferredSide': MuscleViewSide.anterior,
    },
    {
      'day': 'Day 3 • After intervals',
      'focus': 'Posterior chain & unilateral strength',
      'subtitle':
          'Eccentric hamstring resilience and balancing left-right asymmetries.',
      'exercises': [
        'Deadlifts',
        'Bulgarian Split Squats',
        'Single-Leg Romanian Deadlift',
      ],
      'targets': ['hamstrings', 'glutes', 'quadriceps'],
      'preferredSide': MuscleViewSide.posterior,
    },
    {
      'day': 'Day 4 • Upper body & Core',
      'focus': 'Posture & running core',
      'subtitle':
          'Maintain an upright chest and efficient breathing late in a race.',
      'exercises': ['Band Face Pulls', 'Pullups', 'Stabilization Plank'],
      'targets': ['back', 'shoulders', 'core'],
      'preferredSide': MuscleViewSide.posterior,
    },
  ];

  // ── Metadata & Protocol Helpers ─────────────────────────────────────────────

  double _liveReadinessForMuscle(String targetKey) {
    final levels = _buildLiveFatigueLoadLevels();
    final fatigue = levels[targetKey] ?? (_muscleFatigue[targetKey] ?? 0.0);
    return (100.0 - fatigue).clamp(0.0, 100.0);
  }

  MuscleGroup _atlasKeyToMuscleGroup(String key) {
    switch (key.toLowerCase()) {
      case 'quadriceps':
      case 'adductors':
        return MuscleGroup.quadriceps;
      case 'hamstrings':
        return MuscleGroup.hamstrings;
      case 'glutes':
        return MuscleGroup.glutes;
      case 'calves':
        return MuscleGroup.calves;
      case 'chest':
        return MuscleGroup.chest;
      case 'back':
        return MuscleGroup.back;
      case 'shoulders':
        return MuscleGroup.shoulders;
      case 'arms':
        return MuscleGroup.biceps;
      case 'neck':
        return MuscleGroup.traps;
      case 'core':
      default:
        return MuscleGroup.absCore;
    }
  }

  bool _isIsometricExercise(Map<String, dynamic> ex) {
    final n = (ex['name'] as String? ?? '').toLowerCase();
    return n.contains('plank');
  }

  bool _isPlyometricExercise(Map<String, dynamic> ex) {
    final n = (ex['name'] as String? ?? '').toLowerCase();
    return n.contains('hops');
  }

  String _classifyExerciseEquipment(Map<String, dynamic> ex) {
    final n = (ex['name'] as String? ?? '').toLowerCase();
    if (n.contains('deadlift') ||
        n.contains('hip thrust') ||
        n.contains('squat') ||
        n.contains('bulgarian') ||
        n.contains('pullup') ||
        n.contains('face pulls')) {
      return 'BARBELL / GYM';
    }
    if (n.contains('shoulder press') ||
        n.contains('lateral raise') ||
        n.contains('lunge')) {
      return 'DUMBBELLS';
    }
    return 'BODYWEIGHT';
  }

  String _shortExerciseName(String name) => name.split(' (').first.trim();

  List<WorkoutSet> _lookupPreviousSets(String exName) {
    final full = exName.trim().toLowerCase();
    final short = _shortExerciseName(exName).toLowerCase();
    return _previousSetsByExerciseName[full] ??
        _previousSetsByExerciseName[short] ??
        const [];
  }

  ExercisePersonalRecord? _lookupPersonalRecord(String exName) {
    final full = exName.trim().toLowerCase();
    final short = _shortExerciseName(exName).toLowerCase();
    return _prByExerciseName[full] ?? _prByExerciseName[short];
  }

  Map<String, dynamic> _buildAdaptiveProtocol(
    Map<String, dynamic> ex,
    double readinessPct,
  ) {
    final bool isIso = _isIsometricExercise(ex);
    final bool isPlyo = _isPlyometricExercise(ex);
    final String equip = _classifyExerciseEquipment(ex);
    final bool isBodyweight = equip == 'BODYWEIGHT';
    final String nameLower = (ex['name'] as String? ?? '').toLowerCase();

    int defSets = 3;
    int defReps = 10;
    double defWeight = isBodyweight ? 0.0 : 40.0;
    String baseRx;

    if (isIso) {
      defSets = 3;
      defReps = 45;
      defWeight = 0.0;
      baseRx = '3 sets × 40–60 s hold • 45 s rest'.tr();
    } else if (isPlyo) {
      defSets = 3;
      defReps = 12;
      defWeight = 0.0;
      baseRx = '3 sets × 10–12 contacts • max reactivity'.tr();
    } else if (nameLower.contains('deep squats') ||
        nameLower.contains('deadlifts') ||
        nameLower.contains('hip thrust')) {
      defSets = 4;
      defReps = 6;
      defWeight = 60.0;
      baseRx = '4 sets × 5–6 reps • RPE 8 (strength)'.tr();
    } else if (nameLower.contains('calf raises')) {
      defSets = 4;
      defReps = 15;
      defWeight = 20.0;
      baseRx = '4 sets × 12–15 reps • 1 s pause at top'.tr();
    } else if (isBodyweight) {
      defSets = 3;
      defReps = 12;
      defWeight = 0.0;
      baseRx = '3 sets × 10–14 reps • bodyweight'.tr();
    } else if (equip == 'DUMBBELLS') {
      defSets = 3;
      defReps = 10;
      defWeight = 16.0;
      baseRx = '3 sets × 8–10 reps • controlled eccentric'.tr();
    } else {
      defSets = 3;
      defReps = 8;
      defWeight = 40.0;
      baseRx = '3–4 sets × 8–10 reps • RPE 7–8'.tr();
    }

    if (readinessPct < 45.0) {
      return {
        'text': isIso
            ? 'Fatigued muscle ({pct} %) · Deload: 2×30 s easy'.trWith({
                'pct': '${readinessPct.round()}',
              })
            : 'Fatigued muscle ({pct} %) · Deload: 2 sets × -25 % weight'
                  .trWith({'pct': '${readinessPct.round()}'}),
        'isWarning': true,
        'defaultSets': math.max(2, defSets - 1),
        'defaultReps': defReps,
        'defaultWeight': (defWeight * 0.75).roundToDouble(),
        'isIsometric': isIso,
        'isBodyweight': isBodyweight,
      };
    }

    if (readinessPct < 70.0) {
      return {
        'text': '{rx} · Moderate fatigue ({pct} %)'.trWith({
          'rx': baseRx,
          'pct': '${readinessPct.round()}',
        }),
        'isWarning': false,
        'defaultSets': defSets,
        'defaultReps': defReps,
        'defaultWeight': defWeight,
        'isIsometric': isIso,
        'isBodyweight': isBodyweight,
      };
    }

    return {
      'text': baseRx,
      'isWarning': false,
      'defaultSets': defSets,
      'defaultReps': defReps,
      'defaultWeight': defWeight,
      'isIsometric': isIso,
      'isBodyweight': isBodyweight,
    };
  }

  ExerciseItem _buildExerciseItemFromAtlasMap(
    Map<String, dynamic> ex, {
    int? setsCount,
    int? repsCount,
    double? weightKg,
  }) {
    final fullName = ex['name'] as String? ?? 'Exercise';
    final shortName = _shortExerciseName(fullName);
    final targetKey = ex['target'] as String? ?? 'quadriceps';
    final primary = _atlasKeyToMuscleGroup(targetKey);
    final influence =
        (ex['influence'] as Map?)?.cast<String, dynamic>() ?? const {};

    final secondary = <MuscleGroup>[];
    influence.forEach((k, v) {
      final w = (v as num?)?.toDouble() ?? 0.0;
      if (k != targetKey && w >= 0.35) {
        final mg = _atlasKeyToMuscleGroup(k);
        if (mg != primary && !secondary.contains(mg)) {
          secondary.add(mg);
        }
      }
    });

    final readiness = _liveReadinessForMuscle(targetKey);
    final proto = _buildAdaptiveProtocol(ex, readiness);
    final prevSets = _lookupPreviousSets(fullName);

    final int targetSets =
        setsCount ??
        (prevSets.isNotEmpty ? prevSets.length : proto['defaultSets'] as int);
    final int targetReps =
        repsCount ??
        (prevSets.isNotEmpty
            ? prevSets.first.reps
            : proto['defaultReps'] as int);
    final double targetWeight =
        weightKg ??
        (prevSets.isNotEmpty
            ? prevSets.first.weight
            : proto['defaultWeight'] as double);

    final sets = List<WorkoutSet>.generate(targetSets, (idx) {
      final prev = idx < prevSets.length ? prevSets[idx] : null;
      return WorkoutSet(
        setNumber: idx + 1,
        reps: repsCount ?? prev?.reps ?? targetReps,
        weight: weightKg ?? prev?.weight ?? targetWeight,
        isCompleted: false,
        rpe: 8.0,
      );
    });

    return ExerciseItem(
      id: 'atlas_${shortName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
      name: fullName,
      czechName: shortName,
      primaryMuscle: primary,
      secondaryMuscles: secondary,
      sets: sets,
      isBodyweight: (proto['isBodyweight'] as bool) && targetWeight <= 0.0,
      notes: ex['runningBenefit'] as String?,
    );
  }

  String _formatKg(double kg) {
    final rounded = UnitPreferencesService.instance
        .weightInPreferredUnit(kg)
        .round();
    return rounded.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]} ',
    );
  }

  String _weightUnit() => UnitPreferencesService.instance.weightUnit;

  String _formatShortDate(DateTime dt) {
    final now = DateTime.now();
    final diffDays = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(dt.year, dt.month, dt.day)).inDays;
    if (diffDays == 0) return 'Today'.tr();
    if (diffDays == 1) return 'Yesterday'.tr();
    if (diffDays < 7) return '{days} days ago'.trWith({'days': '$diffDays'});
    return '${dt.day}.${dt.month}.${dt.year}';
  }

  void _previewExerciseOnAtlas(Map<String, dynamic> ex) {
    HapticFeedback.selectionClick();
    final target = ex['target'] as String? ?? 'quadriceps';
    final name = ex['name'] as String;
    final bool isBackSide =
        target == 'hamstrings' ||
        target == 'glutes' ||
        target == 'calves' ||
        target == 'back';

    _setAtlasState(() {
      _selectedMuscleKey = target == 'adductors' ? 'quadriceps' : target;
      _muscleViewSide = isBackSide
          ? MuscleViewSide.posterior
          : MuscleViewSide.anterior;
      _selectedExerciseNames
        ..clear()
        ..add(name);
      _selectedWorkoutPreset = null;
      _isWorkoutPlanned = false;
      _activeTopTab = 0;
    });
    _scrollToSelectedChip(_selectedMuscleKey);
    _updateModelVisuals();
  }

  // ── 1. Top Live Gym Logger & 7-Day Progress Card ────────────────────────────

  Widget _buildEnhancedLiveGymLoggerCard() {
    final fatigue = _liveGymFatigue;
    final fatiguePct = fatigue != null
        ? (fatigue.lowerBodyFatigueIndex * 100).round()
        : 0;
    final heavyFatigue = fatigue?.isLowerBodyHeavyFatigue ?? false;

    final now = DateTime.now();
    final weekCutoff = now.subtract(const Duration(days: 7));
    final recentWorkouts = _liveGymHistory
        .where((w) => w.timestamp.isAfter(weekCutoff))
        .toList();
    final double weeklyTonnage = recentWorkouts.fold<double>(
      0.0,
      (sum, w) => sum + w.totalVolumeKg,
    );
    ExercisePersonalRecord? topPr;
    for (final pr in _prByExerciseName.values) {
      if (topPr == null || pr.bestEstimated1RM > topPr.bestEstimated1RM) {
        topPr = pr;
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Strength training'.tr(context),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fatigue != null
                          ? 'Leg fatigue {pct} % · Sets & weights'.trWith({
                              'pct': '$fatiguePct',
                            }, context)
                          : 'Sets & weights log'.tr(context),
                      style: TextStyle(
                        color: heavyFatigue
                            ? const Color(0xFFFF9F0A)
                            : Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (_liveGymHistory.isNotEmpty) ...[
                CyraFocusableTap(
                  onTap: _showGymHistorySheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.history_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'History ({count})'.trWith({
                            'count': '${_liveGymHistory.length}',
                          }, context),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              FilledButton(
                onPressed: () => _openLiveGymLogger(),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF5E3A),
                  foregroundColor: AppTheme.onSurfaceForBackground(
                    const Color(0xFFFF5E3A),
                  ),
                  iconColor: AppTheme.onSurfaceForBackground(
                    const Color(0xFFFF5E3A),
                  ),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  shape: const StadiumBorder(),
                ).withDualContrastFocus(),
                child: const Text(
                  'Start',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildDarkStatColumn(
                    label: 'VOLUME (7 D)'.tr(context),
                    value: '${_formatKg(weeklyTonnage)} ${_weightUnit()}',
                  ),
                ),
                Container(
                  width: 1,
                  height: 24,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                Expanded(
                  child: _buildDarkStatColumn(
                    label: 'WORKOUTS (7 D)'.tr(context),
                    value: '${recentWorkouts.length}×',
                  ),
                ),
                Container(
                  width: 1,
                  height: 24,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                Expanded(
                  child: _buildDarkStatColumn(
                    label: topPr != null
                        ? 'TOP e1RM'
                        : 'LEGS READY'.tr(context),
                    value: topPr != null
                        ? UnitPreferencesService.instance.formatWeight(
                            topPr.bestEstimated1RM,
                            decimals: 0,
                          )
                        : '${100 - fatiguePct} %',
                    highlight: topPr != null
                        ? const Color(0xFF30D158)
                        : (heavyFatigue
                              ? const Color(0xFFFF9F0A)
                              : const Color(0xFF30D158)),
                  ),
                ),
              ],
            ),
          ),
          if (_liveGymRoutines.isNotEmpty) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _liveGymRoutines.map((routine) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: CyraFocusableTap(
                      onTap: () => _openLiveGymLogger(routine: routine),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          routine.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDarkStatColumn({
    required String label,
    required String value,
    Color highlight = Colors.white,
  }) {
    return Column(
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: highlight,
            fontSize: 13,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  void _showGymHistorySheet() {
    HapticFeedback.selectionClick();
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Strength workout history'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.shellBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return AccessibleDraggableSheet(
          showCloseButton: false,
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.90,
          minChildSize: 0.40,
          builder: (_, scrollCtrl) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            headingLevel: 2,
                            child: Text(
                              'Strength workout history'.tr(ctx),
                              style: const TextStyle(
                                color: AppTheme.shellText,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tap to repeat workout in the live logger'.tr(ctx),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Close'.tr(ctx),
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _liveGymHistory.isEmpty
                        ? Center(
                            child: Text(
                              'No saved strength workouts yet.'.tr(ctx),
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: _liveGymHistory.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final w = _liveGymHistory[idx];
                              final distEntries =
                                  w.muscleLoadDistribution.entries.toList()
                                    ..sort(
                                      (a, b) => b.value.compareTo(a.value),
                                    );
                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.black.withValues(alpha: 0.06),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                w.title,
                                                style: const TextStyle(
                                                  color: AppTheme.shellText,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '{date} · {sets} sets · {vol} {unit}'
                                                    .trWith({
                                                      'date': _formatShortDate(
                                                        w.timestamp,
                                                      ),
                                                      'sets':
                                                          '${w.totalSetsCount}',
                                                      'vol': _formatKg(
                                                        w.totalVolumeKg,
                                                      ),
                                                      'unit': _weightUnit(),
                                                    }, ctx),
                                                style: const TextStyle(
                                                  color: AppTheme.shellMuted,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        TextButton.icon(
                                          onPressed: () {
                                            Navigator.pop(ctx);
                                            final resetWorkout = w.copyWith(
                                              id: 'gym_${DateTime.now().millisecondsSinceEpoch}',
                                              timestamp: DateTime.now(),
                                              exercises: w.exercises
                                                  .map(
                                                    (e) => e.copyWith(
                                                      sets: e.sets
                                                          .map(
                                                            (s) => s.copyWith(
                                                              isCompleted:
                                                                  false,
                                                            ),
                                                          )
                                                          .toList(),
                                                    ),
                                                  )
                                                  .toList(),
                                            );
                                            _openLiveGymLogger(
                                              initialWorkout: resetWorkout,
                                            );
                                          },
                                          icon: const Icon(
                                            Icons.replay_rounded,
                                            size: 15,
                                          ),
                                          label: Text('Repeat'.tr(context)),
                                        ),
                                      ],
                                    ),
                                    if (distEntries.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: distEntries.take(4).map((e) {
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.shellBackground,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '${e.key.shortLabel} ${e.value.round()} %',
                                              style: const TextStyle(
                                                color: AppTheme.shellText,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ── 2. Enhanced Runner Strength Section (Tab 1) ─────────────────────────────

  Widget _buildEnhancedRunnerStrengthSection() {
    const categories = [
      'ALL',
      'LEGS',
      'POSTERIOR CHAIN',
      'GLUTES',
      'CALVES',
      'CORE',
      'BACK',
      'UPPER BODY',
    ];
    const equipmentOptions = [
      'ALL',
      'BODYWEIGHT',
      'DUMBBELLS',
      'BARBELL / GYM',
    ];

    final query = _exerciseSearchQuery.trim().toLowerCase();
    final filterKey =
        '$query|$_selectedEquipmentFilter|$_selectedCategoryFilter|$_sortExercisesByReadiness';
    final List<Map<String, dynamic>> filteredExercises;
    if (_cachedFilteredExercises != null &&
        _cachedExerciseFilterKey == filterKey &&
        identical(_cachedExerciseFatigueSource, _liveGymFatigue)) {
      filteredExercises = _cachedFilteredExercises!;
    } else {
      final computed = _exercises.where((ex) {
        final target = ex['target'] as String? ?? '';
        final category = ex['category'] as String? ?? '';
        final name = (ex['name'] as String? ?? '').toLowerCase();
        final benefit = (ex['runningBenefit'] as String? ?? '').toLowerCase();
        final muscleName = (_muscleDatabase[target]?['name'] ?? target)
            .toLowerCase();

        if (query.isNotEmpty &&
            !name.contains(query) &&
            !benefit.contains(query) &&
            !muscleName.contains(query) &&
            !target.toLowerCase().contains(query)) {
          return false;
        }

        if (_selectedEquipmentFilter != 'ALL' &&
            _classifyExerciseEquipment(ex) != _selectedEquipmentFilter) {
          return false;
        }

        if (_selectedCategoryFilter == 'ALL') return true;
        if (_selectedCategoryFilter == 'LEGS' &&
            (target == 'quadriceps' ||
                target == 'adductors' ||
                category == 'LEGS' ||
                category == 'NOHY')) {
          return true;
        }
        if (_selectedCategoryFilter == 'POSTERIOR CHAIN' &&
            (target == 'hamstrings' || target == 'glutes')) {
          return true;
        }
        if (_selectedCategoryFilter == 'GLUTES' && target == 'glutes') {
          return true;
        }
        if (_selectedCategoryFilter == 'CALVES' && target == 'calves') {
          return true;
        }
        if (_selectedCategoryFilter == 'CORE' &&
            (target == 'core' || category == 'CORE')) {
          return true;
        }
        if (_selectedCategoryFilter == 'BACK' &&
            (target == 'back' || category == 'BACK')) {
          return true;
        }
        if (_selectedCategoryFilter == 'UPPER BODY' &&
            (target == 'chest' ||
                target == 'shoulders' ||
                target == 'arms' ||
                target == 'back' ||
                category == 'PUSH' ||
                category == 'PULL')) {
          return true;
        }
        return false;
      }).toList();

      if (_sortExercisesByReadiness) {
        computed.sort((a, b) {
          final ra = _liveReadinessForMuscle(a['target'] as String? ?? 'core');
          final rb = _liveReadinessForMuscle(b['target'] as String? ?? 'core');
          return rb.compareTo(ra);
        });
      }
      _cachedExerciseFilterKey = filterKey;
      _cachedExerciseFatigueSource = _liveGymFatigue;
      _cachedFilteredExercises = computed;
      filteredExercises = computed;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search Input
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
          ),
          child: TextField(
            controller: _exerciseSearchController,
            onChanged: (v) {
              _exerciseSearchDebounce?.cancel();
              if (v.isEmpty) {
                _setAtlasState(() => _exerciseSearchQuery = '');
                return;
              }
              _exerciseSearchDebounce = Timer(
                const Duration(milliseconds: 180),
                () {
                  if (!mounted) return;
                  _setAtlasState(() => _exerciseSearchQuery = v);
                },
              );
            },
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              labelText: 'Search exercise, muscle or running benefit'.tr(
                context,
              ),
              hintText: 'Search exercise, muscle or running benefit...'.tr(
                context,
              ),
              hintStyle: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 13,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppTheme.shellMuted,
                size: 19,
              ),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _exerciseSearchController,
                builder: (context, value, _) {
                  if (value.text.isEmpty) return const SizedBox.shrink();
                  return IconButton(
                    tooltip: 'Clear'.tr(context),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppTheme.shellMuted,
                    ),
                    onPressed: () {
                      _exerciseSearchDebounce?.cancel();
                      _exerciseSearchController.clear();
                      _setAtlasState(() => _exerciseSearchQuery = '');
                    },
                  );
                },
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Category Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: CyraSelectorGroup.radio(
            semanticLabel: 'Exercise category'.tr(context),
            child: Row(
              children: categories.map((cat) {
                final isSel = _selectedCategoryFilter == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 6.0),
                  child: CyraFocusableTap(
                    selected: isSel,
                    onTap: () {
                      _setAtlasState(() => _selectedCategoryFilter = cat);
                      HapticFeedback.selectionClick();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isSel ? AppTheme.accessibleBlue : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSel
                              ? AppTheme.accessibleBlue
                              : Colors.black.withValues(alpha: 0.08),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        cat,
                        style: TextStyle(
                          color: isSel ? Colors.white : AppTheme.shellMuted,
                          fontSize: 11,
                          fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Equipment Filter + "Doporučeno dnes" Readiness Sort
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              CyraFocusableTap(
                toggled: _sortExercisesByReadiness,
                onTap: () {
                  HapticFeedback.selectionClick();
                  final nextSort = !_sortExercisesByReadiness;
                  _setAtlasState(() => _sortExercisesByReadiness = nextSort);
                  unawaited(
                    AccessibilityAnnouncer.announce(
                      context,
                      (nextSort
                              ? 'Readiness sort enabled'
                              : 'Readiness sort disabled')
                          .tr(context),
                    ),
                  );
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _sortExercisesByReadiness
                        ? const Color(0xFF34C759).withValues(alpha: 0.14)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _sortExercisesByReadiness
                          ? const Color(0xFF34C759)
                          : Colors.black.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 13,
                        color: _sortExercisesByReadiness
                            ? AppTheme.ensureContrastOnTint(
                                const Color(0xFF248A3D),
                                const Color(0xFF34C759),
                                AppTheme.shellBackground,
                                alpha: 0.14,
                              )
                            : AppTheme.shellMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Recommended today'.tr(context),
                        style: TextStyle(
                          color: _sortExercisesByReadiness
                              ? AppTheme.ensureContrastOnTint(
                                  const Color(0xFF248A3D),
                                  const Color(0xFF34C759),
                                  AppTheme.shellBackground,
                                  alpha: 0.14,
                                )
                              : AppTheme.shellText,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              CyraSelectorGroup.radio(
                semanticLabel: 'Equipment filter'.tr(context),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: equipmentOptions.map((eq) {
                    final isSel = _selectedEquipmentFilter == eq;
                    return CyraFocusableTap(
                      selected: isSel,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _setAtlasState(() => _selectedEquipmentFilter = eq);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSel ? const Color(0xFF111111) : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSel
                                ? const Color(0xFF111111)
                                : Colors.black.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Text(
                          eq.tr(context),
                          style: TextStyle(
                            color: isSel ? Colors.white : AppTheme.shellMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          liveRegion: true,
          container: true,
          label: 'Filter {filter}: {count} shown'.trWith({
            'filter': _selectedCategoryFilter,
            'count': '{n} exercise|{n} exercises|{n} exercises'.trPlural(
              filteredExercises.length,
              context,
            ),
          }, context),
          child: const SizedBox(width: double.infinity, height: 0),
        ),

        if (filteredExercises.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.search_off_rounded,
                  size: 28,
                  color: AppTheme.shellMuted,
                ),
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  container: true,
                  child: Text(
                    'No exercises match the filter.'.tr(context),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    _exerciseSearchDebounce?.cancel();
                    _exerciseSearchController.clear();
                    _setAtlasState(() {
                      _exerciseSearchQuery = '';
                      _selectedCategoryFilter = 'ALL';
                      _selectedEquipmentFilter = 'ALL';
                    });
                    unawaited(
                      AccessibilityAnnouncer.announce(
                        context,
                        'Filters cleared: {count} shown'.trWith({
                          'count': '{n} exercise|{n} exercises|{n} exercises'
                              .trPlural(_exercises.length, context),
                        }, context),
                      ),
                    );
                  },
                  child: Text('Show all exercises'.tr(context)),
                ),
              ],
            ),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (
                int index = 0;
                index < filteredExercises.length;
                index++
              ) ...[
                if (index > 0) const SizedBox(height: 12),
                _buildEnhancedExerciseCard(filteredExercises[index]),
              ],
            ],
          ),
      ],
    );
  }

  static final Map<String, List<MapEntry<String, dynamic>>>
  _sortedInfluenceCache = <String, List<MapEntry<String, dynamic>>>{};

  Widget _buildEnhancedExerciseCard(Map<String, dynamic> ex) {
    final fullName = ex['name'] as String;
    final target = ex['target'] as String? ?? 'quadriceps';
    final muscleName =
        ((_muscleDatabase[target]?['name'] as String?)?.tr(context) ?? target)
            .split(' (')
            .first;
    final readinessPct = _liveReadinessForMuscle(target);
    final equipment = _classifyExerciseEquipment(ex);
    final protocol = _buildAdaptiveProtocol(ex, readinessPct);
    final bool isWarning = protocol['isWarning'] as bool;
    final prevSets = _lookupPreviousSets(fullName);
    final pr = _lookupPersonalRecord(fullName);

    final Color readinessColor = readinessPct >= 70
        ? AppTheme.greenAccent
        : (readinessPct >= 45
              ? const Color(0xFFFF9500)
              : const Color(0xFFFF3B30));

    final influenceEntries = _sortedInfluenceCache.putIfAbsent(fullName, () {
      final influenceRaw =
          (ex['influence'] as Map?)?.cast<String, dynamic>() ?? const {};
      return influenceRaw.entries
          .where((e) => ((e.value as num?)?.toDouble() ?? 0.0) > 0.05)
          .toList()
        ..sort(
          (a, b) => ((b.value as num).toDouble()).compareTo(
            (a.value as num).toDouble(),
          ),
        );
    });

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Name, Equipment & Readiness
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.blueAccent.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppTheme.blueAccent.withValues(
                                alpha: 0.20,
                              ),
                            ),
                          ),
                          child: Text(
                            muscleName,
                            style: TextStyle(
                              color: AppTheme.resolveLightForeground(
                                AppTheme.blueAccent,
                                AppTheme.shellSurface,
                                tintAlpha: 0.10,
                              ),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.shellBackground,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.06),
                            ),
                          ),
                          child: Text(
                            equipment.tr(context),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.shellBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: readinessColor,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${readinessPct.toStringAsFixed(0)} %',
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // History / PR Strip if previously logged
          if (prevSets.isNotEmpty || pr != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFF30D158).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF30D158).withValues(alpha: 0.22),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.emoji_events_rounded,
                    size: 13,
                    color: Color(0xFF248A3D),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      [
                        if (prevSets.isNotEmpty)
                          'Naposledy: ${prevSets.length}×${prevSets.first.reps}'
                              '${prevSets.first.weight > 0 ? " • ${UnitPreferencesService.instance.formatWeight(prevSets.first.weight, decimals: UnitPreferencesService.instance.isImperial ? 1 : (prevSets.first.weight % 1 == 0 ? 0 : 1))}" : ""}',
                        if (pr != null && pr.bestEstimated1RM > 0)
                          'PR e1RM: ${UnitPreferencesService.instance.formatWeight(pr.bestEstimated1RM)}',
                      ].join('  ·  '),
                      style: const TextStyle(
                        color: Color(0xFF1B6E30),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          // Fatigue-Adaptive Protocol Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isWarning
                  ? const Color(0xFFFF9F0A).withValues(alpha: 0.10)
                  : AppTheme.shellBackground,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isWarning
                    ? const Color(0xFFFF9F0A).withValues(alpha: 0.35)
                    : Colors.black.withValues(alpha: 0.05),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isWarning
                      ? Icons.warning_amber_rounded
                      : Icons.timer_outlined,
                  size: 14,
                  color: isWarning
                      ? const Color(0xFFD97706)
                      : AppTheme.shellMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    protocol['text'] as String,
                    style: TextStyle(
                      color: isWarning
                          ? const Color(0xFF92400E)
                          : AppTheme.shellMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Muscle Activation Breakdown Chips
          if (influenceEntries.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              children: influenceEntries.map((entry) {
                final w = (entry.value as num).toDouble();
                final pct = (w * 100).round();
                final label =
                    _muscleDatabase[entry.key]?['name']?.split(' (').first ??
                    entry.key;
                final Color tierColor = w >= 0.70
                    ? const Color(0xFFFF453A)
                    : (w >= 0.40
                          ? const Color(0xFFFF9F0A)
                          : const Color(0xFF14B8A6));
                final String tierName = w >= 0.70
                    ? 'Primary'.tr(context)
                    : (w >= 0.40
                          ? 'Synergist'.tr(context)
                          : 'Stabilizer'.tr(context));
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: tierColor.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: tierColor.withValues(alpha: 0.24),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: tierColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$tierName: $label $pct %',
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 10),

          // Running Benefit
          if (ex['runningBenefit'] != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.blueAccent.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.blueAccent.withValues(alpha: 0.14),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.bolt_rounded,
                    size: 14,
                    color: AppTheme.blueAccent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      (ex['runningBenefit'] as String).tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          // Technique Guide
          if (ex['guide'] != null)
            Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(top: 4, bottom: 8),
                title: Text(
                  'Proper technique'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                children: [
                  Text(
                    (ex['guide'] as String).tr(context),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 4),

          // Action Row: Atlas Preview + Quick Log + Live Workout
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => _previewExerciseOnAtlas(ex),
                icon: const Icon(Icons.accessibility_new_rounded, size: 15),
                label: const Text('Atlas'),
                style:
                    OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.shellText,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ).copyWith(
                      side: AppTheme.focusableBorderSide(
                        AppTheme.outlinedButtonBorderColor,
                      ),
                    ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showEnhancedLogExerciseSetSheet(ex),
                  icon: const Icon(Icons.add_rounded, size: 15),
                  label: Text('Log'.tr(context)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.blueAccent.withValues(
                      alpha: 0.11,
                    ),
                    foregroundColor: AppTheme.accessibleBlue,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                      side: BorderSide(
                        color: AppTheme.blueAccent.withValues(alpha: 0.25),
                      ),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ).withDualContrastFocus(),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () {
                  final item = _buildExerciseItemFromAtlasMap(ex);
                  final routine = GymRoutineTemplate(
                    id: 'quick_${DateTime.now().millisecondsSinceEpoch}',
                    name: _shortExerciseName(fullName),
                    folder: 'Running strength'.tr(context),
                    description: 'Quick start from muscle atlas'.tr(context),
                    exercises: [item],
                  );
                  _openLiveGymLogger(routine: routine);
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 15),
                label: Text('Live'.tr(context)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF111111),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ).withDualContrastFocus(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── 3. Enhanced Quick-Log Sheet Persisted to GymWorkoutService ──────────────

  void _showEnhancedLogExerciseSetSheet(Map<String, dynamic> ex) {
    HapticFeedback.mediumImpact();
    final fullName = ex['name'] as String? ?? 'Exercise';
    final target = ex['target'] as String? ?? 'quadriceps';
    final muscleName =
        ((_muscleDatabase[target]?['name'] as String?)?.tr(context) ?? target)
            .split(' (')
            .first;
    final readiness = _liveReadinessForMuscle(target);
    final proto = _buildAdaptiveProtocol(ex, readiness);
    final prevSets = _lookupPreviousSets(fullName);
    final pr = _lookupPersonalRecord(fullName);
    final bool isIso = proto['isIsometric'] as bool;

    int sets = prevSets.isNotEmpty
        ? prevSets.length
        : (proto['defaultSets'] as int);
    int reps = prevSets.isNotEmpty
        ? prevSets.first.reps
        : (proto['defaultReps'] as int);
    double weight = prevSets.isNotEmpty
        ? prevSets.first.weight
        : (proto['defaultWeight'] as double);

    bool isSaving = false;

    showCyraModalBottomSheet(
      context: context,
      semanticLabel: fullName.trim().isNotEmpty
          ? fullName.trim().tr(context)
          : 'Log exercise set'.tr(context),
      isScrollControlled: true,
      enableVerticalScroll: true,
      includeKeyboardInsets: true,
      backgroundColor: AppTheme.shellBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final double totalTonnage = sets * reps * weight;
            final double est1RM = (!isIso && weight > 0 && reps > 0)
                ? (reps == 1 ? weight : weight * (1.0 + reps / 30.0))
                : 0.0;
            final String volumeUnitLabel = isIso ? 's' : 'reps'.tr(ctx);

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFFFF5E3A,
                                    ).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    muscleName.toUpperCase(),
                                    style: TextStyle(
                                      color: AppTheme.resolveLightForeground(
                                        AppTheme.trackOrange,
                                        AppTheme.shellBackground,
                                        tintAlpha: 0.14,
                                      ),
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                Text(
                                  prevSets.isNotEmpty
                                      ? 'PREFILLED FROM HISTORY'.tr(ctx)
                                      : 'ADAPTIVE PROTOCOL'.tr(ctx),
                                  style: const TextStyle(
                                    color: AppTheme.shellMuted,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Semantics(
                              header: true,
                              headingLevel: 2,
                              child: Text(
                                fullName,
                                style: const TextStyle(
                                  color: AppTheme.shellText,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close'.tr(ctx),
                        icon: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.06),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: AppTheme.shellText,
                            size: 16,
                          ),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  if (pr != null && pr.bestEstimated1RM > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Current PR: max {max} · e1RM {e1rm}'.trWith({
                        'max': UnitPreferencesService.instance.formatWeight(
                          pr.maxWeightKg,
                        ),
                        'e1rm': UnitPreferencesService.instance.formatWeight(
                          pr.bestEstimated1RM,
                        ),
                      }, ctx),
                      style: const TextStyle(
                        color: Color(0xFF248A3D),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: _buildNumberInputTile(
                          title: 'SETS'.tr(ctx),
                          value: '$sets',
                          unit: 'sets'.tr(ctx),
                          onDecrement: sets > 1
                              ? () {
                                  setModalState(() => sets--);
                                  HapticFeedback.selectionClick();
                                }
                              : null,
                          onIncrement: () {
                            setModalState(() => sets++);
                            HapticFeedback.selectionClick();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildNumberInputTile(
                          title: (isIso ? 'HOLD (S)' : 'REPS').tr(ctx),
                          value: '$reps',
                          unit: (isIso ? 'sec.' : 'reps').tr(ctx),
                          onDecrement: reps > (isIso ? 5 : 1)
                              ? () {
                                  final step = isIso ? 5 : 1;
                                  setModalState(() => reps -= step);
                                  HapticFeedback.selectionClick();
                                }
                              : null,
                          onIncrement: () {
                            final step = isIso ? 5 : 1;
                            setModalState(() => reps += step);
                            HapticFeedback.selectionClick();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildNumberInputTile(
                          title: 'WEIGHT ({unit})'.trWith({
                            'unit': _weightUnit().toUpperCase(),
                          }, ctx),
                          value: UnitPreferencesService.instance
                              .weightInPreferredUnit(weight)
                              .toStringAsFixed(
                                UnitPreferencesService.instance.isImperial
                                    ? 1
                                    : (weight.truncateToDouble() == weight
                                          ? 0
                                          : 1),
                              ),
                          unit: weight <= 0
                              ? 'bodyweight'.tr(ctx)
                              : _weightUnit(),
                          onDecrement: weight > 0
                              ? () {
                                  if (weight >= 2.5) {
                                    setModalState(() => weight -= 2.5);
                                  } else {
                                    setModalState(() => weight = 0.0);
                                  }
                                  HapticFeedback.selectionClick();
                                }
                              : null,
                          onIncrement: () {
                            setModalState(() => weight += 2.5);
                            HapticFeedback.selectionClick();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFFF5E3A).withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFFFF5E3A,
                            ).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.calculate_rounded,
                            color: AppTheme.resolveLightForeground(
                              AppTheme.trackOrange,
                              AppTheme.shellSurface,
                              tintAlpha: 0.14,
                              minRatio: 3.0,
                            ),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                weight > 0
                                    ? 'WORKOUT VOLUME ({sets} × {reps} × {w})'
                                          .trWith({
                                            'sets': '$sets',
                                            'reps': '$reps',
                                            'w': UnitPreferencesService.instance
                                                .formatWeight(
                                                  weight,
                                                  decimals:
                                                      UnitPreferencesService
                                                          .instance
                                                          .isImperial
                                                      ? 1
                                                      : (weight % 1 == 0
                                                            ? 0
                                                            : 1),
                                                ),
                                          }, ctx)
                                    : 'BODYWEIGHT VOLUME ({sets} × {reps} {unit})'
                                          .trWith({
                                            'sets': '$sets',
                                            'reps': '$reps',
                                            'unit': volumeUnitLabel,
                                          }, ctx),
                                style: TextStyle(
                                  color: AppTheme.resolveLightForeground(
                                    AppTheme.trackOrange,
                                    AppTheme.shellSurface,
                                  ),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                weight > 0
                                    ? '+ ${_formatKg(totalTonnage)} ${_weightUnit()}${est1RM > 0 ? "  ·  e1RM ${UnitPreferencesService.instance.formatWeight(est1RM)}" : ""}'
                                    : (isIso
                                              ? '{total} seconds total'
                                              : '{total} reps total')
                                          .trWith({
                                            'total': '${sets * reps}',
                                          }, ctx),
                                style: const TextStyle(
                                  color: AppTheme.shellText,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 50),
                    child: ElevatedButton.icon(
                      onPressed: isSaving
                          ? null
                          : () async {
                              setModalState(() => isSaving = true);
                              final messenger = ScaffoldMessenger.of(
                                this.context,
                              );
                              final exerciseItem =
                                  _buildExerciseItemFromAtlasMap(
                                    ex,
                                    setsCount: sets,
                                    repsCount: reps,
                                    weightKg: weight,
                                  ).copyWith(
                                    sets: List<WorkoutSet>.generate(
                                      sets,
                                      (i) => WorkoutSet(
                                        setNumber: i + 1,
                                        reps: reps,
                                        weight: weight,
                                        isCompleted: true,
                                        rpe: 8.0,
                                      ),
                                    ),
                                  );

                              final workout = ScannedGymWorkout(
                                id: 'atlas_log_${DateTime.now().millisecondsSinceEpoch}',
                                title: _shortExerciseName(fullName),
                                timestamp: DateTime.now(),
                                exercises: [exerciseItem],
                              );

                              final result = await GymWorkoutService.instance
                                  .finishAndSaveWorkout(
                                    workout,
                                    duration: const Duration(minutes: 15),
                                  );

                              if (!mounted) return;
                              _setAtlasState(() {
                                _muscleFatigue[target] =
                                    ((_muscleFatigue[target] ?? 0.0) +
                                            (sets * 4.0))
                                        .clamp(0.0, 100.0);
                                final loggedEx = Map<String, dynamic>.from(ex);
                                loggedEx['loggedSets'] = sets;
                                loggedEx['loggedReps'] = reps;
                                loggedEx['loggedWeight'] = weight;
                                loggedEx['loggedTonnage'] = totalTonnage;
                                _sessionWorkouts.add(loggedEx);
                                _selectedExerciseNames.add(fullName);
                                _isWorkoutPlanned = false;
                              });
                              await _loadLiveGymContext();

                              if (!ctx.mounted) return;
                              HapticFeedback.heavyImpact();
                              Navigator.pop(ctx);

                              final prText =
                                  result.newPersonalRecords.isNotEmpty
                                  ? ' · ${result.newPersonalRecords.first}'
                                  : '';
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Saved: {name} ({sets}×{reps}{weight}){pr}'
                                        .trWith({
                                          'name': _shortExerciseName(fullName),
                                          'sets': '$sets',
                                          'reps': '$reps',
                                          'weight': weight > 0
                                              ? ' @ ${UnitPreferencesService.instance.formatWeight(weight, decimals: UnitPreferencesService.instance.isImperial ? 1 : (weight % 1 == 0 ? 0 : 1))}'
                                              : '',
                                          'pr': prText,
                                        }),
                                  ),
                                ),
                              );
                            },
                      icon: const Icon(Icons.add_task_rounded, size: 18),
                      label: Text(
                        isSaving
                            ? 'Saving...'.tr(ctx)
                            : (weight > 0
                                  ? 'Save to workout ({vol} {unit})'.trWith({
                                      'vol': _formatKg(totalTonnage),
                                      'unit': _weightUnit(),
                                    }, ctx)
                                  : 'Save to workout'.tr(ctx)),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.blueAccent,
                        foregroundColor: AppTheme.onSurfaceForBackground(
                          AppTheme.blueAccent,
                        ),
                        iconColor: AppTheme.onSurfaceForBackground(
                          AppTheme.blueAccent,
                        ),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ).withDualContrastFocus(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: isSaving
                        ? null
                        : () {
                            Navigator.pop(ctx);
                            final item = _buildExerciseItemFromAtlasMap(
                              ex,
                              setsCount: sets,
                              repsCount: reps,
                              weightKg: weight,
                            );
                            final routine = GymRoutineTemplate(
                              id: 'live_${DateTime.now().millisecondsSinceEpoch}',
                              name: _shortExerciseName(fullName),
                              folder: 'Running strength'.tr(ctx),
                              exercises: [item],
                            );
                            _openLiveGymLogger(routine: routine);
                          },
                    icon: const Icon(
                      Icons.play_circle_outline_rounded,
                      size: 17,
                    ),
                    label: Text('Start in live logger (with rests)'.tr(ctx)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.shellText,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ── 4. Enhanced Recovery & Interactive Weekly Runner Plan (Tab 2) ───────────

  Widget _buildEnhancedRecoveryAndPlanSection(double overallReadiness) {
    final Color overallColor = overallReadiness >= 70.0
        ? const Color(0xFF34C759)
        : (overallReadiness >= 40.0
              ? const Color(0xFFFF9F0A)
              : const Color(0xFFFF453A));

    final liveFatigueMap = _buildLiveFatigueLoadLevels();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppleScoreHeroCard(
          title: 'MUSCLE READINESS'.tr(context),
          score: overallReadiness.round(),
          subtitle: overallReadiness >= 70
              ? 'Muscles are optimally ready for hard training.'.tr(context)
              : 'Elevated muscle fatigue — prioritize recovery or a deload day.'
                    .tr(context),
          accent: overallColor,
          actionPrompt: 'Show recommended exercises'.tr(context),
          onTap: () {
            _setAtlasState(() {
              _sortExercisesByReadiness = true;
              _activeTopTab = 1;
            });
          },
        ),
        const SizedBox(height: 14),

        // Live Muscle-by-Muscle Table (tappable -> opens on Atlas)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'MUSCLE GROUP RECOVERY'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      'Tap to view on Atlas'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.accessibleBlue,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              ..._muscleDatabase.entries.toList().asMap().entries.map((
                indexedEntry,
              ) {
                final index = indexedEntry.key;
                final entry = indexedEntry.value;
                final key = entry.key;
                final name = entry.value['name']?.split(' (').first ?? key;
                final fatigue = liveFatigueMap[key] ?? 0.0;
                final readiness = (100.0 - fatigue).clamp(0.0, 100.0);
                final Color readinessColor = readiness >= 70
                    ? const Color(0xFF34C759)
                    : (readiness >= 40
                          ? const Color(0xFFFF9500)
                          : const Color(0xFFFF3B30));

                return Column(
                  children: [
                    CyraFocusableTap(
                      useMaterialInk: true,
                      expand: true,
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        final bool isBack =
                            key == 'hamstrings' ||
                            key == 'glutes' ||
                            key == 'calves' ||
                            key == 'back';
                        _setAtlasState(() {
                          _selectedMuscleKey = key;
                          _muscleViewSide = isBack
                              ? MuscleViewSide.posterior
                              : MuscleViewSide.anterior;
                          _selectedExerciseNames.clear();
                          _selectedWorkoutPreset = null;
                          _activeTopTab = 0;
                        });
                        _scrollToSelectedChip(key);
                        _updateModelVisuals();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                style: const TextStyle(
                                  color: AppTheme.shellText,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 68,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  value: readiness / 100.0,
                                  minHeight: 4,
                                  backgroundColor: AppTheme.progressTrackColor,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppTheme.resolveLightStatusTone(
                                      readinessColor,
                                      surface: AppTheme.shellSurface,
                                      isNonText: true,
                                    ),
                                  ),
                                  semanticsLabel: name,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 42,
                              child: Text(
                                '${readiness.toStringAsFixed(0)} %',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: AppTheme.resolveLightStatusTone(
                                    readinessColor,
                                    surface: AppTheme.shellSurface,
                                  ),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (index < _muscleDatabase.length - 1)
                      Divider(
                        height: 1,
                        thickness: 0.5,
                        color: Colors.black.withValues(alpha: 0.06),
                      ),
                  ],
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Interactive Weekly Runner Strength Blueprint
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 15,
                    color: AppTheme.blueAccent,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'WEEKLY STRENGTH PLAN FOR RUNNERS'.tr(context),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Interactive schedule — preview any day on the atlas or start it directly in the live logger:'
                    .tr(context),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              ..._weeklyStrengthPlanDays.asMap().entries.map((entry) {
                final idx = entry.key;
                final dayMap = entry.value;
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: idx < _weeklyStrengthPlanDays.length - 1 ? 10 : 0,
                  ),
                  child: _buildInteractivePlanDayCard(dayMap),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInteractivePlanDayCard(Map<String, dynamic> dayMap) {
    final dayTitle = dayMap['day'] as String;
    final focus = dayMap['focus'] as String;
    final subtitle = dayMap['subtitle'] as String;
    final exerciseNames = (dayMap['exercises'] as List).cast<String>();
    final targets = (dayMap['targets'] as List).cast<String>();
    final preferredSide = dayMap['preferredSide'] as MuscleViewSide;

    final double avgReadiness = targets.isEmpty
        ? 100.0
        : targets
                  .map((t) => _liveReadinessForMuscle(t))
                  .reduce((a, b) => a + b) /
              targets.length;

    final Color readinessColor = avgReadiness >= 70
        ? const Color(0xFF34C759)
        : (avgReadiness >= 45
              ? const Color(0xFFFF9F0A)
              : const Color(0xFFFF3B30));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dayTitle.tr(context),
                      style: const TextStyle(
                        color: AppTheme.accessibleBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      focus.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: readinessColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${avgReadiness.round()} %',
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle.tr(context),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 11.5,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: exerciseNames.map((exName) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                child: Text(
                  _shortExerciseName(exName),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    _setAtlasState(() {
                      _selectedExerciseNames
                        ..clear()
                        ..addAll(exerciseNames);
                      _selectedWorkoutPreset = null;
                      _isWorkoutPlanned = true;
                      _selectedMuscleKey = targets.isNotEmpty
                          ? (targets.first == 'adductors'
                                ? 'quadriceps'
                                : targets.first)
                          : 'quadriceps';
                      _muscleViewSide = preferredSide;
                      _activeTopTab = 0;
                    });
                    _scrollToSelectedChip(_selectedMuscleKey);
                    _updateModelVisuals();
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 14),
                  label: Text('Preview on Atlas'.tr(context)),
                  style:
                      OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.shellText,
                        backgroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ).copyWith(
                        side: AppTheme.focusableBorderSide(
                          AppTheme.outlinedButtonBorderColor,
                        ),
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    final items = exerciseNames.map((name) {
                      final exMap = _exercises.firstWhere(
                        (e) => e['name'] == name,
                        orElse: () => <String, dynamic>{
                          'name': name,
                          'target': targets.isNotEmpty ? targets.first : 'core',
                          'influence': <String, dynamic>{},
                        },
                      );
                      return _buildExerciseItemFromAtlasMap(exMap);
                    }).toList();

                    final routine = GymRoutineTemplate(
                      id: 'plan_${dayTitle.hashCode}',
                      name:
                          '${focus.tr(context)} (${dayTitle.tr(context).split(' • ').first})',
                      folder: 'Running plan'.tr(context),
                      description: subtitle.tr(context),
                      exercises: items,
                    );
                    _openLiveGymLogger(routine: routine);
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 15),
                  label: Text('Start workout'.tr(context)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.blueAccent,
                    foregroundColor: AppTheme.onSurfaceForBackground(
                      AppTheme.blueAccent,
                    ),
                    iconColor: AppTheme.onSurfaceForBackground(
                      AppTheme.blueAccent,
                    ),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ).withDualContrastFocus(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
