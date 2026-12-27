import 'dart:async';
import '../../widgets/cyra/accessible_draggable_sheet.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../widgets/common/accessible_stepper_scope.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import 'package:flutter/services.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_status_indicator.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/apple_metric_score_card.dart';
import '../../widgets/common/single_pointer_zoom_controls.dart';
import '../../widgets/common/single_pointer_orbit_controls.dart';
import '../main_shell.dart';
import '../../localization/app_strings.dart';
import '../../widgets/social/gym_workout_story_share_modal.dart';
import '../../widgets/training/workout_ingestion_picker_sheet.dart';
import '../../services/training/workout_ingestion_service.dart';
import '../../models/training/exercise_models.dart';
import '../../models/training_session.dart';
import '../../services/training/gym_workout_service.dart';
import '../../services/training/training_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../training/live_gym_workout_screen.dart';
import 'gym_anatomy/realistic_muscle_model_painter.dart';
import '../../theme/app_motion.dart';
import '../../widgets/cyra/cyra_route_title.dart';

part 'gym_anatomy/anatomical_body_painters.dart';
part 'gym_anatomy/gym_anatomy_physiological_cards.dart';
part 'gym_anatomy_science_part.dart';
part 'gym_anatomy_academy_part.dart';
part 'gym_anatomy/gym_strength_section_part.dart';

const Color _neonCyan = Color(0xFF0A84FF);
const Color _neonPurple = Color(0xFFBF5AF2);
const Color _neonPink = Color(0xFFFF453A);
const Color _neonGold = Color(0xFFFF9F0A);
const Color _neonGreen = Color(0xFF30D158);
const Color _textWhite = Color(0xFFFFFFFF);
const Color _textMuted = Color(0xFF8E8E93);

class GymAnatomyAtlasScreen extends StatefulWidget {
  final bool isEmbedded;
  final VoidCallback? onBack;

  const GymAnatomyAtlasScreen({
    super.key,
    this.isEmbedded = false,
    this.onBack,
  });

  @override
  State<GymAnatomyAtlasScreen> createState() => _GymAnatomyAtlasScreenState();
}

