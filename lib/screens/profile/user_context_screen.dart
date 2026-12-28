import 'package:flutter/material.dart';
import '../../models/user_profile.dart';
import '../../models/user_context.dart';
import '../../localization/app_strings.dart';
import '../../utils/numeric_form_validators.dart';
import '../../widgets/cyra/cyra_focus_visibility_scope.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/semantic_heading.dart';

class UserContextScreen extends StatefulWidget {
  const UserContextScreen({super.key});

  @override
  State<UserContextScreen> createState() => _UserContextScreenState();
}

class _UserContextScreenState extends State<UserContextScreen>
    with SingleTickerProviderStateMixin {
  final UserProfileService _profileService = UserProfileService();
  late TabController _tabController;
  UserProfile? _profile;
  bool _isLoading = true;
  bool _isSaving = false;

  // Local state variables for UserContext fields
  // == Tab 1: Lifestyle & Schedule ==
  String _chronotype = 'neutral';
  String _shiftWorkPattern = 'none';
  int _numberOfKids = 0;
  int _workStressScore = 5;
  int _dailyCommuteMinutes = 30;
  String _preferredTrainingTime = 'afternoon';
  int _weekendFlexibility = 5;
  String _doubleSessionTolerance = 'medium';
  int _earlyWakeUpWillingness = 5;
  String _workPeakPeriods = '';
  String _travelFrequency = 'low';
  bool _frequentJetlag = false;
  List<int> _specificWorkDays = [1, 2, 3, 4, 5];
  List<int> _specificFamilyDays = [6, 7];
  List<int> _mandatoryRestDays = [];
  double _carCommuteHours = 2.0;
  double _flightCommuteHours = 0.0;
  int _badSleepDaysPerWeek = 1;

  // Controllers & FocusNodes for validated numeric fields (756b6ce8)
  final TextEditingController _kidsController = TextEditingController(
    text: '0',
  );
  final TextEditingController _commuteController = TextEditingController(
    text: '30',
  );
  final TextEditingController _badSleepController = TextEditingController(
    text: '1',
  );
  final TextEditingController _carHoursController = TextEditingController(
    text: '2.0',
  );
  final TextEditingController _flightHoursController = TextEditingController(
    text: '0.0',
  );
  final TextEditingController _residenceAltController = TextEditingController(
    text: '100',
  );
  final TextEditingController _raceAltController = TextEditingController(
    text: '100',
  );
  final FocusNode _kidsFocus = FocusNode();
  final FocusNode _commuteFocus = FocusNode();
  final FocusNode _badSleepFocus = FocusNode();
  final FocusNode _carHoursFocus = FocusNode();
  final FocusNode _flightHoursFocus = FocusNode();
  final FocusNode _residenceAltFocus = FocusNode();
  final FocusNode _raceAltFocus = FocusNode();
  final Map<String, String?> _numericErrors = <String, String?>{};

  // == Tab 2: Terrain & Environment ==
  bool _gymAvailability = false;
  bool _trackAvailability = false;
  bool _hillsAvailability = false;
  bool _treadmillAccess = false;
  bool _safeRoutesNearby = true;
  String _seasonalAllergies = 'none';
  int _heatSensitivity = 5;
  int _coldSensitivity = 5;
  int _residenceAltitude = 100;
  int _raceAltitude = 100;
  String _surfacePreference = 'road';
  String _trailTechnicalLevel = 'none';
  int _asphaltTolerance = 5;
  int _volumeTolerance = 5;
  int _sprintTolerance = 5;
  int _downhillTolerance = 5;
  int _strengthTolerance = 5;
  int _raceInRainReadiness = 5;
  int _raceInHeatReadiness = 5;
  int _raceInWindReadiness = 5;

  // == Tab 3: Prehab & Injury History ==
  String _injuryAnkle = 'none';
  String _injuryKnee = 'none';
  String _injuryHamstring = 'none';
  String _injuryAchilles = 'none';
  String _injuryBack = 'none';
  String _injuryHip = 'none';
  int _mobilityWillingness = 5;
  int _gymAversion = 5;
  int _logDataWillingness = 5;
  int _writeNotesWillingness = 5;
  int _wearSensorWillingness = 5;
  int _testWillingness = 5;
  int _raceFrequentlyWillingness = 5;
  int _raceRarelyWillingness = 5;
  int _crossTrainWillingness = 5;

  // == Tab 4: Diet & Physiology ==
  String _caffeineSensitivity = 'medium';
  String _giSensitivity = 'medium';
  String _menstrualTracking = 'na';
  String _hormonalContext = '';
  String _weightTrend = 'stable';
  bool _redSRiskHistory = false;
  String _bloodPressureContext = '';
  bool _asthmaContext = false;
  String _medicationContext = '';
  bool _vegetarianDiet = false;
  bool _veganDiet = false;
  bool _religiousFasting = false;
  int _overeatingSusceptibility = 3;
  int _undereatingSusceptibility = 3;

  // == Tab 5: Coaching & Mindset ==
  List<String> _favoriteWorkouts = ['intervals', 'longrun'];
  List<String> _dislikedWorkouts = [];
  String _racePsychology = 'process';
  int _needExternalControl = 5;
  int _motivationPerformance = 5;
  int _motivationHealth = 5;
  int _motivationSocial = 5;
  int _motivationAesthetic = 5;
  int _motivationRoutine = 5;
  int _monotonyTolerance = 5;
  int _varietyNeed = 5;
  String _reactionToPraise = 'motivated';
  String _reactionToPressure = 'neutral';
  String _reactionToFailure = 'analytical';
  String _historyUnfinishedPlans = 'none';
  String _reasonStoppingPlans = 'none';
  String _bestTrainingBlock = '';
  String _worstTrainingBlock = '';
  String _whatWorkedBefore = '';
  String _whatDidNotWorkBefore = '';
  String _seasonalGoalA = '';
  String _seasonalGoalB = '';
  String _seasonalGoalC = '';
  String _healthVsPerformance = 'balanced';
  String _homeEquipmentConstraints = '';
  String _preferredLanguage = 'cs';
  String _coachingTone = 'supportive';
  String _instructionLength = 'medium';
  String _expertiseMode = 'simple';
  int _visualAidsNeed = 5;
  int _audioCoachingNeed = 5;
  int _accountabilityNeed = 5;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await _profileService.getProfile();
      final contextData = profile.context;

      setState(() {
        _profile = profile;

        // == Tab 1 ==
        _chronotype = contextData.chronotype;
        _shiftWorkPattern = contextData.shiftWorkPattern;
        _numberOfKids = contextData.numberOfKids;
        _workStressScore = contextData.workStressScore;
        _dailyCommuteMinutes = contextData.dailyCommuteMinutes;
        _preferredTrainingTime = contextData.preferredTrainingTime;
        _weekendFlexibility = contextData.weekendFlexibility;
        _doubleSessionTolerance = contextData.doubleSessionTolerance;
        _earlyWakeUpWillingness = contextData.earlyWakeUpWillingness;
        _workPeakPeriods = contextData.workPeakPeriods;
        _travelFrequency = contextData.travelFrequency;
        _frequentJetlag = contextData.frequentJetlag;
        _specificWorkDays = List<int>.from(contextData.specificWorkDays);
        _specificFamilyDays = List<int>.from(contextData.specificFamilyDays);
        _mandatoryRestDays = List<int>.from(contextData.mandatoryRestDays);
        _carCommuteHours = contextData.carCommuteHours;
        _flightCommuteHours = contextData.flightCommuteHours;
        _badSleepDaysPerWeek = contextData.badSleepDaysPerWeek;

        // == Tab 2 ==
        _gymAvailability = contextData.gymAvailability;
        _trackAvailability = contextData.trackAvailability;
        _hillsAvailability = contextData.hillsAvailability;
        _treadmillAccess = contextData.treadmillAccess;
        _safeRoutesNearby = contextData.safeRoutesNearby;
        _seasonalAllergies = contextData.seasonalAllergies;
        _heatSensitivity = contextData.heatSensitivity;
        _coldSensitivity = contextData.coldSensitivity;
        _residenceAltitude = contextData.residenceAltitude;
        _raceAltitude = contextData.raceAltitude;
        _kidsController.text = '$_numberOfKids';
        _commuteController.text = '$_dailyCommuteMinutes';
        _badSleepController.text = '$_badSleepDaysPerWeek';
        _carHoursController.text = '$_carCommuteHours';
        _flightHoursController.text = '$_flightCommuteHours';
        _residenceAltController.text = '$_residenceAltitude';
        _raceAltController.text = '$_raceAltitude';
        _surfacePreference = contextData.surfacePreference;
        _trailTechnicalLevel = contextData.trailTechnicalLevel;
        _asphaltTolerance = contextData.asphaltTolerance;
        _volumeTolerance = contextData.volumeTolerance;
        _sprintTolerance = contextData.sprintTolerance;
        _downhillTolerance = contextData.downhillTolerance;
        _strengthTolerance = contextData.strengthTolerance;
        _raceInRainReadiness = contextData.raceInRainReadiness;
        _raceInHeatReadiness = contextData.raceInHeatReadiness;
        _raceInWindReadiness = contextData.raceInWindReadiness;

        // == Tab 3 ==
        _injuryAnkle = contextData.injuryAnkle;
        _injuryKnee = contextData.injuryKnee;
        _injuryHamstring = contextData.injuryHamstring;
        _injuryAchilles = contextData.injuryAchilles;
        _injuryBack = contextData.injuryBack;
        _injuryHip = contextData.injuryHip;
        _mobilityWillingness = contextData.mobilityWillingness;
        _gymAversion = contextData.gymAversion;
        _logDataWillingness = contextData.logDataWillingness;
        _writeNotesWillingness = contextData.writeNotesWillingness;
        _wearSensorWillingness = contextData.wearSensorWillingness;
        _testWillingness = contextData.testWillingness;
        _raceFrequentlyWillingness = contextData.raceFrequentlyWillingness;
        _raceRarelyWillingness = contextData.raceRarelyWillingness;
        _crossTrainWillingness = contextData.crossTrainWillingness;

        // == Tab 4 ==
        _caffeineSensitivity = contextData.caffeineSensitivity;
        _giSensitivity = contextData.giSensitivity;
        _menstrualTracking = contextData.menstrualTracking;
        _hormonalContext = contextData.hormonalContext;
        _weightTrend = contextData.weightTrend;
        _redSRiskHistory = contextData.redSRiskHistory;
        _bloodPressureContext = contextData.bloodPressureContext;
        _asthmaContext = contextData.asthmaContext;
        _medicationContext = contextData.medicationContext;
        _vegetarianDiet = contextData.vegetarianDiet;
        _veganDiet = contextData.veganDiet;
        _religiousFasting = contextData.religiousFasting;
        _overeatingSusceptibility = contextData.overeatingSusceptibility;
        _undereatingSusceptibility = contextData.undereatingSusceptibility;

        // == Tab 5 ==
        _favoriteWorkouts = List<String>.from(contextData.favoriteWorkouts);
        _dislikedWorkouts = List<String>.from(contextData.dislikedWorkouts);
        _racePsychology = contextData.racePsychology;
        _needExternalControl = contextData.needExternalControl;
        _motivationPerformance = contextData.motivationPerformance;
        _motivationHealth = contextData.motivationHealth;
        _motivationSocial = contextData.motivationSocial;
        _motivationAesthetic = contextData.motivationAesthetic;
        _motivationRoutine = contextData.motivationRoutine;
        _monotonyTolerance = contextData.monotonyTolerance;
        _varietyNeed = contextData.varietyNeed;
        _reactionToPraise = contextData.reactionToPraise;
        _reactionToPressure = contextData.reactionToPressure;
        _reactionToFailure = contextData.reactionToFailure;
        _historyUnfinishedPlans = contextData.historyUnfinishedPlans;
        _reasonStoppingPlans = contextData.reasonStoppingPlans;
        _bestTrainingBlock = contextData.bestTrainingBlock;
        _worstTrainingBlock = contextData.worstTrainingBlock;
        _whatWorkedBefore = contextData.whatWorkedBefore;
        _whatDidNotWorkBefore = contextData.whatDidNotWorkBefore;
        _seasonalGoalA = contextData.seasonalGoalA;
        _seasonalGoalB = contextData.seasonalGoalB;
        _seasonalGoalC = contextData.seasonalGoalC;
        _healthVsPerformance = contextData.healthVsPerformance;
        _homeEquipmentConstraints = contextData.homeEquipmentConstraints;
        _preferredLanguage = contextData.preferredLanguage;
        _coachingTone = contextData.coachingTone;
        _instructionLength = contextData.instructionLength;
        _expertiseMode = contextData.expertiseMode;
        _visualAidsNeed = contextData.visualAidsNeed;
        _audioCoachingNeed = contextData.audioCoachingNeed;
        _accountabilityNeed = contextData.accountabilityNeed;

        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading user profile context: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveContext() async {
    if (_profile == null) return;

    final kidsErr = NumericFormValidators.boundedInt(
      _kidsController.text,
      fieldLabel: 'Number of Kids'.tr(context),
      min: 0,
      max: 20,
      context: context,
    );
    final commuteErr = NumericFormValidators.boundedInt(
      _commuteController.text,
      fieldLabel: 'Daily Commute (min)'.tr(context),
      min: 0,
      max: 480,
      unit: 'min',
      context: context,
    );
    final badSleepErr = NumericFormValidators.boundedInt(
      _badSleepController.text,
      fieldLabel: 'Bad Sleep Days Per Week'.tr(context),
      min: 0,
      max: 7,
      context: context,
    );
    final carErr = NumericFormValidators.nonNegativeDecimal(
      _carHoursController.text,
      fieldLabel: 'Weekly Auto Commute Hours'.tr(context),
      unit: 'h',
      max: 168,
      context: context,
    );
    final flightErr = NumericFormValidators.nonNegativeDecimal(
      _flightHoursController.text,
      fieldLabel: 'Weekly Flight Hours'.tr(context),
      unit: 'h',
      max: 168,
      context: context,
    );
    final resAltErr = NumericFormValidators.boundedInt(
      _residenceAltController.text,
      fieldLabel: 'Residence Altitude (m)'.tr(context),
      min: -430,
      max: 6000,
      unit: 'm',
      context: context,
    );
    final raceAltErr = NumericFormValidators.boundedInt(
      _raceAltController.text,
      fieldLabel: 'Race Altitude (m)'.tr(context),
      min: -430,
      max: 6000,
      unit: 'm',
      context: context,
    );

    final errors = <String, String?>{
      'kids': kidsErr,
      'commute': commuteErr,
      'badSleep': badSleepErr,
      'car': carErr,
      'flight': flightErr,
      'resAlt': resAltErr,
      'raceAlt': raceAltErr,
    };
    final order = <(String, int, FocusNode)>[
      ('kids', 0, _kidsFocus),
      ('commute', 0, _commuteFocus),
      ('badSleep', 0, _badSleepFocus),
      ('car', 0, _carHoursFocus),
      ('flight', 0, _flightHoursFocus),
      ('resAlt', 1, _residenceAltFocus),
      ('raceAlt', 1, _raceAltFocus),
    ];
    for (final (key, tab, node) in order) {
      final err = errors[key];
      if (err != null) {
        setState(() {
          _numericErrors
            ..clear()
            ..addAll(errors);
        });
        if (_tabController.index != tab) {
          _tabController.animateTo(tab);
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            NumericFormValidators.reportError(context, err, focusNode: node);
          }
        });
        return;
      }
    }

    _numericErrors.clear();
    _numberOfKids = NumericFormValidators.parseInt(_kidsController.text)!;
    _dailyCommuteMinutes = NumericFormValidators.parseInt(
      _commuteController.text,
    )!;
    _badSleepDaysPerWeek = NumericFormValidators.parseInt(
      _badSleepController.text,
    )!;
    _carCommuteHours = NumericFormValidators.parseDecimal(
      _carHoursController.text,
    )!;
    _flightCommuteHours = NumericFormValidators.parseDecimal(
      _flightHoursController.text,
    )!;
    _residenceAltitude = NumericFormValidators.parseInt(
      _residenceAltController.text,
    )!;
    _raceAltitude = NumericFormValidators.parseInt(_raceAltController.text)!;

    setState(() => _isSaving = true);

    try {
      final updatedContext = UserContext(
        chronotype: _chronotype,
        shiftWorkPattern: _shiftWorkPattern,
        numberOfKids: _numberOfKids,
        workStressScore: _workStressScore,
        dailyCommuteMinutes: _dailyCommuteMinutes,
        preferredTrainingTime: _preferredTrainingTime,
        weekendFlexibility: _weekendFlexibility,
        doubleSessionTolerance: _doubleSessionTolerance,
        earlyWakeUpWillingness: _earlyWakeUpWillingness,
        workPeakPeriods: _workPeakPeriods,
        travelFrequency: _travelFrequency,
        frequentJetlag: _frequentJetlag,
        specificWorkDays: _specificWorkDays,
        specificFamilyDays: _specificFamilyDays,
        mandatoryRestDays: _mandatoryRestDays,
        carCommuteHours: _carCommuteHours,
        flightCommuteHours: _flightCommuteHours,
        badSleepDaysPerWeek: _badSleepDaysPerWeek,
        gymAvailability: _gymAvailability,
        trackAvailability: _trackAvailability,
        hillsAvailability: _hillsAvailability,
        treadmillAccess: _treadmillAccess,
        safeRoutesNearby: _safeRoutesNearby,
        seasonalAllergies: _seasonalAllergies,
        heatSensitivity: _heatSensitivity,
        coldSensitivity: _coldSensitivity,
        residenceAltitude: _residenceAltitude,
        raceAltitude: _raceAltitude,
        surfacePreference: _surfacePreference,
        trailTechnicalLevel: _trailTechnicalLevel,
        asphaltTolerance: _asphaltTolerance,
        volumeTolerance: _volumeTolerance,
        sprintTolerance: _sprintTolerance,
        downhillTolerance: _downhillTolerance,
        strengthTolerance: _strengthTolerance,
        injuryAnkle: _injuryAnkle,
        injuryKnee: _injuryKnee,
        injuryHamstring: _injuryHamstring,
        injuryAchilles: _injuryAchilles,
        injuryBack: _injuryBack,
        injuryHip: _injuryHip,
        mobilityWillingness: _mobilityWillingness,
        gymAversion: _gymAversion,
        logDataWillingness: _logDataWillingness,
        writeNotesWillingness: _writeNotesWillingness,
        wearSensorWillingness: _wearSensorWillingness,
        testWillingness: _testWillingness,
        raceFrequentlyWillingness: _raceFrequentlyWillingness,
        raceRarelyWillingness: _raceRarelyWillingness,
        crossTrainWillingness: _crossTrainWillingness,
        caffeineSensitivity: _caffeineSensitivity,
        giSensitivity: _giSensitivity,
        menstrualTracking: _menstrualTracking,
        hormonalContext: _hormonalContext,
        weightTrend: _weightTrend,
        redSRiskHistory: _redSRiskHistory,
        bloodPressureContext: _bloodPressureContext,
        asthmaContext: _asthmaContext,
        medicationContext: _medicationContext,
        vegetarianDiet: _vegetarianDiet,
        veganDiet: _veganDiet,
        religiousFasting: _religiousFasting,
        overeatingSusceptibility: _overeatingSusceptibility,
        undereatingSusceptibility: _undereatingSusceptibility,
        favoriteWorkouts: _favoriteWorkouts,
        dislikedWorkouts: _dislikedWorkouts,
        racePsychology: _racePsychology,
        needExternalControl: _needExternalControl,
        motivationPerformance: _motivationPerformance,
        motivationHealth: _motivationHealth,
        motivationSocial: _motivationSocial,
        motivationAesthetic: _motivationAesthetic,
        motivationRoutine: _motivationRoutine,
        monotonyTolerance: _monotonyTolerance,
        varietyNeed: _varietyNeed,
        reactionToPraise: _reactionToPraise,
        reactionToPressure: _reactionToPressure,
        reactionToFailure: _reactionToFailure,
        historyUnfinishedPlans: _historyUnfinishedPlans,
        reasonStoppingPlans: _reasonStoppingPlans,
        bestTrainingBlock: _bestTrainingBlock,
        worstTrainingBlock: _worstTrainingBlock,
        whatWorkedBefore: _whatWorkedBefore,
        whatDidNotWorkBefore: _whatDidNotWorkBefore,
        seasonalGoalA: _seasonalGoalA,
        seasonalGoalB: _seasonalGoalB,
        seasonalGoalC: _seasonalGoalC,
        healthVsPerformance: _healthVsPerformance,
        homeEquipmentConstraints: _homeEquipmentConstraints,
        preferredLanguage: _preferredLanguage,
        coachingTone: _coachingTone,
        instructionLength: _instructionLength,
        expertiseMode: _expertiseMode,
        visualAidsNeed: _visualAidsNeed,
        audioCoachingNeed: _audioCoachingNeed,
        accountabilityNeed: _accountabilityNeed,
        raceInRainReadiness: _raceInRainReadiness,
        raceInHeatReadiness: _raceInHeatReadiness,
        raceInWindReadiness: _raceInWindReadiness,
      );

      final updatedProfile = _profile!.copyWith(context: updatedContext);
      await _profileService.saveProfile(updatedProfile);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Coaching Profile updated & synced. Plan is recalculating!'.tr(
                context,
              ),
            ),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error saving configuration: {error}'.trWith({
                'error': e,
              }, context),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _kidsController.dispose();
    _commuteController.dispose();
    _badSleepController.dispose();
    _carHoursController.dispose();
    _flightHoursController.dispose();
    _residenceAltController.dispose();
    _raceAltController.dispose();
    _kidsFocus.dispose();
    _commuteFocus.dispose();
    _badSleepFocus.dispose();
    _carHoursFocus.dispose();
    _flightHoursFocus.dispose();
    _residenceAltFocus.dispose();
    _raceAltFocus.dispose();
    super.dispose();
  }

  static const Color _bgGrouped = Color(0xFFF2F2F7);
  static const Color _cardSurface = Colors.white;
  static const Color _inkPrimary = Color(0xFF1C1C1E);
  static const Color _inkSecondary = Color(0xFF6C6C70);
  static const Color _inkTertiary = Color(0xFF8E8E93);
  static const Color _accentBlue = Color(0xFF007AFF);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgGrouped,
      appBar: AppBar(
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Coaching Profile & Context'.tr(context),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        backgroundColor: _bgGrouped,
        foregroundColor: _inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: _accentBlue,
          unselectedLabelColor: _inkSecondary,
          indicatorColor: _accentBlue,
          dividerColor: Colors.black.withValues(alpha: 0.06),
          tabs: [
            Tab(
              icon: const Icon(Icons.schedule_rounded),
              text: 'Schedule'.tr(context),
            ),
            Tab(
              icon: const Icon(Icons.terrain_rounded),
              text: 'Environment'.tr(context),
            ),
            Tab(
              icon: const Icon(Icons.medical_services_rounded),
              text: 'Prehab'.tr(context),
            ),
            Tab(
              icon: const Icon(Icons.restaurant_rounded),
              text: 'Physiology'.tr(context),
            ),
            Tab(
              icon: const Icon(Icons.psychology_rounded),
              text: 'Tone'.tr(context),
            ),
          ],
        ),
      ),
      body: _isLoading
          ? Center(
              child: Semantics(
                liveRegion: true,
                child: CircularProgressIndicator(
                  color: _accentBlue,
                  semanticsLabel: 'Loading'.tr(),
                ),
              ),
            )
          : CyraFocusVisibilityScope(
              bottomObscuredHeight: 88,
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildScheduleTab(),
                  _buildEnvironmentTab(),
                  _buildPrehabTab(),
                  _buildPhysiologyTab(),
                  _buildCoachingTab(),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isSaving ? null : _saveContext,
        backgroundColor: _accentBlue,
        foregroundColor: Colors.white,
        elevation: 2,
        icon: _isSaving
            ? SizedBox(
                width: 20,
                height: 20,
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Loading'.tr(),
                    color: Colors.white,
                  ),
                ),
              )
            : const Icon(Icons.save_rounded, color: Colors.white),
        label: Text(
          'Apply & Replan'.tr(context),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  // Helper: Visual Card container
  Widget _card({required String title, required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SemanticHeading(
            level: 2,
            child: Text(
              title,
              style: const TextStyle(
                color: _inkPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Divider(color: Colors.black.withValues(alpha: 0.08), height: 24),
          ...children,
        ],
      ),
    );
  }

  // Helper: Switch custom tile
  Widget _switchTile({
    required String title,
    required String description,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      title: Text(
        title,
        style: const TextStyle(color: _inkPrimary, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        description,
        style: const TextStyle(color: _inkSecondary, fontSize: 12),
      ),
      activeThumbColor: Colors.white,
      activeTrackColor: const Color(0xFF248A3D),
      value: value,
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
    );
  }

  // Helper: Slider with custom styling
  Widget _slider({
    required String title,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
    required String lowLabel,
    required String highLabel,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: _inkPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _accentBlue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$value',
                style: const TextStyle(
                  color: _accentBlue,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: _accentBlue,
            inactiveTrackColor: const Color(0xFFE5E5EA),
            thumbColor: _accentBlue,
            overlayColor: _accentBlue.withValues(alpha: 0.18),
            valueIndicatorColor: _inkPrimary,
          ),
          child: Semantics(
            label: 'Context preference value',
            child: Slider(
              semanticFormatterCallback: (double v) => v == v.roundToDouble()
                  ? '${v.round()}'
                  : v.toStringAsFixed(1),
              value: value.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max - min,
              onChanged: (val) => onChanged(val.round()),
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              lowLabel,
              style: const TextStyle(color: _inkTertiary, fontSize: 11),
            ),
            Text(
              highLabel,
              style: const TextStyle(color: _inkTertiary, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  // Helper: Chips selection dropdown/row
  Widget _choiceChips<T>({
    required String title,
    required List<T> options,
    required T selected,
    required String Function(T) labelBuilder,
    required ValueChanged<T> onSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _inkSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((option) {
            final isSelected = option == selected;
            return ChoiceChip(
              label: Text(labelBuilder(option)),
              selected: isSelected,
              selectedColor: _accentBlue.withValues(alpha: 0.14),
              backgroundColor: _bgGrouped,
              showCheckmark: false,
              labelStyle: TextStyle(
                color: isSelected ? _accentBlue : _inkSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isSelected
                      ? _accentBlue.withValues(alpha: 0.45)
                      : Colors.black.withValues(alpha: 0.08),
                ),
              ),
              onSelected: (val) {
                if (val) onSelected(option);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  // Helper: Text input
  Widget _textField({
    required String title,
    required String hint,
    String? initialValue,
    TextEditingController? controller,
    FocusNode? focusNode,
    String? errorText,
    required ValueChanged<String> onChanged,
    bool isNumeric = false,
    bool isDecimal = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _inkSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            focusNode: focusNode,
            initialValue: controller == null ? initialValue : null,
            keyboardType: isDecimal
                ? const TextInputType.numberWithOptions(decimal: true)
                : (isNumeric ? TextInputType.number : TextInputType.text),
            style: const TextStyle(color: _inkPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: title,
              hintText: hint,
              errorText: errorText,
              hintStyle: const TextStyle(color: _inkTertiary),
              filled: true,
              fillColor: _bgGrouped,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: Colors.black.withValues(alpha: 0.06),
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: Colors.black.withValues(alpha: 0.06),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _accentBlue),
              ),
            ),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  // Helper: Multi-select day list
  Widget _daySelector({
    required String title,
    required List<int> selectedDays,
    required ValueChanged<List<int>> onChanged,
  }) {
    final dayNames = [
      'Mon'.tr(context),
      'Tue'.tr(context),
      'Wed'.tr(context),
      'Thu'.tr(context),
      'Fri'.tr(context),
      'Sat'.tr(context),
      'Sun'.tr(context),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _inkSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(7, (index) {
            final dayVal = index + 1;
            final isSelected = selectedDays.contains(dayVal);
            return CyraFocusableTap(
              selected: isSelected,
              useMaterialInk: true,
              enforceMinTargetSize: false,
              borderRadius: BorderRadius.circular(20),
              customBorder: const CircleBorder(),
              onTap: () {
                final list = List<int>.from(selectedDays);
                if (list.contains(dayVal)) {
                  list.remove(dayVal);
                } else {
                  list.add(dayVal);
                }
                onChanged(list);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? _accentBlue : _bgGrouped,
                  border: Border.all(
                    color: isSelected
                        ? _accentBlue
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                child: Text(
                  dayNames[index],
                  style: TextStyle(
                    color: isSelected ? Colors.white : _inkSecondary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  // ================= TAB 1: SCHEDULE & LIFESTYLE =================
  Widget _buildScheduleTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 80),
      children: [
        _card(
          title: 'Daily & Circadian Patterns'.tr(context),
          children: [
            _choiceChips<String>(
              title: 'Chronotype'.tr(context),
              options: ['morning', 'neutral', 'evening'],
              selected: _chronotype,
              labelBuilder: (c) => c == 'morning'
                  ? 'Morning'.tr(context)
                  : (c == 'evening'
                        ? 'Owl'.tr(context)
                        : 'Neutral'.tr(context)),
              onSelected: (val) => setState(() => _chronotype = val),
            ),
            _choiceChips<String>(
              title: 'Shift Work'.tr(context),
              options: ['none', 'rotating', 'night', 'custom'],
              selected: _shiftWorkPattern,
              labelBuilder: (s) => s == 'none'
                  ? 'None'.tr(context)
                  : (s == 'rotating'
                        ? 'Rotating'.tr(context)
                        : (s == 'night' ? 'Night'.tr(context) : 'Custom')),
              onSelected: (val) => setState(() => _shiftWorkPattern = val),
            ),
            _choiceChips<String>(
              title: 'Preferred Workout Time'.tr(context),
              options: [
                'earlyMorning',
                'morning',
                'midday',
                'afternoon',
                'evening',
                'night',
              ],
              selected: _preferredTrainingTime,
              labelBuilder: (t) => t,
              onSelected: (val) => setState(() => _preferredTrainingTime = val),
            ),
            _slider(
              title: 'Work Stress Score'.tr(context),
              value: _workStressScore,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _workStressScore = val),
              lowLabel: 'Low stress (Klid)'.tr(context),
              highLabel: 'Burnout alert'.tr(context),
            ),
          ],
        ),
        _card(
          title: 'Constraints & Flexibility'.tr(context),
          children: [
            _textField(
              title: 'Number of Kids'.tr(context),
              hint: '0',
              controller: _kidsController,
              focusNode: _kidsFocus,
              errorText: _numericErrors['kids'],
              isNumeric: true,
              onChanged: (val) {
                if (_numericErrors['kids'] != null) {
                  setState(() => _numericErrors['kids'] = null);
                }
                final parsed = NumericFormValidators.parseInt(val);
                if (parsed != null) _numberOfKids = parsed;
              },
            ),
            _textField(
              title: 'Daily Commute (min)'.tr(context),
              hint: '30',
              controller: _commuteController,
              focusNode: _commuteFocus,
              errorText: _numericErrors['commute'],
              isNumeric: true,
              onChanged: (val) {
                if (_numericErrors['commute'] != null) {
                  setState(() => _numericErrors['commute'] = null);
                }
                final parsed = NumericFormValidators.parseInt(val);
                if (parsed != null) _dailyCommuteMinutes = parsed;
              },
            ),
            _slider(
              title: 'Weekend Flexibility'.tr(context),
              value: _weekendFlexibility,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _weekendFlexibility = val),
              lowLabel: 'Rigid schedule'.tr(context),
              highLabel: 'Highly flexible'.tr(context),
            ),
            _slider(
              title: 'Early Wakeup Willingness'.tr(context),
              value: _earlyWakeUpWillingness,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _earlyWakeUpWillingness = val),
              lowLabel: 'Sleep-first (Neochota)'.tr(context),
              highLabel: 'Willing'.tr(context),
            ),
            _choiceChips<String>(
              title: 'Double-Day Tolerance'.tr(context),
              options: ['high', 'medium', 'low'],
              selected: _doubleSessionTolerance,
              labelBuilder: (t) => t.toUpperCase(),
              onSelected: (val) =>
                  setState(() => _doubleSessionTolerance = val),
            ),
          ],
        ),
        _card(
          title: 'Work Peaks & Travel'.tr(context),
          children: [
            _textField(
              title: 'Work Peak Periods'.tr(context),
              hint: 'E.g. Q4 closing, exams, summer peaks',
              initialValue: _workPeakPeriods,
              onChanged: (val) => _workPeakPeriods = val,
            ),
            _choiceChips<String>(
              title: 'Travel Frequency'.tr(context),
              options: ['high', 'medium', 'low'],
              selected: _travelFrequency,
              labelBuilder: (t) => t.toUpperCase(),
              onSelected: (val) => setState(() => _travelFrequency = val),
            ),
            _switchTile(
              title: 'Frequent Jetlag Period'.tr(context),
              description:
                  'Adjust targets due to systemic fatigue from timezone jumps.'
                      .tr(context),
              value: _frequentJetlag,
              onChanged: (val) => setState(() => _frequentJetlag = val),
            ),
            _textField(
              title: 'Bad Sleep Days Per Week'.tr(context),
              hint: '1',
              controller: _badSleepController,
              focusNode: _badSleepFocus,
              errorText: _numericErrors['badSleep'],
              isNumeric: true,
              onChanged: (val) {
                if (_numericErrors['badSleep'] != null) {
                  setState(() => _numericErrors['badSleep'] = null);
                }
                final parsed = NumericFormValidators.parseInt(val);
                if (parsed != null) _badSleepDaysPerWeek = parsed;
              },
            ),
            _textField(
              title: 'Weekly Auto Commute Hours'.tr(context),
              hint: '2.0',
              controller: _carHoursController,
              focusNode: _carHoursFocus,
              errorText: _numericErrors['car'],
              isNumeric: true,
              isDecimal: true,
              onChanged: (val) {
                if (_numericErrors['car'] != null) {
                  setState(() => _numericErrors['car'] = null);
                }
                final parsed = NumericFormValidators.parseDecimal(val);
                if (parsed != null) _carCommuteHours = parsed;
              },
            ),
            _textField(
              title: 'Weekly Flight Hours'.tr(context),
              hint: '0.0',
              controller: _flightHoursController,
              focusNode: _flightHoursFocus,
              errorText: _numericErrors['flight'],
              isNumeric: true,
              isDecimal: true,
              onChanged: (val) {
                if (_numericErrors['flight'] != null) {
                  setState(() => _numericErrors['flight'] = null);
                }
                final parsed = NumericFormValidators.parseDecimal(val);
                if (parsed != null) _flightCommuteHours = parsed;
              },
            ),
          ],
        ),
        _card(
          title: 'Temporal Structures'.tr(context),
          children: [
            _daySelector(
              title: 'Specific High-Work Days'.tr(context),
              selectedDays: _specificWorkDays,
              onChanged: (list) => setState(() => _specificWorkDays = list),
            ),
            _daySelector(
              title: 'Specific Family Days'.tr(context),
              selectedDays: _specificFamilyDays,
              onChanged: (list) => setState(() => _specificFamilyDays = list),
            ),
            _daySelector(
              title: 'Mandatory Rest Days'.tr(context),
              selectedDays: _mandatoryRestDays,
              onChanged: (list) => setState(() => _mandatoryRestDays = list),
            ),
          ],
        ),
      ],
    );
  }

  // ================= TAB 2: ENVIRONMENT =================
  Widget _buildEnvironmentTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 80),
      children: [
        _card(
          title: 'Infrastructure (Dostupnost infrastruktury)'.tr(context),
          children: [
            _switchTile(
              title: 'Gym Available (Posilovna)'.tr(context),
              description:
                  'Whether you can access functional strength equipment.'.tr(
                    context,
                  ),
              value: _gymAvailability,
              onChanged: (val) => setState(() => _gymAvailability = val),
            ),
            _switchTile(
              title: 'Athletic Track Available'.tr(context),
              description: 'Enables high-precision interval execution.'.tr(
                context,
              ),
              value: _trackAvailability,
              onChanged: (val) => setState(() => _trackAvailability = val),
            ),
            _switchTile(
              title: 'Hills Nearby'.tr(context),
              description: 'Whether you have climbing terrain for hill repeats.'
                  .tr(context),
              value: _hillsAvailability,
              onChanged: (val) => setState(() => _hillsAvailability = val),
            ),
            _switchTile(
              title: 'Treadmill / Trainer Access'.tr(context),
              description:
                  'Enables indoor workouts during bad weather or air quality.'
                      .tr(context),
              value: _treadmillAccess,
              onChanged: (val) => setState(() => _treadmillAccess = val),
            ),
            _switchTile(
              title: 'Safe Routes Nearby'.tr(context),
              description: 'Allows quiet, uninterrupted outdoor running.'.tr(
                context,
              ),
              value: _safeRoutesNearby,
              onChanged: (val) => setState(() => _safeRoutesNearby = val),
            ),
          ],
        ),
        _card(
          title: 'Sensitivities & Altitudes'.tr(context),
          children: [
            _choiceChips<String>(
              title: 'Seasonal Allergies'.tr(context),
              options: ['none', 'spring', 'summer', 'autumn', 'winter'],
              selected: _seasonalAllergies,
              labelBuilder: (a) => a.toUpperCase(),
              onSelected: (val) => setState(() => _seasonalAllergies = val),
            ),
            _slider(
              title: 'Heat Sensitivity (Citlivost na horko)'.tr(context),
              value: _heatSensitivity,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _heatSensitivity = val),
              lowLabel: 'Cold-loving'.tr(context),
              highLabel: 'Melts in heat'.tr(context),
            ),
            _slider(
              title: 'Cold Sensitivity (Citlivost na zimu)'.tr(context),
              value: _coldSensitivity,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _coldSensitivity = val),
              lowLabel: 'Glacier-proof'.tr(context),
              highLabel: 'Shivers early'.tr(context),
            ),
            _textField(
              title: 'Residence Altitude (m)'.tr(context),
              hint: '100',
              controller: _residenceAltController,
              focusNode: _residenceAltFocus,
              errorText: _numericErrors['resAlt'],
              isNumeric: true,
              onChanged: (val) {
                if (_numericErrors['resAlt'] != null) {
                  setState(() => _numericErrors['resAlt'] = null);
                }
                final parsed = NumericFormValidators.parseInt(val);
                if (parsed != null) _residenceAltitude = parsed;
              },
            ),
            _textField(
              title: 'Race Altitude (m)'.tr(context),
              hint: '100',
              controller: _raceAltController,
              focusNode: _raceAltFocus,
              errorText: _numericErrors['raceAlt'],
              isNumeric: true,
              onChanged: (val) {
                if (_numericErrors['raceAlt'] != null) {
                  setState(() => _numericErrors['raceAlt'] = null);
                }
                final parsed = NumericFormValidators.parseInt(val);
                if (parsed != null) _raceAltitude = parsed;
              },
            ),
          ],
        ),
        _card(
          title: 'Preferences & Surface'.tr(context),
          children: [
            _choiceChips<String>(
              title: 'Surface Preference (Povrch preference)'.tr(context),
              options: ['road', 'trail', 'track', 'mixed'],
              selected: _surfacePreference,
              labelBuilder: (s) => s.toUpperCase(),
              onSelected: (val) => setState(() => _surfacePreference = val),
            ),
            _choiceChips<String>(
              title: 'Trail Technical Difficulty'.tr(context),
              options: [
                'none',
                'beginner',
                'intermediate',
                'advanced',
                'expert',
              ],
              selected: _trailTechnicalLevel,
              labelBuilder: (t) => t.toUpperCase(),
              onSelected: (val) => setState(() => _trailTechnicalLevel = val),
            ),
            _slider(
              title: 'Asphalt Tolerance (Tolerance asfaltu)'.tr(context),
              value: _asphaltTolerance,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _asphaltTolerance = val),
              lowLabel: 'Joint pain (Odpor)'.tr(context),
              highLabel: 'Love road (Pohoda)'.tr(context),
            ),
            _slider(
              title: 'Volume Tolerance (Tolerance objemu)'.tr(context),
              value: _volumeTolerance,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _volumeTolerance = val),
              lowLabel: 'Fragile'.tr(context),
              highLabel: 'Ultra-tank'.tr(context),
            ),
            _slider(
              title: 'Sprint Tolerance'.tr(context),
              value: _sprintTolerance,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _sprintTolerance = val),
              lowLabel: 'Injury risk'.tr(context),
              highLabel: 'Power powerhouse'.tr(context),
            ),
            _slider(
              title: 'Downhill Tolerance'.tr(context),
              value: _downhillTolerance,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _downhillTolerance = val),
              lowLabel: 'Sore quads (Klouby)'.tr(context),
              highLabel: 'Gravity-proof (Sjezd)'.tr(context),
            ),
            _slider(
              title: 'Strength Tolerance'.tr(context),
              value: _strengthTolerance,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _strengthTolerance = val),
              lowLabel: 'DOMS city'.tr(context),
              highLabel: 'Iron lover'.tr(context),
            ),
          ],
        ),
        _card(
          title: 'Race Condition Readiness'.tr(context),
          children: [
            _slider(
              title: 'Race in Rain Readiness'.tr(context),
              value: _raceInRainReadiness,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _raceInRainReadiness = val),
              lowLabel: 'Hates rain'.tr(context),
              highLabel: 'Storm chaser'.tr(context),
            ),
            _slider(
              title: 'Race in Heat Readiness'.tr(context),
              value: _raceInHeatReadiness,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _raceInHeatReadiness = val),
              lowLabel: 'Melts'.tr(context),
              highLabel: 'Desert racer'.tr(context),
            ),
            _slider(
              title: 'Race in Wind Readiness'.tr(context),
              value: _raceInWindReadiness,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _raceInWindReadiness = val),
              lowLabel: 'Draft-seeker'.tr(context),
              highLabel: 'Aerodynamic'.tr(context),
            ),
          ],
        ),
      ],
    );
  }

  // ================= TAB 3: PREHAB & INJURY =================
  Widget _buildPrehabTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 80),
      children: [
        _card(
          title: 'Active / Past Injury Map'.tr(context),
          children: [
            _choiceChips<String>(
              title: 'Ankle History'.tr(context),
              options: ['none', 'past', 'active'],
              selected: _injuryAnkle,
              labelBuilder: (i) => i.toUpperCase(),
              onSelected: (val) => setState(() => _injuryAnkle = val),
            ),
            _choiceChips<String>(
              title: 'Knee History (Koleno)'.tr(context),
              options: ['none', 'past', 'active'],
              selected: _injuryKnee,
              labelBuilder: (i) => i.toUpperCase(),
              onSelected: (val) => setState(() => _injuryKnee = val),
            ),
            _choiceChips<String>(
              title: 'Hamstring History (Hamstringy)'.tr(context),
              options: ['none', 'past', 'active'],
              selected: _injuryHamstring,
              labelBuilder: (i) => i.toUpperCase(),
              onSelected: (val) => setState(() => _injuryHamstring = val),
            ),
            _choiceChips<String>(
              title: 'Achilles History (Achillovka)'.tr(context),
              options: ['none', 'past', 'active'],
              selected: _injuryAchilles,
              labelBuilder: (i) => i.toUpperCase(),
              onSelected: (val) => setState(() => _injuryAchilles = val),
            ),
            _choiceChips<String>(
              title: 'Low-Back History'.tr(context),
              options: ['none', 'past', 'active'],
              selected: _injuryBack,
              labelBuilder: (i) => i.toUpperCase(),
              onSelected: (val) => setState(() => _injuryBack = val),
            ),
            _choiceChips<String>(
              title: 'Hip History'.tr(context),
              options: ['none', 'past', 'active'],
              selected: _injuryHip,
              labelBuilder: (i) => i.toUpperCase(),
              onSelected: (val) => setState(() => _injuryHip = val),
            ),
          ],
        ),
        _card(
          title: 'Adherence & Willingness'.tr(context),
          children: [
            _slider(
              title: 'Mobility Willingness'.tr(context),
              value: _mobilityWillingness,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _mobilityWillingness = val),
              lowLabel: 'Zero mobility'.tr(context),
              highLabel: 'Yoga master'.tr(context),
            ),
            _slider(
              title: 'Gym Aversion'.tr(context),
              value: _gymAversion,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _gymAversion = val),
              lowLabel: 'Loves gym'.tr(context),
              highLabel: 'Hates gym'.tr(context),
            ),
            _slider(
              title: 'Data Logging Willingness'.tr(context),
              value: _logDataWillingness,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _logDataWillingness = val),
              lowLabel: 'Forgetful'.tr(context),
              highLabel: 'Log-maniac'.tr(context),
            ),
            _slider(
              title: 'Sensor Willingness'.tr(context),
              value: _wearSensorWillingness,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _wearSensorWillingness = val),
              lowLabel: 'No watches'.tr(context),
              highLabel: 'Wearable geek'.tr(context),
            ),
            _slider(
              title: 'Willingness to Cross-Train'.tr(context),
              value: _crossTrainWillingness,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _crossTrainWillingness = val),
              lowLabel: 'Only run/ride'.tr(context),
              highLabel: 'Love swimming/rowing'.tr(context),
            ),
          ],
        ),
      ],
    );
  }

  // ================= TAB 4: PHYSIOLOGY & DIET =================
  Widget _buildPhysiologyTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 80),
      children: [
        _card(
          title: 'Dietary & Fasting Styles'.tr(context),
          children: [
            _switchTile(
              title: 'Vegetarian Diet'.tr(context),
              description:
                  'Restricts meat; needs plant-protein recovery targets.'.tr(
                    context,
                  ),
              value: _vegetarianDiet,
              onChanged: (val) => setState(() => _vegetarianDiet = val),
            ),
            _switchTile(
              title: 'Vegan Diet (Vegan)'.tr(context),
              description: 'Zero animal product nutrition guidelines.'.tr(
                context,
              ),
              value: _veganDiet,
              onChanged: (val) => setState(() => _veganDiet = val),
            ),
            _switchTile(
              title: 'Religious Fasting'.tr(context),
              description:
                  'Adjusts intensity blocks due to caloric restriction periods.'
                      .tr(context),
              value: _religiousFasting,
              onChanged: (val) => setState(() => _religiousFasting = val),
            ),
            _choiceChips<String>(
              title: 'Caffeine Sensitivity (Citlivost na kofein)'.tr(context),
              options: ['low', 'medium', 'high'],
              selected: _caffeineSensitivity,
              labelBuilder: (c) => c.toUpperCase(),
              onSelected: (val) => setState(() => _caffeineSensitivity = val),
            ),
            _choiceChips<String>(
              title: 'GI Sensitivity'.tr(context),
              options: ['low', 'medium', 'high'],
              selected: _giSensitivity,
              labelBuilder: (g) => g.toUpperCase(),
              onSelected: (val) => setState(() => _giSensitivity = val),
            ),
          ],
        ),
        _card(
          title: 'Metabolic & Medical'.tr(context),
          children: [
            _choiceChips<String>(
              title: 'Weight Trend'.tr(context),
              options: ['stable', 'losing', 'gaining'],
              selected: _weightTrend,
              labelBuilder: (w) => w.toUpperCase(),
              onSelected: (val) => setState(() => _weightTrend = val),
            ),
            _switchTile(
              title: 'RED-S History (Riziko RED-S)'.tr(context),
              description:
                  'Energy deficiency guardrails inside training intensity capping.'
                      .tr(context),
              value: _redSRiskHistory,
              onChanged: (val) => setState(() => _redSRiskHistory = val),
            ),
            _switchTile(
              title: 'Asthma History (Astma)'.tr(context),
              description:
                  'Enforces warm-up buffers in cold and high pollen zones.'.tr(
                    context,
                  ),
              value: _asthmaContext,
              onChanged: (val) => setState(() => _asthmaContext = val),
            ),
            _textField(
              title: 'Medication context'.tr(context),
              hint: 'E.g. beta-blockers, asthma inhalers',
              initialValue: _medicationContext,
              onChanged: (val) => _medicationContext = val,
            ),
            _textField(
              title: 'Blood Pressure context'.tr(context),
              hint: 'E.g. slightly high, medicated',
              initialValue: _bloodPressureContext,
              onChanged: (val) => _bloodPressureContext = val,
            ),
          ],
        ),
        _card(
          title: 'Hormonal & Gender Context'.tr(context),
          children: [
            _choiceChips<String>(
              title: 'Menstrual Cycle Tracking'.tr(context),
              options: ['na', 'yes', 'no'],
              selected: _menstrualTracking,
              labelBuilder: (m) => m.toUpperCase(),
              onSelected: (val) => setState(() => _menstrualTracking = val),
            ),
            _textField(
              title: 'Hormonal Context Notes'.tr(context),
              hint: 'E.g. HRT, perimenopause, custom phase rules',
              initialValue: _hormonalContext,
              onChanged: (val) => _hormonalContext = val,
            ),
          ],
        ),
      ],
    );
  }

  // ================= TAB 5: COACHING & MINDSET =================
  Widget _buildCoachingTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 80),
      children: [
        _card(
          title: 'Coaching Voice & Tone'.tr(context),
          children: [
            _choiceChips<String>(
              title: 'Coaching Tone'.tr(context),
              options: ['supportive', 'direct', 'elite', 'calm', 'minimalist'],
              selected: _coachingTone,
              labelBuilder: (t) => t.toUpperCase(),
              onSelected: (val) => setState(() => _coachingTone = val),
            ),
            _choiceChips<String>(
              title: 'Instruction Length'.tr(context),
              options: ['short', 'medium', 'long'],
              selected: _instructionLength,
              labelBuilder: (i) => i.toUpperCase(),
              onSelected: (val) => setState(() => _instructionLength = val),
            ),
            _choiceChips<String>(
              title: 'Expertise Mode'.tr(context),
              options: ['simple', 'expert', 'scientific'],
              selected: _expertiseMode,
              labelBuilder: (e) => e.toUpperCase(),
              onSelected: (val) => setState(() => _expertiseMode = val),
            ),
            _choiceChips<String>(
              title: 'Health vs Performance'.tr(context),
              options: ['balanced', 'health_100', 'performance_100'],
              selected: _healthVsPerformance,
              labelBuilder: (h) => h.toUpperCase(),
              onSelected: (val) => setState(() => _healthVsPerformance = val),
            ),
          ],
        ),
        _card(
          title: 'Motivation & Mindset (Psychologie & Motivace)'.tr(context),
          children: [
            _slider(
              title: 'Performance Motivation'.tr(context),
              value: _motivationPerformance,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _motivationPerformance = val),
              lowLabel: 'Participation'.tr(context),
              highLabel: 'Win-at-all-cost'.tr(context),
            ),
            _slider(
              title: 'Health Motivation'.tr(context),
              value: _motivationHealth,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _motivationHealth = val),
              lowLabel: 'Unimportant'.tr(context),
              highLabel: 'Longevity first'.tr(context),
            ),
            _slider(
              title: 'Variety Need'.tr(context),
              value: _varietyNeed,
              min: 1,
              max: 10,
              onChanged: (val) => setState(() => _varietyNeed = val),
              lowLabel: 'Love routine'.tr(context),
              highLabel: 'Bored quickly'.tr(context),
            ),
            _choiceChips<String>(
              title: 'Race Psychology'.tr(context),
              options: ['process', 'outcome', 'anxious', 'confident'],
              selected: _racePsychology,
              labelBuilder: (r) => r.toUpperCase(),
              onSelected: (val) => setState(() => _racePsychology = val),
            ),
            _choiceChips<String>(
              title: 'Reaction to Failure'.tr(context),
              options: ['resilient', 'discouraged', 'analytical'],
              selected: _reactionToFailure,
              labelBuilder: (r) => r.toUpperCase(),
              onSelected: (val) => setState(() => _reactionToFailure = val),
            ),
          ],
        ),
        _card(
          title: 'Training History & Goals'.tr(context),
          children: [
            _textField(
              title: 'Seasonal Goal A'.tr(context),
              hint: 'E.g. Marathon sub 3h, Autumn trail 50k',
              initialValue: _seasonalGoalA,
              onChanged: (val) => _seasonalGoalA = val,
            ),
            _textField(
              title: 'Seasonal Goal B'.tr(context),
              hint: 'E.g. Improve VO2max, 10k PB',
              initialValue: _seasonalGoalB,
              onChanged: (val) => _seasonalGoalB = val,
            ),
            _textField(
              title: 'Best Past Training Block'.tr(context),
              hint: 'Describe your best training block and why it worked...',
              initialValue: _bestTrainingBlock,
              onChanged: (val) => _bestTrainingBlock = val,
            ),
            _textField(
              title: 'Worst Past Training Block'.tr(context),
              hint: 'Describe what caused burnouts or injury...',
              initialValue: _worstTrainingBlock,
              onChanged: (val) => _worstTrainingBlock = val,
            ),
            _textField(
              title: 'Home Gym Equipment'.tr(context),
              hint: 'E.g. dumbbells, kettlebell, pullup bar',
              initialValue: _homeEquipmentConstraints,
              onChanged: (val) => _homeEquipmentConstraints = val,
            ),
          ],
        ),
      ],
    );
  }
}
