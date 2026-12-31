import 'dart:ui' as ui;
import 'dart:async';
import 'dart:math' as math;
import '../../services/crash_reporting_service.dart';
import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import '../../services/training/training_service.dart';
import '../../services/training/activity_import_service.dart';
import '../../services/training/activity_trim_service.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../localization/app_strings.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../services/equipment_intelligence_service.dart';
import '../../models/equipment_intelligence_models.dart';
import 'activity_recording_screen.dart';
import '../../services/weather/weather_service.dart';
import '../../widgets/training/gps_route_recording_card.dart';
import '../../widgets/map/map_tile_presets.dart';
import '../../widgets/common/single_pointer_zoom_controls.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';
import '../../utils/numeric_form_validators.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/common/accessible_map_scope.dart';
import '../../widgets/common/map_directional_pan_overlay.dart';

class AddEditTrainingSessionScreen extends StatefulWidget {
  final TrainingSession? session;
  final DateTime? initialDate;
  final String? importedName;
  final ActivityType? initialActivityType;
  final String? initialTrainingTag;
  final String? initialNotes;
  final int? initialPerceivedExertion;

  const AddEditTrainingSessionScreen({
    super.key,
    this.session,
    this.initialDate,
    this.importedName,
    this.initialActivityType,
    this.initialTrainingTag,
    this.initialNotes,
    this.initialPerceivedExertion,
  });

  @override
  State<AddEditTrainingSessionScreen> createState() =>
      _AddEditTrainingSessionScreenState();
}