class _GymAnatomyAtlasScreenState extends State<GymAnatomyAtlasScreen>
    with SingleTickerProviderStateMixin {
  void _setAtlasState(VoidCallback fn) => setState(fn);

  // Navigation & View selection
  MuscleViewSide _muscleViewSide = MuscleViewSide.anterior;
  int _activeTopTab =
      0; // 0 = Anatomie, 1 = Posilování pro běžce, 2 = Regenerace & Plán
  String _selectedCategoryFilter = 'VŠECHNY';
  bool _isMale = true; // Muscle atlas standard
  bool _use3DModelInAtlas =
      false; // 2D photorealistic plates vs interactive 3D GLB
  double _rotationAngle = 0.0; // Radians, driven by Y rotation (Yaw)
  double _rotationAngleX = 0.0; // Radians, driven by X rotation (Pitch)
  double _cameraScale = 1.0; // Pinch-to-zoom factor
  double _explodeFactor =
      0.0; // Explode disassembly factor (0.0 = solid, 1.0 = fully exploded)
  double _gaitPhase = 0.0; // Gait running cycle phase (0.0 to 1.0)
  bool _gaitAutoPlay = false; // Auto slow-motion gait running toggle
  double _baseScale = 1.0;
  bool _isRotating = false;

  // Exercise 3D Kinematics State variables
  String?
  _activeExerciseAnimationKey; // Target muscle key active in 3D simulator
  double _exerciseRepPhase = 0.0; // Phase of the repetition (0.0 to 1.0)
  bool _exerciseAutoPlay = true; // Loop playback in clinical simulator

  // Cinematic Orbit & Inertia Physics
  bool _cinematicOrbit = false;
  final double _orbitSpeed = 1.0;
  double _velocityAngle = 0.0;
  double _velocityAngleX = 0.0;

  // Animation controller for fluid 60fps rendering of particles and oscillators
  late AnimationController _animationController;
  Map<String, double>? _cachedFatigueLoadLevels;
  MuscleFatigueSnapshot? _fatigueLoadLevelsSource;
  Map<String, double>? _fatigueLoadLevelsBaseSource;

  bool get _needsContinuousAnimation =>
      _cinematicOrbit ||
      _gaitAutoPlay ||
      (_exerciseAutoPlay && _activeExerciseAnimationKey != null) ||
      _velocityAngle.abs() > 0.0001 ||
      _velocityAngleX.abs() > 0.0001;

  void _syncAnimationLoop() {
    if (!mounted) return;
    if (_needsContinuousAnimation && !AppMotion.reduced(context)) {
      if (!_animationController.isAnimating) {
        _animationController.repeat();
      }
    } else if (_animationController.isAnimating) {
      _animationController.stop();
    }
  }

  // Selected Muscle Group & Sub-muscle focus
  String _selectedMuscleKey = 'quadriceps';
  String _selectedSubMuscleName = '';
  bool _isIsolateMode = false; // Isolate focused muscle in 3D wireframe
  int _selectedLayerMode =
      0; // 0 = Všechny vrstvy, 1 = Povrchové svaly, 2 = Hluboké svaly, 3 = Šlachy a vazy, 4 = Kostra

  // 🍏 Apple Luxury Interactive 3D Anatomy State
  final TransformationController _transformationController =
      TransformationController();
  final ScrollController _chipScrollController = ScrollController();
  final ValueNotifier<({double dragY, double tiltX, double tiltY})>
  _muscleTransformNotifier =
      ValueNotifier<({double dragY, double tiltX, double tiltY})>((
        dragY: 0.0,
        tiltX: 0.0,
        tiltY: 0.0,
      ));
  final ValueNotifier<double> _zoomScaleNotifier = ValueNotifier<double>(1.0);
  final ValueNotifier<int> _cameraRevisionNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _fatigueRevisionNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _anatomyParamsNotifier = ValueNotifier<int>(0);
  Timer? _searchDebounce;
  Timer? _exerciseSearchDebounce;
  List<Map<String, dynamic>>? _cachedFilteredExercises;
  String _cachedExerciseFilterKey = '';
  MuscleFatigueSnapshot? _cachedExerciseFatigueSource;
  bool _showHudHotspots = true;
  bool _bodyCanvasFocused = false;
  int? _selectedSubMuscleIndex;

  // Workout Targeting, Tonnage & Instagram Share State
  bool _isWorkoutPlanned =
      false; // false = 🔥 Odcvičeno (Pump & Zátěž), true = 📋 V plánu (Tréninkový cíl)
  final Set<String> _selectedExerciseNames = {'Hluboké dřepy (Squats)'};
  String? _selectedWorkoutPreset = 'leg_day';
  String _selectedExerciseCategory = 'VŠECHNY';

  final List<Map<String, dynamic>> _workoutPresets = [
    {
      'id': 'leg_day',
      'label': 'Nohy & Výbušnost',
      'exercises': [
        'Hluboké dřepy (Squats)',
        'Běžecké výpady (Lunges)',
        'Výpony na schodu (Calf Raises)',
      ],
      'tonnage': 8450.0,
      'sets': 14,
      'reps': 98,
    },
    {
      'id': 'posterior_chain',
      'label': 'Zadní řetězec',
      'exercises': [
        'Mrtvý tah (Deadlifts)',
        'Rumunský mrtvý tah na jedné noze',
        'Supermanské záklony (Supermans)',
      ],
      'tonnage': 7200.0,
      'sets': 12,
      'reps': 84,
    },
    {
      'id': 'upper_body',
      'label': 'Horní tělo & Síla',
      'exercises': [
        'Kliky na zemi (Pushups)',
        'Tlaky na ramena (Shoulder Press)',
        'Shyby na hrazdě (Pullups)',
      ],
      'tonnage': 5400.0,
      'sets': 12,
      'reps': 90,
    },
    {
      'id': 'runner_core',
      'label': 'Běžecká stabilita & Core',
      'exercises': [
        'Bulharské dřepy (Bulgarian Split Squats)',
        'Stabilizační Plank',
        'Boční Plank (Side Plank)',
        'Kotníkové poskoky (Tibialis & Calf Hops)',
      ],
      'tonnage': 4800.0,
      'sets': 16,
      'reps': 120,
    },
    {
      'id': 'full_body',
      'label': 'Celé tělo',
      'exercises': [
        'Hluboké dřepy (Squats)',
        'Mrtvý tah (Deadlifts)',
        'Kliky na zemi (Pushups)',
        'Shyby na hrazdě (Pullups)',
        'Stabilizační Plank',
      ],
      'tonnage': 10500.0,
      'sets': 20,
      'reps': 150,
    },
  ];

  Map<String, double> get _cumulativeWorkoutInfluence {
    final Map<String, double> combined = {};

    // 1. Accumulate influence from logged session workouts
    for (final w in _sessionWorkouts) {
      final inf = w['influence'];
      if (inf is Map<String, dynamic>) {
        inf.forEach((muscle, weight) {
          final double val = (weight as num).toDouble();
          final double cur = combined[muscle] ?? 0.0;
          combined[muscle] = cur == 0.0
              ? val
              : (cur + val * (1.0 - cur * 0.40)).clamp(0.0, 1.0);
        });
      }
    }

    // 2. Accumulate influence from selected exercises in builder
    for (final name in _selectedExerciseNames) {
      final ex = _exercises.firstWhere(
        (e) => e['name'] == name,
        orElse: () => <String, dynamic>{},
      );
      if (ex.isNotEmpty && ex['influence'] != null) {
        final influence = ex['influence'] as Map<String, dynamic>;
        influence.forEach((muscle, weight) {
          final double w = (weight as num).toDouble();
          final double current = combined[muscle] ?? 0.0;
          final double updated = current == 0.0
              ? w
              : (current + w * (1.0 - current * 0.40)).clamp(0.0, 1.0);
          combined[muscle] = updated;
        });
      }
    }
    return combined;
  }

  /// Kompletní rozpis všech cviků v celém tréninku pro sdílení a přehled
  List<String> get _currentWorkoutExerciseDescriptions {
    // 1. Zaznamenané cviky z probíhající / dokončené relace
    if (_sessionWorkouts.isNotEmpty) {
      final List<String> list = [];
      for (final w in _sessionWorkouts) {
        final name = (w['name'] as String?)?.split(' (').first ?? 'Cvik';
        final weight = w['loggedWeight'];
        final reps = w['loggedReps'];
        final sets = w['loggedSets'] ?? 3;
        final ton = w['loggedTonnage'];
        if (weight != null && reps != null) {
          final tonStr = ton is num
              ? ' = ${UnitPreferencesService.instance.formatWeight(ton.toDouble(), decimals: 0)}'
              : '';
          list.add(
            '$name ($sets×$reps op. • ${UnitPreferencesService.instance.formatWeight((weight as num).toDouble(), decimals: 0)}$tonStr)',
          );
        } else {
          list.add('$name ($sets série)');
        }
      }
      return list;
    }

    // 2. Vybrané cviky v interaktivním plánovači
    if (_selectedExerciseNames.isNotEmpty) {
      return _selectedExerciseNames.map((name) {
        final short = name.split(' (').first;
        return '$short (3–4 série)';
      }).toList();
    }

    // 3. Zvolený tréninkový preset
    if (_selectedWorkoutPreset != null) {
      final preset = _workoutPresets.firstWhere(
        (p) => p['id'] == _selectedWorkoutPreset,
        orElse: () => _workoutPresets.first,
      );
      final rawList = preset['exercises'] as List?;
      if (rawList != null && rawList.isNotEmpty) {
        return rawList
            .map((e) => '${e.toString().split(' (').first} (3 série)')
            .toList();
      }
    }

    // Výchozí sestava pro silovou přípravu běžce
    return const [
      'Hluboké dřepy (4×10 • 50 kg)',
      'Bulharské výpady (3×12 • 20 kg)',
      'Výpony na lýtka (4×15 • 35 kg)',
      'Stabilizační Plank (3×45s)',
    ];
  }

  String get _currentWorkoutTitle {
    if (_sessionWorkouts.isNotEmpty) {
      if (_sessionWorkouts.length == 1) {
        return _sessionWorkouts.first['name'].toString().split(' (').first;
      }
      final count = _sessionWorkouts.length;
      final declension = (count >= 2 && count <= 4) ? 'cviky' : 'cviků';
      return 'Kompletní trénink ($count $declension)';
    }
    if (_selectedWorkoutPreset != null) {
      final preset = _workoutPresets.firstWhere(
        (p) => p['id'] == _selectedWorkoutPreset,
        orElse: () => _workoutPresets.first,
      );
      return preset['label'] as String;
    }
    if (_selectedExerciseNames.isEmpty) {
      return 'Silový trénink & regenerace';
    }
    if (_selectedExerciseNames.length == 1) {
      return _selectedExerciseNames.first.split(' (').first;
    }
    return 'Vlastní sestava (${_selectedExerciseNames.length} cviky)';
  }

  double get _currentWorkoutTonnage {
    if (_sessionWorkouts.isNotEmpty) {
      double sum = 0.0;
      for (final w in _sessionWorkouts) {
        final t = w['loggedTonnage'];
        if (t is num && t > 0) {
          sum += t.toDouble();
        } else {
          final s = (w['loggedSets'] is num)
              ? (w['loggedSets'] as num).toDouble()
              : 3.0;
          final r = (w['loggedReps'] is num)
              ? (w['loggedReps'] as num).toDouble()
              : 10.0;
          final wt = (w['loggedWeight'] is num)
              ? (w['loggedWeight'] as num).toDouble()
              : 40.0;
          sum += s * r * wt;
        }
      }
      return sum > 0 ? sum : (_sessionWorkouts.length * 1950.0);
    }
    if (_selectedWorkoutPreset != null) {
      final preset = _workoutPresets.firstWhere(
        (p) => p['id'] == _selectedWorkoutPreset,
        orElse: () => _workoutPresets.first,
      );
      return preset['tonnage'] as double;
    }
    if (_selectedExerciseNames.isEmpty) return 3800.0;
    return (_selectedExerciseNames.length * 1950.0);
  }

  int get _currentWorkoutSets {
    if (_sessionWorkouts.isNotEmpty) {
      int sum = 0;
      for (final w in _sessionWorkouts) {
        final s = w['loggedSets'];
        if (s is num && s > 0) {
          sum += s.toInt();
        } else {
          sum += 3;
        }
      }
      return sum > 0 ? sum : (_sessionWorkouts.length * 3);
    }
    if (_selectedWorkoutPreset != null) {
      final preset = _workoutPresets.firstWhere(
        (p) => p['id'] == _selectedWorkoutPreset,
        orElse: () => _workoutPresets.first,
      );
      return preset['sets'] as int;
    }
    if (_selectedExerciseNames.isEmpty) return 12;
    return _selectedExerciseNames.length * 3 + 2;
  }

  int get _currentWorkoutReps {
    if (_sessionWorkouts.isNotEmpty) {
      int sum = 0;
      for (final w in _sessionWorkouts) {
        final s = (w['loggedSets'] is num)
            ? (w['loggedSets'] as num).toInt()
            : 3;
        final r = (w['loggedReps'] is num)
            ? (w['loggedReps'] as num).toInt()
            : 10;
        sum += s * r;
      }
      return sum > 0 ? sum : (_sessionWorkouts.length * 30);
    }
    if (_selectedWorkoutPreset != null) {
      final preset = _workoutPresets.firstWhere(
        (p) => p['id'] == _selectedWorkoutPreset,
        orElse: () => _workoutPresets.first,
      );
      return preset['reps'] as int;
    }
    if (_selectedExerciseNames.isEmpty) return 96;
    return _currentWorkoutSets * 8;
  }

  String _getMuscleCzechName(String key) {
    switch (key.toLowerCase()) {
      case 'quadriceps':
        return 'Kvadricepsy';
      case 'hamstrings':
        return 'Hamstringy';
      case 'glutes':
        return 'Hýždě';
      case 'calves':
        return 'Lýtka';
      case 'chest':
        return 'Hrudník';
      case 'back':
        return 'Záda';
      case 'shoulders':
      case 'deltoids':
        return 'Ramena';
      case 'arms':
      case 'biceps':
      case 'triceps':
        return 'Paže';
      case 'core':
        return 'Břicho & Core';
      case 'neck':
        return 'Krk';
      default:
        return key;
    }
  }

  void _openStoryShareModal() {
    GymWorkoutStoryShareModal.show(
      context,
      isMale: _isMale,
      workoutTitle: _currentWorkoutTitle,
      tonnage: _currentWorkoutTonnage,
      sets: _currentWorkoutSets,
      reps: _currentWorkoutReps,
      exercises: _currentWorkoutExerciseDescriptions,
      targetMuscles: _cumulativeWorkoutInfluence.isNotEmpty
          ? _cumulativeWorkoutInfluence
          : {
              _selectedMuscleKey: 1.0,
              if (_selectedMuscleKey == 'quadriceps') 'glutes': 0.75,
              if (_selectedMuscleKey == 'hamstrings') 'glutes': 0.85,
              if (_selectedMuscleKey == 'back') 'shoulders': 0.70,
            },
      isPlannedMode: _isWorkoutPlanned,
    );
    HapticFeedback.lightImpact();
  }

  // MyGrowth Academy State
  int _myGrowthTab = 0; // 0 = Mini-Lekce, 1 = Kvíz, 2 = Vědecká fakta
  int _activeLessonIndex = 0; // Active microlearning lesson index
  int _activeLessonStep = 0; // Slide / Step in active lesson (0..2)
  int _quizQuestionIndex = 0; // Active quiz question index
  int _quizScore = 0; // Total correct answers
  int? _quizSelectedOption; // User selected option index
  bool _quizAnswerSubmitted = false;
  // Medical Anatomical Search & Hotspot HUD State
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _showHotspots = true;
  String? _selectedHotspotId;
  bool _showMuscleStriations = true;
  bool _showGoniometer = true;
  bool _showNerves = false;
  bool _showVascular = false;
  bool _showForceVectors = true;
  double _peelFactor = 0.0;
  bool _showCrossSectionSlice = false;
  double _slicePlaneHeight = -0.15; // -1.0 (feet) to 1.0 (head)
  bool _showCoContractionChains = true;
  bool _showXRayMode = false;
  int _contractionMode =
      0; // 0 = Auto, 1 = Koncentrická, 2 = Excentrická, 3 = Izometrická
  double _contractionIntensity = 0.65; // 0.0 to 1.0 MVC
  bool _showTriggerPoints = false;
  String? _selectedTriggerPointId;
  String? _selectedFascialSling; // 'SBL', 'SFL', 'LL', 'SPL'
  bool _showRomArcs = false;
  bool _showCartilageSynovia = false;
  bool _showPedobarography = false;
  bool _showPulmonaryMesh = false;
  bool _showLymphaticSystem = false;
  bool _showThermalCamera = false;
  bool _showKinematicErrors = false;
  bool _showCardiacHemodynamics = false;
  bool _showLactateAcidosis = false;
  bool _showUltrasoundSonography = false;
  bool _showMotorUnitRecruitment = false;
  bool _showLigaments = false;
  bool _showHydrationElectrolytes = false;
  bool _showTendonElasticity = false;
  bool _showProprioceptionSpindles = false;
  bool _showGlycogenEnergy = false;
  bool _showCorticalDrive = false;
  bool _showMitochondriaOxidation = false;
  bool _showSpineDiscPressure = false;
  bool _showIntraAbdominalPressure = false;
  bool _showMicrovascularAngiogenesis = false;
  bool _showSynapticACh = false;
  bool _showTitinPassiveElasticity = false;
  bool _showInterstitialFluid = false;
  bool _showTrabecularBoneRemodeling = false;
  bool _showCalciumRyR1SERCA = false;
  bool _showSatelliteCellsmTOR = false;
  bool _showCerebrospinalFluid = false;
  bool _showFascialHyaluronan = false;
  bool _showEpigeneticsHistones = false;
  bool _showPerineuronalNets = false;
  bool _showDermatomesMyotomes = false;
  bool _showSmO2Nirs = false;
  bool _showCenterOfMass = false;
  bool _showAcousticAMG = false;
  bool _showKinesiotaping = false;
  bool _showAutophagyLysosomes = false;
  bool _showEcmIntegrins = false;
  bool _showMdfEmgFatigue = false;
  bool _showCollagenCrosslinkingLox = false;
  bool _showCreatineTransporterSlc6a8 = false;
  bool _showIrisinMyokinesFndc5 = false;

  // Tab selections
  int _activeDetailTab =
      0; // 0 = ZÁKLAD, 1 = ANATOMIE (SUB-SVALY), 2 = REHABILITACE, 3 = BIOMECH, 4 = MYGROWTH
  int _aiPlannerTab = 0; // 0 = Telemetrie, 1 = Biochemické Grafy

  // Biochemical Timeline scrubbing
  double _biochemScrubMinutes = 45.0;

  // 3D Model viewer integration variables
  WebViewController? _webViewController;
  bool _isModelLoaded = false;
  double _modelAzimuthDeg = 0.0;
  double _modelPolarDeg = 75.0;
  double _modelRadiusPct = 105.0;

  void _adjustModelOrbit({
    double dAzimuth = 0.0,
    double dPolar = 0.0,
    double dRadius = 0.0,
    bool reset = false,
  }) {
    if (reset) {
      _modelAzimuthDeg = 0.0;
      _modelPolarDeg = 75.0;
      _modelRadiusPct = 105.0;
      _rotationAngle = 0.0;
      _rotationAngleX = 0.0;
      _cameraScale = 1.0;
      _explodeFactor = 0.0;
      _velocityAngle = 0.0;
      _velocityAngleX = 0.0;
    } else {
      _modelAzimuthDeg = (_modelAzimuthDeg + dAzimuth) % 360.0;
      _modelPolarDeg = (_modelPolarDeg + dPolar).clamp(15.0, 165.0);
      _modelRadiusPct = (_modelRadiusPct + dRadius).clamp(60.0, 180.0);
      _rotationAngle = (_rotationAngle + (dAzimuth * math.pi / 180.0));
      if (_rotationAngle < 0) _rotationAngle += math.pi * 2;
      if (_rotationAngle >= math.pi * 2) _rotationAngle -= math.pi * 2;
      _rotationAngleX = (_rotationAngleX + (dPolar * math.pi / 180.0)).clamp(
        -math.pi / 2.5,
        math.pi / 2.5,
      );
      _cameraScale = (_cameraScale - (dRadius / 100.0)).clamp(0.5, 2.2);
    }
    _cameraRevisionNotifier.value++;
    final controller = _webViewController;
    if (controller != null && _isModelLoaded) {
      controller.runJavaScript(
        'if (window.__runcyraAdjustOrbit) { '
        'window.__runcyraAdjustOrbit($dAzimuth, $dPolar, $dRadius, $reset); '
        '}',
      );
    }
    if (kIsWeb && mounted) {
      setState(() {});
    }
  }

  bool get _supportsEmbeddedModels {
    if (kIsWeb) {
      return true;
    }
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  void _updateModelVisuals() {
    final controller = _webViewController;
    if (controller == null || !_isModelLoaded) return;

    final muscleKey = _selectedMuscleKey.toLowerCase();

    final orbits = {
      'quadriceps': '0deg 75deg 65%',
      'hamstrings': '180deg 75deg 65%',
      'glutes': '180deg 75deg 65%',
      'calves': '180deg 80deg 55%',
      'core': '0deg 75deg 65%',
      'chest': '0deg 75deg 60%',
      'back': '180deg 75deg 65%',
      'shoulders': '0deg 65deg 55%',
      'arms': '45deg 75deg 65%',
      'neck': '0deg 70deg 50%',
    };

    final targets = {
      'quadriceps': '0m 0.62m 0m',
      'hamstrings': '0m 0.62m 0m',
      'glutes': '0m 0.83m 0m',
      'calves': '0m 0.30m 0m',
      'core': '0m 1.00m 0m',
      'chest': '0m 1.22m 0m',
      'back': '0m 1.18m 0m',
      'shoulders': '0m 1.28m 0m',
      'arms': '0m 1.08m 0m',
      'neck': '0m 1.38m 0m',
    };

    final String? orbit = orbits[muscleKey];
    final String? target = targets[muscleKey];

    final cameraUpdateJs =
        (orbit != null &&
            target != null &&
            _activeExerciseAnimationKey == null &&
            !_gaitAutoPlay)
        ? "viewer.cameraOrbit = '$orbit'; viewer.cameraTarget = '$target';"
        : "";

    final workoutInf = _cumulativeWorkoutInfluence;
    final double armsInfluence = math.max(
      workoutInf['arms'] ?? 0.0,
      math.max(workoutInf['biceps'] ?? 0.0, workoutInf['triceps'] ?? 0.0),
    );
    final double shouldersInfluence = math.max(
      workoutInf['shoulders'] ?? 0.0,
      workoutInf['deltoids'] ?? 0.0,
    );

    // JS code to reset all and highlight active/used muscles, honoring X-Ray transparency & Fatigue Heatmap
    final js =
        """
      (function() {
        const viewer = document.querySelector('model-viewer');
        if (!viewer || !viewer.model) return;
        const materials = viewer.model.materials;
        const alpha = 1.0 - ($_explodeFactor * 0.85);
        const isPlanned = $_isWorkoutPlanned;
        
        // Define fatigue levels (interpolated from Dart)
        const fatigue = {
          quadriceps: ${_muscleFatigue['quadriceps'] ?? 0.0},
          hamstrings: ${_muscleFatigue['hamstrings'] ?? 0.0},
          glutes: ${_muscleFatigue['glutes'] ?? 0.0},
          calves: ${_muscleFatigue['calves'] ?? 0.0},
          core: ${_muscleFatigue['core'] ?? 0.0},
          chest: ${_muscleFatigue['chest'] ?? 0.0},
          back: ${_muscleFatigue['back'] ?? 0.0},
          shoulders: ${_muscleFatigue['shoulders'] ?? 0.0},
          arms: ${_muscleFatigue['arms'] ?? 0.0},
          neck: ${_muscleFatigue['neck'] ?? 0.0}
        };

        // Active workout influence (0.0..1.0)
        const workoutInfluence = {
          quadriceps: ${workoutInf['quadriceps'] ?? 0.0},
          hamstrings: ${workoutInf['hamstrings'] ?? 0.0},
          glutes: ${workoutInf['glutes'] ?? 0.0},
          calves: ${workoutInf['calves'] ?? 0.0},
          core: ${workoutInf['core'] ?? 0.0},
          chest: ${workoutInf['chest'] ?? 0.0},
          back: ${workoutInf['back'] ?? 0.0},
          shoulders: $shouldersInfluence,
          arms: $armsInfluence,
          neck: ${workoutInf['neck'] ?? 0.0}
        };
        const hasWorkoutInfluence = Object.values(workoutInfluence).some(v => v > 0.05);

        const activeName = 'mat_$muscleKey';

        for (const mat of materials) {
          if (mat.name.startsWith('mat_joint_')) {
            // Calm cool-slate tendons so activated muscles stand out clearly
            mat.pbrMetallicRoughness.setBaseColorFactor([0.58, 0.60, 0.65, alpha]);
            if (mat.setEmissiveFactor) {
              mat.setEmissiveFactor([0.0, 0.0, 0.0]);
            }
          } else if (mat.name.startsWith('mat_')) {
            const muscleName = mat.name.replace('mat_', '').toLowerCase();
            const w = workoutInfluence[muscleName] ?? 0.0;
            const fValue = fatigue[muscleName] ?? 0.0;

            if (hasWorkoutInfluence && w > 0.05) {
              if (isPlanned) {
                mat.pbrMetallicRoughness.setBaseColorFactor([0.25, 0.85, 1.0, alpha]);
                if (mat.setEmissiveFactor) {
                  mat.setEmissiveFactor([0.05 * w, 0.38 * w, 0.65 * w]);
                }
              } else {
                mat.pbrMetallicRoughness.setBaseColorFactor([1.0, 0.55 - (0.35 * w), 0.18, alpha]);
                if (mat.setEmissiveFactor) {
                  mat.setEmissiveFactor([0.78 * w, 0.18 * w, 0.02]);
                }
              }
            } else if (!hasWorkoutInfluence && mat.name.toLowerCase() === activeName.toLowerCase()) {
              // Highlight active selected muscle while preserving fiber striations
              mat.pbrMetallicRoughness.setBaseColorFactor([0.25, 1.0, 0.92, alpha]);
              if (mat.setEmissiveFactor) {
                mat.setEmissiveFactor([0.0, 0.50, 0.44]);
              }
            } else if (fValue > 15.0) {
              const factor = (fValue - 15.0) / 85.0; // 0.0 to 1.0
              mat.pbrMetallicRoughness.setBaseColorFactor([1.0, 0.50 - (0.30 * factor), 0.20, alpha]);
              if (mat.setEmissiveFactor) {
                mat.setEmissiveFactor([0.75 * factor, 0.16 * factor, 0.0]);
              }
            } else {
              // Unused healthy muscle: calm cool-slate preserving baked 2K normal/fiber relief
              mat.pbrMetallicRoughness.setBaseColorFactor([0.36, 0.39, 0.45, alpha]);
              if (mat.setEmissiveFactor) {
                mat.setEmissiveFactor([0.0, 0.0, 0.0]);
              }
            }
          }
        }

        // Update active class on hotspots
        const buttons = viewer.querySelectorAll('.hotspot');
        for (const btn of buttons) {
          if (btn.getAttribute('data-zone') === '$muscleKey') {
            btn.classList.add('active');
          } else {
            btn.classList.remove('active');
          }
        }

        $cameraUpdateJs
      })();
    """;
    controller.runJavaScript(js);
  }

  void _selectMuscle(String key, {MuscleViewSide? preferredSide}) {
    setState(() {
      _selectedMuscleKey = key;
      if (preferredSide != null) {
        _muscleViewSide = preferredSide;
      }
      _selectedSubMuscleName = '';
      _selectedSubMuscleIndex = null;
      _selectedExerciseNames.clear();
      _selectedWorkoutPreset = null;
    });
    _scrollToSelectedChip(key);
    _updateModelVisuals();
  }

  Future<void> _initUserGender() async {
    // Standardize solely on the unified photorealistic master muscle atlas
    _isMale = true;
  }

  void _scrollToSelectedChip(String key) {
    const chipKeys = [
      'quadriceps',
      'hamstrings',
      'glutes',
      'calves',
      'core',
      'back',
      'shoulders',
      'chest',
    ];
    final index = chipKeys.indexOf(key);
    if (index != -1 && _chipScrollController.hasClients) {
      final double targetOffset = (index * 110.0) - 40.0;
      _chipScrollController.animateTo(
        targetOffset.clamp(0.0, _chipScrollController.position.maxScrollExtent),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _buildModelViewer({required double height}) {
    if (_isModelLoaded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateModelVisuals();
      });
    }

    if (!_supportsEmbeddedModels) {
      return RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _animationController,
            _cameraRevisionNotifier,
            _fatigueRevisionNotifier,
            _anatomyParamsNotifier,
          ]),
          builder: (context, child) {
            return Semantics(
              image: true,
              label:
                  'Anatomical muscle fatigue body heatmap'
                  '${_selectedMuscleKey.isNotEmpty ? ', selected $_selectedMuscleKey' : ''}',
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: _AnatomicalBodyPainter(
                    rotationAngle: _rotationAngle,
                    rotationAngleX: _rotationAngleX,
                    cameraScale: height > 300
                        ? _cameraScale * 1.1
                        : _cameraScale,
                    explodeFactor: _explodeFactor,
                    animationValue: _animationController.value,
                    isMale: _isMale,
                    selectedMuscle: _selectedMuscleKey,
                    selectedSubMuscle: _selectedSubMuscleName,
                    fatigueLevels: _muscleFatigue,
                    activeExerciseInfluence: _getActiveExerciseInfluence(),
                    gaitPhase: _gaitPhase,
                    activeExerciseAnimationKey: _activeExerciseAnimationKey,
                    exerciseRepPhase: _exerciseRepPhase,
                    isIsolateMode: _isIsolateMode,
                    layerMode: _selectedLayerMode,
                    showHotspots: _showHotspots,
                    selectedHotspotId: _selectedHotspotId,
                    showMuscleStriations: _showMuscleStriations,
                    showGoniometer: _showGoniometer,
                    showNerves: _showNerves,
                    showVascular: _showVascular,
                    showForceVectors: _showForceVectors,
                    peelFactor: _peelFactor,
                    showCrossSectionSlice: _showCrossSectionSlice,
                    slicePlaneHeight: _slicePlaneHeight,
                    showCoContractionChains: _showCoContractionChains,
                    showXRayMode: _showXRayMode,
                    contractionMode: _contractionMode,
                    contractionIntensity: _contractionIntensity,
                    showTriggerPoints: _showTriggerPoints,
                    selectedTriggerPointId: _selectedTriggerPointId,
                    selectedFascialSling: _selectedFascialSling,
                    showRomArcs: _showRomArcs,
                    showCartilageSynovia: _showCartilageSynovia,
                    showPedobarography: _showPedobarography,
                    showPulmonaryMesh: _showPulmonaryMesh,
                    showLymphaticSystem: _showLymphaticSystem,
                    showThermalCamera: _showThermalCamera,
                    showKinematicErrors: _showKinematicErrors,
                    showCardiacHemodynamics: _showCardiacHemodynamics,
                    showLactateAcidosis: _showLactateAcidosis,
                    showUltrasoundSonography: _showUltrasoundSonography,
                    showMotorUnitRecruitment: _showMotorUnitRecruitment,
                    showLigaments: _showLigaments,
                    showHydrationElectrolytes: _showHydrationElectrolytes,
                    showTendonElasticity: _showTendonElasticity,
                    showProprioceptionSpindles: _showProprioceptionSpindles,
                    showGlycogenEnergy: _showGlycogenEnergy,
                    showCorticalDrive: _showCorticalDrive,
                    showMitochondriaOxidation: _showMitochondriaOxidation,
                    showSpineDiscPressure: _showSpineDiscPressure,
                    showIntraAbdominalPressure: _showIntraAbdominalPressure,
                    showMicrovascularAngiogenesis:
                        _showMicrovascularAngiogenesis,
                    showSynapticACh: _showSynapticACh,
                    showTitinPassiveElasticity: _showTitinPassiveElasticity,
                    showInterstitialFluid: _showInterstitialFluid,
                    showTrabecularBoneRemodeling: _showTrabecularBoneRemodeling,
                    showCalciumRyR1SERCA: _showCalciumRyR1SERCA,
                    showSatelliteCellsmTOR: _showSatelliteCellsmTOR,
                    showCerebrospinalFluid: _showCerebrospinalFluid,
                    showFascialHyaluronan: _showFascialHyaluronan,
                    showEpigeneticsHistones: _showEpigeneticsHistones,
                    showPerineuronalNets: _showPerineuronalNets,
                    showDermatomesMyotomes: _showDermatomesMyotomes,
                    showSmO2Nirs: _showSmO2Nirs,
                    showCenterOfMass: _showCenterOfMass,
                    showAcousticAMG: _showAcousticAMG,
                    showKinesiotaping: _showKinesiotaping,
                    showAutophagyLysosomes: _showAutophagyLysosomes,
                    showEcmIntegrins: _showEcmIntegrins,
                    showMdfEmgFatigue: _showMdfEmgFatigue,
                    showCollagenCrosslinkingLox: _showCollagenCrosslinkingLox,
                    showCreatineTransporterSlc6a8:
                        _showCreatineTransporterSlc6a8,
                    showIrisinMyokinesFndc5: _showIrisinMyokinesFndc5,
                    hotspots: _anatomicalHotspots,
                  ),
                ),
              ),
            );
          },
        ),
      );
    }

    String target = '0m 0.85m 0m';
    String orbit =
        '${_modelAzimuthDeg.toStringAsFixed(1)}deg ${_modelPolarDeg.toStringAsFixed(1)}deg ${_modelRadiusPct.toStringAsFixed(0)}%';

    if (_activeExerciseAnimationKey != null) {
      if (_activeExerciseAnimationKey == 'quadriceps' ||
          _activeExerciseAnimationKey == 'glutes') {
        // Squat motion: camera target Y moves down and up
        final double squatFactor =
            (1.0 - math.cos(_exerciseRepPhase * 2 * math.pi)) / 2.0;
        final double y = 0.85 - (0.32 * squatFactor);
        target = '0m ${y.toStringAsFixed(3)}m 0m';
      } else if (_activeExerciseAnimationKey == 'calves') {
        // Calf raise motion: camera target Y moves up and down slightly
        final double raiseFactor =
            (1.0 - math.cos(_exerciseRepPhase * 2 * math.pi)) / 2.0;
        final double y = 0.85 + (0.06 * raiseFactor);
        target = '0m ${y.toStringAsFixed(3)}m 0m';
      } else if (_activeExerciseAnimationKey == 'core' ||
          _activeExerciseAnimationKey == 'back') {
        // Deadlift / bending motion: pitch tilt
        final double bendFactor =
            (1.0 - math.cos(_exerciseRepPhase * 2 * math.pi)) / 2.0;
        final double pitch = 75.0 + (12.0 * bendFactor);
        orbit = '0deg ${pitch.toStringAsFixed(1)}deg 105%';
      }
    } else if (_gaitAutoPlay) {
      // Running bounce (bobbing) and slight body sway
      final double bounce = math.sin(_gaitPhase * 4 * math.pi) * 0.022;
      final double sway = math.sin(_gaitPhase * 2 * math.pi) * 1.5;
      target = '0m ${(0.85 + bounce).toStringAsFixed(3)}m 0m';
      orbit = '${sway.toStringAsFixed(1)}deg 75deg 105%';
    }

    return ModelViewer(
      key: ValueKey('anatomy_viewer_${_isMale ? "male" : "female"}'),
      src: 'assets/models/runner_anatomy.glb',
      alt: '3D Runner Anatomy',
      ar: false,
      autoRotate: false,
      cameraControls: true,
      backgroundColor: AppTheme.primaryLightGray,
      shadowIntensity: 0.75,
      exposure: 1.15,
      cameraOrbit: orbit,
      cameraTarget: target,
      fieldOfView: '30deg',
      minCameraOrbit: 'auto auto 80%',
      maxCameraOrbit: 'auto auto 180%',
      relatedJs: """
        const style = document.createElement('style');
        style.textContent = `
          .hotspot {
            width: 14px;
            height: 14px;
            border-radius: 50%;
            border: 2px solid #00F0FF;
            background-color: rgba(0, 240, 255, 0.35);
            box-shadow: 0 0 8px #00F0FF;
            cursor: pointer;
            padding: 0;
            transition: all 0.3s ease;
            display: block;
            box-sizing: border-box;
          }
          .hotspot:hover {
            background-color: rgba(255, 42, 133, 0.6);
            border-color: #FF2A85;
            box-shadow: 0 0 12px #FF2A85;
            transform: scale(1.2);
          }
          .hotspot.active {
            background-color: rgba(255, 10, 10, 0.7);
            border-color: #FF1A1A;
            box-shadow: 0 0 15px #FF1A1A;
            animation: pulse-active 1.5s infinite alternate;
          }
          @keyframes pulse-active {
            0% { transform: scale(1.0); box-shadow: 0 0 8px #FF1A1A; }
            100% { transform: scale(1.3); box-shadow: 0 0 18px #FF1A1A; }
          }
        `;
        document.head.appendChild(style);

        const viewer = document.querySelector('model-viewer');
        window.__runcyraAdjustOrbit = function(dAzimuth, dPolar, dRadius, reset) {
          const mv = document.querySelector('model-viewer');
          if (!mv) return;
          if (reset) {
            mv.cameraOrbit = '0deg 75deg 105%';
            mv.cameraTarget = '0m 0.85m 0m';
            mv.dataset.runcyraRadiusPct = '105';
            return;
          }
          const orbit = mv.getCameraOrbit();
          if (!orbit) return;
          const radToDeg = 180 / Math.PI;
          const thetaDeg = orbit.theta * radToDeg + (dAzimuth || 0);
          const phiDeg = Math.min(165, Math.max(15, orbit.phi * radToDeg + (dPolar || 0)));
          const currentPct = mv.dataset.runcyraRadiusPct ? parseFloat(mv.dataset.runcyraRadiusPct) : 105;
          const nextPct = Math.min(180, Math.max(60, currentPct + (dRadius || 0)));
          mv.dataset.runcyraRadiusPct = String(nextPct);
          mv.cameraOrbit = thetaDeg.toFixed(1) + 'deg ' + phiDeg.toFixed(1) + 'deg ' + nextPct.toFixed(0) + '%';
        };
        const hotspots = [
          { name: 'quadriceps', slot: 'quads-l', position: '-0.10m 0.62m 0.08m', normal: '0m 0m 1m' },
          { name: 'quadriceps', slot: 'quads-r', position: '0.10m 0.62m 0.08m', normal: '0m 0m 1m' },
          { name: 'hamstrings', slot: 'hams-l', position: '-0.10m 0.62m -0.07m', normal: '0m 0m -1m' },
          { name: 'hamstrings', slot: 'hams-r', position: '0.10m 0.62m -0.07m', normal: '0m 0m -1m' },
          { name: 'glutes', slot: 'glute-l', position: '-0.09m 0.83m -0.10m', normal: '0m 0m -1m' },
          { name: 'glutes', slot: 'glute-r', position: '0.09m 0.83m -0.10m', normal: '0m 0m -1m' },
          { name: 'calves', slot: 'calf-l', position: '-0.09m 0.30m -0.06m', normal: '0m 0m -1m' },
          { name: 'calves', slot: 'calf-r', position: '0.09m 0.30m -0.06m', normal: '0m 0m -1m' },
          { name: 'core', slot: 'core', position: '0.0m 1.00m 0.10m', normal: '0m 0m 1m' },
          { name: 'chest', slot: 'chest', position: '0.0m 1.22m 0.11m', normal: '0m 0m 1m' },
          { name: 'back', slot: 'back', position: '0.0m 1.18m -0.10m', normal: '0m 0m -1m' },
          { name: 'shoulders', slot: 'shoulder-l', position: '-0.19m 1.28m 0.01m', normal: '0m 0m 1m' },
          { name: 'shoulders', slot: 'shoulder-r', position: '0.19m 1.28m 0.01m', normal: '0m 0m 1m' },
          { name: 'arms', slot: 'arm-l', position: '-0.21m 1.08m 0.01m', normal: '0m 0m 1m' },
          { name: 'arms', slot: 'arm-r', position: '0.21m 1.08m 0.01m', normal: '0m 0m 1m' },
          { name: 'neck', slot: 'neck', position: '0.0m 1.38m 0.04m', normal: '0m 0m 1m' }
        ];

        hotspots.forEach(hs => {
          const btn = document.createElement('button');
          btn.className = 'hotspot';
          btn.setAttribute('slot', 'hotspot-' + hs.slot);
          btn.setAttribute('data-position', hs.position);
          btn.setAttribute('data-normal', hs.normal);
          btn.setAttribute('data-zone', hs.name);
          
          btn.addEventListener('click', (e) => {
            e.stopPropagation();
            if (window.FlutterModelViewer) {
              window.FlutterModelViewer.postMessage('hotspot_clicked_' + hs.name);
            }
          });
          viewer.appendChild(btn);
        });

        viewer.addEventListener('load', () => {
          if (window.FlutterModelViewer) {
            window.FlutterModelViewer.postMessage('loaded');
          }
        });
      """,
      javascriptChannels: {
        JavascriptChannel(
          'FlutterModelViewer',
          onMessageReceived: (message) {
            if (message.message == 'loaded') {
              setState(() {
                _isModelLoaded = true;
              });
              _updateModelVisuals();
            } else if (message.message.startsWith('hotspot_clicked_')) {
              final clickedMuscle = message.message.replaceFirst(
                'hotspot_clicked_',
                '',
              );
              _selectMuscle(clickedMuscle);
            }
          },
        ),
      },
      onWebViewCreated: (controller) {
        _webViewController = controller;
      },
    );
  }

  // AI Muscle Fatigue Planner State
  final Map<String, double> _muscleFatigue = {
    'quadriceps': 0.0,
    'hamstrings': 0.0,
    'glutes': 0.0,
    'adductors': 0.0,
    'calves': 0.0,
    'core': 0.0,
    'chest': 0.0,
    'back': 0.0,
    'shoulders': 0.0,
    'arms': 0.0,
    'neck': 0.0,
  };

  // Workout Session Exercises (added by user)
  final List<Map<String, dynamic>> _sessionWorkouts = [];

  // Trio of RPG boosts claimed states
  final Map<String, bool> _rpgBoostsClaimed = {
    'overload': false,
    'shield': false,
    'resonance': false,
  };

  // Muscle Database in Czech with academic subdivisions and runner syndromes
  final Map<String, Map<String, dynamic>> _muscleDatabase = {
    'quadriceps': {
      'name': 'Čtyřhlavý sval stehenní (Kvadriceps)',
      'latin': 'M. Quadriceps Femoris',
      'function':
          'Extenze kolenního kloubu, flexe kyčle. Nejdůležitější sval pro odraz a absorbování dopadové energie.',
      'utility':
          'Generuje absolutní hnací sílu při běhu do kopce a sprintu. Stabilizuje patelu a zabraňuje běžeckému koleni.',
      'rehab':
          'Excentrické dřepy na šikmé ploše, pěnový válec (foam rolling) a strečink v kleče.',
      'microstructure': {
        'pennationAngle': '14° (Rectus) / 45° (VMO)',
        'type1Pct': 45,
        'type2Pct': 55,
        'pcsa': '145 cm²',
        'maxIsometricForce': '4200 N',
        'innervationRoute': 'Nervus Femoralis (Plexus Lumbalis L2-L4)',
        'conductionVelocity': '4.8 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Rectus Femoris',
          'origin': 'Spina iliaca anterior inferior',
          'insertion': 'Patella a tuberositas tibiae skrze ligamentum patellae',
          'innervation': 'Nervus femoralis (L2-L4)',
        },
        {
          'name': 'M. Vastus Lateralis',
          'origin': 'Trochanter major a linea aspera femoris',
          'insertion': 'Báze a laterální okraj pately',
          'innervation': 'Nervus femoralis (L2-L4)',
        },
        {
          'name': 'M. Vastus Medialis',
          'origin': 'Linea aspera a linea intertrochanterica femoris',
          'insertion': 'Báze a mediální okraj pately',
          'innervation': 'Nervus femoralis (L2-L4)',
        },
        {
          'name': 'M. Vastus Intermedius',
          'origin': 'Přední a laterální plocha těla stehenní kosti',
          'insertion': 'Báze pately',
          'innervation': 'Nervus femoralis (L2-L4)',
        },
      ],
      'syndromes': [
        {
          'title': 'Syndrom patelofemorální bolesti (Běžecké koleno)',
          'symptoms':
              'Tupá, hluboká bolest pod čéškou, horší při běhu z kopce, dřepech nebo dlouhém sezení.',
          'rehab':
              'Izometrické posilování VMO (vastus medialis obliquus), myofasciální uvolnění vnější strany stehna a posílení rotátorů kyčle.',
        },
      ],
    },
    'hamstrings': {
      'name': 'Dvouhlavý sval stehenní (Hamstringy)',
      'latin': 'M. Biceps Femoris, Semitendinosus, Semimembranosus',
      'function':
          'Flexe kolene, extenze kyčle. Zpomaluje švih nohy vpřed těsně před došlapem.',
      'utility':
          'Brzdný systém těla. Zabraňuje přetížení kolen při sebězích a stabilizuje kyčle při rychlých změnách tempa.',
      'rehab':
          'Rumunský mrtvý tah na jedné noze, hamstring curls na gymnastickém míči.',
      'microstructure': {
        'pennationAngle': '12° (Biceps femoris) / 15° (Semitendinosus)',
        'type1Pct': 45,
        'type2Pct': 55,
        'pcsa': '78 cm²',
        'maxIsometricForce': '2100 N',
        'innervationRoute': 'Nervus Ischiadicus / Tibialis & Fibularis (L5-S2)',
        'conductionVelocity': '4.5 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Biceps Femoris (caput longum)',
          'origin': 'Tuber ischiadicum (sedací hrbol)',
          'insertion': 'Caput fibulae (hlavice kosti lýtkové)',
          'innervation': 'Nervus tibialis (L5-S2)',
        },
        {
          'name': 'M. Biceps Femoris (caput breve)',
          'origin': 'Linea aspera femoris',
          'insertion': 'Caput fibulae',
          'innervation': 'Nervus fibularis communis (L5-S2)',
        },
        {
          'name': 'M. Semitendinosus',
          'origin': 'Tuber ischiadicum',
          'insertion': 'Pes anserinus (mediální strana tibie)',
          'innervation': 'Nervus tibialis (L5-S2)',
        },
        {
          'name': 'M. Semimembranosus',
          'origin': 'Tuber ischiadicum',
          'insertion': 'Condylus medialis tibiae',
          'innervation': 'Nervus tibialis (L5-S2)',
        },
      ],
      'syndromes': [
        {
          'title': 'Tendinopatie hamstringů',
          'symptoms':
              'Ostrá nebo tahavá bolest hluboko pod hýždí na sedacím hrbolu, zhoršující se při zrychlení nebo předklonu.',
          'rehab':
              'Excentrické zatěžování hamstringů (nordic hamstring curls, jednonohé mrtvé tahy), vyhnutí se agresivnímu protahování v akutní fázi.',
        },
      ],
    },
    'glutes': {
      'name': 'Velký sval hýžďový (Gluteus Maximus)',
      'latin': 'M. Gluteus Maximus, Medius, Minimus',
      'function':
          'Extenze, abdukce a vnější rotace kyčle. Udržuje vzpřímený postoj trupu.',
      'utility':
          'Hlavní motor běžecké ekonomiky. Silný zadek odlehčuje bederní páteři a generuje dynamický odraz dozadu.',
      'rehab':
          'Glute bridges se zátěží, clamshells s gumičkou pro aktivaci gluteus medius.',
      'microstructure': {
        'pennationAngle': '18° (Gluteus maximus) / 20° (Medius)',
        'type1Pct': 52,
        'type2Pct': 48,
        'pcsa': '120 cm²',
        'maxIsometricForce': '3600 N',
        'innervationRoute': 'Nervus Gluteus Inferior et Superior (L4-S2)',
        'conductionVelocity': '4.6 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Gluteus Maximus',
          'origin': 'Křížová kost, zadní plocha lopaty kosti kyčelní',
          'insertion': 'Tuberositas glutea femoris a tractus iliotibialis',
          'innervation': 'Nervus gluteus inferior (L5-S2)',
        },
        {
          'name': 'M. Gluteus Medius',
          'origin': 'Vnější plocha lopaty kosti kyčelní',
          'insertion': 'Trochanter major femoris',
          'innervation': 'Nervus gluteus superior (L4-S1)',
        },
        {
          'name': 'M. Gluteus Minimus',
          'origin': 'Dolní část vnější plochy kosti kyčelní',
          'insertion': 'Přední okraj trochanter major femoris',
          'innervation': 'Nervus gluteus superior (L4-S1)',
        },
      ],
      'syndromes': [
        {
          'title': 'Hýžďová amnézie (Dead Butt Syndrome)',
          'symptoms':
              'Nedostatečná aktivace hýždí při běhu, způsobující přetížení hamstringů a bederní páteře.',
          'rehab':
              'Cílená pre-run aktivace (monster walks s gumičkou, jednonohé zanožování), kontrola podsazení pánve.',
        },
      ],
    },
    'calves': {
      'name': 'Trojhlavý sval lýtkový (Lýtka)',
      'latin': 'M. Gastrocnemius, M. Soleus',
      'function':
          'Plantární flexe nohy (stoj na špičkách), flexe kolene. Soleus absorbuje až 8x tělesné hmotnosti.',
      'utility':
          'Zásadní sval pro elasticitu a došlap přes špičku/střed chodidla. Přeměňuje dopadovou energii na odrazovou.',
      'rehab':
          'Výpony na lýtkách na schodu (pomalé spouštění pod úroveň schodu), masáž Achillesovy šlachy.',
      'microstructure': {
        'pennationAngle': '22° (Gastrocnemius) / 28° (Soleus)',
        'type1Pct': 88, // Soleus has highest slow-twitch in body
        'type2Pct': 12,
        'pcsa': '160 cm²',
        'maxIsometricForce': '5500 N',
        'innervationRoute': 'Nervus Tibialis (L5-S2)',
        'conductionVelocity': '4.2 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Gastrocnemius (caput mediale)',
          'origin': 'Condylus medialis femoris',
          'insertion': 'Tuber calcanei skrze Achillovu šlachu',
          'innervation': 'Nervus tibialis (S1-S2)',
        },
        {
          'name': 'M. Gastrocnemius (caput laterale)',
          'origin': 'Condylus lateralis femoris',
          'insertion': 'Tuber calcanei',
          'innervation': 'Nervus tibialis (S1-S2)',
        },
        {
          'name': 'M. Soleus',
          'origin': 'Zadní plocha hlavice fibuly a tibie',
          'insertion': 'Tuber calcanei (Achillova šlacha)',
          'innervation': 'Nervus tibialis (L5-S2)',
        },
      ],
      'syndromes': [
        {
          'title': 'Tendinopatie Achillovy šlachy',
          'symptoms':
              'Ranní ztuhlost a pálivá bolest v oblasti Achillovy šlachy, která se při běhu zpočátku zmírní, ale poté se vrací silnější.',
          'rehab':
              'Těžké excentrické a izometrické výpony na patách, rázová vlna, korekce přetěžující drop výšky obuvi.',
        },
      ],
    },
    'core': {
      'name': 'Hluboký stabilizační systém trupu (Jádro / Core)',
      'latin': 'M. Transversus Abdominis, Obliquus, Rectus Abdominis',
      'function':
          'Stabilizace páteře a pánve, nitrobřišní tlak. Přenáší torzní síly mezi rameny a kyčlemi.',
      'utility':
          'Zamezuje bočnímu vlnění boků a plýtvání energií při únavě na dlouhých tratích. Drží optimální náklon těla.',
      'rehab':
          'Plank s rotací boků, nošení břemene na jedné straně (Farmer\'s carry), Pallof press.',
      'microstructure': {
        'pennationAngle': '0° (Transversus) / 10° (Obliques)',
        'type1Pct': 60,
        'type2Pct': 40,
        'pcsa': '85 cm²',
        'maxIsometricForce': '2400 N',
        'innervationRoute':
            'Nervus Intercostales (T7-T12) & N. Iliohypogastricus',
        'conductionVelocity': '4.1 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Transversus Abdominis',
          'origin': 'Chrupavky dolních žeber, thorakolumbální fascia',
          'insertion': 'Linea alba a crista pubica',
          'innervation': 'Nn. intercostales, n. iliohypogastricus',
        },
        {
          'name': 'M. Rectus Abdominis',
          'origin': 'Symphysis pubica',
          'insertion': 'Chrupavky 5.-7. žebra, processus xiphoideus',
          'innervation': 'Nn. intercostales (T7-T12)',
        },
        {
          'name': 'M. Obliquus Externus Abdominis',
          'origin': 'Vnější plocha 5.-12. žebra',
          'insertion': 'Crista iliaca, linea alba',
          'innervation': 'Nn. intercostales (T7-T12)',
        },
      ],
      'syndromes': [
        {
          'title': 'Instabilita pánve a beder',
          'symptoms':
              'Rotace pánve při únavě, vedoucí k jednostranné bolesti v kříži a nesymetrickému přetěžování kyčlí.',
          'rehab':
              'Izometrická stabilizace (plank, bird-dog), dechové cvičení pro aktivaci bránice a pánevního dna.',
        },
      ],
    },
    'chest': {
      'name': 'Velký prsní sval',
      'latin': 'M. Pectoralis Major',
      'function':
          'Addukce, vnitřní rotace a předpažení paže. Pomocný dýchací sval při maximální zátěži.',
      'utility':
          'Udržuje otevřený hrudník pro optimální ventilaci plic. Správná síla zamezuje hroucení ramen dopředu.',
      'rehab':
          'Strečink hrudníku v zárubních dveří, kliky s širokým rozpětím rukou.',
      'microstructure': {
        'pennationAngle': '8° (Clavicular) / 12° (Sternal)',
        'type1Pct': 42,
        'type2Pct': 58,
        'pcsa': '65 cm²',
        'maxIsometricForce': '1900 N',
        'innervationRoute': 'Nn. Pectorales Medialis et Lateralis (C5-T1)',
        'conductionVelocity': '4.7 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Pectoralis Major (pars clavicularis)',
          'origin': 'Mediální polovina klíční kosti',
          'insertion': 'Crista tuberculi majoris humeri',
          'innervation': 'Nn. pectorales medialis et lateralis',
        },
        {
          'name': 'M. Pectoralis Major (pars sternocostalis)',
          'origin': 'Přední plocha hrudní kosti a 1.-6. žebra',
          'insertion': 'Crista tuberculi majoris humeri',
          'innervation': 'Nn. pectorales',
        },
      ],
      'syndromes': [
        {
          'title': 'Syndrom horního zkřížení',
          'symptoms':
              'Zkrácené prsní svaly stahují ramena dopředu a nahoru, což omezuje kapacitu plic při intenzivním běhu.',
          'rehab':
              'Protahování prsních svalů, posilování mezilopatkových svalů (YWT cviky) a hlubokých flexorů krku.',
        },
      ],
    },
    'back': {
      'name': 'Široký sval zádový a vzpřimovače páteře',
      'latin': 'M. Latissimus Dorsi, M. Rhomboideus, Erector Spinae',
      'function':
          'Vzpřímení páteře, přitažení paží k tělu, stabilizace lopatek a ramen.',
      'utility':
          'Podporuje dynamický švih paží, který synchronizuje frekvenci kroků. Vzpřimovače drží tělo rovně při únavě.',
      'rehab':
          'Shyby na hrazdě s dopomocí gumy, přítahy klatky, protahování v pozici kočky.',
      'microstructure': {
        'pennationAngle': '6° (Latissimus) / 15° (Erector Spinae)',
        'type1Pct': 75, // Erector spinae highly postural
        'type2Pct': 25,
        'pcsa': '95 cm²',
        'maxIsometricForce': '3100 N',
        'innervationRoute': 'Nervus Thoracodorsalis (C6-C8) & Rami Dorsales',
        'conductionVelocity': '4.3 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Latissimus Dorsi',
          'origin': 'Trny dolních hrudních a bederních obratlů, křížová kost',
          'insertion': 'Crista tuberculi minoris humeri',
          'innervation': 'Nervus thoracodorsalis (C6-C8)',
        },
        {
          'name': 'M. Rhomboideus Major',
          'origin': 'Trny obratlů T2-T5',
          'insertion': 'Margo medialis scapulae',
          'innervation': 'Nervus dorsalis scapulae (C4-C5)',
        },
        {
          'name': 'M. Erector Spinae',
          'origin': 'Křížová kost, crista iliaca, trny bederních obratlů',
          'insertion': 'Úhly žeber, příčné trny hrudních a krčních obratlů',
          'innervation': 'Nervy míšní (zadní větve)',
        },
      ],
      'syndromes': [
        {
          'title': 'Akutní spasm vzpřimovačů (Bolest zad při běhu)',
          'symptoms':
              'Tuhost a ostrá bolest v oblasti beder a spodního hrudníku po delším běhu na tvrdém povrchu.',
          'rehab':
              'Zlepšení odpružení došlapu, posílení jádra a gluteů, rotace páteře vleže a šetrný vis na hrazdě.',
        },
      ],
    },
    'shoulders': {
      'name': 'Deltový sval (Ramena)',
      'latin': 'M. Deltoideus',
      'function': 'Abdukce, flexe a extenze ramenního kloubu. Drží váhu paží.',
      'utility':
          'Zásadní pro rytmický kyvadlový pohyb paží (arm swing), který diktuje běžeckou kadenci.',
      'rehab':
          'Kroužení rameny s lehkými jednoručkami, rotátory ramen s gumičkou.',
      'microstructure': {
        'pennationAngle': '10° (Anterior) / 28° (Lateral multipennate)',
        'type1Pct': 54,
        'type2Pct': 46,
        'pcsa': '70 cm²',
        'maxIsometricForce': '1850 N',
        'innervationRoute': 'Nervus Axillaris (C5-C6)',
        'conductionVelocity': '4.4 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Deltoideus (pars clavicularis)',
          'origin': 'Laterální třetina klíční kosti',
          'insertion': 'Tuberositas deltoidea humeri',
          'innervation': 'Nervus axillaris (C5-C6)',
        },
        {
          'name': 'M. Deltoideus (pars acromialis)',
          'origin': 'Acromion (nadhrobek lopatky)',
          'insertion': 'Tuberositas deltoidea humeri',
          'innervation': 'Nervus axillaris (C5-C6)',
        },
        {
          'name': 'M. Deltoideus (pars spinalis)',
          'origin': 'Spina scapulae (hřeben lopatky)',
          'insertion': 'Tuberositas deltoidea humeri',
          'innervation': 'Nervus axillaris (C5-C6)',
        },
      ],
      'syndromes': [
        {
          'title': 'Tuhost ramenního pletence',
          'symptoms':
              'Vytažení ramen nahoru k uším při únavě, což blokuje plynulý dýchací vzorec a zvyšuje tepovou frekvenci.',
          'rehab':
              'Pravidelné kroužení rameny za běhu, posílení dolních fixátorů lopatek, masáž spouštěcích bodů (trigger points).',
        },
      ],
    },
    'arms': {
      'name': 'Dvojhlavý a trojhlavý sval pažní (Biceps & Triceps)',
      'latin': 'M. Biceps Brachii, M. Triceps Brachii',
      'function': 'Flexe a extenze v loketním kloubu, stabilizace ramene.',
      'utility':
          'Biceps udržuje loket v 90° úhlu po celou dobu běhu. Triceps napomáhá zpětnému švihu paže dozadu.',
      'rehab': 'Tricepsové kliky na lavičce, bicepsové zdvihy s lehkou osou.',
      'microstructure': {
        'pennationAngle': '0° (Biceps fusiform) / 15° (Triceps)',
        'type1Pct': 38,
        'type2Pct': 62,
        'pcsa': '55 cm²',
        'maxIsometricForce': '1600 N',
        'innervationRoute': 'Nervus Musculocutaneus & Radialis (C5-C8)',
        'conductionVelocity': '4.9 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Biceps Brachii',
          'origin':
              'Processus coracoideus a tuberculum supraglenoidale scapulae',
          'insertion': 'Tuberositas radii',
          'innervation': 'Nervus musculocutaneus (C5-C6)',
        },
        {
          'name': 'M. Triceps Brachii',
          'origin': 'Tuberculum infraglenoidale scapulae, zadní plocha humeru',
          'insertion': 'Olecranon ulnae (loketní výběžek)',
          'innervation': 'Nervus radialis (C6-C8)',
        },
      ],
      'syndromes': [
        {
          'title': 'Únavová křeč flexorů lokte',
          'symptoms':
              'Tupé svírání a křeč v bicepsu a předloktí při maratonských bězích ze stereotypního držení rukou.',
          'rehab':
              'Občasné vytřepání a plné propnutí paží podél těla během běhu, posilování svalů předloktí.',
        },
      ],
    },
    'neck': {
      'name': 'Trapézový sval a zdvihač lopatky (Krk)',
      'latin': 'M. Trapezius',
      'function':
          'Stabilizace krční páteře, zvedání a rotace lopatek. Drží pozici hlavy.',
      'utility':
          'Zabraňuje napětí a bolestem krční páteře z vibrací při dlouhých bězích. Udržuje uvolněný postoj.',
      'rehab':
          'Uvolnění krční páteře úklony stranou, protahování trapézů s pohledem do podpaží.',
      'microstructure': {
        'pennationAngle': '12°',
        'type1Pct': 65,
        'type2Pct': 35,
        'pcsa': '48 cm²',
        'maxIsometricForce': '1400 N',
        'innervationRoute': 'Nervus Accessorius (XI. hlavový nerv) & C3-C4',
        'conductionVelocity': '4.3 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Trapezius (pars descendens)',
          'origin': 'Protuberantia occipitalis externa, trny krčních obratlů',
          'insertion': 'Laterální třetina klíční kosti',
          'innervation': 'Nervus accessorius (XI. hlavový nerv)',
        },
        {
          'name': 'M. Trapezius (pars transversa)',
          'origin': 'Trny 1.-4. hrudního obratle',
          'insertion': 'Acromion',
          'innervation': 'Nervus accessorius',
        },
        {
          'name': 'M. Trapezius (pars ascendens)',
          'origin': 'Trny 5.-12. hrudního obratle',
          'insertion': 'Spina scapulae',
          'innervation': 'Nervus accessorius',
        },
      ],
      'syndromes': [
        {
          'title': 'Tenzní bolest hlavy a krku',
          'symptoms':
              'Bolest vystřelující z krku do spánků, způsobená předsunutým držením hlavy při běhu.',
          'rehab':
              'Zatahování brady (chin tucks), posilování mezilopatkových svalů, rolování krční páteře na lakrosovém míčku.',
        },
      ],
    },
    'adductors': {
      'name': 'Přitahovače stehna (Adduktory)',
      'latin': 'M. Adductor Magnus, Longus, Brevis, Gracilis, Pectineus',
      'function':
          'Addukce a vnitřní rotace kyčle, stabilizace pánve v čelní rovině při jednonohém došlapu.',
      'utility':
          'Klíčový stabilizátor pánve pro eliminaci bočního kymácení a prevenci bolesti třísel při změnách směru a sprintu.',
      'rehab':
          'Kodaňský plank (Copenhagen plank), pomalé stlačování gymnastického míče mezi koleny a dynamický strečink ve výpadu.',
      'microstructure': {
        'pennationAngle': '15° (Magnus) / 8° (Gracilis)',
        'type1Pct': 50,
        'type2Pct': 50,
        'pcsa': '75 cm²',
        'maxIsometricForce': '2300 N',
        'innervationRoute': 'Nervus Obturatorius (L2-L4) & N. Tibialis',
        'conductionVelocity': '4.5 m/s',
      },
      'subMuscles': [
        {
          'name': 'M. Adductor Magnus',
          'origin': 'Ramus inferior ossis pubis a tuber ischiadicum',
          'insertion': 'Linea aspera a tuberculum adductorium femoris',
          'innervation': 'Nervus obturatorius a nervus tibialis (L2-S1)',
        },
        {
          'name': 'M. Adductor Longus',
          'origin': 'Přední plocha kosti stydké',
          'insertion': 'Střední třetina linea aspera femoris',
          'innervation': 'Nervus obturatorius (L2-L4)',
        },
        {
          'name': 'M. Adductor Brevis',
          'origin': 'Ramus inferior ossis pubis',
          'insertion': 'Horní část linea aspera femoris',
          'innervation': 'Nervus obturatorius (L2-L4)',
        },
        {
          'name': 'M. Gracilis',
          'origin': 'Symphysis pubica a ramus inferior ossis pubis',
          'insertion': 'Pes anserinus (mediální strana tibie)',
          'innervation': 'Nervus obturatorius (L2-L4)',
        },
        {
          'name': 'M. Pectineus',
          'origin': 'Pecten ossis pubis',
          'insertion': 'Linea pectinea femoris',
          'innervation': 'Nervus femoralis a nervus obturatorius (L2-L4)',
        },
      ],
      'syndromes': [
        {
          'title':
              'Adduktorová tendinopatie / Bolest třísel (Athletic Pubalgia)',
          'symptoms':
              'Tahavá až ostrá bolest v oblasti třísel a vnitřního stehna při prudkém odrazu, kopu nebo přitažení kolen k sobě.',
          'rehab':
              'Progresivní izometrické a excentrické zatěžování adduktorů (Copenhagen exercise), posílení šikmých břišních svalů a gluteus medius.',
        },
      ],
    },
  };

  // Exercise Database
  final List<Map<String, dynamic>> _exercises = [
    {
      'name': 'Hluboké dřepy (Squats)',
      'category': 'NOHY',
      'target': 'quadriceps',
      'influence': {
        'quadriceps': 1.0, // Primary
        'glutes': 0.7, // Secondary
        'hamstrings': 0.4, // Tertiary
        'core': 0.3,
      },
      'guide':
          '1. Stůjte s nohama na šíři ramen.\n2. Pomalu klesejte boky dolů, jako byste si sedali na židli, záda držte rovně.\n3. Klesněte tak hluboko, jak vám flexibilita dovolí (ideálně stehna rovnoběžně se zemí).\n4. Vytlačte se přes paty zpět nahoru.',
      'runningBenefit':
          'Buduje absolutní výbušnou sílu kvadricepsů pro dynamické odrazy do kopce a zpevňuje úpony kolenních vazů.',
    },
    {
      'name': 'Mrtvý tah (Deadlifts)',
      'category': 'NOHY',
      'target': 'hamstrings',
      'influence': {'hamstrings': 1.0, 'glutes': 0.8, 'back': 0.6, 'core': 0.5},
      'guide':
          '1. Postavte se k čince s chodidly pod osou.\n2. Předkloňte se v kyčlích a uchopte osu nadhmatem.\n3. Narovnejte záda, zpevněte jádro a zvedejte činku nahoru tak, že narovnáváte kyčle a kolena.\n4. Držte osu těsně u těla.',
      'runningBenefit':
          'Klíčový cvik pro zadní řetězec svalů (hamstringy a hýždě). Chrání kolena před zraněním a zlepšuje celkovou stabilitu trupu.',
    },
    {
      'name': 'Běžecké výpady (Lunges)',
      'category': 'NOHY',
      'target': 'glutes',
      'influence': {
        'glutes': 1.0,
        'quadriceps': 0.7,
        'hamstrings': 0.6,
        'core': 0.4,
      },
      'guide':
          '1. Udělejte dlouhý krok vpřed jednou nohou.\n2. Klesejte kolenem zadní nohy těsně nad zem.\n3. Přední koleno by mělo svírat úhel 90° a nemělo by jít před špičku.\n4. Odtlačte se přední nohou zpět do stoje.',
      'runningBenefit':
          'Simuluje unilateralní běžecký krok, odstraňuje silové asymetrie mezi pravou a levou nohou a masivně stabilizuje kyčelní klouby.',
    },
    {
      'name': 'Bulharské dřepy (Bulgarian Split Squats)',
      'category': 'NOHY',
      'target': 'quadriceps',
      'influence': {
        'quadriceps': 1.0,
        'glutes': 0.9,
        'hamstrings': 0.5,
        'core': 0.4,
      },
      'guide':
          '1. Postavte se zády k lavičce a jednu nohu položte nártem na lavičku.\n2. S druhou nohou vpředu klesejte boky dolů, dokud přední stehno není rovnoběžně se zemí.\n3. Záda držte vzpřímená, koleno přední nohy nesmí jít před prsty.\n4. Vytlačte se nahoru.',
      'runningBenefit':
          'Extrémní unilaterální rozvoj síly kvadricepsů a hýždí. Odstraňuje dysbalance a posiluje stabilizační svaly kyčle.',
    },
    {
      'name': 'Rumunský mrtvý tah na jedné noze',
      'category': 'NOHY',
      'target': 'hamstrings',
      'influence': {
        'hamstrings': 1.0,
        'glutes': 0.8,
        'core': 0.6,
        'calves': 0.4,
      },
      'guide':
          '1. Stůjte na jedné noze s mírně pokrčeným kolenem.\n2. S rovnou páteří se předklánějte v kyčlích a zanožujte druhou nohu.\n3. Klesejte trupem k zemi, dokud neucítíte tah v hamstringu.\n4. Aktivním stažením hýždě se vraťte do stoje.',
      'runningBenefit':
          'Skvělý cvik pro sílu a flexibilitu hamstringů. Masivně zlepšuje rovnováhu a stabilitu kotníku běžce.',
    },
    {
      'name': 'Výpony na schodu (Calf Raises)',
      'category': 'NOHY',
      'target': 'calves',
      'influence': {'calves': 1.0, 'neck': 0.0},
      'guide':
          '1. Postavte se špičkami nohou na hranu schodu, paty nechte viset ve vzduchu.\n2. Pomalu spouštějte paty dolů pod úroveň schodu (hluboký strečink).\n3. Výbušně se vytlačte nahoru na špičky.\n4. Nahoře na 1 sekundu podržte kontrakci.',
      'runningBenefit':
          'Posiluje lýtkový soleus a šlachy chodidla. Klíčové pro prevenci zánětu Achillesovy šlachy a plantární fasciitidy.',
    },
    {
      'name': 'Kotníkové poskoky (Tibialis & Calf Hops)',
      'category': 'NOHY',
      'target': 'calves',
      'influence': {'calves': 0.9, 'quadriceps': 0.3},
      'guide':
          '1. Stůjte vzpřímeně s mírně pokrčenými koleny.\n2. Provádějte rychlé a výbušné malé poskoky pouze pomocí odrazu z kotníků.\n3. Minimalizujte čas kontaktu se zemí, kolena se téměř neohýbají.\n4. Došlapujte na bříško chodidla.',
      'runningBenefit':
          'Rozvíjí reaktivní sílu a elasticitu šlach (stiffness). Snižuje energetické ztráty při každém kroku a zkracuje kontakt chodidla s povrchem.',
    },
    {
      'name': 'Kliky na zemi (Pushups)',
      'category': 'TLAKOVÉ',
      'target': 'chest',
      'influence': {'chest': 1.0, 'arms': 0.6, 'shoulders': 0.5, 'core': 0.4},
      'guide':
          '1. Přejděte do pozice vzporu ležmo, ruce o něco širší než ramena.\n2. Zpevněte celé tělo v jedné přímce.\n3. Pomalu klesejte hrudníkem k zemi.\n4. Vytlačte se zpět do plného propnutí paží.',
      'runningBenefit':
          'Zpevňuje horní polovinu těla, což umožňuje běžci udržet stabilní polohu hrudníku bez zbytečného houpání v ramenou.',
    },
    {
      'name': 'Tlaky na ramena (Shoulder Press)',
      'category': 'TLAKOVÉ',
      'target': 'shoulders',
      'influence': {'shoulders': 1.0, 'arms': 0.5, 'core': 0.3},
      'guide':
          '1. Stůjte rovně s činkami v úrovni uší.\n2. Zpevněte břišní svaly, abyste se neprohýbali v bedrech.\n3. Vytlačte činky přímo nad hlavu do propnutých paží.\n4. Pomalu spouštějte zpět do výchozí polohy.',
      'runningBenefit':
          'Posiluje ramenní pletenec. Silná ramena stabilizují švih paží, což přímo přispívá k udržení optimální běžecké kadence.',
    },
    {
      'name': 'Shyby na hrazdě (Pullups)',
      'category': 'TAHOVÉ',
      'target': 'back',
      'influence': {'back': 1.0, 'arms': 0.7, 'core': 0.4, 'shoulders': 0.3},
      'guide':
          '1. Zavěste se na hrazdu nadhmatem na šířku ramen.\n2. Aktivujte mezilopatkové svaly a táhněte se nahoru, dokud se brada nedostane nad úroveň hrazdy.\n3. Lokty táhněte směrem k bokům.\n4. Kontrolovaně se spouštějte dolů.',
      'runningBenefit':
          'Posiluje široký sval zádový. Silná záda zabraňují hrbení běžce při extrémní únavě a podporují efektivnější dýchání.',
    },
    {
      'name': 'Stabilizační Plank',
      'category': 'JÁDRO',
      'target': 'core',
      'influence': {'core': 1.0, 'back': 0.5, 'shoulders': 0.4, 'glutes': 0.3},
      'guide':
          '1. Opřete se o předloktí a špičky nohou.\n2. Lokty mějte přímo pod rameny.\n3. Tělo držte v naprosto rovné lince, zpevněte břicho a zadek, nepropadejte se v bedrech.\n4. Dýchejte klidně a držte pozici po stanovenou dobu.',
      'runningBenefit':
          'Dokonalý cvik pro vytrvalost jádra. Zamezuje rotacím pánve a zbytečným bočním pohybům trupu, které běžce okrádají o drahocennou energii.',
    },
    {
      'name': 'Boční Plank (Side Plank)',
      'category': 'JÁDRO',
      'target': 'core',
      'influence': {'core': 1.0, 'glutes': 0.6, 'back': 0.4, 'shoulders': 0.4},
      'guide':
          '1. Lehněte si na bok, opřete se o předloktí dolní ruky.\n2. Zvedněte boky nahoru tak, aby tělo tvořilo přímku od hlavy k patám.\n3. Druhou ruku mějte v bok nebo nataženou vzhůru.\n4. Zpevněte šikmé břišní svaly a držte.',
      'runningBenefit':
          'Posiluje šikmé břišní svaly a stabilizátory kyčlí (gluteus medius). Zásadní pro eliminaci bočního propadu boků při došlapu.',
    },
    {
      'name': 'Ruské torzní rotace (Russian Twists)',
      'category': 'JÁDRO',
      'target': 'core',
      'influence': {'core': 1.0, 'back': 0.4},
      'guide':
          '1. Posaďte se s pokrčenými koleny, paty mírně nad zem.\n2. Zakloňte trup o cca 45 stupňů dozadu.\n3. Spojte ruce před hrudníkem a rotujte trupem střídavě doleva a doprava.\n4. Kontrolujte pohyb břišními svaly, rotujte celá ramena, ne pouze ruce.',
      'runningBenefit':
          'Buduje rotační sílu a stabilitu trupu. Pomáhá běžci efektivně přenášet protisměrné síly mezi švihem ramen a protipohybem boků.',
    },
    {
      'name': 'Supermanské záklony (Supermans)',
      'category': 'TAHOVÉ',
      'target': 'back',
      'influence': {'back': 1.0, 'glutes': 0.7, 'hamstrings': 0.5},
      'guide':
          '1. Lehněte si na břicho s nataženýma rukama před sebe.\n2. Současně zvedejte hrudník, paže a natažené nohy několik centimetrů nad zem.\n3. V horní pozici na 2 sekundy stáhněte záda a hýždě.\n4. Kontrolovaně se spusťte zpět.',
      'runningBenefit':
          'Posiluje vzpřimovače páteře a svaly spodních zad. Umožňuje udržet perfektní běžecký postoj bez ohýbání v pase i při únavě.',
    },
    {
      'name': 'Královský Bird-Dog',
      'category': 'JÁDRO',
      'target': 'core',
      'influence': {'core': 1.0, 'back': 0.7, 'glutes': 0.6},
      'guide':
          '1. Přejděte na všechny čtyři (klek na kolenou, ruce pod rameny).\n2. Pomalým tahem natahujte pravou paži vpřed a levou nohu vzad, dokud nejsou rovnoběžně se zemí.\n3. Nezaklánějte krk ani se neprohýbejte v bedrech.\n4. Vraťte se a vystřídejte strany.',
      'runningBenefit':
          'Zlepšuje zkřížený stabilizační vzorec těla (kontralaterální propojení), který je biomechanickým základem přirozeného lidského běhu.',
    },
    {
      'name': 'Kodaňský adduktorový plank (Copenhagen Plank)',
      'category': 'NOHY',
      'target': 'adductors',
      'influence': {'adductors': 1.0, 'core': 0.7, 'glutes': 0.4},
      'guide':
          '1. Lehněte si na bok, horní nohu položte kotníkem na lavičku.\n2. Zvedněte boky nahoru a spodní nohu držte těsně pod lavičkou ve vzduchu.\n3. Držte tělo v naprosto rovné linii a aktivujte vnitřní stehna.\n4. Dýchejte plynule po stanovenou dobu (15-30s).',
      'runningBenefit':
          'Zlatý standard pro prevenci zranění třísel a stabilizaci pánve při prudkém sprintu a změnách směru.',
    },
    {
      'name': 'Pánevní most se zátěží (Hip Thrust)',
      'category': 'NOHY',
      'target': 'glutes',
      'influence': {'glutes': 1.0, 'hamstrings': 0.6, 'core': 0.4},
      'guide':
          '1. Opřete se horní částí zad o lavičku a osu položte přes boky.\n2. Chodidla mějte na šíři ramen, kolena v úhlu 90° v horní pozici.\n3. Výbušně vytlačte boky vzhůru stažením hýždí.\n4. Nahoře na 2 sekundy podržte vrcholnou kontrakci s podsazenou pánví.',
      'runningBenefit':
          'Maximální horizontální síla hýždí – přímo zvyšuje délku a frekvenci běžeckého kroku při maximální rychlosti.',
    },
    {
      'name': 'Upažování s jednoručkami (Lateral Raises)',
      'category': 'TLAKOVÉ',
      'target': 'shoulders',
      'influence': {'shoulders': 1.0, 'neck': 0.3, 'core': 0.2},
      'guide':
          '1. Stůjte s mírně pokrčenými koleny, jednoručky podél těla.\n2. Pomalým obloukem zvedejte paže do stran do výšky ramen.\n3. Lokty mějte mírně pokrčené a výše než zápěstí.\n4. Kontrolovaně spouštějte dolů.',
      'runningBenefit':
          'Izoluje střední hlavu deltového svalu pro stabilní a symetrický švih paží bez únavy ramenních kloubů.',
    },
    {
      'name': 'Přítahy na obličej s gumou (Face Pulls)',
      'category': 'TAHOVÉ',
      'target': 'back',
      'influence': {'back': 0.9, 'shoulders': 0.8, 'neck': 0.4},
      'guide':
          '1. Upevněte expandér ve výšce očí.\n2. Uchopte konce nadhmatem a táhněte směrem k čelu s lokty směřujícími do stran a vzhůru.\n3. Ve finální fázi proveďte vnější rotaci v ramenním kloubu.\n4. Vydržte 1 sekundu a pomalu se vracejte.',
      'runningBenefit':
          'Posiluje mezilopatkové svaly a rotátorovou manžetu, čímž otevírá hrudník a dramaticky zlepšuje kapacitu plic při běhu.',
    },
  ];

  // ══════════════════════════════════════════════════════════════════════════════
  // 📚 MYGROWTH ACADEMY (app.mygrowth.one Inspirace - Microlearning & Kvízy)
  // ══════════════════════════════════════════════════════════════════════════════
  final List<Map<String, dynamic>> _myGrowthLessons = [
    {
      'id': 'vmo_knee',
      'title': 'Tajemství Vastus Medialis (VMO) & Zdravá kolena',
      'subtitle':
          'Jak vnitřní hlava kvadricepsu brání syndromu běžeckého kolene',
      'icon': Icons.healing_rounded,
      'accent': Color(0xFF5AC8FA),
      'targetMuscle': 'quadriceps',
      'duration': '2 min',
      'slides': [
        {
          'badge': '1/3 • ANATOMIE & MECHANIKA',
          'heading': 'Vastus Medialis Obliquus (VMO)',
          'body':
              'VMO je šikmá část vnitřního čtyřhlavého svalu stehna. Jeho unikátním úkolem je táhnout čéšku (patelu) mediálně (dovnitř) v posledních 15° extenze kolene.',
          'highlight':
              'Klíčový stabilizátor, který udržuje patelu v hladké stehenní drážce (sulcus intercondylaris).',
          'visualCue': 'VMO vede patelu přesně v ose pohybu.',
        },
        {
          'badge': '2/3 • PATOLOGIE & PROBLÉM',
          'heading': 'Proč vzniká běžecké koleno?',
          'body':
              'Pokud je vnější Vastus Lateralis příliš dominantní a VMO oslabený, patela je při každém dopadu tažena do strany. Dochází k tření chrupavky, zánětu a pálivé bolesti pod čéškou.',
          'highlight':
              'Až 85% bolestí předního kolene u vytrvalostních sportovců pramení z opožděné aktivace VMO.',
          'visualCue':
              'Asymetrie tahu kvadricepsu deformuje trajektorii čéšky.',
        },
        {
          'badge': '3/3 • TRÉNINKOVÉ ŘEŠENÍ',
          'heading': 'Jak správně aktivovat a cvičit VMO?',
          'body':
              'Pro izolaci VMO jsou nejúčinnější izometrické poloviční dřepy s měkkým míčkem stlačeným mezi koleny, výstupy na nízkou bedýnku (Poliquin step-up) a pomalé spouštění paty ze schodu.',
          'highlight':
              'Doporučení: 3 série po 15 opakováních s 3s izometrickou pauzou v dolní pozici.',
          'visualCue': 'Cviky v plném rozsahu s kontrolou vnitřní rotace.',
        },
      ],
    },
    {
      'id': 'posterior_chain',
      'title': 'Zadní řetězec: Proč bez hýždí a hamstringů nezrychlíte',
      'subtitle': 'Biomechanický generátor horizontální síly a odrazu',
      'icon': Icons.bolt_rounded,
      'accent': Color(0xFFFFD700),
      'targetMuscle': 'glutes',
      'duration': '2 min',
      'slides': [
        {
          'badge': '1/3 • ANATOMICKÝ MOTOR',
          'heading': 'Gluteus Maximus a Biceps Femoris',
          'body':
              'Zadní svalový řetězec tvoří Gluteus Maximus, hamstringy a vzpřimovače páteře. Zatímco kvadricepsy dominují při brzdění a stoupání, zadní řetězec vytváří čistou horizontální tahovou sílu.',
          'highlight':
              'Usain Bolt dosahoval své maximální rychlosti 44.7 km/h díky extrémnímu zapojení gluteálního komplexu.',
          'visualCue': 'Extenze v kyčli generuje 60% hnací síly kroku.',
        },
        {
          'badge': '2/3 • HÝŽĎOVÁ AMNÉZIE',
          'heading': 'Fenomén zlenivělých hýždí',
          'body':
              'Dlouhodobé sezení způsobuje zkrácení flexorů kyčle (M. Iliopsoas), což nervově tlumí aktivaci Gluteu Maximu (reciproční inhibice). Tělo pak přetěžuje hamstringy a spodní záda.',
          'highlight':
              'Oslabené hýždě jsou příčinou číslo jedna pro natržení hamstringů a únavové bolesti beder.',
          'visualCue': 'Neschopnost plné extenze v kyčelním kloubu.',
        },
        {
          'badge': '3/3 • MASTER PROTOKOL',
          'heading': 'Cviky pro aktivaci a maximální sílu',
          'body':
              'Před tréninkem: aktivace mini-bandem (Monster walks, Clamshells). V posilovně: těžké Hip Thrusty s 2s stopkou, Rumunské mrtvé tahy (RDL) a Nordic Hamstring Curls.',
          'highlight':
              'Tip: Soustřeďte se na podsazení pánve na vrcholu každého opakování.',
          'visualCue': 'Izolovaná kontrakce hýždí bez prohnutí v bedrech.',
        },
      ],
    },
    {
      'id': 'soleus_spring',
      'title': 'Soleus vs Gastrocnemius: Tajemství pružiny Achillovky',
      'subtitle': 'Jak hluboký sval lýtka absorbuje 8násobek vaší hmotnosti',
      'icon': Icons.sports_gymnastics_rounded,
      'accent': Color(0xFFFF2A85),
      'targetMuscle': 'calves',
      'duration': '2 min',
      'slides': [
        {
          'badge': '1/3 • DVA SVALY, DVA SVĚTY',
          'heading': 'Gastrocnemius vs M. Soleus',
          'body':
              'Gastrocnemius (dvouhlavý povrchový sval) přechází přes koleno i kotník a skládá se z rychlých vláken pro výbušný skok. Soleus leží pod ním, začíná až na tibii a je tvořen z 80% pomalými vytrvalostními vlákny.',
          'highlight':
              'Soleus je největším metabolickým spalovačem tuku a pumpou žilní krve zpět k srdci.',
          'visualCue': 'Soleus pracuje nezávisle na úhlu v koleni.',
        },
        {
          'badge': '2/3 • ABSORPCE NÁRAZU',
          'heading': 'Pružinový efekt Achillovy šlachy',
          'body':
              'Při každém došlapu se Soleus a Achillova šlacha natáhnou jako tětiva luku. Soleus absorbuje zatížení o síle 6.5 až 8.0x tělesné hmotnosti a bezplatně vrací až 50% energie do odrazu.',
          'highlight':
              'Nedostatečná kapacita Soleu přenáší náraz přímo do okostice tibie (vznik Shin Splints).',
          'visualCue': 'Reaktivní elastická akumulace kinetické energie.',
        },
        {
          'badge': '3/3 • SPRÁVNÝ TRÉNINK',
          'heading': 'Jak izolovaně cvičit Soleus?',
          'body':
              'Protože Gastrocnemius se při pokrčeném koleni zkrátí a vyřadí z činnosti, Soleus se cvičí výhradně výpony VSEDĚ s koleny ohnutými v úhlu 90°. Dále zařaďte excentrické výpony na schodu a kotníkové poskoky.',
          'highlight':
              'Protokol: 4 série po 15-20 opakováních s těžkou vahou a 3s fází spouštění pod schod.',
          'visualCue': 'Pomalé excentrické klesání buduje šlachovou tuhost.',
        },
      ],
    },
    {
      'id': 'transversus_core',
      'title': 'Hluboký Core & Transversus: Přenos torzních sil',
      'subtitle': 'Vnitřní korzet těla eliminující boční úniky energie',
      'icon': Icons.shield_rounded,
      'accent': Color(0xFF39FF14),
      'targetMuscle': 'core',
      'duration': '2 min',
      'slides': [
        {
          'badge': '1/3 • VNITŘNÍ KORZET',
          'heading': 'M. Transversus Abdominis',
          'body':
              'Nejhlubší vrstva břišní stěny. Jeho vlákna probíhají vodorovně jako elastický pás kolem celého pasu. Aktivuje se dříve než jakýkoliv pohyb končetin a vytváří nitrobřišní tlak (IAP).',
          'highlight':
              'Chrání ploténky před střižnými silami a drží pánev v neutrální rovině.',
          'visualCue': 'Horizontální stažení pasu při správném výdechu.',
        },
        {
          'badge': '2/3 • TORZNÍ LINKA',
          'heading': 'Přenos energie mezi rameny a kyčlemi',
          'body':
              'Při běhu rotují ramena doprava, zatímco pánev doleva. Pevný Transversus působí jako zkrutná pružina – absorbuje torzi a vrací ji do zrychlení těla vpřed. Slabý core znamená vlnění boků a ztrátu rychlosti.',
          'highlight':
              'Silný stabilizační systém ušetří až 8% celkové energie na kilometr.',
          'visualCue': 'Diagonální přenos sil po fasciálních drahách.',
        },
        {
          'badge': '3/3 • NEJLEPŠÍ CVIKY',
          'heading': 'Anti-rotační a stabilizační trénink',
          'body':
              'Zapomeňte na klasické sedy-lehy. Cvičte cviky zabraňující pohybu: Pallof Press s expandérem, Farmer\'s Carry na jedné ruce (jednostranná zátěž), Bird-Dog a Deadbug s bráničním dýcháním.',
          'highlight':
              'Zásada: Břicho při cviku nevytlačujte ven, ale vtahujte pupík jemně k páteři s plným dýcháním do břicha.',
          'visualCue': 'Udržení stabilního trupu proti vnějšímu odporu.',
        },
      ],
    },
    {
      'id': 'copenhagen_adductors',
      'title': 'Adduktory: Tajná zbraň pro stabilitu pánve a prevenci třísel',
      'subtitle': 'Proč jsou přitahovače stehna stejně důležité jako abduktory',
      'icon': Icons.fitness_center_rounded,
      'accent': Color(0xFFBD00FF),
      'targetMuscle': 'adductors',
      'duration': '2 min',
      'slides': [
        {
          'badge': '1/3 • PŘITAHOVAČE STEHNA',
          'heading': 'Adductor Magnus, Longus a Gracilis',
          'body':
              'Adduktorová skupina na vnitřní straně stehna tvoří mohutnou svalovou masu. M. Adductor Magnus je dokonce druhým nejmohutnějším svalem dolní končetiny hned po Gluteu.',
          'highlight':
              'Kromě přitažení nohy pomáhají adduktory při extenzi i flexi kyčle v extrémních rozsazích.',
          'visualCue': 'Masivní vnitřní stabilizátor celého kyčelního kloubu.',
        },
        {
          'badge': '2/3 • BOLEST TŘÍSEL & DYSBALANCE',
          'heading': 'Proč trpí atleti na natažená třísla?',
          'body':
              'Poměr síly mezi adduktory a abduktory (Gluteus Medius) by měl být minimálně 80:100. Pokud jsou adduktory slabé a neohebné, při každém prudkém došlapu nebo změně směru hrozí mikrotrauma v úponu na stydkou kost.',
          'highlight':
              'Posílení adduktorů snižuje riziko zranění třísel o více než 40% podle klinických studií.',
          'visualCue': 'Stabilizace pánve proti bočnímu propadu.',
        },
        {
          'badge': '3/3 • KODAŇSKÝ PROTOKOL',
          'heading': 'Copenhagen Plank – Zlatý standard',
          'body':
              'Kodaňský plank (horní noha na lavičce, tělo ve vzporu na boku) je vědecky nejúčinnější cvik s maximální myoelektrickou aktivací adduktorů. Začněte s kolenem na lavičce (kratší páka) a postupujte ke kotníku.',
          'highlight':
              'Dávkování: 2-3x týdně, 3 série po 15-20 sekundách na každou stranu.',
          'visualCue':
              'Statické držení těla v jedné přímce na vnitřní hraně nohy.',
        },
      ],
    },
  ];

  // ══════════════════════════════════════════════════════════════════════════════
  // 🧠 ANATOMICKÝ INTERAKTIVNÍ KVÍZ (Master Muscle Quiz)
  // ══════════════════════════════════════════════════════════════════════════════
  final List<Map<String, dynamic>> _myGrowthQuiz = [
    {
      'question':
          'Který sval absorbuje při běhu sílu odpovídající až 8násobku tělesné hmotnosti a leží pod Gastrocnemiem?',
      'targetMuscle': 'calves',
      'options': [
        'M. Rectus Abdominis',
        'M. Soleus (Šikmý sval lýtkový)',
        'M. Biceps Brachii',
        'M. Trapezius',
      ],
      'correctIndex': 1,
      'explanation':
          'Správně! M. Soleus je vytrvalostní hluboký sval lýtka, který absorbuje 6-8x BW a působí jako hydraulický tlumič chránící holenní kost.',
    },
    {
      'question':
          'Jaká je klíčová biomechanická role svalu Vastus Medialis Obliquus (VMO)?',
      'targetMuscle': 'quadriceps',
      'options': [
        'Zvedání paže nad hlavu',
        'Stabilizace pately (čéšky) a její vedení v ose kolene',
        'Ohýbání prstů na noze',
        'Předklon hlavy',
      ],
      'correctIndex': 1,
      'explanation':
          'Správně! VMO drží patelu v mediální ose v posledních 15° extenze a brání jejímu vychýlení ven, což je hlavní prevence běžeckého kolene.',
    },
    {
      'question':
          'Který sval je nejmohutnějším extenzorem kyčle a hlavním motorem horizontální rychlosti při sprintu?',
      'targetMuscle': 'glutes',
      'options': [
        'M. Gluteus Maximus (Velký sval hýžďový)',
        'M. Pectoralis Minor',
        'M. Tibialis Anterior',
        'M. Brachioradialis',
      ],
      'correctIndex': 0,
      'explanation':
          'Přesně tak! Gluteus Maximus je největší sval lidského těla a generuje absolutní hnací sílu pro dynamický krok a sprint.',
    },
    {
      'question':
          'Který sval tvoří nejhlubší vrstvu břišní stěny a funguje jako vnitřní stabilizační korzet těla?',
      'targetMuscle': 'core',
      'options': [
        'M. Transversus Abdominis',
        'M. Gastrocnemius',
        'M. Deltoideus',
        'M. Biceps Femoris',
      ],
      'correctIndex': 0,
      'explanation':
          'Výborně! Transversus abdominis obepíná pas jako elastický korzet, stabilizuje nitrobřišní tlak a zabraňuje energetickým ztrátám.',
    },
    {
      'question':
          'Který cvik je považován za zlatý standard pro posílení přitahovačů stehna a prevenci zranění třísel?',
      'targetMuscle': 'adductors',
      'options': [
        'Bicepsový zdvih s velkou osou',
        'Kodaňský plank (Copenhagen Plank)',
        'Tlaky na ramena vsedě',
        'Zakopávání na stroji',
      ],
      'correctIndex': 1,
      'explanation':
          'Správně! Copenhagen plank je nejúčinnější cvik pro rozvoj excentrické a izometrické síly adduktorů stehna.',
    },
  ];

  // ══════════════════════════════════════════════════════════════════════════════
  // 🔬 DENNÍ ANATOMICKÁ FAKTA (Fun Facts & Biomechanics)
  // ══════════════════════════════════════════════════════════════════════════════
  final List<Map<String, String>> _dailyFunFacts = [
    {
      'title': 'Achillova šlacha udrží až 1 tunu',
      'fact':
          'Achillova šlacha je nejsilnější a nejtlustší šlacha v lidském těle. Dokáže odolat tahové síle přes 1000 kg a při běhu vrací až 35% elastické energie zcela zdarma.',
      'tag': 'ŠLACHY & ELASTICITA',
    },
    {
      'title': 'Soleus spaluje tuk i při sezení',
      'fact':
          'Vědci z University of Houston zjistili, že izolovaná aktivace M. Soleus (tzv. Soleus pushup) dokáže zrychlit oxidaci tuků a glukózy až o 54% bez únavy kardiovaskulárního systému.',
      'tag': 'METABOLISMUS',
    },
    {
      'title': 'Svalová paměť je zapsána v buněčných jádrech',
      'fact':
          'Když posilujete, svalová vlákna získávají nová myonukleární jádra. I když na rok přestanete cvičit a sval se zmenší, tato jádra zůstávají a umožní bleskový návrat formy.',
      'tag': 'BUNĚČNÁ BIOLOGIE',
    },
    {
      'title': 'Gluteus Maximus a evoluce člověka',
      'fact':
          'Lidé mají v poměru k tělu největší hýžďové svaly ze všech primátů. Nevyvinuly se pro chůzi, ale pro vytrvalostní běh a udržení vzpřímeného trupu při sprintu za kořistí.',
      'tag': 'EVOLUCE & BĚH',
    },
  ];

  // ══════════════════════════════════════════════════════════════════════════════
  // 📍 3D ANATOMICKÉ HOTSPOTY & KLÍČOVÉ BODY (Interactive 3D Landmark Pins)
  // ══════════════════════════════════════════════════════════════════════════════
  final List<Map<String, dynamic>> _anatomicalHotspots = [
    {
      'id': 'vmo_patella',
      'title': 'Úpon VMO & Patella',
      'latin': 'Vastus Medialis Obliquus / Ligamentum Patellae',
      'muscleKey': 'quadriceps',
      'yaw': 0.0,
      'pitch': 0.0,
      'role':
          'Vnitřní dynamický stabilizátor čéšky bránící laterální subluxaci a patelofemorálnímu syndromu.',
      'icon': Icons.radio_button_checked_rounded,
      'color': Color(0xFF5AC8FA),
      'x': 0.16,
      'y': -0.26,
      'z': 0.10,
    },
    {
      'id': 'achilles_complex',
      'title': 'Achillova šlacha & Bursa',
      'latin': 'Tendo Calcaneus / Bursa Tendinis',
      'muscleKey': 'calves',
      'yaw': math.pi,
      'pitch': 0.0,
      'role':
          'Nejsilnější šlacha lidského těla schopná akumulovat a vrátit až 35% elastické odrazové energie.',
      'icon': Icons.bolt_rounded,
      'color': Color(0xFFFF8C00),
      'x': 0.16,
      'y': -0.78,
      'z': -0.14,
    },
    {
      'id': 'it_band',
      'title': 'Iliotibiální trakt (IT Band)',
      'latin': 'Tractus Iliotibialis',
      'muscleKey': 'quadriceps',
      'yaw': math.pi / 2,
      'pitch': 0.0,
      'role':
          'Fasciální pás stabilizující vnější koleno a pánev. Při přetížení vzniká ITB třecí syndrom.',
      'icon': Icons.linear_scale_rounded,
      'color': Color(0xFFFF2A85),
      'x': 0.42,
      'y': -0.05,
      'z': 0.02,
    },
    {
      'id': 'serratus_ant',
      'title': 'Přední pilovitý sval (Serratus)',
      'latin': 'M. Serratus Anterior',
      'muscleKey': 'chest',
      'yaw': math.pi / 4,
      'pitch': 0.0,
      'role':
          'Boxerský sval fixující lopatku k hrudníku. Klíčový pro zvedání paže a expanzi hrudního koše.',
      'icon': Icons.dehaze_rounded,
      'color': Color(0xFF39FF14),
      'x': -0.32,
      'y': 0.65,
      'z': 0.09,
    },
    {
      'id': 'thoracolumbar',
      'title': 'Thorakolumbální fascie',
      'latin': 'Fascia Thoracolumbalis',
      'muscleKey': 'back',
      'yaw': math.pi,
      'pitch': 0.0,
      'role':
          'Hluboká vazivová membrána propojující Latissimus Dorsi a Gluteus Maximus do diagonálního řetězce.',
      'icon': Icons.shield_rounded,
      'color': Color(0xFFBD00FF),
      'x': 0.0,
      'y': 0.35,
      'z': -0.10,
    },
    {
      'id': 'rotator_cuff',
      'title': 'Rotátorová manžeta (Supraspinatus)',
      'latin': 'M. Supraspinatus & Infraspinatus',
      'muscleKey': 'shoulders',
      'yaw': math.pi * 0.8,
      'pitch': 0.1,
      'role':
          'Centruje hlavici humeru v jamce lopatky. Zabraňuje subakromiálnímu impingementu při švihu.',
      'icon': Icons.adjust_rounded,
      'color': Color(0xFFFFD700),
      'x': 0.50,
      'y': 0.90,
      'z': -0.05,
    },
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationLoop();
  }

  @override
  void initState() {
    super.initState();
    _initUserGender();
    _loadLiveGymContext();
    // Continuous controller started only while orbit, playback, or inertia is active.
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );

    _animationController.addListener(() {
      if (mounted) {
        // Cinematic auto-rotation
        if (_cinematicOrbit && !_isRotating) {
          _rotationAngle += 0.005 * _orbitSpeed;
          if (_rotationAngle >= math.pi * 2) _rotationAngle -= math.pi * 2;
        }

        // Gait Auto-Play slow-motion running update
        if (_gaitAutoPlay) {
          _gaitPhase += 0.008;
          if (_gaitPhase >= 1.0) _gaitPhase -= 1.0;
        }

        // Exercise Auto-Play repetition update
        if (_exerciseAutoPlay && _activeExerciseAnimationKey != null) {
          _exerciseRepPhase += 0.015;
          if (_exerciseRepPhase >= 1.0) _exerciseRepPhase -= 1.0;
        }

        // Camera drag inertia physics
        if (!_isRotating) {
          if (_velocityAngle.abs() > 0.0001 || _velocityAngleX.abs() > 0.0001) {
            _rotationAngle += _velocityAngle;
            _rotationAngleX += _velocityAngleX;

            // Apply friction
            _velocityAngle *= 0.92;
            _velocityAngleX *= 0.92;

            // Pitch bounds
            _rotationAngleX = _rotationAngleX.clamp(
              -math.pi / 2.5,
              math.pi / 2.5,
            );

            if (_rotationAngle >= math.pi * 2) _rotationAngle -= math.pi * 2;
            if (_rotationAngle < 0) _rotationAngle += math.pi * 2;
          }
        }
        _syncAnimationLoop();
      }
    });
    _transformationController.addListener(() {
      final scale = _transformationController.value.getMaxScaleOnAxis();
      if ((scale - _zoomScaleNotifier.value).abs() > 0.04) {
        _zoomScaleNotifier.value = scale;
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _exerciseSearchDebounce?.cancel();
    _searchController.dispose();
    _exerciseSearchController.dispose();
    _transformationController.dispose();
    _muscleTransformNotifier.dispose();
    _zoomScaleNotifier.dispose();
    _cameraRevisionNotifier.dispose();
    _fatigueRevisionNotifier.dispose();
    _anatomyParamsNotifier.dispose();
    _chipScrollController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _addExerciseToSession(Map<String, dynamic> exercise) {
    setState(() {
      _sessionWorkouts.add(exercise);

      // Accumulate fatigue based on exercise influence
      final influence = exercise['influence'] as Map<String, double>;
      influence.forEach((muscle, amount) {
        if (_muscleFatigue.containsKey(muscle)) {
          // Accumulate fatigue up to 100%
          _muscleFatigue[muscle] = (_muscleFatigue[muscle]! + amount * 25.0)
              .clamp(0.0, 100.0);
        }
      });
    });
  }

  void _clearSession() {
    setState(() {
      _sessionWorkouts.clear();
      _muscleFatigue.updateAll((key, value) => 0.0);
      _rpgBoostsClaimed.updateAll((key, value) => false);
    });
  }

  void _handleBack(BuildContext context) {
    HapticFeedback.selectionClick();
    if (widget.onBack != null) {
      widget.onBack!();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(
      cyraPageRoute(
        routeName: '/main_shell',
        title: 'Main Shell',
        builder: (_) => const MainShell(initialIndex: 0),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context);
    // Calculate total session + live 72h load %
    final mergedLoad = _buildLiveFatigueLoadLevels();
    double totalLoad = 0.0;
    if (_sessionWorkouts.isNotEmpty ||
        (_liveGymFatigue?.fatigueByMuscle.isNotEmpty ?? false)) {
      double sum = 0.0;
      mergedLoad.forEach((k, v) => sum += v);
      totalLoad =
          (sum / (mergedLoad.length * 100.0)) *
          250.0; // Scaled to look realistic
      if (totalLoad > 100.0) totalLoad = 100.0;
    }

    final double overallReadiness = (100.0 - totalLoad).clamp(10.0, 100.0);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack(context);
      },
      child: Scaffold(
        backgroundColor: AppTheme.shellBackground,
        appBar: widget.isEmbedded
            ? null
            : AppBar(
                backgroundColor: AppTheme.shellBackground,
                elevation: 0,
                scrolledUnderElevation: 0,
                centerTitle: false,
                leading: IconButton(
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: AppTheme.shellText,
                    size: 20,
                  ),
                  tooltip: 'Zpět',
                  onPressed: () => _handleBack(context),
                ),
                title: Semantics(
                  header: true,
                  headingLevel: 1,
                  child: const Text(
                    'Svaly & Posilování',
                    style: TextStyle(
                      color: AppTheme.shellText,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppTheme.shellText,
                      size: 22,
                    ),
                    tooltip: 'Zavřít',
                    onPressed: () => _handleBack(context),
                  ),
                ],
              ),
        body: SafeArea(
          top: !widget.isEmbedded,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Editorial Header + OCR Ingestion Icon Action
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Síla',
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ),
                    Tooltip(
                      message: 'Nahrát rozpis (Foto / Soubor)',
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        child: CyraFocusableTap(
                          useMaterialInk: true,
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            HapticFeedback.mediumImpact();
                            WorkoutIngestionPickerSheet.show(
                              context,
                              initialMode: IngestionMode.gymWorkout,
                            );
                          },
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFE5E5EA),
                                width: 0.8,
                              ),
                            ),
                            child: const Icon(
                              Icons.document_scanner_outlined,
                              color: Color(0xFF111111),
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                _buildEnhancedLiveGymLoggerCard(),

                // Apple Cupertino Segmented Tab Bar
                _buildAppleTopTabs(),
                const SizedBox(height: 16),

                // Tab content
                if (_activeTopTab == 0) ...[
                  // TAB 0: ANATOMIE & REALISTICKÝ MODEL
                  _buildAppleRealisticAnatomyCard(),
                  const SizedBox(height: 14),
                  _buildAppleMuscleDetailsCard(),
                  const SizedBox(height: 16),
                ] else if (_activeTopTab == 1) ...[
                  // TAB 1: POSILOVÁNÍ PRO BĚŽCE (EXERCISES)
                  _buildEnhancedRunnerStrengthSection(),
                  const SizedBox(height: 16),
                ] else ...[
                  // TAB 2: REGENERACE & PLÁN
                  _buildEnhancedRecoveryAndPlanSection(overallReadiness),
                  const SizedBox(height: 16),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════════
  // 🍏 APPLE SEGMENTED CONTROL & REALISTIC ANATOMY CARDS
  // ══════════════════════════════════════════════════════════════════════════════

  Widget _buildAppleTopTabs() {
    const tabs = ['Atlas', 'Cviky', 'Regenerace'];

    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0xFFE5E5EA), width: 0.5),
        ),
      ),
      child: Semantics(
        role: SemanticsRole.tabBar,
        container: true,
        explicitChildNodes: true,
        child: Row(
          children: List.generate(tabs.length, (index) {
            final isSelected = _activeTopTab == index;
            return Expanded(
              child: CyraFocusableTap(
                selected: isSelected,
                inMutuallyExclusiveGroup: true,
                semanticRole: SemanticsRole.tab,
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() => _activeTopTab = index);
                  HapticFeedback.selectionClick();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: isSelected
                            ? const Color(0xFF111111)
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    tabs[index],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelected
                          ? const Color(0xFF111111)
                          : const Color(0xFF8E8E93),
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildAppleRealisticAnatomyCard() {
    final muscleName = _muscleDatabase[_selectedMuscleKey]?['name'] ?? 'Sval';

    // Anatomical Hotspot Landmarks (normalized coordinates [0..1] x [0..1] of the body mesh)
    final List<Map<String, dynamic>> anteriorLandmarks = _isMale
        ? [
            {
              'key': 'chest',
              'label': 'Hrudník',
              'pos': const Offset(0.40, 0.250),
            },
            {
              'key': 'chest',
              'label': 'Hrudník',
              'pos': const Offset(0.60, 0.250),
            },
            {
              'key': 'shoulders',
              'label': 'Rameno',
              'pos': const Offset(0.24, 0.230),
            },
            {
              'key': 'shoulders',
              'label': 'Rameno',
              'pos': const Offset(0.76, 0.230),
            },
            {
              'key': 'arms',
              'label': 'Biceps',
              'pos': const Offset(0.18, 0.365),
            },
            {
              'key': 'arms',
              'label': 'Biceps',
              'pos': const Offset(0.82, 0.365),
            },
            {
              'key': 'core',
              'label': 'Core (Břicho)',
              'pos': const Offset(0.50, 0.370),
            },
            {
              'key': 'quadriceps',
              'label': 'Kvadriceps',
              'pos': const Offset(0.39, 0.590),
            },
            {
              'key': 'quadriceps',
              'label': 'Kvadriceps',
              'pos': const Offset(0.61, 0.590),
            },
            {
              'key': 'calves',
              'label': 'Holenní sval',
              'pos': const Offset(0.40, 0.810),
            },
            {
              'key': 'calves',
              'label': 'Holenní sval',
              'pos': const Offset(0.60, 0.810),
            },
          ]
        : [
            {
              'key': 'chest',
              'label': 'Hrudník',
              'pos': const Offset(0.42, 0.280),
            },
            {
              'key': 'chest',
              'label': 'Hrudník',
              'pos': const Offset(0.58, 0.280),
            },
            {
              'key': 'shoulders',
              'label': 'Rameno',
              'pos': const Offset(0.26, 0.235),
            },
            {
              'key': 'shoulders',
              'label': 'Rameno',
              'pos': const Offset(0.74, 0.235),
            },
            {
              'key': 'arms',
              'label': 'Biceps',
              'pos': const Offset(0.20, 0.365),
            },
            {
              'key': 'arms',
              'label': 'Biceps',
              'pos': const Offset(0.80, 0.365),
            },
            {
              'key': 'core',
              'label': 'Core (Břicho)',
              'pos': const Offset(0.50, 0.375),
            },
            {
              'key': 'quadriceps',
              'label': 'Kvadriceps',
              'pos': const Offset(0.39, 0.585),
            },
            {
              'key': 'quadriceps',
              'label': 'Kvadriceps',
              'pos': const Offset(0.61, 0.585),
            },
            {
              'key': 'calves',
              'label': 'Holenní sval',
              'pos': const Offset(0.40, 0.810),
            },
            {
              'key': 'calves',
              'label': 'Holenní sval',
              'pos': const Offset(0.60, 0.810),
            },
          ];

    final List<Map<String, dynamic>> posteriorLandmarks = _isMale
        ? [
            {
              'key': 'neck',
              'label': 'Trapézy',
              'pos': const Offset(0.50, 0.170),
            },
            {
              'key': 'shoulders',
              'label': 'Zadní delt',
              'pos': const Offset(0.24, 0.230),
            },
            {
              'key': 'shoulders',
              'label': 'Zadní delt',
              'pos': const Offset(0.76, 0.230),
            },
            {
              'key': 'arms',
              'label': 'Triceps',
              'pos': const Offset(0.18, 0.360),
            },
            {
              'key': 'arms',
              'label': 'Triceps',
              'pos': const Offset(0.82, 0.360),
            },
            {
              'key': 'back',
              'label': 'Lats (Záda)',
              'pos': const Offset(0.50, 0.320),
            },
            {
              'key': 'glutes',
              'label': 'Hýždě',
              'pos': const Offset(0.41, 0.510),
            },
            {
              'key': 'glutes',
              'label': 'Hýždě',
              'pos': const Offset(0.59, 0.510),
            },
            {
              'key': 'hamstrings',
              'label': 'Hamstringy',
              'pos': const Offset(0.40, 0.640),
            },
            {
              'key': 'hamstrings',
              'label': 'Hamstringy',
              'pos': const Offset(0.60, 0.640),
            },
            {
              'key': 'calves',
              'label': 'Lýtka',
              'pos': const Offset(0.40, 0.800),
            },
            {
              'key': 'calves',
              'label': 'Lýtka',
              'pos': const Offset(0.60, 0.800),
            },
            {
              'key': 'calves',
              'label': 'Achillova šlacha',
              'pos': const Offset(0.50, 0.900),
            },
          ]
        : [
            {
              'key': 'neck',
              'label': 'Trapézy',
              'pos': const Offset(0.50, 0.170),
            },
            {
              'key': 'shoulders',
              'label': 'Zadní delt',
              'pos': const Offset(0.26, 0.235),
            },
            {
              'key': 'shoulders',
              'label': 'Zadní delt',
              'pos': const Offset(0.74, 0.235),
            },
            {
              'key': 'arms',
              'label': 'Triceps',
              'pos': const Offset(0.20, 0.360),
            },
            {
              'key': 'arms',
              'label': 'Triceps',
              'pos': const Offset(0.80, 0.360),
            },
            {
              'key': 'back',
              'label': 'Lats (Záda)',
              'pos': const Offset(0.50, 0.320),
            },
            {
              'key': 'glutes',
              'label': 'Hýždě',
              'pos': const Offset(0.40, 0.505),
            },
            {
              'key': 'glutes',
              'label': 'Hýždě',
              'pos': const Offset(0.60, 0.505),
            },
            {
              'key': 'hamstrings',
              'label': 'Hamstringy',
              'pos': const Offset(0.40, 0.635),
            },
            {
              'key': 'hamstrings',
              'label': 'Hamstringy',
              'pos': const Offset(0.60, 0.635),
            },
            {
              'key': 'calves',
              'label': 'Lýtka',
              'pos': const Offset(0.40, 0.800),
            },
            {
              'key': 'calves',
              'label': 'Lýtka',
              'pos': const Offset(0.60, 0.800),
            },
            {
              'key': 'calves',
              'label': 'Achillova šlacha',
              'pos': const Offset(0.50, 0.900),
            },
          ];

    final activeLandmarks = _muscleViewSide == MuscleViewSide.anterior
        ? anteriorLandmarks
        : posteriorLandmarks;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ─── Header: View Switcher, 2D/3D Mode, Visual Style & Story Share ────
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 8,
            children: [
              // Front / Back Segmented Switch
              Container(
                decoration: BoxDecoration(
                  color: AppTheme.shellSurfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.all(2),
                child: Semantics(
                  role: SemanticsRole.radioGroup,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildSideSegmentButton(
                        MuscleViewSide.anterior,
                        'Přední',
                      ),
                      _buildSideSegmentButton(
                        MuscleViewSide.posterior,
                        'Zadní',
                      ),
                    ],
                  ),
                ),
              ),

              // 2D / 3D Switcher Pill
              CyraFocusableTap(
                toggled: _use3DModelInAtlas,
                semanticLabel: _use3DModelInAtlas ? '3D' : '2D',
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _use3DModelInAtlas = !_use3DModelInAtlas;
                  });
                  if (_use3DModelInAtlas) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      _updateModelVisuals();
                    });
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _use3DModelInAtlas
                        ? const Color(0xFF111111)
                        : AppTheme.shellBackground,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _use3DModelInAtlas
                          ? const Color(0xFF111111)
                          : Colors.black.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _use3DModelInAtlas
                            ? Icons.view_in_ar_rounded
                            : Icons.layers_outlined,
                        size: 13,
                        color: _use3DModelInAtlas
                            ? Colors.white
                            : const Color(0xFF6C6C70),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _use3DModelInAtlas ? '3D' : '2D',
                        style: TextStyle(
                          color: _use3DModelInAtlas
                              ? Colors.white
                              : const Color(0xFF111111),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              _buildAtlasVisualStyleChip(),

              // Story Share Quick Pill
              CyraFocusableTap(
                onTap: _openStoryShareModal,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.ios_share_rounded,
                        size: 13,
                        color: Color(0xFF111111),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Sdílet',
                        style: TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ─── Interactive 2D / 3D Anatomical Canvas ─────────────────────
          LayoutBuilder(
            builder: (context, constraints) {
              const double canvasHeight = 410.0;
              final double imgAspect = 768.0 / 1376.0;
              final double bodyWidth = canvasHeight * imgAspect;
              final double bodyLeft = (constraints.maxWidth - bodyWidth) / 2.0;

              if (_use3DModelInAtlas) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    height: canvasHeight,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLightGray,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: _buildModelViewer(height: canvasHeight),
                        ),
                        Positioned(
                          bottom: 10,
                          right: 10,
                          child: SinglePointerOrbitControls(
                            visualSize: 28,
                            minTargetSize: 44,
                            onRotateLeft: () =>
                                _adjustModelOrbit(dAzimuth: -16.0),
                            onRotateRight: () =>
                                _adjustModelOrbit(dAzimuth: 16.0),
                            onTiltUp: () => _adjustModelOrbit(dPolar: -11.5),
                            onTiltDown: () => _adjustModelOrbit(dPolar: 11.5),
                            onZoomIn: () => _adjustModelOrbit(dRadius: -15.0),
                            onZoomOut: () => _adjustModelOrbit(dRadius: 15.0),
                            onReset: () => _adjustModelOrbit(reset: true),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: FocusableActionDetector(
                  onShowFocusHighlight: (focused) {
                    if (_bodyCanvasFocused != focused && mounted) {
                      setState(() => _bodyCanvasFocused = focused);
                    }
                  },
                  shortcuts: const <ShortcutActivator, Intent>{
                    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
                    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
                    SingleActivator(LogicalKeyboardKey.arrowLeft):
                        DirectionalFocusIntent(TraversalDirection.left),
                    SingleActivator(LogicalKeyboardKey.arrowRight):
                        DirectionalFocusIntent(TraversalDirection.right),
                    SingleActivator(LogicalKeyboardKey.arrowUp):
                        DirectionalFocusIntent(TraversalDirection.up),
                    SingleActivator(LogicalKeyboardKey.arrowDown):
                        DirectionalFocusIntent(TraversalDirection.down),
                  },
                  actions: <Type, Action<Intent>>{
                    ActivateIntent: CallbackAction<ActivateIntent>(
                      onInvoke: (_) {
                        setState(() {
                          final nextSide =
                              _muscleViewSide == MuscleViewSide.anterior
                              ? MuscleViewSide.posterior
                              : MuscleViewSide.anterior;
                          _muscleViewSide = nextSide;
                          if (nextSide == MuscleViewSide.anterior &&
                              (_selectedMuscleKey == 'glutes' ||
                                  _selectedMuscleKey == 'hamstrings' ||
                                  _selectedMuscleKey == 'back')) {
                            _selectedMuscleKey = 'quadriceps';
                          } else if (nextSide == MuscleViewSide.posterior &&
                              (_selectedMuscleKey == 'chest' ||
                                  _selectedMuscleKey == 'quadriceps' ||
                                  _selectedMuscleKey == 'core')) {
                            _selectedMuscleKey = 'glutes';
                          }
                        });
                        _scrollToSelectedChip(_selectedMuscleKey);
                        HapticFeedback.mediumImpact();
                        return null;
                      },
                    ),
                    DirectionalFocusIntent:
                        CallbackAction<DirectionalFocusIntent>(
                          onInvoke: (intent) {
                            final keys = <String>[];
                            for (final lm in activeLandmarks) {
                              final k = lm['key'] as String?;
                              if (k != null && !keys.contains(k)) {
                                keys.add(k);
                              }
                            }
                            if (keys.isEmpty) return null;
                            final idx = keys.indexOf(_selectedMuscleKey);
                            final step =
                                (intent.direction == TraversalDirection.right ||
                                    intent.direction == TraversalDirection.down)
                                ? 1
                                : -1;
                            final nextKey =
                                keys[(idx < 0 ? 0 : idx + step + keys.length) %
                                    keys.length];
                            _selectMuscle(nextKey);
                            _scrollToSelectedChip(nextKey);
                            HapticFeedback.selectionClick();
                            return null;
                          },
                        ),
                  },
                  child: Semantics(
                    button: true,
                    label:
                        'Interactive muscle anatomy map, ${_muscleViewSide == MuscleViewSide.anterior ? 'front' : 'back'} view, selected ${_muscleDatabase[_selectedMuscleKey]?['name'] ?? _selectedMuscleKey}. Use arrows to change muscle, Enter to flip view.',
                    child: Container(
                      height: canvasHeight,
                      width: double.infinity,
                      foregroundDecoration: _bodyCanvasFocused
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color(0xFF0055CC),
                                width: 2.5,
                              ),
                            )
                          : null,
                      decoration: BoxDecoration(
                        gradient: const RadialGradient(
                          center: Alignment(0.0, -0.15),
                          radius: 0.95,
                          colors: [
                            Color(0xFFFFFFFF),
                            Color(0xFFF2F2F7),
                            Color(0xFFE5E5EA),
                          ],
                          stops: [0.0, 0.58, 1.0],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.05),
                        ),
                      ),
                      child: InteractiveViewer(
                        transformationController: _transformationController,
                        minScale: 1.0,
                        maxScale: 2.8,
                        panEnabled: true,
                        scaleEnabled: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragUpdate: (details) {
                            final cur = _muscleTransformNotifier.value;
                            _muscleTransformNotifier.value = (
                              dragY: cur.dragY + details.primaryDelta! * 0.015,
                              tiltX: cur.tiltX,
                              tiltY: cur.tiltY,
                            );
                          },
                          onHorizontalDragEnd: (details) {
                            final cur = _muscleTransformNotifier.value;
                            if (cur.dragY.abs() > 0.35 ||
                                details.primaryVelocity!.abs() > 300) {
                              // Complete flip
                              _muscleTransformNotifier.value = (
                                dragY: 0.0,
                                tiltX: cur.tiltX,
                                tiltY: cur.tiltY,
                              );
                              setState(() {
                                final nextSide =
                                    _muscleViewSide == MuscleViewSide.anterior
                                    ? MuscleViewSide.posterior
                                    : MuscleViewSide.anterior;
                                _muscleViewSide = nextSide;
                                if (nextSide == MuscleViewSide.anterior &&
                                    (_selectedMuscleKey == 'glutes' ||
                                        _selectedMuscleKey == 'hamstrings' ||
                                        _selectedMuscleKey == 'back')) {
                                  _selectedMuscleKey = 'quadriceps';
                                } else if (nextSide ==
                                        MuscleViewSide.posterior &&
                                    (_selectedMuscleKey == 'chest' ||
                                        _selectedMuscleKey == 'quadriceps' ||
                                        _selectedMuscleKey == 'core')) {
                                  _selectedMuscleKey = 'glutes';
                                }
                              });
                              _scrollToSelectedChip(_selectedMuscleKey);
                              HapticFeedback.mediumImpact();
                            } else {
                              // Spring back to 0 without rebuilding the screen
                              _muscleTransformNotifier.value = (
                                dragY: 0.0,
                                tiltX: cur.tiltX,
                                tiltY: cur.tiltY,
                              );
                            }
                          },
                          onPanUpdate: (details) {
                            final cur = _muscleTransformNotifier.value;
                            _muscleTransformNotifier.value = (
                              dragY: cur.dragY,
                              tiltX:
                                  ((details.localPosition.dy / canvasHeight) -
                                      0.5) *
                                  -0.20,
                              tiltY:
                                  ((details.localPosition.dx /
                                          constraints.maxWidth) -
                                      0.5) *
                                  0.25,
                            );
                          },
                          onPanEnd: (details) {
                            final cur = _muscleTransformNotifier.value;
                            _muscleTransformNotifier.value = (
                              dragY: cur.dragY,
                              tiltX: 0.0,
                              tiltY: 0.0,
                            );
                          },
                          onTapUp: (details) {
                            final detected =
                                RealisticMuscleModelPainter.detectTappedMuscle(
                                  details.localPosition,
                                  Size(constraints.maxWidth, canvasHeight),
                                  _muscleViewSide,
                                );
                            if (detected != null) {
                              _selectMuscle(detected);
                              HapticFeedback.selectionClick();
                            }
                          },
                          child: ValueListenableBuilder<({double dragY, double tiltX, double tiltY})>(
                            valueListenable: _muscleTransformNotifier,
                            builder: (context, t, child) {
                              return Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, 0.0012)
                                  ..rotateY(t.dragY + t.tiltY)
                                  ..rotateX(t.tiltX),
                                child: child,
                              );
                            },
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // 0. Studio Floor Elliptical Contact Shadow Pedestal
                                Positioned(
                                  bottom: 14,
                                  child: Container(
                                    width: bodyWidth * 0.72,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(100),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.75,
                                          ),
                                          blurRadius: 18,
                                          spreadRadius: 4,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                                // 1–3. Single-layer Photorealistic Écorché Stack (Graphite Base -> Clipped Full-Color Reveal -> Biological Shader)
                                RepaintBoundary(
                                  child: SizedBox(
                                    height: canvasHeight,
                                    width: double.infinity,
                                    child: Builder(
                                      builder: (context) {
                                        final String plateAsset = _isMale
                                            ? (_muscleViewSide ==
                                                      MuscleViewSide.anterior
                                                  ? 'assets/anatomy/muscle_atlas_anterior.png'
                                                  : 'assets/anatomy/muscle_atlas_posterior.png')
                                            : (_muscleViewSide ==
                                                      MuscleViewSide.anterior
                                                  ? 'assets/anatomy/muscle_atlas_female_anterior.png'
                                                  : 'assets/anatomy/muscle_atlas_female_posterior.png');
                                        final int cacheH =
                                            (canvasHeight *
                                                    (MediaQuery.maybeDevicePixelRatioOf(
                                                          context,
                                                        ) ??
                                                        2.0))
                                                .round();
                                        final basePlate = ColorFiltered(
                                          colorFilter:
                                              const ColorFilter.matrix(<double>[
                                                0.29,
                                                0.54,
                                                0.12,
                                                0,
                                                -4,
                                                0.24,
                                                0.59,
                                                0.14,
                                                0,
                                                -4,
                                                0.24,
                                                0.54,
                                                0.24,
                                                0,
                                                2,
                                                0,
                                                0,
                                                0,
                                                1,
                                                0,
                                              ]),
                                          child: Image.asset(
                                            plateAsset,
                                            fit: BoxFit.contain,
                                            cacheHeight: cacheH,
                                            excludeFromSemantics: true,
                                            errorBuilder:
                                                (context, error, stackTrace) =>
                                                    const SizedBox.shrink(),
                                          ),
                                        );
                                        final vividRevealPlate = ColorFiltered(
                                          colorFilter:
                                              const ColorFilter.matrix(<double>[
                                                1.24,
                                                -0.06,
                                                -0.06,
                                                0,
                                                6,
                                                -0.04,
                                                1.04,
                                                -0.04,
                                                0,
                                                -4,
                                                -0.04,
                                                -0.04,
                                                1.04,
                                                0,
                                                -4,
                                                0,
                                                0,
                                                0,
                                                1,
                                                0,
                                              ]),
                                          child: Image.asset(
                                            plateAsset,
                                            fit: BoxFit.contain,
                                            cacheHeight: cacheH,
                                            excludeFromSemantics: true,
                                            errorBuilder:
                                                (context, error, stackTrace) =>
                                                    const SizedBox.shrink(),
                                          ),
                                        );

                                        final liveFatigueLevels =
                                            _buildLiveFatigueLoadLevels();
                                        return RepaintBoundary(
                                          child: AnimatedBuilder(
                                            animation: _animationController,
                                            builder: (context, _) {
                                              final painter =
                                                  RealisticMuscleModelPainter(
                                                    viewSide: _muscleViewSide,
                                                    selectedMuscleKey:
                                                        _selectedMuscleKey,
                                                    muscleFatigue:
                                                        _muscleFatigue,
                                                    isHighlightOnly: true,
                                                    isMale: _isMale,
                                                    visualStyle:
                                                        _atlasVisualStyle,
                                                    workoutLoadLevels:
                                                        liveFatigueLevels,
                                                    activeExerciseInfluence:
                                                        _cumulativeWorkoutInfluence
                                                            .isNotEmpty
                                                        ? _cumulativeWorkoutInfluence
                                                        : null,
                                                    isPlannedMode:
                                                        _isWorkoutPlanned,
                                                    animationValue:
                                                        (_animationController
                                                                .value *
                                                            8) %
                                                        1.0,
                                                  );

                                              return Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  Positioned.fill(
                                                    child: basePlate,
                                                  ),
                                                  if (!_isWorkoutPlanned)
                                                    Positioned.fill(
                                                      child: ClipPath(
                                                        clipper:
                                                            ActiveMuscleRevealClipper(
                                                              painter: painter,
                                                            ),
                                                        child: vividRevealPlate,
                                                      ),
                                                    ),
                                                  Positioned.fill(
                                                    child: ExcludeSemantics(
                                                      child: CustomPaint(
                                                        painter: painter,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              );
                                            },
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),

                                // 3. Interactive Hotspot Pins HUD (if enabled & not in workout mode)
                                if (_showHudHotspots &&
                                    _selectedExerciseNames.isEmpty)
                                  ...activeLandmarks.map((landmark) {
                                    final isSel =
                                        _selectedMuscleKey == landmark['key'];
                                    final pos = landmark['pos'] as Offset;
                                    final px = bodyLeft + (pos.dx * bodyWidth);
                                    final py = pos.dy * canvasHeight;

                                    return Positioned(
                                      left: px - 14,
                                      top: py - 14,
                                      child: CyraFocusableTap(
                                        behavior: HitTestBehavior.opaque,
                                        semanticLabel:
                                            (landmark['label'] ??
                                                    landmark['key'])
                                                .toString(),
                                        selected: isSel,
                                        excludeSemantics: true,
                                        onTap: () {
                                          _selectMuscle(
                                            landmark['key'] as String,
                                          );
                                          HapticFeedback.selectionClick();
                                        },
                                        child: Container(
                                          width: 28,
                                          height: 28,
                                          alignment: Alignment.center,
                                          child: Container(
                                            width: isSel ? 14 : 8,
                                            height: isSel ? 14 : 8,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isSel
                                                  ? const Color(0xFFFF9F0A)
                                                  : Colors.white.withValues(
                                                      alpha: 0.45,
                                                    ),
                                              border: Border.all(
                                                color: isSel
                                                    ? Colors.white
                                                    : Colors.white.withValues(
                                                        alpha: 0.85,
                                                      ),
                                                width: isSel ? 2.0 : 1.0,
                                              ),
                                              boxShadow: isSel
                                                  ? [
                                                      BoxShadow(
                                                        color:
                                                            const Color(
                                                              0xFFFF9F0A,
                                                            ).withValues(
                                                              alpha: 0.70,
                                                            ),
                                                        blurRadius: 10,
                                                        spreadRadius: 2,
                                                      ),
                                                    ]
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),

                                // Pattern legend (WCAG 2.2 SC 1.4.1)
                                Positioned(
                                  left: 8,
                                  right: 8,
                                  bottom: 8,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.90,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: const Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          alignment: WrapAlignment.center,
                                          children: [
                                            AccessibleLegendItem(
                                              swatch: VisualHatchSwatch(
                                                color: Color(0xFFE11D48),
                                                style:
                                                    VisualHatchStyle.crossHatch,
                                                size: 11,
                                              ),
                                              label: 'Primary (P)',
                                              textStyle: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1C1C1E),
                                              ),
                                            ),
                                            AccessibleLegendItem(
                                              swatch: VisualHatchSwatch(
                                                color: Color(0xFFF97316),
                                                style:
                                                    VisualHatchStyle.diagonal,
                                                size: 11,
                                              ),
                                              label: 'Secondary (S)',
                                              textStyle: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1C1C1E),
                                              ),
                                            ),
                                            AccessibleLegendItem(
                                              swatch: VisualHatchSwatch(
                                                color: Color(0xFF14B8A6),
                                                style: VisualHatchStyle.stipple,
                                                size: 11,
                                              ),
                                              label: 'Stabilizer (St)',
                                              textStyle: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1C1C1E),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                // 4. Floating Top Hints & Zoom Controls
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.90,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: Colors.black.withValues(
                                              alpha: 0.06,
                                            ),
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.swap_horiz_rounded,
                                              size: 12,
                                              color: AppTheme.shellMuted,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Potažením otočíte 360°',
                                              style: TextStyle(
                                                color: AppTheme.shellMuted,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      ValueListenableBuilder<double>(
                                        valueListenable: _zoomScaleNotifier,
                                        builder: (context, zoomScale, _) {
                                          if (zoomScale <= 1.05) {
                                            return const SizedBox.shrink();
                                          }
                                          return Padding(
                                            padding: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            child: CyraFocusableTap(
                                              onTap: () {
                                                _transformationController
                                                        .value =
                                                    Matrix4.identity();
                                                HapticFeedback.lightImpact();
                                              },
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: Colors.black
                                                        .withValues(
                                                          alpha: 0.08,
                                                        ),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons.restart_alt_rounded,
                                                      size: 11,
                                                      color:
                                                          AppTheme.blueAccent,
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      'Reset (${zoomScale.toStringAsFixed(1)}×)',
                                                      style: const TextStyle(
                                                        color:
                                                            AppTheme.shellText,
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),

                                // 5. Floating Hotspots Toggle (Top Right)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: CyraFocusableTap(
                                    semanticLabel: 'Body hotspots'.tr(context),
                                    toggled: _showHudHotspots,
                                    onTap: () {
                                      setState(
                                        () => _showHudHotspots =
                                            !_showHudHotspots,
                                      );
                                      HapticFeedback.selectionClick();
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.92,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: _showHudHotspots
                                              ? const Color(
                                                  0xFF111111,
                                                ).withValues(alpha: 0.35)
                                              : Colors.black.withValues(
                                                  alpha: 0.08,
                                                ),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.adjust_rounded,
                                            size: 11,
                                            color: _showHudHotspots
                                                ? const Color(0xFF111111)
                                                : const Color(0xFF8E8E93),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Body',
                                            style: TextStyle(
                                              color: _showHudHotspots
                                                  ? const Color(0xFF111111)
                                                  : const Color(0xFF8E8E93),
                                              fontSize: 9.5,
                                              fontWeight: _showHudHotspots
                                                  ? FontWeight.w600
                                                  : FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                                // 6. Single-pointer zoom & pan controls (WCAG 2.2 SC 2.5.1 / 2.5.7)
                                Positioned(
                                  bottom: 8,
                                  right: 8,
                                  child: ValueListenableBuilder<Matrix4>(
                                    valueListenable: _transformationController,
                                    builder: (context, matrix, _) {
                                      final isZoomed =
                                          matrix.getMaxScaleOnAxis() > 1.01;
                                      final viewportSize = Size(
                                        constraints.maxWidth,
                                        canvasHeight,
                                      );
                                      final panStepX = math.max(
                                        24.0,
                                        constraints.maxWidth * 0.2,
                                      );
                                      final panStepY = math.max(
                                        24.0,
                                        canvasHeight * 0.2,
                                      );
                                      return SinglePointerZoomControls(
                                        dark: false,
                                        visualSize: 34,
                                        showPanControls: isZoomed,
                                        onZoomIn: () =>
                                            SinglePointerZoomControls.zoomTransformBy(
                                              _transformationController,
                                              1.35,
                                              minScale: 1.0,
                                              maxScale: 2.8,
                                            ),
                                        onZoomOut: () =>
                                            SinglePointerZoomControls.zoomTransformBy(
                                              _transformationController,
                                              1 / 1.35,
                                              minScale: 1.0,
                                              maxScale: 2.8,
                                            ),
                                        onPanLeft: () =>
                                            SinglePointerZoomControls.panTransformBy(
                                              _transformationController,
                                              dx: panStepX,
                                              dy: 0,
                                              viewportSize: viewportSize,
                                            ),
                                        onPanRight: () =>
                                            SinglePointerZoomControls.panTransformBy(
                                              _transformationController,
                                              dx: -panStepX,
                                              dy: 0,
                                              viewportSize: viewportSize,
                                            ),
                                        onPanUp: () =>
                                            SinglePointerZoomControls.panTransformBy(
                                              _transformationController,
                                              dx: 0,
                                              dy: panStepY,
                                              viewportSize: viewportSize,
                                            ),
                                        onPanDown: () =>
                                            SinglePointerZoomControls.panTransformBy(
                                              _transformationController,
                                              dx: 0,
                                              dy: -panStepY,
                                              viewportSize: viewportSize,
                                            ),
                                        onReset: () =>
                                            _transformationController.value =
                                                Matrix4.identity(),
                                      );
                                    },
                                  ),
                                ),

                                // Floating Bottom Badge for Selected Muscle
                                Positioned(
                                  bottom: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.94,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.black.withValues(
                                          alpha: 0.08,
                                        ),
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.08,
                                          ),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: _selectedExerciseNames.isNotEmpty
                                        ? Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: _isWorkoutPlanned
                                                      ? AppTheme.blueAccent
                                                      : AppTheme.greenAccent,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                _currentWorkoutTitle,
                                                style: const TextStyle(
                                                  color: AppTheme.shellText,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                _isWorkoutPlanned
                                                    ? '• ${_selectedExerciseNames.length} v plánu'
                                                    : '• ${_selectedExerciseNames.length} odcvičeno',
                                                style: const TextStyle(
                                                  color: AppTheme.shellMuted,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          )
                                        : ValueListenableBuilder<int>(
                                            valueListenable:
                                                _fatigueRevisionNotifier,
                                            builder: (context, _, _) {
                                              final liveFatigue =
                                                  _muscleFatigue[_selectedMuscleKey] ??
                                                  0.0;
                                              final liveReadiness =
                                                  (100.0 - liveFatigue).clamp(
                                                    0.0,
                                                    100.0,
                                                  );
                                              final liveColor =
                                                  liveFatigue >= 65.0
                                                  ? const Color(0xFFFF453A)
                                                  : (liveFatigue >= 30.0
                                                        ? const Color(
                                                            0xFFFF9F0A,
                                                          )
                                                        : const Color(
                                                            0xFF34C759,
                                                          ));
                                              return Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    width: 7,
                                                    height: 7,
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      color: liveColor,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    (muscleName as String)
                                                        .split(' (')
                                                        .first,
                                                    style: const TextStyle(
                                                      color: AppTheme.shellText,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    '• ${liveReadiness.toStringAsFixed(0)} % připraveno',
                                                    style: TextStyle(
                                                      color: liveColor,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              );
                                            },
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          _buildAtlasFatigueLegendBar(),
          const SizedBox(height: 12),
          _buildTargetExerciseChips(),
          const SizedBox(height: 10),

          // ─── Engaged Muscles Breakdown Bar ──────────────────────────────
          if (_cumulativeWorkoutInfluence.isNotEmpty) ...[
            _buildEngagedMusclesBreakdownBar(),
            const SizedBox(height: 10),
          ],

          // ─── Interactive Muscle Activation & Fatigue (DOMS) Slider ──────
          ValueListenableBuilder<int>(
            valueListenable: _fatigueRevisionNotifier,
            builder: (context, _, _) {
              final liveFatigue = _muscleFatigue[_selectedMuscleKey] ?? 0.0;
              final Color liveFatigueColor = liveFatigue >= 65.0
                  ? const Color(0xFFFF453A)
                  : (liveFatigue >= 30.0
                        ? const Color(0xFFFF9F0A)
                        : const Color(0xFF34C759));
              final String liveFatigueStatusText = liveFatigue >= 65.0
                  ? 'Vysoké zatížení / DOMS — nutná regenerace'
                  : (liveFatigue >= 30.0
                        ? 'Mírná únava — vhodné pro technické série'
                        : 'Plně zregenerováno — připraveno k výkonu');
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.shellBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 13,
                              color: liveFatigueColor,
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'SIMULACE ZÁTĚŽE A ÚNAVY (DOMS)',
                              style: TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${liveFatigue.round()} %',
                          style: TextStyle(
                            color: liveFatigueColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      liveFatigueStatusText,
                      style: TextStyle(
                        color: liveFatigueColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 8,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 16,
                        ),
                        activeTrackColor: liveFatigueColor,
                        inactiveTrackColor: AppTheme.shellSurfaceAlt,
                        thumbColor: Colors.white,
                        overlayColor: liveFatigueColor.withValues(alpha: 0.2),
                      ),
                      child: Semantics(
                        label: 'Muscle fatigue',
                        child: Slider(
                          semanticFormatterCallback: (double v) => v <= 1.0
                              ? '${(v * 100).round()}%'
                              : '${v.round()}%',
                          value: liveFatigue,
                          min: 0.0,
                          max: 100.0,
                          divisions: 20,
                          onChanged: (val) {
                            _muscleFatigue[_selectedMuscleKey] = val;
                            _cachedFatigueLoadLevels = null;
                            _fatigueRevisionNotifier.value++;
                            HapticFeedback.selectionClick();
                          },
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text(
                          '0 % (Čerstvý stav)',
                          style: TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 9.5,
                          ),
                        ),
                        Text(
                          '100 % (Vyčerpání / DOMS)',
                          style: TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 9.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 12),

          // ─── Quick Muscle Selector Chips (Horizontal Scroll) ───────────
          SingleChildScrollView(
            controller: _chipScrollController,
            scrollDirection: Axis.horizontal,
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: [
                  _buildMuscleChip(
                    'quadriceps',
                    'Kvadricepsy',
                    MuscleViewSide.anterior,
                  ),
                  const SizedBox(width: 6),
                  _buildMuscleChip(
                    'hamstrings',
                    'Hamstringy',
                    MuscleViewSide.posterior,
                  ),
                  const SizedBox(width: 6),
                  _buildMuscleChip('glutes', 'Hýždě', MuscleViewSide.posterior),
                  const SizedBox(width: 6),
                  _buildMuscleChip(
                    'calves',
                    'Lýtka & Šlachy',
                    MuscleViewSide.posterior,
                  ),
                  const SizedBox(width: 6),
                  _buildMuscleChip(
                    'core',
                    'Střed těla (Core)',
                    MuscleViewSide.anterior,
                  ),
                  const SizedBox(width: 6),
                  _buildMuscleChip(
                    'back',
                    'Záda & Lats',
                    MuscleViewSide.posterior,
                  ),
                  const SizedBox(width: 6),
                  _buildMuscleChip(
                    'shoulders',
                    'Ramena',
                    MuscleViewSide.anterior,
                  ),
                  const SizedBox(width: 6),
                  _buildMuscleChip('chest', 'Hrudník', MuscleViewSide.anterior),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // ─── Direct Exercise & Weight Logger for Selected Muscle ───────
          _buildDirectMuscleWorkoutLogger(),
          const SizedBox(height: 12),

          // ─── Workout Tonnage & Instagram Share Action ──────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF141722),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF222836),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Icon(
                    _isWorkoutPlanned
                        ? Icons.track_changes_rounded
                        : Icons.fitness_center_rounded,
                    color: const Color(0xFF38BDF8),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isWorkoutPlanned
                            ? 'TRÉNINKOVÝ PLÁN & CÍLE'
                            : 'ODCVIČENÁ TONÁŽ & VÝKON',
                        style: const TextStyle(
                          color: Color(0xFF8E8E93),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${UnitPreferencesService.instance.formatWeight(_currentWorkoutTonnage, decimals: 0)} ($_currentWorkoutSets sérií • $_currentWorkoutReps op.)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _openStoryShareModal,
                  icon: const Icon(Icons.ios_share_rounded, size: 13),
                  label: const Text('Sdílet'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF222836),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEngagedMusclesBreakdownBar() {
    final entries = _cumulativeWorkoutInfluence.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
              const Icon(
                Icons.donut_small_rounded,
                size: 14,
                color: AppTheme.blueAccent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _isWorkoutPlanned
                      ? 'ZAPOJENÉ SVALY (CÍLE)'
                      : 'ZAPOJENÉ SVALY (ZÁTĚŽ)',
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${entries.length} svalů',
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: entries.map((entry) {
                final muscle = entry.key;
                final pct = (entry.value * 100).toInt();
                final isPrimary = entry.value >= 0.68;
                final muscleLabel = _getMuscleCzechName(muscle);
                final tierLabel = isPrimary
                    ? 'Primary'.tr(context)
                    : 'Secondary'.tr(context);

                return Padding(
                  padding: const EdgeInsets.only(right: 6.0),
                  child: CyraFocusableTap(
                    semanticLabel: '$muscleLabel, $pct %, $tierLabel',
                    excludeSemantics: true,
                    onTap: () {
                      final side =
                          (muscle == 'back' ||
                              muscle == 'glutes' ||
                              muscle == 'hamstrings')
                          ? MuscleViewSide.posterior
                          : MuscleViewSide.anterior;
                      _selectMuscle(muscle, preferredSide: side);
                      HapticFeedback.selectionClick();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isPrimary
                            ? Colors.white
                            : AppTheme.shellSurfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isPrimary
                              ? AppTheme.blueAccent.withValues(alpha: 0.40)
                              : Colors.black.withValues(alpha: 0.06),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CyraStatusIndicator(
                            shape: isPrimary
                                ? VisualGlyphShape.diamond
                                : VisualGlyphShape.hollowSquare,
                            color: isPrimary
                                ? AppTheme.blueAccent
                                : AppTheme.shellMuted,
                            surfaceColor: isPrimary
                                ? Colors.white
                                : AppTheme.shellSurfaceAlt,
                            size: 8,
                            strokeWidth: 1.3,
                            excludeSemantics: true,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '$muscleLabel $pct %',
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTargetExerciseChips() {
    final filteredExercises = _selectedExerciseCategory == 'VŠECHNY'
        ? _exercises
        : _exercises
              .where((e) => e['category'] == _selectedExerciseCategory)
              .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Mode Switcher (Odcvičeno vs V plánu) & Reset Button
        Row(
          children: [
            // Mode Segmented Pill
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: AppTheme.shellSurfaceAlt,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CyraFocusableTap(
                    onTap: () {
                      setState(() => _isWorkoutPlanned = false);
                      HapticFeedback.selectionClick();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: !_isWorkoutPlanned
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: !_isWorkoutPlanned
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            size: 12,
                            color: !_isWorkoutPlanned
                                ? const Color(0xFFFF5E3A)
                                : AppTheme.shellMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Odcvičeno',
                            style: TextStyle(
                              color: !_isWorkoutPlanned
                                  ? AppTheme.shellText
                                  : AppTheme.shellMuted,
                              fontSize: 11,
                              fontWeight: !_isWorkoutPlanned
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  CyraFocusableTap(
                    onTap: () {
                      setState(() => _isWorkoutPlanned = true);
                      HapticFeedback.selectionClick();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _isWorkoutPlanned
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: _isWorkoutPlanned
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.track_changes_rounded,
                            size: 12,
                            color: _isWorkoutPlanned
                                ? AppTheme.blueAccent
                                : AppTheme.shellMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'V plánu',
                            style: TextStyle(
                              color: _isWorkoutPlanned
                                  ? AppTheme.shellText
                                  : AppTheme.shellMuted,
                              fontSize: 11,
                              fontWeight: _isWorkoutPlanned
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),

            // Clear Selection Button
            if (_selectedExerciseNames.isNotEmpty)
              CyraFocusableTap(
                onTap: () {
                  setState(() {
                    _selectedExerciseNames.clear();
                    _selectedWorkoutPreset = null;
                  });
                  HapticFeedback.lightImpact();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.shellBackground,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.close_rounded,
                        size: 12,
                        color: AppTheme.shellMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Vyčistit (${_selectedExerciseNames.length})',
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),

        // 2. Quick Workout Presets Horizontal Bar
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _workoutPresets.map((preset) {
              final isSel = _selectedWorkoutPreset == preset['id'];
              return Padding(
                padding: const EdgeInsets.only(right: 6.0),
                child: CyraFocusableTap(
                  onTap: () {
                    setState(() {
                      _selectedWorkoutPreset = preset['id'] as String;
                      _selectedExerciseNames.clear();
                      _selectedExerciseNames.addAll(
                        List<String>.from(preset['exercises'] as List),
                      );
                      // Auto-view side check
                      if (preset['id'] == 'posterior_chain') {
                        _muscleViewSide = MuscleViewSide.posterior;
                      } else if (preset['id'] == 'leg_day' ||
                          preset['id'] == 'runner_core') {
                        _muscleViewSide = MuscleViewSide.anterior;
                      }
                    });
                    HapticFeedback.selectionClick();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSel
                          ? AppTheme.blueAccent.withValues(alpha: 0.12)
                          : AppTheme.shellBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSel
                            ? AppTheme.blueAccent.withValues(alpha: 0.45)
                            : Colors.black.withValues(alpha: 0.06),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      preset['label'] as String,
                      style: TextStyle(
                        color: isSel
                            ? AppTheme.blueAccent
                            : AppTheme.shellMuted,
                        fontSize: 10.5,
                        fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 8),

        // 3. Category Filter Pills & Multi-select Exercise Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              // Category Filter Dropdown / Pill
              Container(
                margin: const EdgeInsets.only(right: 6.0),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.shellBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: Semantics(
                    label: 'Exercise category filter'.tr(),
                    child: DropdownButton<String>(
                      value: _selectedExerciseCategory,
                      dropdownColor: Colors.white,
                      icon: const Icon(
                        Icons.arrow_drop_down_rounded,
                        color: AppTheme.shellMuted,
                        size: 16,
                      ),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedExerciseCategory = val);
                        }
                      },
                      items: const [
                        DropdownMenuItem(
                          value: 'VŠECHNY',
                          child: Text('Všechny cviky'),
                        ),
                        DropdownMenuItem(
                          value: 'NOHY',
                          child: Text('Nohy & Běh'),
                        ),
                        DropdownMenuItem(
                          value: 'TLAKOVÉ',
                          child: Text('Tlaky & Prsa'),
                        ),
                        DropdownMenuItem(
                          value: 'TAHOVÉ',
                          child: Text('Tah & Záda'),
                        ),
                        DropdownMenuItem(
                          value: 'JÁDRO',
                          child: Text('Core & Břicho'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Exercises Chips
              ...filteredExercises.map((ex) {
                final String name = ex['name'] as String;
                final isSelected = _selectedExerciseNames.contains(name);
                final shortName = name.split(' (').first;

                return Padding(
                  padding: const EdgeInsets.only(right: 6.0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CyraFocusableTap(
                        selected: isSelected,
                        onTap: () {
                          _showLogExerciseSetSheet(ex);
                        },
                        onLongPress: isSelected
                            ? () {
                                setState(() {
                                  _selectedExerciseNames.remove(name);
                                  _sessionWorkouts.removeWhere(
                                    (w) => w['name'] == name,
                                  );
                                });
                                HapticFeedback.mediumImpact();
                              }
                            : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppTheme.blueAccent.withValues(alpha: 0.12)
                                : AppTheme.shellBackground,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? AppTheme.blueAccent.withValues(alpha: 0.45)
                                  : Colors.black.withValues(alpha: 0.06),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isSelected
                                    ? Icons.check_rounded
                                    : Icons.add_rounded,
                                size: 11,
                                color: isSelected
                                    ? AppTheme.blueAccent
                                    : AppTheme.shellMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                shortName,
                                style: TextStyle(
                                  color: isSelected
                                      ? AppTheme.blueAccent
                                      : AppTheme.shellText,
                                  fontSize: 10.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 2),
                        CyraFocusableTap(
                          semanticLabel: '${'Remove'.tr()} $shortName',
                          excludeSemantics: true,
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            setState(() {
                              _selectedExerciseNames.remove(name);
                              _sessionWorkouts.removeWhere(
                                (w) => w['name'] == name,
                              );
                            });
                            HapticFeedback.mediumImpact();
                          },
                          child: const SizedBox(
                            width: 24,
                            height: 24,
                            child: Icon(
                              Icons.close_rounded,
                              size: 13,
                              color: AppTheme.blueAccent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSideSegmentButton(MuscleViewSide side, String label) {
    final bool isSelected = _muscleViewSide == side;
    return CyraFocusableTap(
      semanticLabel: label,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      excludeSemantics: true,
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        setState(() {
          _muscleViewSide = side;
          if (side == MuscleViewSide.anterior &&
              (_selectedMuscleKey == 'glutes' ||
                  _selectedMuscleKey == 'hamstrings' ||
                  _selectedMuscleKey == 'back')) {
            _selectedMuscleKey = 'quadriceps';
          } else if (side == MuscleViewSide.posterior &&
              (_selectedMuscleKey == 'chest' ||
                  _selectedMuscleKey == 'quadriceps' ||
                  _selectedMuscleKey == 'core')) {
            _selectedMuscleKey = 'glutes';
          }
        });
        _scrollToSelectedChip(_selectedMuscleKey);
        if (_use3DModelInAtlas) {
          _updateModelVisuals();
        }
        HapticFeedback.selectionClick();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? AppTheme.shellText : AppTheme.shellMuted,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _buildMuscleChip(
    String key,
    String label,
    MuscleViewSide preferredSide,
  ) {
    final bool isSelected = _selectedMuscleKey == key;
    return CyraFocusableTap(
      semanticLabel: label,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      excludeSemantics: true,
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        _selectMuscle(key, preferredSide: preferredSide);
        HapticFeedback.selectionClick();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.blueAccent.withValues(alpha: 0.12)
              : AppTheme.shellBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppTheme.blueAccent.withValues(alpha: 0.45)
                : Colors.black.withValues(alpha: 0.06),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? AppTheme.blueAccent : AppTheme.shellMuted,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildDirectMuscleWorkoutLogger() {
    final muscleName = _muscleDatabase[_selectedMuscleKey]?['name'] ?? 'Sval';
    final loggedForThis = _sessionWorkouts
        .where((w) => w['target'] == _selectedMuscleKey)
        .toList();
    final relevant = _exercises
        .where((e) => e['target'] == _selectedMuscleKey)
        .toList();
    final exercisesToShow = relevant.isNotEmpty
        ? relevant
        : _exercises.take(3).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFF9F0A).withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.fitness_center_rounded,
                size: 15,
                color: Color(0xFFFF9F0A),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'ZAPSAT ODCVIČENÝ TRÉNINK: ${(muscleName as String).toUpperCase()}',
                  style: const TextStyle(
                    color: Color(0xFFFF9F0A),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Text(
                'Série • Váha • Opakování',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Zadejte kolik sérií, opakování a jakou váhu jste pro tento sval odcvičili. Vše se automaticky spočítá do celkové tonáže tréninku a na sdílenou kartu.',
            style: TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 11,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),

          // Zobrazení již zapsaných sérií pro tento sval v relaci
          if (loggedForThis.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF34C759).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF34C759).withValues(alpha: 0.30),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 13,
                        color: Color(0xFF34C759),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'JIŽ ODCVIČENO PRO TENTO SVAL (${loggedForThis.length} CVIKŮ):',
                        style: const TextStyle(
                          color: Color(0xFF34C759),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...loggedForThis.map((w) {
                    final name =
                        (w['name'] as String?)?.split(' (').first ?? 'Cvik';
                    final s = w['loggedSets'] ?? 3;
                    final r = w['loggedReps'] ?? 10;
                    final wt = (w['loggedWeight'] as num?)?.toDouble() ?? 50.0;
                    final ton =
                        (w['loggedTonnage'] as num?)?.toDouble() ??
                        (s * r * wt);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '✓ $name ($s sérií × $r op.)',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${UnitPreferencesService.instance.formatWeight(wt.toDouble(), decimals: 0)}  ➜  ${UnitPreferencesService.instance.formatWeight(ton.toDouble(), decimals: 0)}',
                            style: const TextStyle(
                              color: Color(0xFFFFD60A),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],

          // Seznam doporučených cviků pro tento sval s tlačítkem zápisu
          Column(
            children: exercisesToShow.take(3).map((ex) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C2E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ex['name'] as String,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Doporučeno: 3–4 série × 8–10 op.',
                              style: const TextStyle(
                                color: Color(0xFF8E8E93),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _showLogExerciseSetSheet(ex),
                        icon: const Icon(Icons.add_rounded, size: 14),
                        label: const Text('Zadat váhu & série'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF9F0A),
                          foregroundColor: Colors.black,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAppleMuscleDetailsCard() {
    final details =
        _muscleDatabase[_selectedMuscleKey] ??
        {
          'name': 'Sval',
          'latin': 'Musculus',
          'function': 'Základní pohybová funkce',
          'utility': 'Biomechanická podpora kroku',
          'rehab': 'Strečink a masáž',
          'subMuscles': <Map<String, dynamic>>[],
        };
    final subMuscles =
        (details['subMuscles'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Name, Latin, Readiness Tag
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      details['name'] as String,
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details['latin'] as String,
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
              ValueListenableBuilder<int>(
                valueListenable: _fatigueRevisionNotifier,
                builder: (context, _, _) {
                  final liveFatigue = _muscleFatigue[_selectedMuscleKey] ?? 0.0;
                  final liveReadiness = (100.0 - liveFatigue).clamp(0.0, 100.0);
                  final Color liveStatusColor = liveReadiness >= 70.0
                      ? const Color(0xFF34C759)
                      : (liveReadiness >= 40.0
                            ? const Color(0xFFFF9500)
                            : const Color(0xFFFF3B30));
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: liveStatusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: liveStatusColor.withValues(alpha: 0.5),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      '${liveReadiness.toStringAsFixed(0)} % PŘIPRAVENO',
                      style: TextStyle(
                        color: liveStatusColor,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Running Biomechanics Callout (Function & Utility)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.shellBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.directions_run_rounded,
                      size: 15,
                      color: Color(0xFFFF5E3A),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'PŘÍNOS PRO BĚH & BIOMECHANIKU',
                      style: TextStyle(
                        color: Color(0xFFFF5E3A),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  details['utility'] as String? ??
                      details['function'] as String,
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ─── Interactive Sub-Muscles Inspector ─────────────────────────
          if (subMuscles.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'ANATOMICKÉ SOUČÁSTI SVALU',
                  style: TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                if (_selectedSubMuscleIndex != null)
                  CyraFocusableTap(
                    onTap: () => setState(() => _selectedSubMuscleIndex = null),
                    child: const Text(
                      'Zavřít detail',
                      style: TextStyle(
                        color: AppTheme.blueAccent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(subMuscles.length, (idx) {
                final sm = subMuscles[idx];
                final isSubSel = _selectedSubMuscleIndex == idx;
                return CyraFocusableTap(
                  onTap: () {
                    setState(() {
                      _selectedSubMuscleIndex = isSubSel ? null : idx;
                    });
                    HapticFeedback.selectionClick();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isSubSel
                          ? AppTheme.blueAccent.withValues(alpha: 0.12)
                          : AppTheme.shellBackground,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSubSel
                            ? AppTheme.blueAccent
                            : Colors.black.withValues(alpha: 0.08),
                        width: isSubSel ? 1.0 : 0.6,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSubSel) ...[
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 11,
                            color: AppTheme.blueAccent,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          sm['name'] as String,
                          style: TextStyle(
                            color: isSubSel
                                ? AppTheme.blueAccent
                                : AppTheme.shellText,
                            fontSize: 11,
                            fontWeight: isSubSel
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),

            // Expanded Sub-Muscle Card
            if (_selectedSubMuscleIndex != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.shellBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.blueAccent.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subMuscles[_selectedSubMuscleIndex!]['name'] as String,
                      style: const TextStyle(
                        color: AppTheme.blueAccent,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (subMuscles[_selectedSubMuscleIndex!]['origin'] !=
                        null) ...[
                      Text(
                        'Začátek (origo): ${subMuscles[_selectedSubMuscleIndex!]['origin']}',
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    if (subMuscles[_selectedSubMuscleIndex!]['insertion'] !=
                        null) ...[
                      Text(
                        'Úpon (insertio): ${subMuscles[_selectedSubMuscleIndex!]['insertion']}',
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    if (subMuscles[_selectedSubMuscleIndex!]['innervation'] !=
                        null) ...[
                      Text(
                        'Inervace: ${subMuscles[_selectedSubMuscleIndex!]['innervation']}',
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
          ],

          // ─── Pre-Workout Subjective Muscle Recovery & Readiness Setting ───
          ValueListenableBuilder<int>(
            valueListenable: _fatigueRevisionNotifier,
            builder: (context, _, _) {
              final liveFatigue = _muscleFatigue[_selectedMuscleKey] ?? 0.0;
              final readinessPct = (100.0 - liveFatigue).clamp(0.0, 100.0);
              final Color statusColor = readinessPct >= 70.0
                  ? const Color(0xFF34C759)
                  : (readinessPct >= 40.0
                        ? const Color(0xFFFF9500)
                        : const Color(0xFFFF3B30));
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.shellBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.30),
                    width: 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              readinessPct >= 70
                                  ? Icons.battery_charging_full_rounded
                                  : (readinessPct >= 40
                                        ? Icons.battery_alert_rounded
                                        : Icons.warning_amber_rounded),
                              size: 15,
                              color: statusColor,
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'PŘEDTRÉNINKOVÝ STAV SVALU',
                              style: TextStyle(
                                color: AppTheme.shellText,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: statusColor, width: 0.7),
                          ),
                          child: Text(
                            '${readinessPct.toStringAsFixed(0)} % STAV',
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Cítíte před tréninkem únavu, ztuhlost nebo nedokonalou regeneraci? Nastavte aktuální míru regenerace pro přesné doporučení zátěže.',
                      style: TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 4 Rychlá tlačítka pro okamžité nakliknutí stavu
                    Semantics(
                      role: SemanticsRole.radioGroup,
                      container: true,
                      explicitChildNodes: true,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildPreWorkoutStateChip(
                            label: '100% • Plně fit',
                            targetReadiness: 100.0,
                            currentReadiness: readinessPct,
                            activeColor: const Color(0xFF34C759),
                            icon: Icons.check_circle_outline_rounded,
                          ),
                          _buildPreWorkoutStateChip(
                            label: '80% • Mírná ztuhlost',
                            targetReadiness: 80.0,
                            currentReadiness: readinessPct,
                            activeColor: const Color(0xFFD97706),
                            icon: Icons.schedule_rounded,
                          ),
                          _buildPreWorkoutStateChip(
                            label: '50% • Znatelná únava',
                            targetReadiness: 50.0,
                            currentReadiness: readinessPct,
                            activeColor: const Color(0xFFFF9500),
                            icon: Icons.battery_3_bar_rounded,
                          ),
                          _buildPreWorkoutStateChip(
                            label: '25% • Bolest / DOMS',
                            targetReadiness: 25.0,
                            currentReadiness: readinessPct,
                            activeColor: const Color(0xFFFF3B30),
                            icon: Icons.healing_rounded,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Plynulý posuvník pro detailní nastavení
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 7,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 14,
                        ),
                        activeTrackColor: statusColor,
                        inactiveTrackColor: AppTheme.shellSurfaceAlt,
                        thumbColor: Colors.white,
                        overlayColor: statusColor.withValues(alpha: 0.2),
                      ),
                      child: Semantics(
                        label: 'Muscle readiness',
                        child: Slider(
                          semanticFormatterCallback: (double v) => v <= 1.0
                              ? '${(v * 100).round()}%'
                              : '${v.round()}%',
                          value: readinessPct,
                          min: 0.0,
                          max: 100.0,
                          divisions: 20,
                          onChanged: (val) {
                            _muscleFatigue[_selectedMuscleKey] = (100.0 - val)
                                .clamp(0.0, 100.0);
                            _cachedFatigueLoadLevels = null;
                            _fatigueRevisionNotifier.value++;
                            HapticFeedback.selectionClick();
                          },
                        ),
                      ),
                    ),

                    // Kontextové doporučení k tréninku
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.20),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            readinessPct >= 70
                                ? Icons.verified_rounded
                                : (readinessPct >= 40
                                      ? Icons.info_outline_rounded
                                      : Icons.report_problem_rounded),
                            size: 14,
                            color: statusColor,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              readinessPct >= 85
                                  ? 'Sval je 100% zregenerovaný a připravený na plnou intenzitu i těžké série.'
                                  : (readinessPct >= 65
                                        ? 'Sval vykazuje mírnou ztuhlost. Zařaďte 3–5 min dynamického rozcvičení.'
                                        : (readinessPct >= 40
                                              ? 'Sval není plně zregenerovaný. Doporučujeme snížit váhy o 20–30 %.'
                                              : 'Sval je výrazně přetížený / bolavý! Dnes vynechejte těžké série a zvolte regeneraci.')),
                              style: TextStyle(
                                color: AppTheme.shellText,
                                fontSize: 11,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),

          // Injury Prevention / Rehab
          if (details['rehab'] != null) ...[
            const Row(
              children: [
                Icon(
                  Icons.health_and_safety_rounded,
                  size: 14,
                  color: AppTheme.greenAccent,
                ),
                SizedBox(width: 6),
                Text(
                  'PREVENCE ZRANĚNÍ & REGENERACE',
                  style: TextStyle(
                    color: AppTheme.greenAccent,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              details['rehab'] as String,
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 12,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Quick Action to see exercises
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _activeTopTab = 1;
                  if (_selectedMuscleKey == 'quadriceps' ||
                      _selectedMuscleKey == 'calves') {
                    _selectedCategoryFilter = 'NOHY';
                  } else if (_selectedMuscleKey == 'hamstrings') {
                    _selectedCategoryFilter = 'ZADNÍ ŘETĚZEC';
                  } else if (_selectedMuscleKey == 'glutes') {
                    _selectedCategoryFilter = 'HÝŽDĚ';
                  } else if (_selectedMuscleKey == 'core') {
                    _selectedCategoryFilter = 'CORE';
                  } else if (_selectedMuscleKey == 'back') {
                    _selectedCategoryFilter = 'ZÁDA';
                  } else {
                    _selectedCategoryFilter = 'VŠECHNY';
                  }
                });
                HapticFeedback.selectionClick();
              },
              icon: const Icon(Icons.fitness_center_rounded, size: 16),
              label: const Text('Zobrazit posilovací cviky pro tento sval'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.blueAccent,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreWorkoutStateChip({
    required String label,
    required double targetReadiness,
    required double currentReadiness,
    required Color activeColor,
    required IconData icon,
  }) {
    final bool isSelected = (currentReadiness - targetReadiness).abs() <= 10.0;
    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        setState(() {
          _muscleFatigue[_selectedMuscleKey] = (100.0 - targetReadiness).clamp(
            0.0,
            100.0,
          );
        });
        HapticFeedback.mediumImpact();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.14)
              : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? activeColor
                : Colors.black.withValues(alpha: 0.08),
            width: isSelected ? 1.2 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? Icons.check_circle_rounded : icon,
              size: 12,
              color: isSelected ? activeColor : AppTheme.shellMuted,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? AppTheme.shellText : AppTheme.shellMuted,
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLogExerciseSetSheet(Map<String, dynamic> ex) =>
      _showEnhancedLogExerciseSetSheet(ex);

  Widget _buildNumberInputTile({
    required String title,
    required String value,
    required String unit,
    required VoidCallback? onDecrement,
    required VoidCallback? onIncrement,
  }) {
    return AccessibleStepperScope(
      label: title,
      valueText: '$value $unit'.trim(),
      onDecrease: onDecrement,
      onIncrease: onIncrement,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
              ),
            ),
            Text(
              unit,
              style: const TextStyle(color: AppTheme.shellMuted, fontSize: 9),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Semantics(
                  container: true,
                  button: true,
                  enabled: onDecrement != null,
                  label: 'Decrease {label}'.trWith({'label': title}),
                  onTap: onDecrement,
                  child: CyraFocusableTap(
                    exposeDisabledSemantics: true,
                    excludeSemantics: true,
                    onTap: onDecrement,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: AppTheme.shellSurfaceAlt.withValues(
                          alpha: onDecrement != null ? 1.0 : 0.5,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.remove_rounded,
                        color: AppTheme.shellText.withValues(
                          alpha: onDecrement != null ? 1.0 : 0.35,
                        ),
                        size: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  container: true,
                  button: true,
                  enabled: onIncrement != null,
                  label: 'Increase {label}'.trWith({'label': title}),
                  onTap: onIncrement,
                  child: CyraFocusableTap(
                    exposeDisabledSemantics: true,
                    excludeSemantics: true,
                    onTap: onIncrement,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: AppTheme.blueAccent.withValues(
                          alpha: onIncrement != null ? 1.0 : 0.4,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        color: Colors.white.withValues(
                          alpha: onIncrement != null ? 1.0 : 0.5,
                        ),
                        size: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════════
  // 🔍 ANATOMICKÝ VYHLEDÁVAČ & 3D HOTSPOT CARDS
  // ══════════════════════════════════════════════════════════════════════════════

  // ignore: unused_element
  Widget _buildAnatomicalSearchBar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFF5AC8FA).withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                color: Color(0xFF5AC8FA),
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _searchController,
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                  decoration: const InputDecoration(
                    labelText: 'Vyhledat sval, šlachu, vaz nebo syndrom',
                    hintText:
                        'Vyhledat sval, šlachu, vaz nebo syndrom (např. VMO, Achillovka, Soleus)...',
                    hintStyle: TextStyle(color: _textMuted, fontSize: 9.5),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                  ),
                  onChanged: (val) {
                    _searchDebounce?.cancel();
                    final trimmed = val.trim().toLowerCase();
                    if (trimmed.isEmpty) {
                      setState(() => _searchQuery = '');
                      return;
                    }
                    _searchDebounce = Timer(
                      const Duration(milliseconds: 180),
                      () {
                        if (!mounted) return;
                        setState(() => _searchQuery = trimmed);
                      },
                    );
                  },
                ),
              ),
              if (_searchQuery.isNotEmpty)
                Semantics(
                  container: true,
                  button: true,
                  label: 'Clear'.tr(),
                  child: InkWell(
                    onTap: () {
                      _searchDebounce?.cancel();
                      setState(() {
                        _searchController.clear();
                        _searchQuery = '';
                      });
                    },
                    child: const SizedBox(
                      width: 28,
                      height: 28,
                      child: Center(
                        child: Icon(
                          Icons.close_rounded,
                          color: _textMuted,
                          size: 14,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // Quick Anatomical Landmark Jump Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: [
                _buildQuickJumpChip('🎯 VMO (Koleno)', 'quadriceps', 0.0, 0.0),
                const SizedBox(width: 4),
                _buildQuickJumpChip('⚡ Achillovka', 'calves', math.pi, 0.0),
                const SizedBox(width: 4),
                _buildQuickJumpChip('🛡️ Transversus', 'core', 0.0, 0.0),
                const SizedBox(width: 4),
                _buildQuickJumpChip(
                  '🦵 Hamstringy',
                  'hamstrings',
                  math.pi,
                  0.0,
                ),
                const SizedBox(width: 4),
                _buildQuickJumpChip(
                  '🔄 Rotátory',
                  'shoulders',
                  math.pi * 0.8,
                  0.1,
                ),
                const SizedBox(width: 4),
                _buildQuickJumpChip('📐 Adduktory', 'adductors', 0.0, 0.0),
              ],
            ),
          ),
        ),

        // Search Autocomplete Results Dropdown
        if (_searchQuery.isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF0D1117).withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF5AC8FA).withValues(alpha: 0.4),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Builder(
              builder: (context) {
                final matches = _muscleDatabase.entries.where((e) {
                  final name = e.value['name']!.toString().toLowerCase();
                  final latin = e.value['latin']!.toString().toLowerCase();
                  final subMuscles =
                      (e.value['subMuscles'] as List<dynamic>?)
                          ?.map((s) => s['name'].toString().toLowerCase())
                          .join(' ') ??
                      '';
                  return name.contains(_searchQuery) ||
                      latin.contains(_searchQuery) ||
                      subMuscles.contains(_searchQuery);
                }).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.only(
                          left: 6,
                          right: 6,
                          bottom: 4,
                        ),
                        child: Text(
                          matches.isEmpty
                              ? 'Žádné svaly nenalezeny'
                              : 'Nalezeno svalů: ${matches.length}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    ...matches.map((e) {
                      return CyraFocusableTap(
                        useMaterialInk: true,
                        expand: true,
                        onTap: () {
                          setState(() {
                            _selectMuscle(e.key);
                            _searchQuery = '';
                            _searchController.clear();
                            _isIsolateMode = true;
                            _explodeFactor = 0.35;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 6,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.gps_fixed_rounded,
                                color: Color(0xFF5AC8FA),
                                size: 12,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${e.value['name']} (${e.value['latin']})',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Text(
                                'ZAOSTŘIT 3D',
                                style: TextStyle(
                                  color: Color(0xFF5AC8FA),
                                  fontSize: 7,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuickJumpChip(
    String label,
    String muscleKey,
    double yaw,
    double pitch,
  ) {
    final isSelected = _selectedMuscleKey == muscleKey;
    return Semantics(
      button: false,
      selected: isSelected,
      checked: isSelected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedMuscleKey = muscleKey;
            _rotationAngle = yaw;
            _rotationAngleX = pitch;
            _velocityAngle = 0.0;
            _velocityAngleX = 0.0;
            _isIsolateMode = true;
            _explodeFactor = 0.35;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF5AC8FA).withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isSelected ? const Color(0xFF5AC8FA) : Colors.white10,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? const Color(0xFF5AC8FA) : _textMuted,
              fontSize: 7.5,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildHotspotDetailsCard() {
    final hotspot = _anatomicalHotspots.firstWhere(
      (h) => h['id'] == _selectedHotspotId,
      orElse: () => _anatomicalHotspots.first,
    );
    final Color col = hotspot['color'] as Color;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: col.withValues(alpha: 0.5), width: 1.2),
        boxShadow: [
          BoxShadow(color: col.withValues(alpha: 0.1), blurRadius: 12),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(hotspot['icon'] as IconData, color: col, size: 16),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hotspot['title'] as String,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        hotspot['latin'] as String,
                        style: TextStyle(
                          color: col,
                          fontSize: 8,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Semantics(
                container: true,
                button: true,
                label: 'Close'.tr(),
                child: InkWell(
                  onTap: () {
                    setState(() => _selectedHotspotId = null);
                  },
                  child: const SizedBox(
                    width: 28,
                    height: 28,
                    child: Center(
                      child: Icon(
                        Icons.close_rounded,
                        color: _textMuted,
                        size: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hotspot['role'] as String,
            style: const TextStyle(
              color: _textWhite,
              fontSize: 9.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: col.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'KLÍČOVÝ ANATOMICKÝ BOD',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 6.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              CyraFocusableTap(
                useMaterialInk: true,
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  setState(() {
                    _selectedMuscleKey = hotspot['muscleKey'] as String;
                    _rotationAngle = (hotspot['yaw'] as num).toDouble();
                    _rotationAngleX = (hotspot['pitch'] as num).toDouble();
                    _isIsolateMode = true;
                    _explodeFactor = 0.35;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: col.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: col),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.threed_rotation_rounded, color: col, size: 10),
                      const SizedBox(width: 4),
                      Text(
                        'ZAOSTŘIT V 3D',
                        style: TextStyle(
                          color: col,
                          fontSize: 7.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _buildAnatomyCoreCard() {
    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      glow: const Color(0xFF5AC8FA).withValues(alpha: 0.12),
      child: Column(
        children: [
          // Gender Selector & Instructions
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'VIZUALIZACE ANATOMIE'.tr(),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(3),
                child: Semantics(
                  role: SemanticsRole.radioGroup,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    children: [
                      _buildGenderButton(true, 'MUŽ'),
                      const SizedBox(width: 4),
                      _buildGenderButton(false, 'ŽENA'),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Glowing custom painter frame with Yaw, Pitch and Zoom gestures
          GestureDetector(
            onScaleStart: _supportsEmbeddedModels
                ? null
                : (details) {
                    _baseScale = _cameraScale;
                    setState(() => _isRotating = true);
                  },
            onScaleUpdate: _supportsEmbeddedModels
                ? null
                : (details) {
                    if (details.pointerCount == 1) {
                      // Dragging rotates the model in 3D (Yaw and Pitch)
                      _rotationAngle += details.focalPointDelta.dx * 0.012;
                      _rotationAngleX += details.focalPointDelta.dy * 0.012;

                      // Keep Pitch bounded to avoid flipping upside down
                      _rotationAngleX = _rotationAngleX.clamp(
                        -math.pi / 2.5,
                        math.pi / 2.5,
                      );

                      // Keep Yaw bounded within 2*pi
                      if (_rotationAngle >= math.pi * 2) {
                        _rotationAngle -= math.pi * 2;
                      }
                      if (_rotationAngle < 0) _rotationAngle += math.pi * 2;
                    } else if (details.pointerCount == 2) {
                      // Pinching scales (zooms) the model
                      _cameraScale = (_baseScale * details.scale).clamp(
                        0.5,
                        2.2,
                      );
                    }
                    _cameraRevisionNotifier.value++;
                  },
            onScaleEnd: _supportsEmbeddedModels
                ? null
                : (details) {
                    setState(() {
                      _isRotating = false;
                      _velocityAngle =
                          details.velocity.pixelsPerSecond.dx * 0.000035;
                      _velocityAngleX =
                          details.velocity.pixelsPerSecond.dy * 0.000035;
                    });
                    _syncAnimationLoop();
                  },
            child: Container(
              height: 280,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white10),
              ),
              child: Stack(
                children: [
                  Positioned.fill(child: _buildModelViewer(height: 280)),

                  Positioned(
                    top: 52,
                    right: 8,
                    child: SinglePointerOrbitControls(
                      visualSize: 28,
                      minTargetSize: 44,
                      onRotateLeft: () => _adjustModelOrbit(dAzimuth: -16.0),
                      onRotateRight: () => _adjustModelOrbit(dAzimuth: 16.0),
                      onTiltUp: () => _adjustModelOrbit(dPolar: -11.5),
                      onTiltDown: () => _adjustModelOrbit(dPolar: 11.5),
                      onZoomIn: () => _adjustModelOrbit(dRadius: -15.0),
                      onZoomOut: () => _adjustModelOrbit(dRadius: 15.0),
                      onReset: () => _adjustModelOrbit(reset: true),
                    ),
                  ),

                  // Floating Reset Camera Button
                  if (_supportsEmbeddedModels ||
                      (_rotationAngle != 0.0 ||
                          _rotationAngleX != 0.0 ||
                          _cameraScale != 1.0 ||
                          _explodeFactor != 0.0))
                    Positioned(
                      top: 12,
                      right: 12,
                      child: CyraFocusableTap(
                        useMaterialInk: true,
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          setState(() {
                            _adjustModelOrbit(reset: true);
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _neonCyan.withValues(alpha: 0.6),
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.cameraswitch_rounded,
                                color: _neonCyan,
                                size: 10,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'RESET KAMERY'.tr(),
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // Camera Coordinate Overlays
                  Positioned(
                    top: 12,
                    left: 12,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _animationController,
                        _cameraRevisionNotifier,
                      ]),
                      builder: (context, child) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black45,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'YAW: ${(_rotationAngle * 180 / math.pi).toStringAsFixed(0)}°  PITCH: ${(_rotationAngleX * 180 / math.pi).toStringAsFixed(0)}°  ZOOM: ${(_cameraScale * 100).toStringAsFixed(0)}%',
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 7,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // Floating EMG Biofeedback Mini-HUD
                  Positioned(
                    bottom: 38,
                    left: 12,
                    child: AnimatedBuilder(
                      animation: _animationController,
                      builder: (context, child) {
                        final double fatigueVal =
                            _muscleFatigue[_selectedMuscleKey] ?? 0.0;
                        final double activeContraction =
                            _getActiveExerciseInfluence()[_selectedMuscleKey] ??
                            0.0;
                        final double emgRms =
                            (120.0 +
                            fatigueVal * 3.5 +
                            activeContraction * 420.0 +
                            (math.sin(_animationController.value * 30).abs() *
                                65.0));
                        final double mvcPct = ((emgRms / 650.0) * 100).clamp(
                          5.0,
                          99.0,
                        );

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _neonCyan.withValues(alpha: 0.35),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: _neonGreen,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: _neonGreen.withValues(alpha: 0.8),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'EMG: ${emgRms.toStringAsFixed(0)} µV  (${mvcPct.toStringAsFixed(0)}% MVC)',
                                style: const TextStyle(
                                  color: _neonCyan,
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w900,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  Positioned(
                    bottom: 12,
                    left: 12,
                    right: 12,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.pinch_rounded,
                                color: _neonCyan,
                                size: 10,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'DRAG ROTUJE (3D) • PINCH ZOOM • INERCIE'.tr(),
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_isRotating)
                          Text(
                            '360° SKEN...'.tr(),
                            style: TextStyle(
                              color: _neonCyan,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Futuristic Camera Preset HUD & Auto-rotation Panel
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.01),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: Column(
              children: [
                // Medical View Toggles Row (Hotspots, Striations, Goniometer, Nerves, Vascular, Force Vectors, CT Slice, Chains)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildTogglePill('📍 HOTSPOTY', _showHotspots, () {
                        setState(() => _showHotspots = !_showHotspots);
                      }),
                      const SizedBox(width: 4),
                      _buildTogglePill('🧬 VLÁKNA', _showMuscleStriations, () {
                        setState(
                          () => _showMuscleStriations = !_showMuscleStriations,
                        );
                      }),
                      const SizedBox(width: 4),
                      _buildTogglePill('📐 ÚHLY', _showGoniometer, () {
                        setState(() => _showGoniometer = !_showGoniometer);
                      }),
                      const SizedBox(width: 4),
                      _buildTogglePill('⚡ NERVY', _showNerves, () {
                        setState(() => _showNerves = !_showNerves);
                      }),
                      const SizedBox(width: 4),
                      _buildTogglePill('🩸 TEPNY', _showVascular, () {
                        setState(() => _showVascular = !_showVascular);
                      }),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🏹 VEKTORY SÍLY',
                        _showForceVectors,
                        () {
                          setState(
                            () => _showForceVectors = !_showForceVectors,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🔬 TOMOGRAFIE CT',
                        _showCrossSectionSlice,
                        () {
                          setState(
                            () => _showCrossSectionSlice =
                                !_showCrossSectionSlice,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🔗 SVALOVÉ ŘETĚZCE',
                        _showCoContractionChains,
                        () {
                          setState(
                            () => _showCoContractionChains =
                                !_showCoContractionChains,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill('🩻 RENTGEN (X-RAY)', _showXRayMode, () {
                        setState(() => _showXRayMode = !_showXRayMode);
                      }),
                      const SizedBox(width: 4),
                      _buildTogglePill('🎯 ROZSAH ROM', _showRomArcs, () {
                        setState(() => _showRomArcs = !_showRomArcs);
                      }),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '⚡ TRIGGER POINTY',
                        _showTriggerPoints,
                        () {
                          setState(
                            () => _showTriggerPoints = !_showTriggerPoints,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🌐 FASCIÁLNÍ MERIDIÁNY',
                        _selectedFascialSling != null,
                        () {
                          setState(() {
                            if (_selectedFascialSling == null) {
                              _selectedFascialSling = 'SBL';
                            } else {
                              _selectedFascialSling = null;
                            }
                          });
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🦴 CHRUPAVKA & SYNOVIE',
                        _showCartilageSynovia,
                        () {
                          setState(
                            () =>
                                _showCartilageSynovia = !_showCartilageSynovia,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '👣 PEDOBAROGRAFIE',
                        _showPedobarography,
                        () {
                          setState(
                            () => _showPedobarography = !_showPedobarography,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🫁 DÝCHÁNÍ & PLÍCE',
                        _showPulmonaryMesh,
                        () {
                          setState(
                            () => _showPulmonaryMesh = !_showPulmonaryMesh,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🟢 LYMFA & EDÉM',
                        _showLymphaticSystem,
                        () {
                          setState(
                            () => _showLymphaticSystem = !_showLymphaticSystem,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🔥 TERMOVIZE (IR)',
                        _showThermalCamera,
                        () {
                          setState(
                            () => _showThermalCamera = !_showThermalCamera,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '⚠️ KINEMATICKÉ CHYBY',
                        _showKinematicErrors,
                        () {
                          setState(
                            () => _showKinematicErrors = !_showKinematicErrors,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '❤️ SRDCE & EKG',
                        _showCardiacHemodynamics,
                        () {
                          setState(
                            () => _showCardiacHemodynamics =
                                !_showCardiacHemodynamics,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧪 LAKTÁT & ACIDÓZA',
                        _showLactateAcidosis,
                        () {
                          setState(
                            () => _showLactateAcidosis = !_showLactateAcidosis,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '📡 ULTRAZVUK (USG)',
                        _showUltrasoundSonography,
                        () {
                          setState(
                            () => _showUltrasoundSonography =
                                !_showUltrasoundSonography,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '⚡ MOTORICKÉ JEDNOTKY',
                        _showMotorUnitRecruitment,
                        () {
                          setState(
                            () => _showMotorUnitRecruitment =
                                !_showMotorUnitRecruitment,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧬 VAZY & LIGAMENTA',
                        _showLigaments,
                        () {
                          setState(() => _showLigaments = !_showLigaments);
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '💧 HYDRATACE & MINERÁLY',
                        _showHydrationElectrolytes,
                        () {
                          setState(
                            () => _showHydrationElectrolytes =
                                !_showHydrationElectrolytes,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧬 ŠLACHY & KOLAGEN',
                        _showTendonElasticity,
                        () {
                          setState(
                            () =>
                                _showTendonElasticity = !_showTendonElasticity,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧠 PROPRIOCEPCE & REFLEXY',
                        _showProprioceptionSpindles,
                        () {
                          setState(
                            () => _showProprioceptionSpindles =
                                !_showProprioceptionSpindles,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '⚡ GLYKOGEN & ATP/PCr',
                        _showGlycogenEnergy,
                        () {
                          setState(
                            () => _showGlycogenEnergy = !_showGlycogenEnergy,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧠 KORTIKÁLNÍ DRIVE',
                        _showCorticalDrive,
                        () {
                          setState(
                            () => _showCorticalDrive = !_showCorticalDrive,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🔋 MITOCHONDRIE & OXIDACE',
                        _showMitochondriaOxidation,
                        () {
                          setState(
                            () => _showMitochondriaOxidation =
                                !_showMitochondriaOxidation,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🩻 MEZIOBRATLOVÉ PLOTÉNKY',
                        _showSpineDiscPressure,
                        () {
                          setState(
                            () => _showSpineDiscPressure =
                                !_showSpineDiscPressure,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🛡️ NITROBŘIŠNÍ TLAK (IAP)',
                        _showIntraAbdominalPressure,
                        () {
                          setState(
                            () => _showIntraAbdominalPressure =
                                !_showIntraAbdominalPressure,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🩸 ANGIOGENEZE & KAPILÁRY',
                        _showMicrovascularAngiogenesis,
                        () {
                          setState(
                            () => _showMicrovascularAngiogenesis =
                                !_showMicrovascularAngiogenesis,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '⚡ SYNAPSE & ACETYLCHOLIN',
                        _showSynapticACh,
                        () {
                          setState(() => _showSynapticACh = !_showSynapticACh);
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧬 TITIN & PASIVNÍ ELASTICITA',
                        _showTitinPassiveElasticity,
                        () {
                          setState(
                            () => _showTitinPassiveElasticity =
                                !_showTitinPassiveElasticity,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🌊 INTERSTICIÁLNÍ TEKUTINA',
                        _showInterstitialFluid,
                        () {
                          setState(
                            () => _showInterstitialFluid =
                                !_showInterstitialFluid,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🦴 TRABEKULÁRNÍ KOST & REMODELACE',
                        _showTrabecularBoneRemodeling,
                        () {
                          setState(
                            () => _showTrabecularBoneRemodeling =
                                !_showTrabecularBoneRemodeling,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '⚡ VÁPNÍK & RYR1/SERCA',
                        _showCalciumRyR1SERCA,
                        () {
                          setState(
                            () =>
                                _showCalciumRyR1SERCA = !_showCalciumRyR1SERCA,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧬 SATELITNÍ BUŇKY & mTORC1',
                        _showSatelliteCellsmTOR,
                        () {
                          setState(
                            () => _showSatelliteCellsmTOR =
                                !_showSatelliteCellsmTOR,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧠 LIQVOR & KRANIOSAKRÁLNÍ',
                        _showCerebrospinalFluid,
                        () {
                          setState(
                            () => _showCerebrospinalFluid =
                                !_showCerebrospinalFluid,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧴 HYALURONAN & LUBRIKACE FASCIÍ',
                        _showFascialHyaluronan,
                        () {
                          setState(
                            () => _showFascialHyaluronan =
                                !_showFascialHyaluronan,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧬 EPIGENETIKA & HISTONY',
                        _showEpigeneticsHistones,
                        () {
                          setState(
                            () => _showEpigeneticsHistones =
                                !_showEpigeneticsHistones,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🕸️ PERINEURONÁLNÍ SÍTĚ (PNN)',
                        _showPerineuronalNets,
                        () {
                          setState(
                            () =>
                                _showPerineuronalNets = !_showPerineuronalNets,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🗺️ DERMATOMY & MYOTOMY',
                        _showDermatomesMyotomes,
                        () {
                          setState(
                            () => _showDermatomesMyotomes =
                                !_showDermatomesMyotomes,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🩸 OXYMETRIE SmO2 / NIRS',
                        _showSmO2Nirs,
                        () {
                          setState(() => _showSmO2Nirs = !_showSmO2Nirs);
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '⚖️ TĚŽIŠTĚ TĚLA (CoM)',
                        _showCenterOfMass,
                        () {
                          setState(
                            () => _showCenterOfMass = !_showCenterOfMass,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🔊 AKUSTICKÁ AMG',
                        _showAcousticAMG,
                        () {
                          setState(() => _showAcousticAMG = !_showAcousticAMG);
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🩹 KINESIOTAPING',
                        _showKinesiotaping,
                        () {
                          setState(
                            () => _showKinesiotaping = !_showKinesiotaping,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '♻️ AUTOFÁGIE & LYZOSOMY',
                        _showAutophagyLysosomes,
                        () {
                          setState(
                            () => _showAutophagyLysosomes =
                                !_showAutophagyLysosomes,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🕸️ ECM & INTEGRINY',
                        _showEcmIntegrins,
                        () {
                          setState(
                            () => _showEcmIntegrins = !_showEcmIntegrins,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '📉 MDF ELEKTROMYOGRAFICKÁ ÚNAVA',
                        _showMdfEmgFatigue,
                        () {
                          setState(
                            () => _showMdfEmgFatigue = !_showMdfEmgFatigue,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🧬 KOLAGENNÍ CROSS-LINKING & LOX',
                        _showCollagenCrosslinkingLox,
                        () {
                          setState(
                            () => _showCollagenCrosslinkingLox =
                                !_showCollagenCrosslinkingLox,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '⚡ KREATINOVÝ TRANSPORTÉR SLC6A8',
                        _showCreatineTransporterSlc6a8,
                        () {
                          setState(
                            () => _showCreatineTransporterSlc6a8 =
                                !_showCreatineTransporterSlc6a8,
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      _buildTogglePill(
                        '🔥 IRISIN & MYOKINY FNDC5',
                        _showIrisinMyokinesFndc5,
                        () {
                          setState(
                            () => _showIrisinMyokinesFndc5 =
                                !_showIrisinMyokinesFndc5,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildPresetPill('🫀 KARDIOPULMONÁLNÍ', () {
                        setState(() {
                          _resetAllLayers();
                          _showCardiacHemodynamics = true;
                          _showPulmonaryMesh = true;
                          _showVascular = true;
                          _showLactateAcidosis = true;
                          _showIrisinMyokinesFndc5 = true;
                        });
                      }),
                      const SizedBox(width: 4),
                      _buildPresetPill('🧠 NEUROMOTORICKÝ', () {
                        setState(() {
                          _resetAllLayers();
                          _showCorticalDrive = true;
                          _showNerves = true;
                          _showMotorUnitRecruitment = true;
                          _showSynapticACh = true;
                          _showPerineuronalNets = true;
                          _showDermatomesMyotomes = true;
                          _showMdfEmgFatigue = true;
                        });
                      }),
                      const SizedBox(width: 4),
                      _buildPresetPill('🦴 ORTOPEDIE & KLOUBY', () {
                        setState(() {
                          _resetAllLayers();
                          _showCartilageSynovia = true;
                          _showLigaments = true;
                          _showSpineDiscPressure = true;
                          _showTrabecularBoneRemodeling = true;
                          _showKinematicErrors = true;
                          _showCollagenCrosslinkingLox = true;
                        });
                      }),
                      const SizedBox(width: 4),
                      _buildPresetPill('🧬 MOLEKULÁRNÍ BIOHACKING', () {
                        setState(() {
                          _resetAllLayers();
                          _showTitinPassiveElasticity = true;
                          _showCalciumRyR1SERCA = true;
                          _showSatelliteCellsmTOR = true;
                          _showGlycogenEnergy = true;
                          _showEpigeneticsHistones = true;
                          _showSmO2Nirs = true;
                          _showAutophagyLysosomes = true;
                          _showCreatineTransporterSlc6a8 = true;
                        });
                      }),
                      const SizedBox(width: 4),
                      _buildPresetPill('🔄 RESET VRSTEV', () {
                        setState(() => _resetAllLayers());
                      }, isReset: true),
                    ],
                  ),
                ),
                if (_selectedFascialSling != null) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Semantics(
                      role: SemanticsRole.radioGroup,
                      container: true,
                      explicitChildNodes: true,
                      child: Row(
                        children: [
                          _buildFascialSlingPill(
                            'SBL',
                            'SBL: Zadní povrchová linie',
                            const Color(0xFF5AC8FA),
                          ),
                          const SizedBox(width: 4),
                          _buildFascialSlingPill(
                            'SFL',
                            'SFL: Přední povrchová linie',
                            const Color(0xFFFFD700),
                          ),
                          const SizedBox(width: 4),
                          _buildFascialSlingPill(
                            'LL',
                            'LL: Laterální linie',
                            const Color(0xFFFF2A85),
                          ),
                          const SizedBox(width: 4),
                          _buildFascialSlingPill(
                            'SPL',
                            'SPL: Spirálová linie',
                            const Color(0xFFBD00FF),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const Divider(color: Colors.white10, height: 16),

                // Muscle Contraction Kinematics Mode Row
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SVALOVÁ KONTRAKCE & NAPĚTÍ:',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Semantics(
                        role: SemanticsRole.radioGroup,
                        container: true,
                        explicitChildNodes: true,
                        child: Row(
                          children: [
                            _buildContractionModeButton(0, 'AUTO'),
                            const SizedBox(width: 4),
                            _buildContractionModeButton(1, 'KONCENTRICKÁ'),
                            const SizedBox(width: 4),
                            _buildContractionModeButton(2, 'EXCENTRICKÁ'),
                            const SizedBox(width: 4),
                            _buildContractionModeButton(3, 'IZOMETRICKÁ'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (_contractionMode > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.flash_on_rounded,
                        color: _neonGold,
                        size: 12,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SliderTheme(
                          data: SliderThemeData(
                            activeTrackColor: _neonGold,
                            inactiveTrackColor: Colors.white12,
                            thumbColor: _neonGold,
                            trackHeight: 2.0,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 5,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 10,
                            ),
                          ),
                          child: ValueListenableBuilder<int>(
                            valueListenable: _anatomyParamsNotifier,
                            builder: (context, _, _) => Semantics(
                              label: 'Contraction intensity',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    v <= 1.0
                                    ? '${(v * 100).round()}%'
                                    : '${v.round()}%',
                                value: _contractionIntensity,
                                min: 0.1,
                                max: 1.0,
                                onChanged: (val) {
                                  _contractionIntensity = val;
                                  _anatomyParamsNotifier.value++;
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ValueListenableBuilder<int>(
                        valueListenable: _anatomyParamsNotifier,
                        builder: (context, _, _) => Text(
                          'INTENZITA: ${(_contractionIntensity * 100).toStringAsFixed(0)}% MVC',
                          style: const TextStyle(
                            color: _neonGold,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),

                if (_showCrossSectionSlice) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.line_weight_rounded,
                        color: Color(0xFF5AC8FA),
                        size: 12,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SliderTheme(
                          data: SliderThemeData(
                            activeTrackColor: const Color(0xFF5AC8FA),
                            inactiveTrackColor: Colors.white12,
                            thumbColor: const Color(0xFF5AC8FA),
                            trackHeight: 2.0,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 5,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 10,
                            ),
                          ),
                          child: ValueListenableBuilder<int>(
                            valueListenable: _anatomyParamsNotifier,
                            builder: (context, _, _) => Semantics(
                              label: 'Cross-section slice height',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    v == v.roundToDouble()
                                    ? '${v.round()}'
                                    : v.toStringAsFixed(1),
                                value: _slicePlaneHeight,
                                min: -0.95,
                                max: 1.25,
                                onChanged: (val) {
                                  _slicePlaneHeight = val;
                                  _anatomyParamsNotifier.value++;
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF5AC8FA,
                          ).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF5AC8FA)),
                        ),
                        child: ValueListenableBuilder<int>(
                          valueListenable: _anatomyParamsNotifier,
                          builder: (context, _, _) => Text(
                            'CT VÝŠKA ŘEZU: ${(_slicePlaneHeight * 100).toStringAsFixed(0)} cm',
                            style: const TextStyle(
                              color: Color(0xFF5AC8FA),
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],

                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PŘEDVOLBY KAMERY:',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildPresetButton('ZEPŘEDU', 0.0, 0.0),
                          const SizedBox(width: 5),
                          _buildPresetButton('ZEZADU', math.pi, 0.0),
                          const SizedBox(width: 5),
                          _buildPresetButton('Z BOKU', math.pi / 2, 0.0),
                          const SizedBox(width: 5),
                          _buildPresetButton('SHORA', 0.0, math.pi / 2.5),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.zoom_in_rounded,
                      color: _neonCyan,
                      size: 12,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SliderTheme(
                        data: SliderThemeData(
                          activeTrackColor: _neonCyan,
                          inactiveTrackColor: Colors.white12,
                          thumbColor: _neonCyan,
                          trackHeight: 2.0,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 10,
                          ),
                        ),
                        child: ValueListenableBuilder<int>(
                          valueListenable: _cameraRevisionNotifier,
                          builder: (context, _, _) => Semantics(
                            label: 'Camera zoom scale',
                            child: Slider(
                              semanticFormatterCallback: (double v) =>
                                  v == v.roundToDouble()
                                  ? '${v.round()}'
                                  : v.toStringAsFixed(1),
                              value: _cameraScale,
                              min: 0.5,
                              max: 2.2,
                              onChanged: (val) {
                                _cameraScale = val;
                                _cameraRevisionNotifier.value++;
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    ValueListenableBuilder<int>(
                      valueListenable: _cameraRevisionNotifier,
                      builder: (context, _, _) => Text(
                        'ZOOM: ${(_cameraScale * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          color: _neonCyan,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // Explode factor slider
                Row(
                  children: [
                    const Icon(Icons.hub_rounded, color: _neonPurple, size: 12),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SliderTheme(
                        data: SliderThemeData(
                          activeTrackColor: _neonPurple,
                          inactiveTrackColor: Colors.white12,
                          thumbColor: _neonPurple,
                          trackHeight: 2.0,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 10,
                          ),
                        ),
                        child: ValueListenableBuilder<int>(
                          valueListenable: _anatomyParamsNotifier,
                          builder: (context, _, _) => Semantics(
                            label: 'Exploded anatomy view',
                            child: Slider(
                              semanticFormatterCallback: (double v) => v <= 1.0
                                  ? '${(v * 100).round()}%'
                                  : '${v.round()}%',
                              value: _explodeFactor,
                              min: 0.0,
                              max: 1.0,
                              onChanged: (val) {
                                _explodeFactor = val;
                                _anatomyParamsNotifier.value++;
                              },
                              onChangeEnd: (_) {
                                if (mounted) setState(() {});
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ValueListenableBuilder<int>(
                      valueListenable: _anatomyParamsNotifier,
                      builder: (context, _, _) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _explodeFactor > 0.0
                              ? _neonPurple.withValues(alpha: 0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _explodeFactor > 0.0
                                ? _neonPurple
                                : Colors.white10,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.auto_awesome_mosaic_rounded,
                              color: _neonPurple,
                              size: 10,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _explodeFactor > 0.0
                                  ? 'ROZKLAD: ${(_explodeFactor * 100).toStringAsFixed(0)}%'
                                  : 'MEDICÍNSKÁ ROZBORKA',
                              style: TextStyle(
                                color: _explodeFactor > 0.0
                                    ? Colors.white
                                    : _textMuted,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // Surgical Muscle Peeling (Odklopení vrstvy) Slider
                Row(
                  children: [
                    const Icon(
                      Icons.content_cut_rounded,
                      color: Color(0xFFFF2A85),
                      size: 12,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SliderTheme(
                        data: SliderThemeData(
                          activeTrackColor: const Color(0xFFFF2A85),
                          inactiveTrackColor: Colors.white12,
                          thumbColor: const Color(0xFFFF2A85),
                          trackHeight: 2.0,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 10,
                          ),
                        ),
                        child: ValueListenableBuilder<int>(
                          valueListenable: _anatomyParamsNotifier,
                          builder: (context, _, _) => Semantics(
                            label: 'Layer peel factor',
                            child: Slider(
                              semanticFormatterCallback: (double v) => v <= 1.0
                                  ? '${(v * 100).round()}%'
                                  : '${v.round()}%',
                              value: _peelFactor,
                              min: 0.0,
                              max: 1.0,
                              onChanged: (val) {
                                _peelFactor = val;
                                _anatomyParamsNotifier.value++;
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ValueListenableBuilder<int>(
                      valueListenable: _anatomyParamsNotifier,
                      builder: (context, _, _) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _peelFactor > 0.0
                              ? const Color(0xFFFF2A85).withValues(alpha: 0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _peelFactor > 0.0
                                ? const Color(0xFFFF2A85)
                                : Colors.white10,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.layers_clear_rounded,
                              color: Color(0xFFFF2A85),
                              size: 10,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _peelFactor > 0.0
                                  ? 'ODKLOPENO: ${(_peelFactor * 100).toStringAsFixed(0)}%'
                                  : 'PITEVNÍ ODKLOPENÍ',
                              style: TextStyle(
                                color: _peelFactor > 0.0
                                    ? Colors.white
                                    : _textMuted,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    // Cinematic orbit button
                    CyraFocusableTap(
                      useMaterialInk: true,
                      toggled: _cinematicOrbit,
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        setState(() {
                          _cinematicOrbit = !_cinematicOrbit;
                        });
                        _syncAnimationLoop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _cinematicOrbit
                              ? _neonCyan.withValues(alpha: 0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _cinematicOrbit ? _neonCyan : Colors.white10,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _cinematicOrbit
                                  ? Icons.circle_notifications_rounded
                                  : Icons.play_circle_outline_rounded,
                              color: _cinematicOrbit ? _neonCyan : _textMuted,
                              size: 10,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'FILMOVÝ ORBIT',
                              style: TextStyle(
                                color: _cinematicOrbit
                                    ? Colors.white
                                    : _textMuted,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.unfold_more_rounded,
                      color: _neonPurple,
                      size: 12,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SliderTheme(
                        data: SliderThemeData(
                          activeTrackColor: _neonPurple,
                          inactiveTrackColor: Colors.white12,
                          thumbColor: _neonPurple,
                          trackHeight: 2.0,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 10,
                          ),
                        ),
                        child: ValueListenableBuilder<int>(
                          valueListenable: _anatomyParamsNotifier,
                          builder: (context, _, _) => Semantics(
                            label: 'Exploded anatomy factor',
                            child: Slider(
                              semanticFormatterCallback: (double v) => v <= 1.0
                                  ? '${(v * 100).round()}%'
                                  : '${v.round()}%',
                              value: _explodeFactor,
                              min: 0.0,
                              max: 1.0,
                              onChanged: (val) {
                                _explodeFactor = val;
                                _anatomyParamsNotifier.value++;
                              },
                              onChangeEnd: (_) {
                                if (mounted) setState(() {});
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ValueListenableBuilder<int>(
                      valueListenable: _anatomyParamsNotifier,
                      builder: (context, _, _) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _explodeFactor > 0.0
                              ? _neonPurple.withValues(alpha: 0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _explodeFactor > 0.0
                                ? _neonPurple
                                : Colors.white10,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.auto_awesome_mosaic_rounded,
                              color: _neonPurple,
                              size: 10,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _explodeFactor > 0.0
                                  ? 'ROZKLAD: ${(_explodeFactor * 100).toStringAsFixed(0)}%'
                                  : 'MEDICÍNSKÁ ROZBORKA',
                              style: TextStyle(
                                color: _explodeFactor > 0.0
                                    ? Colors.white
                                    : _textMuted,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Anatomical Layer Filtering Row & Isolate Button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Semantics(
                          role: SemanticsRole.radioGroup,
                          container: true,
                          explicitChildNodes: true,
                          child: Row(
                            children: [
                              _buildLayerFilterButton(0, 'VŠECHNY VRSTVY'),
                              const SizedBox(width: 4),
                              _buildLayerFilterButton(1, 'POVRCHOVÉ'),
                              const SizedBox(width: 4),
                              _buildLayerFilterButton(2, 'HLUBOKÉ'),
                              const SizedBox(width: 4),
                              _buildLayerFilterButton(3, 'ŠLACHY & VAZY'),
                              const SizedBox(width: 4),
                              _buildLayerFilterButton(4, 'SKELET'),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Isolate button
                    CyraFocusableTap(
                      selected: _isIsolateMode,
                      onTap: () {
                        setState(() {
                          _isIsolateMode = !_isIsolateMode;
                          if (_isIsolateMode) {
                            _explodeFactor = 0.35;
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _isIsolateMode
                              ? _neonGold.withValues(alpha: 0.2)
                              : Colors.white.withValues(alpha: 0.02),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _isIsolateMode ? _neonGold : Colors.white10,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isIsolateMode
                                  ? Icons.filter_center_focus_rounded
                                  : Icons.crop_free_rounded,
                              color: _isIsolateMode ? _neonGold : _textMuted,
                              size: 11,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _isIsolateMode ? 'IZOLOVÁNO' : 'IZOLOVAT SVAL',
                              style: TextStyle(
                                color: _isIsolateMode
                                    ? Colors.white
                                    : _textMuted,
                                fontSize: 7.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Horizontal muscle quick tap-selectors
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: _muscleDatabase.keys.map((key) {
                  final isSelected = _selectedMuscleKey == key;
                  final fatigue = _muscleFatigue[key] ?? 0.0;
                  final czName = _muscleDatabase[key]!['name']!
                      .split(' (')
                      .first;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: Semantics(
                      button: false,
                      selected: isSelected,
                      checked: isSelected,
                      inMutuallyExclusiveGroup: true,
                      child: InkWell(
                        onTap: () => _selectMuscle(key),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? _neonCyan.withValues(alpha: 0.15)
                                : Colors.white.withValues(alpha: 0.02),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? _neonCyan
                                  : (fatigue > 50.0
                                        ? _neonPink.withValues(alpha: 0.5)
                                        : Colors.white10),
                            ),
                          ),
                          child: Row(
                            children: [
                              if (fatigue > 0) ...[
                                Icon(
                                  Icons.flash_on_rounded,
                                  color: fatigue > 50.0 ? _neonPink : _neonGold,
                                  size: 10,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                czName,
                                style: TextStyle(
                                  color: isSelected ? Colors.white : _textMuted,
                                  fontSize: 9,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          if (_showCrossSectionSlice) ...[
            const SizedBox(height: 14),
            _buildCrossSectionAnatomyCard(),
          ],
          if (_showCoContractionChains) ...[
            const SizedBox(height: 14),
            _buildCoContractionMatrixCard(),
          ],
          if (_showTriggerPoints) ...[
            const SizedBox(height: 14),
            _buildTriggerPointCard(),
          ],
          if (_showCartilageSynovia) ...[
            const SizedBox(height: 14),
            _buildCartilageHealthCard(),
          ],
          if (_showPedobarography) ...[
            const SizedBox(height: 14),
            _buildPedobarographyCard(),
          ],
          if (_showPulmonaryMesh) ...[
            const SizedBox(height: 14),
            _buildPulmonaryVentilationCard(),
          ],
          if (_showLymphaticSystem) ...[
            const SizedBox(height: 14),
            _buildLymphaticSystemCard(),
          ],
          if (_showThermalCamera) ...[
            const SizedBox(height: 14),
            _buildThermalAnalysisCard(),
          ],
          if (_showKinematicErrors) ...[
            const SizedBox(height: 14),
            _buildKinematicErrorCorrectionCard(),
          ],
          if (_showCardiacHemodynamics) ...[
            const SizedBox(height: 14),
            _buildCardiacHemodynamicsCard(),
          ],
          if (_showLactateAcidosis) ...[
            const SizedBox(height: 14),
            _buildLactateAcidosisCard(),
          ],
          if (_showUltrasoundSonography) ...[
            const SizedBox(height: 14),
            _buildUltrasoundSonographyCard(),
          ],
          if (_showMotorUnitRecruitment) ...[
            const SizedBox(height: 14),
            _buildMotorUnitRecruitmentCard(),
          ],
          if (_showLigaments) ...[
            const SizedBox(height: 14),
            _buildLigamentousStabilityCard(),
          ],
          if (_showHydrationElectrolytes) ...[
            const SizedBox(height: 14),
            _buildHydrationElectrolytesCard(),
          ],
          if (_showTendonElasticity) ...[
            const SizedBox(height: 14),
            _buildTendonElasticityCard(),
          ],
          if (_showProprioceptionSpindles) ...[
            const SizedBox(height: 14),
            _buildProprioceptionSpindlesCard(),
          ],
          if (_showGlycogenEnergy) ...[
            const SizedBox(height: 14),
            _buildGlycogenEnergyCard(),
          ],
          if (_showCorticalDrive) ...[
            const SizedBox(height: 14),
            _buildCorticalDriveCard(),
          ],
          if (_showMitochondriaOxidation) ...[
            const SizedBox(height: 14),
            _buildMitochondriaOxidationCard(),
          ],
          if (_showSpineDiscPressure) ...[
            const SizedBox(height: 14),
            _buildSpineDiscPressureCard(),
          ],
          if (_showIntraAbdominalPressure) ...[
            const SizedBox(height: 14),
            _buildIntraAbdominalPressureCard(),
          ],
          if (_showMicrovascularAngiogenesis) ...[
            const SizedBox(height: 14),
            _buildMicrovascularAngiogenesisCard(),
          ],
          if (_showSynapticACh) ...[
            const SizedBox(height: 14),
            _buildSynapticAChCard(),
          ],
          if (_showTitinPassiveElasticity) ...[
            const SizedBox(height: 14),
            _buildTitinPassiveElasticityCard(),
          ],
          if (_showInterstitialFluid) ...[
            const SizedBox(height: 14),
            _buildInterstitialFluidCard(),
          ],
          if (_showTrabecularBoneRemodeling) ...[
            const SizedBox(height: 14),
            _buildTrabecularBoneRemodelingCard(),
          ],
          if (_showCalciumRyR1SERCA) ...[
            const SizedBox(height: 14),
            _buildCalciumRyR1SERCACard(),
          ],
          if (_showSatelliteCellsmTOR) ...[
            const SizedBox(height: 14),
            _buildSatelliteCellsmTORCard(),
          ],
          if (_showCerebrospinalFluid) ...[
            const SizedBox(height: 14),
            _buildCerebrospinalFluidCard(),
          ],
          if (_showFascialHyaluronan) ...[
            const SizedBox(height: 14),
            _buildFascialHyaluronanCard(),
          ],
          if (_showEpigeneticsHistones) ...[
            const SizedBox(height: 14),
            _buildEpigeneticsHistonesCard(),
          ],
          if (_showPerineuronalNets) ...[
            const SizedBox(height: 14),
            _buildPerineuronalNetsCard(),
          ],
          if (_showDermatomesMyotomes) ...[
            const SizedBox(height: 14),
            _buildDermatomesMyotomesCard(),
          ],
          if (_showSmO2Nirs) ...[
            const SizedBox(height: 14),
            _buildSmO2NirsCard(),
          ],
          if (_showCenterOfMass) ...[
            const SizedBox(height: 14),
            _buildCenterOfMassCard(),
          ],
          if (_showAcousticAMG) ...[
            const SizedBox(height: 14),
            _buildAcousticAMGCard(),
          ],
          if (_showKinesiotaping) ...[
            const SizedBox(height: 14),
            _buildKinesiotapingCard(),
          ],
          if (_showAutophagyLysosomes) ...[
            const SizedBox(height: 14),
            _buildAutophagyLysosomesCard(),
          ],
          if (_showEcmIntegrins) ...[
            const SizedBox(height: 14),
            _buildEcmIntegrinsCard(),
          ],
          if (_showMdfEmgFatigue) ...[
            const SizedBox(height: 14),
            _buildMdfEmgFatigueCard(),
          ],
          if (_showCollagenCrosslinkingLox) ...[
            const SizedBox(height: 14),
            _buildCollagenCrosslinkingLoxCard(),
          ],
          if (_showCreatineTransporterSlc6a8) ...[
            const SizedBox(height: 14),
            _buildCreatineTransporterSlc6a8Card(),
          ],
          if (_showIrisinMyokinesFndc5) ...[
            const SizedBox(height: 14),
            _buildIrisinMyokinesFndc5Card(),
          ],
        ],
      ),
    );
  }

  Widget _buildFascialSlingPill(String code, String name, Color color) {
    final active = _selectedFascialSling == code;
    return CyraFocusableTap(
      selected: active,
      inMutuallyExclusiveGroup: true,
      onTap: () => setState(() => _selectedFascialSling = active ? null : code),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active
              ? color.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? color : Colors.white10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.polyline_rounded,
              color: active ? color : _textMuted,
              size: 10,
            ),
            const SizedBox(width: 4),
            Text(
              name,
              style: TextStyle(
                color: active ? Colors.white : _textMuted,
                fontSize: 8,
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGenderButton(bool isMale, String label) {
    final active = _isMale == isMale;
    return CyraFocusableTap(
      selected: active,
      inMutuallyExclusiveGroup: true,
      onTap: () => setState(() {
        _isMale = isMale;
        _isModelLoaded = false;
        _webViewController = null;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _neonCyan.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : _textMuted,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildContractionModeButton(int mode, String label) {
    final active = _contractionMode == mode;
    Color btnColor = _neonCyan;
    if (mode == 1) btnColor = const Color(0xFFFF5252);
    if (mode == 2) btnColor = const Color(0xFF448AFF);
    if (mode == 3) btnColor = _neonGold;

    return CyraFocusableTap(
      selected: active,
      inMutuallyExclusiveGroup: true,
      onTap: () => setState(() => _contractionMode = mode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: active
              ? btnColor.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: active ? btnColor : Colors.white10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : _textMuted,
            fontSize: 7,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildTogglePill(String label, bool active, VoidCallback onTap) {
    return CyraFocusableTap(
      selected: active,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFF5AC8FA).withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: active ? const Color(0xFF5AC8FA) : Colors.white10,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : _textMuted,
            fontSize: 7,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  void _resetAllLayers() {
    _showHotspots = false;
    _showMuscleStriations = false;
    _showGoniometer = false;
    _showNerves = false;
    _showVascular = false;
    _showForceVectors = false;
    _showCrossSectionSlice = false;
    _showCoContractionChains = false;
    _showXRayMode = false;
    _showRomArcs = false;
    _showTriggerPoints = false;
    _selectedFascialSling = null;
    _showCartilageSynovia = false;
    _showPedobarography = false;
    _showPulmonaryMesh = false;
    _showLymphaticSystem = false;
    _showThermalCamera = false;
    _showKinematicErrors = false;
    _showCardiacHemodynamics = false;
    _showLactateAcidosis = false;
    _showUltrasoundSonography = false;
    _showMotorUnitRecruitment = false;
    _showLigaments = false;
    _showHydrationElectrolytes = false;
    _showTendonElasticity = false;
    _showProprioceptionSpindles = false;
    _showGlycogenEnergy = false;
    _showCorticalDrive = false;
    _showMitochondriaOxidation = false;
    _showSpineDiscPressure = false;
    _showIntraAbdominalPressure = false;
    _showMicrovascularAngiogenesis = false;
    _showSynapticACh = false;
    _showTitinPassiveElasticity = false;
    _showInterstitialFluid = false;
    _showTrabecularBoneRemodeling = false;
    _showCalciumRyR1SERCA = false;
    _showSatelliteCellsmTOR = false;
    _showCerebrospinalFluid = false;
    _showFascialHyaluronan = false;
    _showEpigeneticsHistones = false;
    _showPerineuronalNets = false;
    _showDermatomesMyotomes = false;
    _showSmO2Nirs = false;
    _showCenterOfMass = false;
    _showAcousticAMG = false;
    _showKinesiotaping = false;
    _showAutophagyLysosomes = false;
    _showEcmIntegrins = false;
    _showMdfEmgFatigue = false;
    _showCollagenCrosslinkingLox = false;
    _showCreatineTransporterSlc6a8 = false;
    _showIrisinMyokinesFndc5 = false;
  }

  Widget _buildPresetPill(
    String label,
    VoidCallback onTap, {
    bool isReset = false,
  }) {
    return CyraFocusableTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isReset
              ? Colors.redAccent.withValues(alpha: 0.12)
              : const Color(0xFF5AC8FA).withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: isReset
                ? Colors.redAccent.withValues(alpha: 0.4)
                : const Color(0xFF5AC8FA).withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isReset ? const Color(0xFFFF5252) : const Color(0xFF5AC8FA),
            fontSize: 7.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildPresetButton(String label, double yaw, double pitch) {
    return CyraFocusableTap(
      onTap: () {
        setState(() {
          _rotationAngle = yaw;
          _rotationAngleX = pitch;
          _velocityAngle = 0.0;
          _velocityAngleX = 0.0;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 7,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildLayerFilterButton(int layerIndex, String label) {
    final active = _selectedLayerMode == layerIndex;
    return CyraFocusableTap(
      selected: active,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        setState(() {
          _selectedLayerMode = layerIndex;
          if (layerIndex == 0) {
            _explodeFactor = 0.0;
          } else if (layerIndex == 1) {
            _explodeFactor = 0.15;
          } else if (layerIndex == 2) {
            _explodeFactor = 0.45;
          } else if (layerIndex == 3) {
            _explodeFactor = 0.75;
          } else if (layerIndex == 4) {
            _explodeFactor = 0.95;
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active
              ? _neonPurple.withValues(alpha: 0.2)
              : Colors.white.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: active ? _neonPurple : Colors.white10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : _textMuted,
            fontSize: 7,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildDetailTabButton(int index, String label) {
    final active = _activeDetailTab == index;
    return CyraFocusableTap(
      useMaterialInk: true,
      semanticRole: SemanticsRole.tab,
      selected: active,
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _activeDetailTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? _neonCyan.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? _neonCyan : Colors.white10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : _textMuted,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildMuscleDetailsCard() {
    final details = _muscleDatabase[_selectedMuscleKey]!;
    final fatigue = _muscleFatigue[_selectedMuscleKey] ?? 0.0;

    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      glow: _neonPurple.withValues(alpha: 0.12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      details['name']!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          details['latin']!,
                          style: const TextStyle(
                            color: _neonCyan,
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        const SizedBox(width: 8),
                        CyraFocusableTap(
                          useMaterialInk: true,
                          borderRadius: BorderRadius.circular(4),
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '🔊 Latinská výslovnost: ${details['latin']!} • Lékařský fonetický standard',
                                ),
                                backgroundColor: _neonCyan,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _neonCyan.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: _neonCyan.withValues(alpha: 0.4),
                                width: 0.6,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.volume_up_rounded,
                                  color: _neonCyan,
                                  size: 9,
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'AUDIO'.tr(),
                                  style: TextStyle(
                                    color: _neonCyan,
                                    fontSize: 6.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (fatigue > 0.0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: fatigue > 50.0
                        ? _neonPink.withValues(alpha: 0.15)
                        : _neonGold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: fatigue > 50.0 ? _neonPink : _neonGold,
                    ),
                  ),
                  child: Text(
                    'ZATÍŽENÍ: ${fatigue.toStringAsFixed(0)}%',
                    style: TextStyle(
                      color: fatigue > 50.0 ? _neonPink : _neonGold,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const Divider(color: Colors.white10, height: 20),

          // Detail Sub-Tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildDetailTabButton(0, 'ZÁKLAD'),
                const SizedBox(width: 4),
                _buildDetailTabButton(1, 'ANATOMIE'),
                const SizedBox(width: 4),
                _buildDetailTabButton(2, 'REHAB'),
                const SizedBox(width: 4),
                _buildDetailTabButton(3, 'BIOMECH'),
                const SizedBox(width: 4),
                _buildDetailTabButton(4, 'MYGROWTH'),
                const SizedBox(width: 4),
                _buildDetailTabButton(5, 'HISTOLOGIE'),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Render Tab Contents
          if (_activeDetailTab == 0) ...[
            _buildInfoSubsection(
              'Hlavní biomechanická funkce svalu:',
              details['function']!,
            ),
            const SizedBox(height: 12),
            _buildInfoSubsection(
              'Využití a význam pro běžce:',
              details['utility']!,
            ),
            const SizedBox(height: 12),
            _buildInfoSubsection(
              'Základní doporučená regenerace:',
              details['rehab']!,
            ),
          ] else if (_activeDetailTab == 1) ...[
            const Text(
              'AKADEMICKÉ ČLENĚNÍ & SVALOVÁ ANATOMIE (KLEPNUTÍM ZAOSTŘÍTE):',
              style: TextStyle(
                color: _neonCyan,
                fontSize: 8,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),
            ...((details['subMuscles'] as List<dynamic>?)?.map((sub) {
                  final isSubSelected = _selectedSubMuscleName == sub['name']!;
                  return CyraFocusableTap(
                    useMaterialInk: true,
                    expand: true,
                    selected: isSubSelected,
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      setState(() {
                        if (isSubSelected) {
                          _selectedSubMuscleName = '';
                          _explodeFactor = 0.0;
                        } else {
                          _selectedSubMuscleName = sub['name']!;
                          // Snap camera to front
                          _rotationAngle = 0.0;
                          _rotationAngleX = 0.0;
                          _velocityAngle = 0.0;
                          _velocityAngleX = 0.0;
                          _explodeFactor = 0.45;
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isSubSelected
                            ? _neonCyan.withValues(alpha: 0.08)
                            : Colors.white.withValues(alpha: 0.02),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSubSelected ? _neonCyan : Colors.white10,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                sub['name']!,
                                style: TextStyle(
                                  color: isSubSelected
                                      ? _neonCyan
                                      : Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (isSubSelected)
                                const Icon(
                                  Icons.gps_fixed_rounded,
                                  color: _neonCyan,
                                  size: 12,
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _buildSubMuscleInfo(
                                  'ZAČÁTEK (ORIGIN):',
                                  sub['origin']!,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildSubMuscleInfo(
                                  'ÚPON (INSERTION):',
                                  sub['insertion']!,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          _buildSubMuscleInfo(
                            'INERVACE:'.tr(),
                            sub['innervation']!,
                          ),
                        ],
                      ),
                    ),
                  );
                }) ??
                [
                  const Text(
                    'Žádné sub-svaly v databázi.',
                    style: TextStyle(color: _textMuted, fontSize: 10),
                  ),
                ]),
          ] else if (_activeDetailTab == 2) ...[
            const Text(
              'KLINICKÉ BĚŽECKÉ SYNDROMY & REHABILITAČNÍ PROTOKOLY:',
              style: TextStyle(
                color: _neonPink,
                fontSize: 8,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),
            ...((details['syndromes'] as List<dynamic>?)?.map((syn) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _neonPink.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _neonPink.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.healing_rounded,
                              color: _neonPink,
                              size: 14,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                syn['title']!,
                                style: const TextStyle(
                                  color: _neonPink,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Symptomy: ${syn['symptoms']!}',
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 10,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black38,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('💪', style: TextStyle(fontSize: 12)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'REHABILITACE / PREVENCE:'.tr(),
                                      style: TextStyle(
                                        color: _neonGreen,
                                        fontSize: 7.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      syn['rehab']!,
                                      style: const TextStyle(
                                        color: _textWhite,
                                        fontSize: 9.5,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        // Rehabilitation Integration Button
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _neonGreen.withValues(alpha: 0.12),
                            foregroundColor: _neonGreen,
                            side: const BorderSide(
                              color: _neonGreen,
                              width: 0.8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            minimumSize: const Size.fromHeight(28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () {
                            // Find matching exercise for the rehab
                            Map<String, dynamic>? matchingEx;
                            for (final ex in _exercises) {
                              if (ex['target'] == _selectedMuscleKey) {
                                matchingEx = ex;
                                break;
                              }
                            }

                            if (matchingEx != null) {
                              _addExerciseToSession(matchingEx);
                              // Reduce some fatigue as a rehabilitation factor
                              setState(() {
                                _muscleFatigue[_selectedMuscleKey] =
                                    (_muscleFatigue[_selectedMuscleKey]! - 12.0)
                                        .clamp(0.0, 100.0);
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '🍀 Rehabilitační cvik "${matchingEx['name']}" přidán! Svalové napětí kleslo.',
                                  ),
                                  backgroundColor: const Color(0xFF34C759),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.add_task_rounded, size: 12),
                          label: const Text(
                            'Přidat kompenzační rehabilitaci do Gymu',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }) ??
                [
                  const Text(
                    'Žádné klinické syndromy v databázi.',
                    style: TextStyle(color: _textMuted, fontSize: 10),
                  ),
                ]),
          ] else if (_activeDetailTab == 3) ...[
            _buildGaitAndOrthopedicsPanel(),
          ] else if (_activeDetailTab == 4) ...[
            _buildMyGrowthAcademyPanel(),
          ] else if (_activeDetailTab == 5) ...[
            _buildHistologyAndMicrostructurePanel(
              details['microstructure'] as Map<String, dynamic>? ?? {},
            ),
          ],

          const SizedBox(height: 16),
          const Text(
            'MYOELEKTRICKÁ AKTIVITA (EMG KANÁL):',
            style: TextStyle(
              color: _textMuted,
              fontSize: 8,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          EmgOscilloscope(
            muscleKey: _selectedMuscleKey,
            fatigue: fatigue,
            contraction:
                _getActiveExerciseInfluence()[_selectedMuscleKey] ?? 0.0,
          ),
        ],
      ),
    );
  }

  Widget _buildSubMuscleInfo(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _textMuted,
            fontSize: 6.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(color: _textWhite, fontSize: 9, height: 1.3),
        ),
      ],
    );
  }

  List<GymRoutineTemplate> _liveGymRoutines = const [];
  MuscleFatigueSnapshot? _liveGymFatigue;
  List<ScannedGymWorkout> _liveGymHistory = const [];
  Map<String, List<WorkoutSet>> _previousSetsByExerciseName = const {};
  Map<String, ExercisePersonalRecord> _prByExerciseName = const {};
  String _exerciseSearchQuery = '';
  String _selectedEquipmentFilter = 'VŠE';
  bool _sortExercisesByReadiness = false;
  final TextEditingController _exerciseSearchController =
      TextEditingController();
  AtlasVisualStyle _atlasVisualStyle = AtlasVisualStyle.photorealisticFibers;

  Map<String, double> _buildLiveFatigueLoadLevels() {
    if (_cachedFatigueLoadLevels != null &&
        identical(_fatigueLoadLevelsSource, _liveGymFatigue) &&
        identical(_fatigueLoadLevelsBaseSource, _muscleFatigue)) {
      return _cachedFatigueLoadLevels!;
    }
    final merged = Map<String, double>.from(_muscleFatigue);
    final live = _liveGymFatigue;
    if (live == null) {
      _fatigueLoadLevelsSource = live;
      _fatigueLoadLevelsBaseSource = _muscleFatigue;
      _cachedFatigueLoadLevels = merged;
      return merged;
    }

    void mergeKey(String key, double val01) {
      final pct = (val01 * 100.0).clamp(0.0, 100.0);
      if (pct > (merged[key] ?? 0.0)) {
        merged[key] = pct;
      }
    }

    live.fatigueByMuscle.forEach((group, val) {
      switch (group) {
        case MuscleGroup.quadriceps:
          mergeKey('quadriceps', val);
        case MuscleGroup.hamstrings:
          mergeKey('hamstrings', val);
        case MuscleGroup.glutes:
          mergeKey('glutes', val);
        case MuscleGroup.calves:
          mergeKey('calves', val);
        case MuscleGroup.chest:
          mergeKey('chest', val);
        case MuscleGroup.back:
        case MuscleGroup.lats:
        case MuscleGroup.lowerBack:
          mergeKey('back', val);
        case MuscleGroup.shoulders:
        case MuscleGroup.frontDelts:
        case MuscleGroup.sideDelts:
        case MuscleGroup.rearDelts:
          mergeKey('shoulders', val);
        case MuscleGroup.biceps:
        case MuscleGroup.triceps:
        case MuscleGroup.forearms:
          mergeKey('arms', val);
        case MuscleGroup.absCore:
          mergeKey('core', val);
        case MuscleGroup.traps:
          mergeKey('neck', val);
      }
    });
    _fatigueLoadLevelsSource = live;
    _fatigueLoadLevelsBaseSource = _muscleFatigue;
    _cachedFatigueLoadLevels = merged;
    return merged;
  }

  Widget _buildAtlasVisualStyleChip() {
    final String label;
    final IconData icon;
    switch (_atlasVisualStyle) {
      case AtlasVisualStyle.photorealisticFibers:
        label = 'Vlákna';
        icon = Icons.texture_rounded;
      case AtlasVisualStyle.fatigueHeatmap:
        label = 'Únava';
        icon = Icons.local_fire_department_rounded;
      case AtlasVisualStyle.workoutTarget:
        label = 'Cílení';
        icon = Icons.radar_rounded;
    }

    return CyraFocusableTap(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          final nextIdx =
              (_atlasVisualStyle.index + 1) % AtlasVisualStyle.values.length;
          _atlasVisualStyle = AtlasVisualStyle.values[nextIdx];
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: const Color(0xFF111111)),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF111111),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadLiveGymContext() async {
    final routinesFuture = GymWorkoutService.instance.getRoutines();
    final historyFuture = GymWorkoutService.instance.getWorkoutHistory();
    final sessionsFuture = TrainingService()
        .getAllTrainingSessions()
        .catchError((_) => const <TrainingSession>[]);
    await Future.wait([routinesFuture, historyFuture, sessionsFuture]);
    final routines = await routinesFuture;
    final history = await historyFuture;
    final sessions = await sessionsFuture;
    final fatigue = await GymWorkoutService.instance.computeMuscleFatigue(
      runningSessions: sessions,
      historyOverride: history,
    );

    final prevSetsMap = <String, List<WorkoutSet>>{};
    final prMap = <String, ExercisePersonalRecord>{};

    for (final workout in history) {
      for (final ex in workout.exercises) {
        final fullKey = ex.name.trim().toLowerCase();
        final shortKey = ex.name.split(' (').first.trim().toLowerCase();
        final czechKey = (ex.czechName ?? '').trim().toLowerCase();
        final keys = <String>{
          if (fullKey.isNotEmpty) fullKey,
          if (shortKey.isNotEmpty) shortKey,
          if (czechKey.isNotEmpty) czechKey,
        };

        if (ex.sets.isNotEmpty) {
          for (final k in keys) {
            prevSetsMap.putIfAbsent(k, () => ex.sets);
          }
        }

        double maxW = 0.0;
        for (final s in ex.sets) {
          if (s.isCompleted && !s.isWarmup && s.effectiveWeightKg > maxW) {
            maxW = s.effectiveWeightKg;
          }
        }
        final best1RM = ex.bestEstimated1RM;
        if (best1RM > 0 || maxW > 0) {
          for (final k in keys) {
            final existing = prMap[k];
            if (existing == null ||
                best1RM > existing.bestEstimated1RM ||
                maxW > existing.maxWeightKg) {
              prMap[k] = ExercisePersonalRecord(
                exerciseName: ex.displayName,
                maxWeightKg: existing != null
                    ? math.max(existing.maxWeightKg, maxW)
                    : maxW,
                bestEstimated1RM: existing != null
                    ? math.max(existing.bestEstimated1RM, best1RM)
                    : best1RM,
                maxSessionVolumeKg: existing != null
                    ? math.max(existing.maxSessionVolumeKg, ex.totalVolumeKg)
                    : ex.totalVolumeKg,
                achievedAt: workout.timestamp,
              );
            }
          }
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _liveGymRoutines = routines;
      _liveGymFatigue = fatigue;
      _liveGymHistory = history;
      _previousSetsByExerciseName = prevSetsMap;
      _prByExerciseName = prMap;
    });
  }

  Future<void> _openLiveGymLogger({
    GymRoutineTemplate? routine,
    ScannedGymWorkout? initialWorkout,
  }) async {
    HapticFeedback.mediumImpact();
    final saved = await Navigator.of(context).push<bool>(
      cyraPageRoute(
        routeName: '/live_gym_workout_screen',
        title: 'Live Gym Workout',
        builder: (_) => LiveGymWorkoutScreen(
          routine: routine,
          initialWorkout: initialWorkout,
        ),
      ),
    );
    if (saved == true && mounted) {
      await _loadLiveGymContext();
    }
  }

  Widget _buildAtlasFatigueLegendBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: AccessibleMultiSeriesLegend(
        swatchMode: AccessibleLegendSwatchMode.glyph,
        alignment: WrapAlignment.spaceBetween,
        spacing: 10,
        textStyle: const TextStyle(
          color: AppTheme.shellMuted,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
        entries: [
          AccessibleLegendEntry(
            label: 'Čerstvý',
            style: AccessibleChartSeriesStyle.forIndex(
              0,
              color: const Color(0xFF8E8E93),
            ),
          ),
          AccessibleLegendEntry(
            label: 'Aktivní',
            style: AccessibleChartSeriesStyle.forIndex(
              1,
              color: const Color(0xFFFB923C),
            ),
          ),
          AccessibleLegendEntry(
            label: 'Zatížený',
            style: AccessibleChartSeriesStyle.forIndex(
              2,
              color: const Color(0xFFEF4444),
            ),
          ),
          AccessibleLegendEntry(
            label: 'Těžký DOMS',
            style: AccessibleChartSeriesStyle.forIndex(
              3,
              color: const Color(0xFFDC2626),
            ),
          ),
        ],
      ),
    );
  }
}