class _AddEditTrainingSessionScreenState
    extends State<AddEditTrainingSessionScreen> {
  static const List<String> _trainingTagSuggestions = [
    'Easy run',
    'Recovery run',
    'Long run',
    'Tempo',
    'Threshold',
    'Intervals',
    'Speed',
    'Hill reps',
    'Race',
    'Strength',
    'Mobility',
    'Specka',
  ];

  final _formKey = GlobalKey<FormState>();
  final TrainingService _trainingService = TrainingService();
  final UserProfileService _profileService = UserProfileService();
  final ActivityImportService _importService = ActivityImportService();
  final MapController _routePreviewMapController = MapController();

  late DateTime _dateTime;
  late double _distance;
  late Duration _duration;
  late int _heartRateZone;
  late int _paceZone;
  late int _perceivedExertion;
  String? _notes;
  List<LatLng>? _route;
  double? _averageHeartRate;
  double? _maxHeartRate;
  double? _averagePace;
  double? _elevationGain;
  late ActivityType _activityType;
  String? _trainingTag;
  String? _equipmentId;
  TrainingSession? _pendingTrimmedSession;

  bool _isLoading = false;
  bool _wasImperial = false;
  bool _advancedMetricsExpanded = false;
  List<EquipmentItem> _equipmentList = [];
  EquipmentIntelligenceSnapshot? _equipmentSnapshot;
  WeatherData? _weatherData;

  // Controllers for form fields
  late TextEditingController _distanceController;
  late TextEditingController _notesController;
  late TextEditingController _avgHeartRateController;
  late TextEditingController _maxHeartRateController;
  late TextEditingController _avgPaceController;
  late TextEditingController _elevationController;
  late TextEditingController _durationDisplayController;
  late TextEditingController _trainingTagController;
  final ExpansibleController _advancedMetricsController =
      ExpansibleController();
  final FocusNode _distanceFocusNode = FocusNode();
  final FocusNode _durationFocusNode = FocusNode();
  final FocusNode _avgHrFocusNode = FocusNode();
  final FocusNode _maxHrFocusNode = FocusNode();
  final FocusNode _avgPaceFocusNode = FocusNode();
  final FocusNode _elevationFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
    _loadEquipment();
    _loadWeather();

    if (widget.session != null) {
      // Editing existing session
      _dateTime = widget.session!.dateTime;
      _distance = widget.session!.distance;
      _duration = widget.session!.duration;
      _heartRateZone = widget.session!.heartRateZone;
      _paceZone = widget.session!.paceZone;
      _perceivedExertion = widget.session!.perceivedExertion;
      _notes = widget.session!.notes;
      _route = widget.session!.route;
      _averageHeartRate = widget.session!.averageHeartRate;
      _maxHeartRate = widget.session!.maxHeartRate;
      _averagePace = widget.session!.averagePaceMinutesPerKm;
      _elevationGain = widget.session!.elevationGain;
      _activityType = widget.session!.activityType;
      _trainingTag = widget.session!.resolvedTrainingTag;
      _equipmentId = widget.session!.equipmentId;
    } else {
      // Creating new session
      _dateTime = widget.initialDate ?? DateTime.now();
      _distance = 0.0;
      _duration = const Duration(minutes: 0);
      _heartRateZone = 2;
      _paceZone = 2;
      _perceivedExertion = widget.initialPerceivedExertion ?? 5;
      _notes = widget.initialNotes ?? widget.importedName;
      _route = null;
      _averageHeartRate = null;
      _maxHeartRate = null;
      _averagePace = null;
      _elevationGain = null;
      _activityType = widget.initialActivityType ?? ActivityType.running;
      _trainingTag = widget.initialTrainingTag;
      _equipmentId = null;
    }

    // Initialize controllers with current values in active unit system
    final units = UnitPreferencesService.instance;
    _wasImperial = units.isImperial;
    _distanceController = TextEditingController(
      text: _distance > 0
          ? units.distanceInPreferredUnit(_distance).toStringAsFixed(2)
          : '',
    );
    _notesController = TextEditingController(text: _notes ?? '');
    _avgHeartRateController = TextEditingController(
      text: _averageHeartRate?.toInt().toString() ?? '',
    );
    _maxHeartRateController = TextEditingController(
      text: _maxHeartRate?.toInt().toString() ?? '',
    );
    _avgPaceController = TextEditingController(
      text: _averagePace != null
          ? units.paceMinPerKmInPreferredUnit(_averagePace!).toStringAsFixed(2)
          : '',
    );
    _elevationController = TextEditingController(
      text: _elevationGain != null
          ? units.elevationInPreferredUnit(_elevationGain!).round().toString()
          : '',
    );
    _trainingTagController = TextEditingController(text: _trainingTag ?? '');
    _durationDisplayController = TextEditingController();
    _updateDurationDisplay();
  }

  void _updateDurationDisplay() {
    final hours = _duration.inHours;
    final minutes = _duration.inMinutes.remainder(60);
    final seconds = _duration.inSeconds.remainder(60);
    _durationDisplayController.text =
        '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  void _onUnitPreferenceChanged() {
    if (!mounted) return;
    final units = UnitPreferencesService.instance;
    final nowImperial = units.isImperial;
    if (nowImperial != _wasImperial) {
      final rawDist = double.tryParse(_distanceController.text);
      if (rawDist != null && rawDist > 0) {
        final km = _wasImperial
            ? rawDist * UnitPreferencesService.milesToKm
            : rawDist;
        _distanceController.text = units
            .distanceInPreferredUnit(km)
            .toStringAsFixed(2);
      }
      final rawPace = double.tryParse(_avgPaceController.text);
      if (rawPace != null && rawPace > 0) {
        final minPerKm = _wasImperial
            ? rawPace * UnitPreferencesService.kmToMiles
            : rawPace;
        _avgPaceController.text = units
            .paceMinPerKmInPreferredUnit(minPerKm)
            .toStringAsFixed(2);
      }
      final rawElev = double.tryParse(_elevationController.text);
      if (rawElev != null && rawElev > 0) {
        final meters = _wasImperial
            ? rawElev * UnitPreferencesService.feetToMeters
            : rawElev;
        _elevationController.text = units
            .elevationInPreferredUnit(meters)
            .round()
            .toString();
      }
      _wasImperial = nowImperial;
    }
    setState(() {});
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    _distanceController.dispose();
    _notesController.dispose();
    _avgHeartRateController.dispose();
    _maxHeartRateController.dispose();
    _avgPaceController.dispose();
    _elevationController.dispose();
    _durationDisplayController.dispose();
    _trainingTagController.dispose();
    _advancedMetricsController.dispose();
    _distanceFocusNode.dispose();
    _durationFocusNode.dispose();
    _avgHrFocusNode.dispose();
    _maxHrFocusNode.dispose();
    _avgPaceFocusNode.dispose();
    _elevationFocusNode.dispose();
    _routePreviewMapController.dispose();
    super.dispose();
  }

  Future<void> _loadEquipment() async {
    final profile = await _profileService.getProfile();
    final sessions = await _trainingService.getAllTrainingSessions();
    final snapshot = const EquipmentIntelligenceService().build(
      equipment: profile.equipment,
      sessions: sessions,
      profile: profile,
    );
    if (mounted) {
      setState(() {
        _equipmentList = profile.equipment.where((e) => !e.isRetired).toList();
        _equipmentSnapshot = snapshot;

        // If no equipment selected, check for default
        if (_equipmentId == null) {
          final defaultFor = _activityType.isCyclingLike
              ? EquipmentDefaultFor.cycling
              : EquipmentDefaultFor.running;
          try {
            final defaultEquip = _equipmentList.firstWhere(
              (e) => e.defaultFor == defaultFor,
            );
            _equipmentId = defaultEquip.id;
          } catch (_) {
            // No default found
          }
        }
      });
    }
  }

  Future<void> _loadWeather() async {
    try {
      final weather = await WeatherService.instance.getCurrentWeather();
      if (mounted) {
        setState(() {
          _weatherData = weather;
        });
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'add_edit_training_session_screen_error',
        ),
      );
    }
  }

  Future<void> _saveSession() async {
    // First save form field values from controllers
    _formKey.currentState?.save();

    if (!_formKey.currentState!.validate()) {
      final distanceErr = (() {
        final v = _distanceController.text;
        if (v.isEmpty) return 'Please enter distance'.tr(context);
        final parsed = double.tryParse(v);
        if (parsed == null || parsed <= 0) {
          return 'Please enter a valid distance'.tr(context);
        }
        return null;
      })();
      final durationErr = _durationDisplayController.text.isEmpty
          ? 'Please enter duration'.tr(context)
          : null;
      final avgHrErr = NumericFormValidators.optionalBoundedInt(
        _avgHeartRateController.text,
        fieldLabel: 'Average Heart Rate (bpm)'.tr(context),
        min: 30,
        max: 240,
        unit: 'bpm',
        context: context,
      );
      final maxHrErr = (() {
        final err = NumericFormValidators.optionalBoundedInt(
          _maxHeartRateController.text,
          fieldLabel: 'Max Heart Rate (bpm)'.tr(context),
          min: 30,
          max: 250,
          unit: 'bpm',
          context: context,
        );
        if (err != null) return err;
        final maxHr = NumericFormValidators.parseInt(
          _maxHeartRateController.text,
        );
        final avgHr = NumericFormValidators.parseInt(
          _avgHeartRateController.text,
        );
        if (maxHr != null && avgHr != null && maxHr < avgHr) {
          return 'Max heart rate must be greater than or equal to average heart rate.'
              .tr(context);
        }
        return null;
      })();
      final avgPaceErr = NumericFormValidators.optionalPositiveDecimal(
        _avgPaceController.text,
        fieldLabel: UnitPreferencesService.instance.isImperial
            ? 'Average Pace (min/mi)'.tr(context)
            : 'Average Pace (min/km)'.tr(context),
        context: context,
      );
      final elevationErr = NumericFormValidators.optionalNonNegativeDecimal(
        _elevationController.text,
        fieldLabel: UnitPreferencesService.instance.isImperial
            ? 'Elevation Gain (ft)'.tr(context)
            : 'Elevation Gain (m)'.tr(context),
        context: context,
      );

      final orderedChecks = <(String?, FocusNode, bool)>[
        (distanceErr, _distanceFocusNode, false),
        (durationErr, _durationFocusNode, false),
        (avgHrErr, _avgHrFocusNode, true),
        (maxHrErr, _maxHrFocusNode, true),
        (avgPaceErr, _avgPaceFocusNode, true),
        (elevationErr, _elevationFocusNode, true),
      ];
      for (final (err, node, inAdvanced) in orderedChecks) {
        if (err != null) {
          if (inAdvanced && !_advancedMetricsExpanded) {
            setState(() => _advancedMetricsExpanded = true);
            _advancedMetricsController.expand();
          }
          NumericFormValidators.reportError(context, err, focusNode: node);
          break;
        }
      }
      return;
    }

    setState(() {
      _isLoading = true;
    });

    // Capture values from controllers
    final distanceText = _distanceController.text;
    final avgHrText = _avgHeartRateController.text;
    final maxHrText = _maxHeartRateController.text;
    final avgPaceText = _avgPaceController.text;
    final elevText = _elevationController.text;
    final notesText = _notesController.text;
    final trainingTagText = _trainingTagController.text.trim();

    final units = UnitPreferencesService.instance;
    final parsedDistance = NumericFormValidators.parseDecimal(distanceText);
    final parsedAvgHr = NumericFormValidators.parseDecimal(avgHrText);
    final parsedMaxHr = NumericFormValidators.parseDecimal(maxHrText);
    final parsedAvgPace = NumericFormValidators.parseDecimal(avgPaceText);
    final parsedElev = NumericFormValidators.parseDecimal(elevText);

    final finalDistance = parsedDistance != null
        ? units.distanceToKm(parsedDistance)
        : _distance;
    final finalElev = parsedElev != null
        ? units.elevationToMeters(parsedElev)
        : null;
    final finalAvgPace = (parsedAvgPace != null && parsedAvgPace > 0)
        ? TrainingSession.normalizeAveragePaceMinutesPerKm(
            units.paceToMinPerKm(parsedAvgPace),
          )
        : (finalDistance > 0 && _duration.inSeconds > 0
              ? (_duration.inSeconds / 60.0) / finalDistance
              : null);

    // Reconcile telemetry only when scalar distance, duration, or route removal changes.
    // Metadata-only edits preserve all recorded streams, splits, zones, and movingTime.
    final baseSession = _pendingTrimmedSession ?? widget.session;
    final bool distanceChanged =
        baseSession != null &&
        (finalDistance - baseSession.distance).abs() > 0.01;
    final bool durationChanged =
        baseSession != null &&
        (_duration.inSeconds - baseSession.duration.inSeconds).abs() >= 1;
    final bool routeRemoved =
        baseSession != null &&
        (baseSession.route?.isNotEmpty ?? false) &&
        (_route == null || _route!.isEmpty);
    final bool shouldClearStaleTelemetry =
        distanceChanged || durationChanged || routeRemoved;

    final session = baseSession != null
        ? baseSession.copyWith(
            dateTime: _dateTime,
            distance: finalDistance,
            duration: _duration,
            movingTime: durationChanged ? _duration : baseSession.movingTime,
            heartRateZone: _heartRateZone,
            paceZone: _paceZone,
            perceivedExertion: _perceivedExertion,
            notes: notesText.isNotEmpty ? notesText : null,
            clearNotes: notesText.isEmpty,
            route: _route,
            clearRoute: _route == null,
            averageHeartRate: parsedAvgHr,
            maxHeartRate: parsedMaxHr,
            averagePace: finalAvgPace,
            elevationGain: finalElev,
            activityType: _activityType,
            trainingTag: trainingTagText.isNotEmpty ? trainingTagText : null,
            clearTrainingTag: trainingTagText.isEmpty,
            equipmentId: _equipmentId,
            clearEquipmentId: _equipmentId == null,
            clearSplitsData: shouldClearStaleTelemetry,
            clearZoneBreakdown: shouldClearStaleTelemetry,
            clearTelemetryStreams:
                routeRemoved || distanceChanged || durationChanged,
          )
        : TrainingSession(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            dateTime: _dateTime,
            distance: finalDistance,
            duration: _duration,
            heartRateZone: _heartRateZone,
            paceZone: _paceZone,
            perceivedExertion: _perceivedExertion,
            notes: notesText.isNotEmpty ? notesText : null,
            route: _route,
            averageHeartRate: parsedAvgHr,
            maxHeartRate: parsedMaxHr,
            averagePace: finalAvgPace,
            elevationGain: finalElev,
            activityType: _activityType,
            trainingTag: trainingTagText.isNotEmpty ? trainingTagText : null,
            equipmentId: _equipmentId,
          );

    await _trainingService.saveTrainingSession(session);
    HapticService.success();

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _importRouteFromFile() async {
    try {
      final activities = await _importService.pickAndParseFiles();
      if (activities.isEmpty) return;

      final parsed = activities.first;
      if (parsed.route == null || parsed.route!.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            CyraSnackBar.build(
              message: 'No route found in the imported file'.tr(),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      setState(() {
        _route = parsed.route;

        // Pre-populate fields if currently empty/zero
        final units = UnitPreferencesService.instance;
        final distanceVal = double.tryParse(_distanceController.text) ?? 0.0;
        if (distanceVal == 0.0 && parsed.distanceKm > 0.0) {
          _distanceController.text = units
              .distanceInPreferredUnit(parsed.distanceKm)
              .toStringAsFixed(2);
        }

        final elevVal = double.tryParse(_elevationController.text) ?? 0.0;
        if (elevVal == 0.0 &&
            parsed.elevationGain != null &&
            parsed.elevationGain! > 0.0) {
          _elevationController.text = units
              .elevationInPreferredUnit(parsed.elevationGain!)
              .round()
              .toString();
        }

        if (_duration == const Duration(minutes: 0) &&
            parsed.duration > Duration.zero) {
          _duration = parsed.duration;
          _updateDurationDisplay();
        }

        if (_notesController.text.trim().isEmpty && parsed.name.isNotEmpty) {
          _notesController.text = parsed.name;
        }

        final avgHrVal = double.tryParse(_avgHeartRateController.text) ?? 0.0;
        if (avgHrVal == 0.0 && parsed.avgHeartRate != null) {
          _avgHeartRateController.text = parsed.avgHeartRate!
              .toInt()
              .toString();
        }

        final maxHrVal = double.tryParse(_maxHeartRateController.text) ?? 0.0;
        if (maxHrVal == 0.0 && parsed.maxHeartRate != null) {
          _maxHeartRateController.text = parsed.maxHeartRate!
              .toInt()
              .toString();
        }
      });

      if (mounted) {
        HapticService.success();
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'Route imported successfully'.tr(),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: '${'Failed to parse route'.tr()}: $e',
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _recordRouteLive() async {
    final session = await Navigator.of(context).push<TrainingSession?>(
      cyraPageRoute(
        routeName: '/activity_recording_screen',
        title: 'Activity Recording',
        builder: (context) =>
            const ActivityRecordingScreen(returnSessionOnly: true),
      ),
    );
    if (session == null) return;

    setState(() {
      _route = session.route;

      // Pre-populate fields
      final units = UnitPreferencesService.instance;
      _distanceController.text = units
          .distanceInPreferredUnit(session.distance)
          .toStringAsFixed(2);

      if (session.elevationGain != null && session.elevationGain! > 0.0) {
        _elevationController.text = units
            .elevationInPreferredUnit(session.elevationGain!)
            .round()
            .toString();
      }

      _duration = session.duration;
      _updateDurationDisplay();

      if (_notesController.text.trim().isEmpty &&
          session.notes != null &&
          session.notes!.isNotEmpty) {
        _notesController.text = session.notes!;
      }

      final avgHr = session.averageHeartRate;
      if (avgHr != null && avgHr > 0.0) {
        _avgHeartRateController.text = avgHr.toInt().toString();
      }

      final maxHr = session.maxHeartRate;
      if (maxHr != null && maxHr > 0.0) {
        _maxHeartRateController.text = maxHr.toInt().toString();
      }

      _activityType = session.activityType;
    });

    if (mounted) {
      HapticService.success();
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'Route recorded successfully'.tr(),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Widget? _buildEquipmentWarning() {
    if (_equipmentId == null || _equipmentSnapshot == null) return null;
    final usage = _equipmentSnapshot!.usageByEquipmentId[_equipmentId];
    if (usage == null) return null;

    final item = _equipmentList.firstWhere(
      (e) => e.id == _equipmentId,
      orElse: () => _equipmentList.first,
    );

    if (item.category != EquipmentCategory.runningShoes &&
        item.category != EquipmentCategory.spikes) {
      return null;
    }

    final double distance = usage.displayDistanceKm;
    final double cushioning = usage.cushioningIntegrity;

    final bool isCritical = cushioning < 0.20;
    final bool isLowCushioning = cushioning < 0.40;
    final bool isHighMileage = distance >= 500.0;

    if (!isLowCushioning && !isHighMileage) {
      return null;
    }

    final Color accentColor = isCritical
        ? const Color(0xFFFF2A85)
        : const Color(0xFFFFD700);
    final IconData icon = isCritical
        ? Icons.warning_amber_rounded
        : Icons.info_outline;

    String textKey;
    if (isCritical) {
      textKey =
          'Critical wear: Cushioning integrity is at \$percentage%. Consider replacing this shoe.';
    } else if (isHighMileage) {
      textKey =
          'Shoe exceeded 500 km: \$distance km. Cushioning integrity is \$percentage%.';
    } else {
      textKey =
          'Low cushioning: Integrity is at \$percentage%. We recommend adding a new pair to rotation.';
    }

    final percentageVal = (cushioning * 100).toStringAsFixed(0);
    final distanceVal = UnitPreferencesService.instance
        .distanceInPreferredUnit(distance)
        .toStringAsFixed(0);
    final rawText = isHighMileage && UnitPreferencesService.instance.isImperial
        ? textKey
              .tr()
              .replaceAll('500 km', '311 mi')
              .replaceAll(r'$distance km', r'$distance mi')
        : textKey.tr();
    final resolvedText = rawText
        .replaceAll('\$percentage', percentageVal)
        .replaceAll('\$distance', distanceVal);

    return Container(
      key: const ValueKey('equipment_warning_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withValues(alpha: 0.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accentColor, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCritical ? 'CRITICAL'.tr() : 'WARNING'.tr(),
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  resolvedText,
                  style: const TextStyle(
                    color: Color(0xFFE2E8F0),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget? _buildWeatherGearAdvisor() {
    if (_equipmentId == null ||
        _weatherData == null ||
        _equipmentList.isEmpty) {
      return null;
    }

    final item = _equipmentList.firstWhere(
      (e) => e.id == _equipmentId,
      orElse: () => _equipmentList.first,
    );

    if (item.category != EquipmentCategory.runningShoes &&
        item.category != EquipmentCategory.spikes) {
      return null;
    }

    final String shoeName = item.name;
    final String shoeNameLower = shoeName.toLowerCase();

    // Analyze weather condition
    final String condition = _weatherData!.condition.toLowerCase();
    final double temp = _weatherData!.temperature;
    final bool isRainy =
        condition.contains('rain') ||
        condition.contains('dešt') ||
        condition.contains('sprinkl') ||
        condition.contains('drizzle') ||
        condition.contains('wet') ||
        condition.contains('bouř') ||
        condition.contains('storm') ||
        _weatherData!.weatherCode == 51 ||
        _weatherData!.weatherCode == 61 ||
        _weatherData!.weatherCode == 80;

    // Classify shoe type based on naming patterns
    final bool isCarbonPlated =
        shoeNameLower.contains('carbon') ||
        shoeNameLower.contains('vapor') ||
        shoeNameLower.contains('alpha') ||
        shoeNameLower.contains('meta') ||
        shoeNameLower.contains('elite') ||
        shoeNameLower.contains('race') ||
        shoeNameLower.contains('speed') ||
        shoeNameLower.contains('next') ||
        shoeNameLower.contains('pro') ||
        shoeNameLower.contains('flats');

    final bool isTrailShoe =
        shoeNameLower.contains('trail') ||
        shoeNameLower.contains('speedcross') ||
        shoeNameLower.contains('wildhorse') ||
        shoeNameLower.contains('terra') ||
        shoeNameLower.contains('sg') ||
        shoeNameLower.contains('speedgoat') ||
        shoeNameLower.contains('fuji') ||
        shoeNameLower.contains('hierro') ||
        shoeNameLower.contains('gore') ||
        shoeNameLower.contains('gtx');

    String? title;
    String? message;
    Color alertColor = const Color(0xFFF59E0B); // Amber default
    IconData alertIcon = Icons.lightbulb_rounded;

    if (isRainy && isCarbonPlated) {
      title = 'Traction Advisory: Racing Carbon Flat'.tr();
      message =
          'Wet road conditions detected. {shoeName} is a racing flat with smooth outsole. Wet surfaces increase slippage risk. Consider switching to your daily trainer with better rubber grip.'
              .trWith({'shoeName': shoeName});
      alertColor = const Color(0xFFEF4444); // Red
      alertIcon = Icons.warning_amber_rounded;
    } else if (isRainy &&
        _activityType == ActivityType.trailRunning &&
        !isTrailShoe) {
      title = 'Traction Alert: Road Shoe on Wet Trail'.tr();
      message =
          'Trail running on wet/muddy terrain requires deep lugged outsoles. {shoeName} is a road trainer. Slippery mud requires trail lugs for grip. Consider switching to trail gear.'
              .trWith({'shoeName': shoeName});
      alertColor = const Color(0xFFEF4444); // Red
      alertIcon = Icons.warning_amber_rounded;
    } else if (temp >= 28.0 &&
        (shoeNameLower.contains('shield') ||
            shoeNameLower.contains('gore') ||
            shoeNameLower.contains('gtx') ||
            shoeNameLower.contains('waterproof') ||
            shoeNameLower.contains('winflo'))) {
      title = 'Thermal Alert: Non-Breathable Upper'.tr();
      message =
          'High temperatures ({temp}) detected. {shoeName} uses a waterproof/shield membrane which severely limits breathability in heat, increasing blister risk. Switch to standard mesh.'
              .trWith({
                'temp': UnitPreferencesService.instance.formatTemperature(temp),
                'shoeName': shoeName,
              });
      alertColor = const Color(0xFFF97316); // Orange
      alertIcon = Icons.wb_sunny_rounded;
    } else if (temp <= 2.0 && isCarbonPlated) {
      title = 'Temperature Alert: Stiff Carbon Plate'.tr();
      message =
          'Freezing temperature ({temp}) causes carbon plates to stiffen excessively, altering gait biomechanics and increasing lower leg strain. A flexible training shoe is safer.'
              .trWith({
                'temp': UnitPreferencesService.instance.formatTemperature(temp),
              });
      alertColor = const Color(0xFF06B6D4); // Cyan
      alertIcon = Icons.ac_unit_rounded;
    }

    if (title == null || message == null) return null;

    return Container(
      key: const ValueKey('weather_gear_warning_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: alertColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: alertColor.withValues(alpha: 0.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: alertColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(alertIcon, color: alertColor, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    color: alertColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _buildInputDecoration({
    required String labelText,
    Widget? prefixIcon,
    String? hintText,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      labelStyle: const TextStyle(color: AppTheme.shellMuted, fontSize: 13.5),
      hintStyle: TextStyle(
        color: AppTheme.shellMuted.withValues(alpha: 0.65),
        fontSize: 13.5,
      ),
      prefixIcon: prefixIcon,
      prefixIconColor: AppTheme.shellMuted,
      filled: true,
      fillColor: AppTheme.shellSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppTheme.inputBorderColor,
          width: 1.0,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppTheme.inputBorderColor,
          width: 1.0,
        ),
      ),
      focusedBorder: AppTheme.lightFocusedBorder(borderRadius: 14),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFFF453A), width: 0.8),
      ),
    );
  }

  String? get _computedLivePace {
    final rawDist = double.tryParse(_distanceController.text);
    if (rawDist == null || rawDist <= 0 || _duration.inSeconds <= 0) {
      return null;
    }
    final distKm = UnitPreferencesService.instance.distanceToKm(rawDist);
    final totalSec = _duration.inSeconds;
    final secPerKm = totalSec / distKm;
    return RunCyraFormatters.formatPaceSeconds(secPerKm, includeUnit: true);
  }

  Widget _buildBorgRpeSelector() {
    final descriptions = {
      1: '1/10 – Very light (active recovery, no breathlessness)'.tr(context),
      2: '2/10 – Easy (light jog, effortless conversation)'.tr(context),
      3: '3/10 – Moderate (comfortable aerobic base)'.tr(context),
      4: '4/10 – Steady (base endurance, slight breathlessness)'.tr(context),
      5: '5/10 – Medium (tempo run, speaking in full sentences)'.tr(context),
      6: '6/10 – Challenging (sustainable brisk pace)'.tr(context),
      7: '7/10 – Hard (lactate threshold, short phrases only)'.tr(context),
      8: '8/10 – Very hard (interval pace, heavy breathing)'.tr(context),
      9: '9/10 – Extreme (near-maximal effort, sprint)'.tr(context),
      10: '10/10 – Maximal exhaustion (all-out finish)'.tr(context),
    };

    Color getRpeColor(int rpe) {
      if (rpe <= 2) return const Color(0xFF38BDF8);
      if (rpe <= 4) return const Color(0xFF30D158);
      if (rpe <= 6) return const Color(0xFFFFD60A);
      if (rpe <= 8) return const Color(0xFFFF9F0A);
      return const Color(0xFFFF453A);
    }

    final activeColor = getRpeColor(_perceivedExertion);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.shellBorder, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.bolt_rounded, color: activeColor, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Perceived Exertion (RPE)'.tr(),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: activeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: activeColor.withValues(alpha: 0.3),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  '$_perceivedExertion / 10',
                  style: TextStyle(
                    color: activeColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: List.generate(10, (index) {
                final step = index + 1;
                final isSelected = _perceivedExertion == step;
                final stepColor = getRpeColor(step);
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: index < 9 ? 4.0 : 0.0),
                    child: CyraFocusableTap(
                      selected: isSelected,
                      inMutuallyExclusiveGroup: true,
                      onTap: () {
                        HapticService.selection();
                        setState(() => _perceivedExertion = step);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        constraints: const BoxConstraints(minHeight: 36),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? stepColor
                              : stepColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected
                                ? stepColor
                                : AppTheme.shellBorder,
                            width: isSelected ? 1.5 : 0.8,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$step',
                          style: TextStyle(
                            color: isSelected
                                ? Colors.black
                                : AppTheme.shellText,
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            descriptions[_perceivedExertion] ?? '',
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  static Color _zoneColor(int zone) {
    switch (zone) {
      case 1:
        return const Color(0xFF5E5CE6);
      case 2:
        return const Color(0xFF0A84FF);
      case 3:
        return const Color(0xFF30D158);
      case 4:
        return const Color(0xFFFF9F0A);
      case 5:
        return const Color(0xFFFF453A);
      default:
        return const Color(0xFF8E8E93);
    }
  }

  Widget _buildActivityTypeSelector() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.shellBorder, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Activity Type'.tr().toUpperCase(),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: _supportedActivityTypes.map((type) {
                  final selected = _activityType == type;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: CyraFocusableTap(
                      selected: selected,
                      inMutuallyExclusiveGroup: true,
                      onTap: () {
                        if (_activityType == type) return;
                        HapticService.selection();
                        setState(() {
                          _activityType = type;
                          _equipmentId = null;
                          _loadEquipment();
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        constraints: const BoxConstraints(minHeight: 34),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFFFF5E3A).withValues(alpha: 0.14)
                              : AppTheme.shellBackground,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? const Color(0xFFFF5E3A)
                                : AppTheme.shellBorder,
                            width: selected ? 1.2 : 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _iconForActivity(type),
                              size: 15,
                              color: selected
                                  ? AppTheme.resolveLightForeground(
                                      const Color(0xFFFF5E3A),
                                      AppTheme.shellSurface,
                                      tintAlpha: 0.14,
                                      minRatio: 3.0,
                                    )
                                  : AppTheme.shellMuted,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              type.displayName,
                              style: TextStyle(
                                color: selected
                                    ? AppTheme.resolveLightForeground(
                                        const Color(0xFFFF5E3A),
                                        AppTheme.shellSurface,
                                        tintAlpha: 0.14,
                                        minRatio: 4.5,
                                      )
                                    : AppTheme.shellText,
                                fontSize: 12.5,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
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
          ),
        ],
      ),
    );
  }

  Widget _buildEquipmentSelector() {
    final selected = _equipmentId == null
        ? null
        : _equipmentList.where((e) => e.id == _equipmentId).firstOrNull;
    final usage = selected != null
        ? _equipmentSnapshot?.usageByEquipmentId[selected.id]
        : null;
    final distKm = usage?.displayDistanceKm ?? selected?.totalDistance ?? 0.0;
    final isCarbon =
        selected?.isCarbonPlated ?? (usage?.isCarbonPlated ?? false);
    final maxKm = selected?.maxDistanceKm ?? (isCarbon ? 350.0 : 700.0);
    final wearRatio = maxKm > 0 ? (distKm / maxKm).clamp(0.0, 1.0) : 0.0;
    final Color barColor = wearRatio >= 0.85
        ? const Color(0xFFFF453A)
        : wearRatio >= 0.65
        ? const Color(0xFFFF9F0A)
        : const Color(0xFF30D158);

    return CyraFocusableTap(
      key: const Key('equipment_dropdown'),
      onTap: _showEquipmentPickerSheet,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.shellSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.shellBorder, width: 0.9),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppTheme.shellBackground,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.shellBorder, width: 0.8),
                  ),
                  child: Icon(
                    selected != null
                        ? _getEquipmentIcon(selected.category)
                        : Icons.inventory_2_outlined,
                    color: selected != null
                        ? AppTheme.resolveLightForeground(
                            AppTheme.trackOrange,
                            AppTheme.shellBackground,
                            minRatio: 3.0,
                          )
                        : AppTheme.shellMuted,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Equipment'.tr().toUpperCase(),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        selected?.name ?? 'No equipment'.tr(),
                        style: TextStyle(
                          color: selected != null
                              ? AppTheme.shellText
                              : AppTheme.shellMuted,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (selected != null) ...[
                  Text(
                    '${RunCyraFormatters.formatDistanceKm(distKm, decimals: 0, includeUnit: false)} / ${RunCyraFormatters.formatDistanceKm(maxKm, decimals: 0)}',
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                const Icon(
                  Icons.unfold_more_rounded,
                  color: Color(0xFF8E8E93),
                  size: 18,
                ),
              ],
            ),
            if (selected != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: wearRatio,
                  minHeight: 4,
                  backgroundColor: AppTheme.progressTrackColor,
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                  semanticsLabel: 'Equipment wear'.tr(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showEquipmentPickerSheet() {
    HapticService.selection();
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Equipment'.tr(context),
      backgroundColor: AppTheme.shellSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.shellBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Equipment'.tr(),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SizedBox(
                      height: ((_equipmentList.length + 1) * 84.0).clamp(
                        0.0,
                        MediaQuery.sizeOf(ctx).height * 0.55,
                      ),
                      child: Semantics(
                        role: SemanticsRole.radioGroup,
                        container: true,
                        explicitChildNodes: true,
                        child: ListView.separated(
                          itemCount: _equipmentList.length + 1,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            if (idx == 0) {
                              return _buildEquipmentOptionTile(
                                ctx: ctx,
                                isSelected: _equipmentId == null,
                                title: 'No equipment'.tr(),
                                subtitle: null,
                                icon: Icons.block_rounded,
                                onTap: () {
                                  HapticService.selection();
                                  setState(() => _equipmentId = null);
                                  Navigator.pop(ctx);
                                },
                              );
                            }
                            final e = _equipmentList[idx - 1];
                            final usage =
                                _equipmentSnapshot?.usageByEquipmentId[e.id];
                            final dist =
                                usage?.displayDistanceKm ?? e.totalDistance;
                            final isCarbon =
                                e.isCarbonPlated ??
                                (usage?.isCarbonPlated ?? false);
                            final maxKm =
                                e.maxDistanceKm ?? (isCarbon ? 350.0 : 700.0);
                            final integrityPct =
                                ((usage?.cushioningIntegrity ??
                                            (1.0 - (dist / maxKm)).clamp(
                                              0.0,
                                              1.0,
                                            )) *
                                        100)
                                    .round();
                            return _buildEquipmentOptionTile(
                              ctx: ctx,
                              isSelected: _equipmentId == e.id,
                              title: e.name,
                              subtitle:
                                  '${RunCyraFormatters.formatDistanceKm(dist, decimals: 0, includeUnit: false)} / ${RunCyraFormatters.formatDistanceKm(maxKm, decimals: 0)} • $integrityPct%',
                              icon: _getEquipmentIcon(e.category),
                              isDefault: e.isDefault,
                              onTap: () {
                                HapticService.selection();
                                setState(() => _equipmentId = e.id);
                                Navigator.pop(ctx);
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEquipmentOptionTile({
    required BuildContext ctx,
    required bool isSelected,
    required String title,
    required String? subtitle,
    required IconData icon,
    bool isDefault = false,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFFFF5E3A).withValues(alpha: 0.12)
              : AppTheme.shellBackground,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? const Color(0xFFFF5E3A) : AppTheme.shellBorder,
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected
                  ? AppTheme.resolveLightForeground(
                      AppTheme.trackOrange,
                      AppTheme.shellSurface,
                      tintAlpha: 0.12,
                      minRatio: 3.0,
                    )
                  : AppTheme.shellMuted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isDefault) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.shellSurface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppTheme.shellBorder),
                          ),
                          child: Text(
                            'Default'.tr(),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 11.5,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_circle_rounded,
                color: AppTheme.resolveLightForeground(
                  AppTheme.trackOrange,
                  AppTheme.shellSurface,
                  tintAlpha: 0.12,
                  minRatio: 3.0,
                ),
                size: 18,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildZoneSelectorCard({
    required String title,
    required IconData icon,
    required int selectedZone,
    required String description,
    required ValueChanged<int> onSelect,
  }) {
    final activeColor = _zoneColor(selectedZone);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.shellBorder, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: activeColor, size: 17),
              const SizedBox(width: 8),
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  'Z$selectedZone • $description',
                  style: TextStyle(
                    color: activeColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: List.generate(5, (index) {
                final zone = index + 1;
                final isSelected = selectedZone == zone;
                final zoneColor = _zoneColor(zone);
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: index < 4 ? 6.0 : 0.0),
                    child: CyraFocusableTap(
                      selected: isSelected,
                      inMutuallyExclusiveGroup: true,
                      onTap: () {
                        HapticService.selection();
                        onSelect(zone);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        constraints: const BoxConstraints(minHeight: 36),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? zoneColor.withValues(alpha: 0.16)
                              : AppTheme.shellBackground,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? zoneColor
                                : AppTheme.shellBorder,
                            width: isSelected ? 1.2 : 0.8,
                          ),
                        ),
                        child: Text(
                          'Z$zone',
                          style: TextStyle(
                            color: isSelected ? zoneColor : AppTheme.shellMuted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditMode = widget.session != null;

    return AppSectionScaffold(
      title: Text(
        isEditMode ? 'Edit Training Session'.tr() : 'Add Training Session'.tr(),
      ),
      body: _isLoading
          ? Center(
              child: Semantics(
                liveRegion: true,
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading'.tr(),
                ),
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  GpsRouteRecordingCard(
                    onRouteCompleted: (distKm, durationSec, elevationM) {
                      HapticService.success();
                      final units = UnitPreferencesService.instance;
                      setState(() {
                        _distance = distKm;
                        _distanceController.text = units
                            .distanceInPreferredUnit(distKm)
                            .toStringAsFixed(2);
                        _duration = Duration(seconds: durationSec);
                        final mins = durationSec ~/ 60;
                        final secs = durationSec % 60;
                        _durationDisplayController.text =
                            '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
                        _elevationGain = elevationM;
                        _elevationController.text = units
                            .elevationInPreferredUnit(elevationM)
                            .toStringAsFixed(0);
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        CyraSnackBar.build(
                          message: units.isImperial
                              ? 'GPS Route Attached: {distance} mi, +{elevation} ft elevation gain!'
                                    .trWith({
                                      'distance': units
                                          .distanceInPreferredUnit(distKm)
                                          .toStringAsFixed(2),
                                      'elevation': units
                                          .elevationInPreferredUnit(elevationM)
                                          .toStringAsFixed(0),
                                    })
                              : 'GPS Route Attached: {distance} km, +{elevation} m elevation gain!'
                                    .trWith({
                                      'distance': distKm.toStringAsFixed(2),
                                      'elevation': elevationM.toStringAsFixed(
                                        0,
                                      ),
                                    }),
                          backgroundColor: const Color(0xFF10B981),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  // Date and Time
                  CyraGroupedSection(
                    header: 'Schedule'.tr(),
                    margin: const EdgeInsets.only(bottom: 16.0),
                    children: [
                      CyraGroupedTile(
                        leading: const CyraGroupedIcon(
                          icon: Icons.calendar_today_rounded,
                          backgroundColor: Color(0xFF38BDF8),
                        ),
                        title: 'Date'.tr(),
                        valueText: DateFormat.yMMMd().format(_dateTime),
                        onTap: () => _selectDate(context),
                      ),
                      CyraGroupedTile(
                        leading: const CyraGroupedIcon(
                          icon: Icons.access_time_rounded,
                          backgroundColor: Color(0xFF8B5CF6),
                        ),
                        title: 'Time'.tr(),
                        valueText: DateFormat.Hm().format(_dateTime),
                        onTap: () => _selectTime(context),
                      ),
                    ],
                  ),
                  if (_route != null && _route!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        height: 180,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppTheme.shellBorder,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Stack(
                          children: [
                            AccessibleMapScope(
                              label: 'Route preview map'.tr(context),
                              mapController: _routePreviewMapController,
                              child: FlutterMap(
                                mapController: _routePreviewMapController,
                                options: MapOptions(
                                  initialCenter: ll.LatLng(
                                    _route!.first.latitude,
                                    _route!.first.longitude,
                                  ),
                                  initialZoom: 14.0,
                                  interactionOptions: const InteractionOptions(
                                    flags:
                                        InteractiveFlag.all &
                                        ~InteractiveFlag.rotate,
                                  ),
                                ),
                                children: [
                                  MapTilePresets.outdoor(darkMode: true),
                                  PolylineLayer(
                                    polylines: [
                                      Polyline(
                                        points: _route!
                                            .map(
                                              (p) => ll.LatLng(
                                                p.latitude,
                                                p.longitude,
                                              ),
                                            )
                                            .toList(),
                                        color: const Color(0xFFFF5A36),
                                        strokeWidth: 4.0,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              bottom: 8,
                              left: 8,
                              child: MapDirectionalPanOverlay(
                                mapController: _routePreviewMapController,
                                darkMode: true,
                              ),
                            ),
                            Positioned(
                              bottom: 8,
                              right: 8,
                              child: SinglePointerZoomControls(
                                onZoomIn: () =>
                                    SinglePointerZoomControls.zoomMapBy(
                                      _routePreviewMapController,
                                      1.0,
                                    ),
                                onZoomOut: () =>
                                    SinglePointerZoomControls.zoomMapBy(
                                      _routePreviewMapController,
                                      -1.0,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              HapticService.selection();
                              final removedRoute = _route;
                              setState(() {
                                _route = null;
                              });
                              if (removedRoute != null) {
                                final messenger = ScaffoldMessenger.of(context);
                                messenger.clearSnackBars();
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text('Route removed'.tr(context)),
                                    duration: const Duration(days: 1),
                                    showCloseIcon: true,
                                    action: SnackBarAction(
                                      label: 'Undo'.tr(context),
                                      onPressed: () {
                                        if (!mounted) return;
                                        setState(() {
                                          _route = removedRoute;
                                        });
                                      },
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                            ),
                            label: Text(
                              'Remove route'.tr(),
                              style: const TextStyle(color: Colors.redAccent),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.redAccent),
                            ).withFocusRingSide(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              HapticService.selection();
                              _importRouteFromFile();
                            },
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text('Change route'.tr()),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.shellSurface,
                              foregroundColor: AppTheme.shellText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              final route = _route;
                              if (route == null || route.length < 2) return;
                              final km =
                                  ActivityTrimService.recalculateGpsDistanceKm(
                                    route,
                                    totalDurationSeconds: _duration.inSeconds
                                        .toDouble(),
                                    isCyclingLike: _activityType.isCyclingLike,
                                  );
                              if (km <= 0) return;
                              final units = UnitPreferencesService.instance;
                              setState(() {
                                _distance = km;
                                _distanceController.text = units
                                    .distanceInPreferredUnit(km)
                                    .toStringAsFixed(2);
                                if (_duration.inSeconds > 0) {
                                  _averagePace =
                                      (_duration.inSeconds / 60.0) / km;
                                  _avgPaceController.text = units
                                      .paceMinPerKmInPreferredUnit(
                                        _averagePace!,
                                      )
                                      .toStringAsFixed(2);
                                }
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                CyraSnackBar.build(
                                  message: 'Distance recalculated from GPS.'.tr(
                                    context,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.straighten_rounded,
                              size: 18,
                            ),
                            label: Text('Recalculate distance'.tr(context)),
                          ),
                        ),
                        if (widget.session != null) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _showTrimDialog(context),
                              icon: const Icon(
                                Icons.content_cut_rounded,
                                size: 18,
                              ),
                              label: Text('Trim start / end'.tr(context)),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                  ] else ...[
                    const SizedBox(height: 8),
                    CyraCard(
                      onTap: () {
                        HapticService.selection();
                        _importRouteFromFile();
                      },
                      radius: 18,
                      elevation: CyraElevation.e0,
                      padding: const EdgeInsets.symmetric(
                        vertical: 18,
                        horizontal: 16,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.map_outlined,
                            color: AppTheme.shellMuted,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Import route from file'.tr(),
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    CyraCard(
                      onTap: () {
                        HapticService.selection();
                        _recordRouteLive();
                      },
                      radius: 18,
                      elevation: CyraElevation.e0,
                      padding: const EdgeInsets.symmetric(
                        vertical: 18,
                        horizontal: 16,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.play_circle_outline_rounded,
                            color: Colors.redAccent.withValues(alpha: 0.8),
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Record route live with GPS'.tr(),
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Activity Type
                  _buildActivityTypeSelector(),
                  const SizedBox(height: 16),

                  // Equipment
                  if (_equipmentList.isNotEmpty) _buildEquipmentSelector(),
                  if (_buildEquipmentWarning() != null) ...[
                    const SizedBox(height: 12),
                    _buildEquipmentWarning()!,
                  ],
                  if (_buildWeatherGearAdvisor() != null) ...[
                    const SizedBox(height: 12),
                    _buildWeatherGearAdvisor()!,
                  ],
                  const SizedBox(height: 16),

                  InputDecorator(
                    decoration: _buildInputDecoration(
                      labelText: 'Training Label'.tr(),
                      prefixIcon: const Icon(Icons.label_outline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: _trainingTagController,
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontSize: 14,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Training Label'.tr(),
                            hintText: 'Easy run, intervals, race...'.tr(),
                            hintStyle: TextStyle(
                              color: AppTheme.shellMuted.withValues(
                                alpha: 0.65,
                              ),
                              fontSize: 13.5,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.only(
                              top: 4,
                              bottom: 8,
                            ),
                          ),
                          textCapitalization: TextCapitalization.sentences,
                          onChanged: (value) {
                            setState(() {
                              _trainingTag = value.trim().isEmpty
                                  ? null
                                  : value.trim();
                            });
                          },
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ..._trainingTagSuggestions.map((tag) {
                              final isSelected =
                                  _normalizeTrainingTag(
                                    _trainingTagController.text,
                                  ) ==
                                  _normalizeTrainingTag(tag);
                              return ChoiceChip(
                                label: Text(
                                  tag,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? Colors.white
                                        : AppTheme.shellText,
                                  ),
                                ),
                                selected: isSelected,
                                selectedColor: const Color(0xFF0A84FF),
                                backgroundColor: AppTheme.shellBackground,
                                side: BorderSide(
                                  color: isSelected
                                      ? Colors.transparent
                                      : AppTheme.shellBorder,
                                  width: 0.8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                onSelected: (_) {
                                  HapticService.selection();
                                  setState(() {
                                    _trainingTagController.text = tag;
                                    _trainingTag = tag;
                                  });
                                },
                              );
                            }),
                            ActionChip(
                              label: Text(
                                'Clear'.tr(),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.shellMuted,
                                ),
                              ),
                              backgroundColor: AppTheme.shellBackground,
                              side: const BorderSide(
                                color: AppTheme.shellBorder,
                                width: 0.8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onPressed: () {
                                HapticService.selection();
                                setState(() {
                                  _trainingTagController.clear();
                                  _trainingTag = null;
                                });
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Distance
                  TextFormField(
                    controller: _distanceController,
                    focusNode: _distanceFocusNode,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 15,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                    decoration: _buildInputDecoration(
                      labelText: UnitPreferencesService.instance.isImperial
                          ? 'Distance (mi)'.tr()
                          : 'Distance (km)'.tr(),
                      prefixIcon: const Icon(Icons.straighten),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter distance'.tr();
                      }
                      if (double.tryParse(value) == null ||
                          double.parse(value) <= 0) {
                        return 'Please enter a valid distance'.tr();
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Duration
                  TextFormField(
                    controller: _durationDisplayController,
                    focusNode: _durationFocusNode,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 15,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                    decoration: _buildInputDecoration(
                      labelText: 'Duration (HH:MM)'.tr(),
                      prefixIcon: const Icon(Icons.timer),
                    ),
                    onTap: () {
                      HapticService.selection();
                      _selectDuration(context);
                    },
                    readOnly: true,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter duration'.tr();
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _distanceController,
                    builder: (context, _, _) {
                      final livePace = _computedLivePace;
                      if (livePace == null) {
                        return const SizedBox(height: 4);
                      }
                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.shellSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(
                              0xFF0A84FF,
                            ).withValues(alpha: 0.35),
                            width: 0.9,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.speed_rounded,
                              size: 18,
                              color: Color(0xFF0A84FF),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Calculated average pace: '.tr(context),
                              style: const TextStyle(
                                color: AppTheme.shellMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              livePace,
                              style: const TextStyle(
                                color: Color(0xFF0A84FF),
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  // Heart Rate Zone
                  _buildZoneSelectorCard(
                    title: 'Heart Rate Zone'.tr(),
                    icon: Icons.favorite_rounded,
                    selectedZone: _heartRateZone,
                    description: _getHRZoneDescription(_heartRateZone),
                    onSelect: (zone) => setState(() => _heartRateZone = zone),
                  ),
                  const SizedBox(height: 16),

                  // Pace Zone
                  _buildZoneSelectorCard(
                    title: 'Pace Zone'.tr(),
                    icon: Icons.speed_rounded,
                    selectedZone: _paceZone,
                    description: _getPaceZoneDescription(_paceZone),
                    onSelect: (zone) => setState(() => _paceZone = zone),
                  ),
                  const SizedBox(height: 16),

                  // Perceived Exertion (Borg RPE 1-10 Scrubber)
                  _buildBorgRpeSelector(),
                  const SizedBox(height: 16),

                  // Optional fields
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.shellSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.shellBorder,
                        width: 0.9,
                      ),
                    ),
                    child: Theme(
                      data: Theme.of(
                        context,
                      ).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        key: const PageStorageKey<String>(
                          'advanced_metrics_tile',
                        ),
                        controller: _advancedMetricsController,
                        maintainState: true,
                        initiallyExpanded: _advancedMetricsExpanded,
                        onExpansionChanged: (expanded) =>
                            _advancedMetricsExpanded = expanded,
                        title: Text(
                          'Advanced Metrics'.tr(),
                          style: const TextStyle(
                            color: AppTheme.shellText,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        leading: const Icon(
                          Icons.show_chart,
                          color: Color(0xFF0A84FF),
                          size: 20,
                        ),
                        iconColor: AppTheme.shellText,
                        collapsedIconColor: AppTheme.shellMuted,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                            child: Column(
                              children: [
                                TextFormField(
                                  controller: _avgHeartRateController,
                                  focusNode: _avgHrFocusNode,
                                  validator: (v) =>
                                      NumericFormValidators.optionalBoundedInt(
                                        v,
                                        fieldLabel: 'Average Heart Rate (bpm)'
                                            .tr(),
                                        min: 30,
                                        max: 240,
                                        unit: 'bpm',
                                        context: context,
                                      ),
                                  style: const TextStyle(
                                    color: AppTheme.shellText,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  decoration: _buildInputDecoration(
                                    labelText: 'Average Heart Rate (bpm)'.tr(),
                                    prefixIcon: const Icon(Icons.favorite),
                                  ),
                                  keyboardType: TextInputType.number,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _maxHeartRateController,
                                  focusNode: _maxHrFocusNode,
                                  validator: (v) {
                                    final err =
                                        NumericFormValidators.optionalBoundedInt(
                                          v,
                                          fieldLabel: 'Max Heart Rate (bpm)'
                                              .tr(),
                                          min: 30,
                                          max: 250,
                                          unit: 'bpm',
                                          context: context,
                                        );
                                    if (err != null) return err;
                                    final maxHr =
                                        NumericFormValidators.parseInt(v);
                                    final avgHr =
                                        NumericFormValidators.parseInt(
                                          _avgHeartRateController.text,
                                        );
                                    if (maxHr != null &&
                                        avgHr != null &&
                                        maxHr < avgHr) {
                                      return 'Max heart rate must be greater than or equal to average heart rate.'
                                          .tr(context);
                                    }
                                    return null;
                                  },
                                  style: const TextStyle(
                                    color: AppTheme.shellText,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  decoration: _buildInputDecoration(
                                    labelText: 'Max Heart Rate (bpm)'.tr(),
                                    prefixIcon: const Icon(Icons.favorite),
                                  ),
                                  keyboardType: TextInputType.number,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _avgPaceController,
                                  focusNode: _avgPaceFocusNode,
                                  validator: (v) =>
                                      NumericFormValidators.optionalPositiveDecimal(
                                        v,
                                        fieldLabel:
                                            UnitPreferencesService
                                                .instance
                                                .isImperial
                                            ? 'Average Pace (min/mi)'.tr()
                                            : 'Average Pace (min/km)'.tr(),
                                        context: context,
                                      ),
                                  style: const TextStyle(
                                    color: AppTheme.shellText,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  decoration: _buildInputDecoration(
                                    labelText:
                                        UnitPreferencesService
                                            .instance
                                            .isImperial
                                        ? 'Average Pace (min/mi)'.tr()
                                        : 'Average Pace (min/km)'.tr(),
                                    prefixIcon: const Icon(Icons.speed),
                                  ),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _elevationController,
                                  focusNode: _elevationFocusNode,
                                  validator: (v) =>
                                      NumericFormValidators.optionalNonNegativeDecimal(
                                        v,
                                        fieldLabel:
                                            UnitPreferencesService
                                                .instance
                                                .isImperial
                                            ? 'Elevation Gain (ft)'.tr()
                                            : 'Elevation Gain (m)'.tr(),
                                        context: context,
                                      ),
                                  style: const TextStyle(
                                    color: AppTheme.shellText,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  decoration: _buildInputDecoration(
                                    labelText:
                                        UnitPreferencesService
                                            .instance
                                            .isImperial
                                        ? 'Elevation Gain (ft)'.tr()
                                        : 'Elevation Gain (m)'.tr(),
                                    prefixIcon: const Icon(Icons.terrain),
                                  ),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Notes
                  TextFormField(
                    controller: _notesController,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 14,
                    ),
                    decoration: _buildInputDecoration(
                      labelText: 'Notes'.tr(),
                      prefixIcon: const Icon(Icons.note),
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 24),

                  // Save Button
                  CyraButton(
                    label: 'Save Training Session'.tr(),
                    icon: Icons.check_circle_rounded,
                    expand: true,
                    onPressed: _saveSession,
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    HapticService.selection();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _dateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _dateTime) {
      HapticService.selection();
      setState(() {
        _dateTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _dateTime.hour,
          _dateTime.minute,
        );
      });
    }
  }

  Future<void> _selectTime(BuildContext context) async {
    HapticService.selection();
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dateTime),
    );
    if (picked != null) {
      HapticService.selection();
      setState(() {
        _dateTime = DateTime(
          _dateTime.year,
          _dateTime.month,
          _dateTime.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  Future<void> _showTrimDialog(BuildContext context) async {
    final base = _pendingTrimmedSession ?? widget.session;
    if (base == null) return;
    final startCtrl = TextEditingController(text: '0');
    final endCtrl = TextEditingController(text: '0');
    String? startFieldError;
    String? endFieldError;
    String? errorText;
    final errorColor = AppTheme.resolveLightForeground(
      Colors.redAccent,
      AppTheme.shellSurface,
      minRatio: 4.5,
    );
    try {
      final applied = await showDialog<TrainingSession>(
        context: context,
        builder: (dialogCtx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            scrollable: true,
            title: Text('Trim start / end'.tr(ctx)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: startCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) {
                    if (startFieldError != null || errorText != null) {
                      setDialogState(() {
                        startFieldError = null;
                        errorText = null;
                      });
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Trim start (s)'.tr(ctx),
                    errorText: startFieldError,
                    errorStyle: TextStyle(color: errorColor, fontSize: 12),
                    errorMaxLines: 3,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: endCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) {
                    if (endFieldError != null || errorText != null) {
                      setDialogState(() {
                        endFieldError = null;
                        errorText = null;
                      });
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'Trim end (s)'.tr(ctx),
                    errorText: endFieldError,
                    errorStyle: TextStyle(color: errorColor, fontSize: 12),
                    errorMaxLines: 3,
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      errorText!,
                      style: TextStyle(color: errorColor, fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text('Cancel'.tr(ctx)),
              ),
              FilledButton(
                onPressed: () {
                  final parsedStart = int.tryParse(startCtrl.text.trim());
                  final parsedEnd = int.tryParse(endCtrl.text.trim());
                  final nextStartErr = (parsedStart == null || parsedStart < 0)
                      ? 'Trim values must be non-negative.'.tr(ctx)
                      : null;
                  final nextEndErr = (parsedEnd == null || parsedEnd < 0)
                      ? 'Trim values must be non-negative.'.tr(ctx)
                      : null;
                  if (nextStartErr != null || nextEndErr != null) {
                    setDialogState(() {
                      startFieldError = nextStartErr;
                      endFieldError = nextEndErr;
                      errorText = null;
                    });
                    return;
                  }
                  try {
                    final next = const ActivityTrimService().trimSession(
                      base,
                      trimStartSeconds: parsedStart!,
                      trimEndSeconds: parsedEnd!,
                    );
                    Navigator.of(ctx).pop(next);
                  } on ActivityTrimValidationException catch (e) {
                    final localized = switch (e.code) {
                      ActivityTrimErrorCode.negativeTrim =>
                        'Trim values must be non-negative.'.tr(ctx),
                      ActivityTrimErrorCode.durationTooShort =>
                        'Trimmed activity must retain at least {seconds} seconds.'
                            .trWith({
                              'seconds':
                                  '${e.minimumValue ?? ActivityTrimService.minRemainingSeconds}',
                            }, ctx),
                      ActivityTrimErrorCode.routeTooShort =>
                        'Trimmed route must retain at least {points} GPS points.'
                            .trWith({
                              'points':
                                  '${e.minimumValue ?? ActivityTrimService.minRemainingRoutePoints}',
                            }, ctx),
                    };
                    setDialogState(() => errorText = localized);
                  } on ArgumentError catch (e) {
                    setDialogState(() => errorText = '${e.message}');
                  }
                },
                child: Text('Apply trim'.tr(ctx)),
              ),
            ],
          ),
        ),
      );
      if (applied == null || !mounted) return;
      final units = UnitPreferencesService.instance;
      setState(() {
        _pendingTrimmedSession = applied;
        _dateTime = applied.dateTime;
        _distance = applied.distance;
        _distanceController.text = units
            .distanceInPreferredUnit(applied.distance)
            .toStringAsFixed(2);
        _duration = applied.duration;
        _updateDurationDisplay();
        _route = applied.route;
        _averagePace = applied.averagePace;
        if (applied.averagePace != null) {
          _avgPaceController.text = units
              .paceMinPerKmInPreferredUnit(applied.averagePace!)
              .toStringAsFixed(2);
        }
        _averageHeartRate = applied.averageHeartRate;
        _maxHeartRate = applied.maxHeartRate;
      });
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(message: 'Activity trimmed.'.tr(context)),
      );
    } finally {
      startCtrl.dispose();
      endCtrl.dispose();
    }
  }

  Future<void> _selectDuration(BuildContext context) async {
    int selectedHours = _duration.inHours.clamp(0, 11);
    int selectedMinutes = _duration.inMinutes.remainder(60).clamp(0, 59);
    int selectedSeconds = _duration.inSeconds.remainder(60).clamp(0, 59);
    final hoursController = FixedExtentScrollController(
      initialItem: selectedHours,
    );
    final minutesController = FixedExtentScrollController(
      initialItem: selectedMinutes,
    );
    final secondsController = FixedExtentScrollController(
      initialItem: selectedSeconds,
    );

    Map<String, int>? result;
    bool hoursFocused = false;
    bool minutesFocused = false;
    bool secondsFocused = false;
    try {
      result = await showDialog<Map<String, int>>(
        context: context,
        builder: (BuildContext context) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              void setHours(int next) {
                final clamped = next.clamp(0, 11);
                if (clamped == selectedHours) return;
                HapticService.selection();
                setDialogState(() => selectedHours = clamped);
                if (hoursController.hasClients) {
                  hoursController.jumpToItem(clamped);
                }
              }

              void setMinutes(int next) {
                final clamped = next.clamp(0, 59);
                if (clamped == selectedMinutes) return;
                HapticService.selection();
                setDialogState(() => selectedMinutes = clamped);
                if (minutesController.hasClients) {
                  minutesController.jumpToItem(clamped);
                }
              }

              void setSeconds(int next) {
                final clamped = next.clamp(0, 59);
                if (clamped == selectedSeconds) return;
                HapticService.selection();
                setDialogState(() => selectedSeconds = clamped);
                if (secondsController.hasClients) {
                  secondsController.jumpToItem(clamped);
                }
              }

              final textScaler = MediaQuery.textScalerOf(context);
              final wheelItemExtent = math.max(
                40.0,
                textScaler.scale(24.0) * 1.5,
              );
              final wheelContainerHeight = math.min(
                MediaQuery.sizeOf(context).height * 0.55,
                math.max(248.0, wheelItemExtent * 4.5 + 68.0),
              );

              return AlertDialog(
                scrollable: true,
                title: Text('Select Duration'.tr()),
                content: SizedBox(
                  height: wheelContainerHeight,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Hours picker
                      Expanded(
                        child: Semantics(
                          label: 'Hours'.tr(),
                          value: '$selectedHours',
                          increasedValue: selectedHours < 11
                              ? '${selectedHours + 1}'
                              : null,
                          decreasedValue: selectedHours > 0
                              ? '${selectedHours - 1}'
                              : null,
                          onIncrease: selectedHours < 11
                              ? () => setHours(selectedHours + 1)
                              : null,
                          onDecrease: selectedHours > 0
                              ? () => setHours(selectedHours - 1)
                              : null,
                          child: CallbackShortcuts(
                            bindings: <ShortcutActivator, VoidCallback>{
                              const SingleActivator(
                                LogicalKeyboardKey.arrowUp,
                              ): () =>
                                  setHours(selectedHours + 1),
                              const SingleActivator(
                                LogicalKeyboardKey.arrowDown,
                              ): () =>
                                  setHours(selectedHours - 1),
                              const SingleActivator(
                                LogicalKeyboardKey.home,
                              ): () =>
                                  setHours(0),
                              const SingleActivator(
                                LogicalKeyboardKey.end,
                              ): () =>
                                  setHours(11),
                            },
                            child: Focus(
                              onFocusChange: (focused) {
                                if (hoursFocused != focused) {
                                  setDialogState(() => hoursFocused = focused);
                                }
                              },
                              child: DecoratedBox(
                                position: DecorationPosition.foreground,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: hoursFocused
                                      ? Border.all(
                                          color: AppTheme.focusRingColor,
                                          width: 2.5,
                                        )
                                      : null,
                                ),
                                child: Column(
                                  children: [
                                    Text('Hours'.tr()),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        IconButton(
                                          tooltip: 'Decrease hours'.tr(),
                                          onPressed: selectedHours > 0
                                              ? () =>
                                                    setHours(selectedHours - 1)
                                              : null,
                                          constraints: const BoxConstraints(
                                            minWidth: 36,
                                            minHeight: 36,
                                          ),
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.remove_rounded,
                                            size: 18,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Increase hours'.tr(),
                                          onPressed: selectedHours < 11
                                              ? () =>
                                                    setHours(selectedHours + 1)
                                              : null,
                                          constraints: const BoxConstraints(
                                            minWidth: 36,
                                            minHeight: 36,
                                          ),
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.add_rounded,
                                            size: 18,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Expanded(
                                      child: ListWheelScrollView.useDelegate(
                                        itemExtent: wheelItemExtent,
                                        perspective: 0.003,
                                        diameterRatio: 1.5,
                                        controller: hoursController,
                                        onSelectedItemChanged: (index) {
                                          HapticService.selection();
                                          setDialogState(() {
                                            selectedHours = index;
                                          });
                                        },
                                        childDelegate:
                                            ListWheelChildBuilderDelegate(
                                              childCount: 12,
                                              builder: (context, index) {
                                                return Center(
                                                  child: Text(
                                                    '$index',
                                                    style: TextStyle(
                                                      fontSize: 24,
                                                      fontFeatures: const [
                                                        ui.FontFeature.tabularFigures(),
                                                      ],
                                                      fontWeight:
                                                          index == selectedHours
                                                          ? FontWeight.bold
                                                          : FontWeight.normal,
                                                      color:
                                                          index == selectedHours
                                                          ? Theme.of(context)
                                                                .colorScheme
                                                                .primary
                                                          : AppTheme.shellMuted,
                                                    ),
                                                  ),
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
                      Text(':'.tr(), style: const TextStyle(fontSize: 32)),
                      // Minutes picker
                      Expanded(
                        child: Semantics(
                          label: 'Minutes'.tr(),
                          value: selectedMinutes.toString().padLeft(2, '0'),
                          increasedValue: selectedMinutes < 59
                              ? (selectedMinutes + 1).toString().padLeft(2, '0')
                              : null,
                          decreasedValue: selectedMinutes > 0
                              ? (selectedMinutes - 1).toString().padLeft(2, '0')
                              : null,
                          onIncrease: selectedMinutes < 59
                              ? () => setMinutes(selectedMinutes + 1)
                              : null,
                          onDecrease: selectedMinutes > 0
                              ? () => setMinutes(selectedMinutes - 1)
                              : null,
                          child: CallbackShortcuts(
                            bindings: <ShortcutActivator, VoidCallback>{
                              const SingleActivator(
                                LogicalKeyboardKey.arrowUp,
                              ): () =>
                                  setMinutes(selectedMinutes + 1),
                              const SingleActivator(
                                LogicalKeyboardKey.arrowDown,
                              ): () =>
                                  setMinutes(selectedMinutes - 1),
                              const SingleActivator(
                                LogicalKeyboardKey.home,
                              ): () =>
                                  setMinutes(0),
                              const SingleActivator(
                                LogicalKeyboardKey.end,
                              ): () =>
                                  setMinutes(59),
                            },
                            child: Focus(
                              onFocusChange: (focused) {
                                if (minutesFocused != focused) {
                                  setDialogState(
                                    () => minutesFocused = focused,
                                  );
                                }
                              },
                              child: DecoratedBox(
                                position: DecorationPosition.foreground,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: minutesFocused
                                      ? Border.all(
                                          color: AppTheme.focusRingColor,
                                          width: 2.5,
                                        )
                                      : null,
                                ),
                                child: Column(
                                  children: [
                                    Text('Minutes'.tr()),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        IconButton(
                                          tooltip: 'Decrease minutes'.tr(),
                                          onPressed: selectedMinutes > 0
                                              ? () => setMinutes(
                                                  selectedMinutes - 1,
                                                )
                                              : null,
                                          constraints: const BoxConstraints(
                                            minWidth: 36,
                                            minHeight: 36,
                                          ),
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.remove_rounded,
                                            size: 18,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Increase minutes'.tr(),
                                          onPressed: selectedMinutes < 59
                                              ? () => setMinutes(
                                                  selectedMinutes + 1,
                                                )
                                              : null,
                                          constraints: const BoxConstraints(
                                            minWidth: 36,
                                            minHeight: 36,
                                          ),
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.add_rounded,
                                            size: 18,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Expanded(
                                      child: ListWheelScrollView.useDelegate(
                                        itemExtent: wheelItemExtent,
                                        perspective: 0.003,
                                        diameterRatio: 1.5,
                                        controller: minutesController,
                                        onSelectedItemChanged: (index) {
                                          HapticService.selection();
                                          setDialogState(() {
                                            selectedMinutes = index;
                                          });
                                        },
                                        childDelegate:
                                            ListWheelChildBuilderDelegate(
                                              childCount: 60,
                                              builder: (context, index) {
                                                return Center(
                                                  child: Text(
                                                    index.toString().padLeft(
                                                      2,
                                                      '0',
                                                    ),
                                                    style: TextStyle(
                                                      fontSize: 24,
                                                      fontFeatures: const [
                                                        ui.FontFeature.tabularFigures(),
                                                      ],
                                                      fontWeight:
                                                          index ==
                                                              selectedMinutes
                                                          ? FontWeight.bold
                                                          : FontWeight.normal,
                                                      color:
                                                          index ==
                                                              selectedMinutes
                                                          ? Theme.of(context)
                                                                .colorScheme
                                                                .primary
                                                          : AppTheme.shellMuted,
                                                    ),
                                                  ),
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
                      const SizedBox(width: 8),
                      // Seconds picker
                      Expanded(
                        child: Semantics(
                          label: 'Seconds'.tr(),
                          value: '$selectedSeconds',
                          increasedValue: selectedSeconds < 59
                              ? '${selectedSeconds + 1}'
                              : null,
                          decreasedValue: selectedSeconds > 0
                              ? '${selectedSeconds - 1}'
                              : null,
                          onIncrease: selectedSeconds < 59
                              ? () => setSeconds(selectedSeconds + 1)
                              : null,
                          onDecrease: selectedSeconds > 0
                              ? () => setSeconds(selectedSeconds - 1)
                              : null,
                          child: CallbackShortcuts(
                            bindings: <ShortcutActivator, VoidCallback>{
                              const SingleActivator(
                                LogicalKeyboardKey.arrowUp,
                              ): () =>
                                  setSeconds(selectedSeconds + 1),
                              const SingleActivator(
                                LogicalKeyboardKey.arrowDown,
                              ): () =>
                                  setSeconds(selectedSeconds - 1),
                              const SingleActivator(
                                LogicalKeyboardKey.home,
                              ): () =>
                                  setSeconds(0),
                              const SingleActivator(
                                LogicalKeyboardKey.end,
                              ): () =>
                                  setSeconds(59),
                            },
                            child: Focus(
                              onFocusChange: (focused) {
                                if (secondsFocused != focused) {
                                  setDialogState(
                                    () => secondsFocused = focused,
                                  );
                                }
                              },
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: secondsFocused
                                      ? Border.all(
                                          color: AppTheme.focusRingColor,
                                          width: 2,
                                        )
                                      : null,
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      'Seconds'.tr(),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Expanded(
                                      child: ListWheelScrollView.useDelegate(
                                        itemExtent: wheelItemExtent,
                                        perspective: 0.003,
                                        diameterRatio: 1.5,
                                        controller: secondsController,
                                        onSelectedItemChanged: (index) {
                                          HapticService.selection();
                                          setDialogState(() {
                                            selectedSeconds = index;
                                          });
                                        },
                                        childDelegate:
                                            ListWheelChildBuilderDelegate(
                                              childCount: 60,
                                              builder: (context, index) {
                                                return Center(
                                                  child: Text(
                                                    index.toString().padLeft(
                                                      2,
                                                      '0',
                                                    ),
                                                    style: TextStyle(
                                                      fontSize: 24,
                                                      fontFeatures: const [
                                                        ui.FontFeature.tabularFigures(),
                                                      ],
                                                      fontWeight:
                                                          index ==
                                                              selectedSeconds
                                                          ? FontWeight.bold
                                                          : FontWeight.normal,
                                                      color:
                                                          index ==
                                                              selectedSeconds
                                                          ? Theme.of(context)
                                                                .colorScheme
                                                                .primary
                                                          : AppTheme.shellMuted,
                                                    ),
                                                  ),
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
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      HapticService.selection();
                      Navigator.of(context).pop();
                    },
                    child: Text('Cancel'.tr()),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      HapticService.selection();
                      Navigator.of(context).pop({
                        'hours': selectedHours,
                        'minutes': selectedMinutes,
                        'seconds': selectedSeconds,
                      });
                    },
                    child: Text('OK'.tr()),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      hoursController.dispose();
      minutesController.dispose();
      secondsController.dispose();
    }

    final selected = result;
    if (selected != null) {
      setState(() {
        _duration = Duration(
          hours: selected['hours']!,
          minutes: selected['minutes']!,
          seconds: selected['seconds'] ?? 0,
        );
        _updateDurationDisplay();
      });
    }
  }

  String _getHRZoneDescription(int zone) {
    switch (zone) {
      case 1:
        return 'Very Light (50-60%)';
      case 2:
        return 'Light (60-70%)';
      case 3:
        return 'Moderate (70-80%)';
      case 4:
        return 'Hard (80-90%)';
      case 5:
        return 'Maximum (90-100%)';
      default:
        return 'Unknown';
    }
  }

  String _getPaceZoneDescription(int zone) {
    switch (zone) {
      case 1:
        return 'Very Easy/Jogging';
      case 2:
        return 'Easy/Endurance';
      case 3:
        return 'Moderate/Tempo';
      case 4:
        return 'Hard/Threshold';
      case 5:
        return 'Very Hard/Interval';
      default:
        return 'Unknown';
    }
  }

  String _normalizeTrainingTag(String value) {
    return value.trim().toLowerCase();
  }

  static const List<ActivityType> _supportedActivityTypes = [
    ActivityType.running,
    ActivityType.trailRunning,
    ActivityType.treadmill,
    ActivityType.walking,
    ActivityType.hiking,
    ActivityType.cycling,
    ActivityType.mountainBiking,
    ActivityType.swimming,
    ActivityType.rowing,
    ActivityType.elliptical,
    ActivityType.skiing,
    ActivityType.skating,
    ActivityType.soccer,
    ActivityType.strengthTraining,
    ActivityType.yoga,
    ActivityType.workout,
    ActivityType.other,
  ];

  IconData _iconForActivity(ActivityType type) {
    switch (type) {
      case ActivityType.running:
      case ActivityType.trailRunning:
      case ActivityType.treadmill:
        return Icons.directions_run;
      case ActivityType.walking:
      case ActivityType.hiking:
        return Icons.hiking;
      case ActivityType.cycling:
      case ActivityType.mountainBiking:
        return Icons.directions_bike;
      case ActivityType.swimming:
        return Icons.pool;
      case ActivityType.rowing:
        return Icons.rowing;
      case ActivityType.elliptical:
        return Icons.fitness_center;
      case ActivityType.skiing:
      case ActivityType.snowboarding:
        return Icons.downhill_skiing;
      case ActivityType.skating:
        return Icons.roller_skating;
      case ActivityType.soccer:
        return Icons.sports_soccer;
      case ActivityType.strengthTraining:
      case ActivityType.workout:
        return Icons.fitness_center;
      case ActivityType.yoga:
        return Icons.self_improvement;
      case ActivityType.other:
        return Icons.sports;
    }
  }

  IconData _getEquipmentIcon(EquipmentCategory category) {
    switch (category) {
      case EquipmentCategory.runningShoes:
      case EquipmentCategory.spikes:
        return Icons.directions_run;
      case EquipmentCategory.bike:
        return Icons.directions_bike;
    }
  }
}
