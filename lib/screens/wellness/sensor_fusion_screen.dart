import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';

class SensorFusionScreen extends StatefulWidget {
  const SensorFusionScreen({super.key});

  @override
  State<SensorFusionScreen> createState() => _SensorFusionScreenState();
}

class _SensorFusionScreenState extends State<SensorFusionScreen>
    with SingleTickerProviderStateMixin {
  // Configured Priorities
  String _heartRatePriority = 'POLAR'; // POLAR, GARMIN
  String _powerPriority = 'STRYD'; // STRYD, GARMIN_CALC
  String _gpsPriority = 'GARMIN_GPS'; // GARMIN_GPS, STRAVA_GPS

  // Metrics
  double _dataFidelityIndex = 98.6; // %
  bool _simulateAnomaly = false;
  String _anomalyLog = 'ALL CHANNELS STABLE - NO ANOMALIES';

  // Animation controller for data constellation streams (pauses when obscured)
  late final AnimationController _streamController;

  // Sensory Hub state variables
  bool _sweatConnected = false;
  bool _cgmConnected = false;
  bool _moxyConnected = false;
  bool _isScanning = false;
  String? _scanningDeviceType; // 'SWEAT' | 'CGM' | 'MOXY'
  final ValueNotifier<double> _scanProgressNotifier = ValueNotifier<double>(
    0.0,
  );
  Timer? _scanTimer;

  // Live Telemetry stream variables
  double _liveGlucose = 5.6;
  double _liveSweatRate = 0.8;
  double _liveSodiumLoss = 850.0;
  double _liveSmO2 = 64.0;
  final List<double> _glucoseHistory = [
    5.4,
    5.5,
    5.6,
    5.5,
    5.7,
    5.8,
    5.6,
    5.5,
    5.6,
    5.7,
  ];
  Timer? _liveDataTimer;
  final ValueNotifier<int> _telemetryTickNotifier = ValueNotifier<int>(0);

  // Aesthetics
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonPurple = Color(0xFFBD00FF);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonPink = Color(0xFFFF2A85);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _streamController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6200),
    );

    _liveDataTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted ||
          (ModalRoute.of(context)?.isCurrent == false) ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }
      if (!_cgmConnected && !_sweatConnected && !_moxyConnected) return;
      final rand = math.Random();
      if (_cgmConnected) {
        _liveGlucose = (_liveGlucose + (rand.nextDouble() * 0.2 - 0.1)).clamp(
          4.2,
          8.5,
        );
        _glucoseHistory.removeAt(0);
        _glucoseHistory.add(_liveGlucose);
      }
      if (_sweatConnected) {
        _liveSweatRate = (_liveSweatRate + (rand.nextDouble() * 0.08 - 0.04))
            .clamp(0.4, 2.2);
        _liveSodiumLoss = (_liveSodiumLoss + (rand.nextDouble() * 20.0 - 10.0))
            .clamp(600.0, 1500.0);
      }
      if (_moxyConnected) {
        _liveSmO2 = (_liveSmO2 + (rand.nextDouble() * 2.0 - 1.0)).clamp(
          40.0,
          85.0,
        );
      }
      _telemetryTickNotifier.value++;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _streamController.stop();
    } else if (!_streamController.isAnimating) {
      _streamController.repeat();
    }
  }

  @override
  void dispose() {
    _streamController.dispose();
    _scanTimer?.cancel();
    _scanProgressNotifier.dispose();
    _liveDataTimer?.cancel();
    _telemetryTickNotifier.dispose();
    super.dispose();
  }

  void _startBleScan(String deviceType) {
    if (_isScanning) return;
    _scanProgressNotifier.value = 0.0;
    setState(() {
      _isScanning = true;
      _scanningDeviceType = deviceType;
    });

    _scanTimer?.cancel();
    _scanTimer = Timer.periodic(const Duration(milliseconds: 150), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final next = _scanProgressNotifier.value + 0.05;
      if (next >= 1.0) {
        _scanProgressNotifier.value = 1.0;
        timer.cancel();
        setState(() {
          _isScanning = false;

          if (_scanningDeviceType == 'SWEAT') {
            _sweatConnected = true;
          } else if (_scanningDeviceType == 'CGM') {
            _cgmConnected = true;
          } else if (_scanningDeviceType == 'MOXY') {
            _moxyConnected = true;
          }
          _recalculateFidelity();

          // No BLE stack is wired up: this "pairing" is a demo of what the
          // screen will look like once one is. Naming a real, purchasable
          // medical device here made an invented reading look like that
          // device's output.
          final sensorLabel =
              (_scanningDeviceType == 'SWEAT'
                      ? 'sweat sensor'
                      : (_scanningDeviceType == 'CGM'
                            ? 'glucose sensor'
                            : 'muscle oxygen sensor'))
                  .tr();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Demo mode: {sensor} — simulated data, no device connected.'
                    .trWith({'sensor': sensorLabel}),
              ),
              backgroundColor: _neonGold,
            ),
          );
        });
      }
    });
  }

  void _disconnectDevice(String deviceType) {
    setState(() {
      if (deviceType == 'SWEAT') {
        _sweatConnected = false;
      } else if (deviceType == 'CGM') {
        _cgmConnected = false;
      } else if (deviceType == 'MOXY') {
        _moxyConnected = false;
      }
      _recalculateFidelity();
    });
  }

  void _recalculateFidelity() {
    setState(() {
      double base = 99.0;
      if (_simulateAnomaly) {
        base -= 14.5;
        _anomalyLog =
            'SYSTEM DELTA DETECTED: Optical Garmin sensor shows 18 ms HRV lag vs. Polar ECG strap. Optical noise filtered.';
      } else {
        _anomalyLog =
            'ALL CHANNELS STABLE. Polar H10 ECG priority ensures millisecond RR-interval accuracy.';
      }

      // Fine adjustments based on priorities (EKG + Footpod are higher fidelity)
      if (_heartRatePriority == 'GARMIN') base -= 1.2;
      if (_powerPriority == 'GARMIN_CALC') base -= 2.4;

      // Biochem hardware additions! Connect sensors increases fidelity and adds data streams
      if (_sweatConnected) base += 0.5;
      if (_cgmConnected) base += 0.4;
      if (_moxyConnected) base += 0.5;

      _dataFidelityIndex = base.clamp(60.0, 100.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.gear,
      hueShift: 0.57,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'Biometric Sensor Fusion'.tr(),
          style: const TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header description
              Text(
                'MULTI-SOURCE SENSOR FUSION ENGINE'.tr(),
                style: const TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Control panel for consolidating watch and external sensor streams. Removes duplicates, filters optical noise, and fuses signals into one precise stream.'
                    .tr(),
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              // The app has no BLE stack yet, so nothing on this screen is a
              // real device reading. Saying so once, at the top, is the only
              // honest way to keep the preview.
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _neonGold.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _neonGold.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.science_outlined,
                      color: _neonGold,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'FEATURE PREVIEW — all numbers on this screen are simulated. BLE pairing is not implemented yet, so nothing connects to a real sensor or reflects your body.'
                            .tr(),
                        style: const TextStyle(
                          color: _textWhite,
                          fontSize: 11,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 1. Constellation Map Card
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'ACTIVE DATA SOURCE CONSTELLATION'.tr(),
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _dataFidelityIndex > 90
                                ? _neonCyan.withValues(alpha: 0.1)
                                : _neonPink.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _dataFidelityIndex > 90
                                  ? _neonCyan.withValues(alpha: 0.3)
                                  : _neonPink.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            'FIDELITY INDEX: {value}%'.trWith({
                              'value': _dataFidelityIndex.toStringAsFixed(1),
                            }),
                            style: TextStyle(
                              color: _dataFidelityIndex > 90
                                  ? _neonCyan
                                  : _neonPink,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Sensor Constellation Painter
                    SizedBox(
                      height: 200,
                      width: double.infinity,
                      child: RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _streamController,
                          builder: (context, _) => Semantics(
                            image: true,
                            label:
                                'Sensor fusion constellation for heart rate, power, and GPS',
                            child: ExcludeSemantics(
                              child: CustomPaint(
                                painter: _SensorConstellationPainter(
                                  streamPhase:
                                      _streamController.value * math.pi * 2,
                                  heartRateSource: _heartRatePriority,
                                  powerSource: _powerPriority,
                                  gpsSource: _gpsPriority,
                                  colorCyan: _neonCyan,
                                  colorPurple: _neonPurple,
                                  colorGold: _neonGold,
                                  colorPink: _neonPink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Priority settings selector
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FUSION PRIORITY CONFIGURATION'.tr(),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Heart Rate priority
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Heart rate source'.tr(),
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Semantics(
                          label: 'Heart rate source'.tr(),
                          child: DropdownButton<String>(
                            value: _heartRatePriority,
                            dropdownColor: const Color(0xFF0D121F),
                            underline: const SizedBox(),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 'POLAR',
                                child: Text('Polar H10 (ECG chest strap)'.tr()),
                              ),
                              DropdownMenuItem(
                                value: 'GARMIN',
                                child: Text('Garmin Watch (Optical)'.tr()),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _heartRatePriority = val;
                                  _recalculateFidelity();
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white10),

                    // Power priority
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Running power (W)'.tr(),
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Semantics(
                          label: 'Running power (W)'.tr(),
                          child: DropdownButton<String>(
                            value: _powerPriority,
                            dropdownColor: const Color(0xFF0D121F),
                            underline: const SizedBox(),
                            style: const TextStyle(
                              color: _neonPurple,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 'STRYD',
                                child: Text(
                                  'Stryd Footpod (Akcelerometr)'.tr(),
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'GARMIN_CALC',
                                child: Text(
                                  'Garmin OS (Pressure estimate)'.tr(),
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _powerPriority = val;
                                  _recalculateFidelity();
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white10),

                    // GPS priority
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Route & elevation tracking'.tr(),
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Semantics(
                          label: 'Route & elevation tracking'.tr(),
                          child: DropdownButton<String>(
                            value: _gpsPriority,
                            dropdownColor: const Color(0xFF0D121F),
                            underline: const SizedBox(),
                            style: const TextStyle(
                              color: _neonGold,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 'GARMIN_GPS',
                                child: Text('Garmin (Multi-Band GNSS)'.tr()),
                              ),
                              DropdownMenuItem(
                                value: 'STRAVA_GPS',
                                child: Text('Strava App (Telefon GPS)'.tr()),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _gpsPriority = val;
                                  _recalculateFidelity();
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Biochem BLE Hardware Connector Card
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.bluetooth_searching_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'BIOCHEM HARDWARE CONSOLIDATION (BLE)'.tr(),
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (_isScanning) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _neonCyan.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: Semantics(
                                    liveRegion: true,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      semanticsLabel: 'Loading'.tr(),
                                      color: _neonCyan,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Builder(
                                    builder: (_) {
                                      final label =
                                          (_scanningDeviceType == 'SWEAT'
                                                  ? 'sweat sensor'
                                                  : (_scanningDeviceType ==
                                                            'CGM'
                                                        ? 'glucose sensor'
                                                        : 'muscle oxygen sensor'))
                                              .tr();
                                      return Text(
                                        'Simulating pairing: {sensor}…'.trWith({
                                          'sensor': label,
                                        }),
                                        style: const TextStyle(
                                          color: _neonCyan,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ValueListenableBuilder<double>(
                              valueListenable: _scanProgressNotifier,
                              builder: (context, progress, _) =>
                                  LinearProgressIndicator(
                                    value: progress,
                                    color: _neonCyan,
                                    backgroundColor: Colors.white10,
                                    minHeight: 4,
                                    semanticsLabel: 'Sensor pairing progress',
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _buildDeviceConnectionRow(
                      name: 'FlowBio Sweat Patch',
                      desc: 'Na+ electrolytes & sweat rate'.tr(),
                      connected: _sweatConnected,
                      typeCode: 'SWEAT',
                      color: _neonCyan,
                    ),
                    const Divider(color: Colors.white10, height: 20),
                    _buildDeviceConnectionRow(
                      name: 'Abbott Lingo CGM',
                      desc: 'Continuous glucose monitoring (CGM)'.tr(),
                      connected: _cgmConnected,
                      typeCode: 'CGM',
                      color: _neonPurple,
                    ),
                    const Divider(color: Colors.white10, height: 20),
                    _buildDeviceConnectionRow(
                      name: 'Moxy NIRS Sensor',
                      desc: 'Muscle oxygen saturation (SmO2)'.tr(),
                      connected: _moxyConnected,
                      typeCode: 'MOXY',
                      color: _neonGold,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Live Biochem Telemetry Dashboard Card
              if (_sweatConnected || _cgmConnected || _moxyConnected) ...[
                _buildGlassmorphicCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.sensors_rounded,
                                color: _neonPink,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'SIMULATED PHYSIOLOGICAL TELEMETRY'.tr(),
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _neonGold.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'DEMO'.tr(),
                              style: const TextStyle(
                                color: _neonGold,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ValueListenableBuilder<int>(
                        valueListenable: _telemetryTickNotifier,
                        builder: (context, tick, _) => Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            if (_sweatConnected) ...[
                              _buildLiveTelemetryBox(
                                title: 'Sweat loss (simulated)'.tr(),
                                value:
                                    '${_liveSweatRate.toStringAsFixed(2)} l/h',
                                color: _neonCyan,
                                desc: 'Na+ concentration: {value} mg/l'.trWith({
                                  'value': _liveSodiumLoss.toStringAsFixed(0),
                                }),
                                indicator: LinearProgressIndicator(
                                  value: (_liveSweatRate / 2.5).clamp(0.0, 1.0),
                                  color: _neonCyan,
                                  backgroundColor: Colors.white10,
                                  minHeight: 4,
                                  semanticsLabel: 'Simulated sweat rate',
                                ),
                              ),
                            ],
                            if (_cgmConnected) ...[
                              _buildLiveTelemetryBox(
                                title: 'Glucose (simulated)'.tr(),
                                value:
                                    '${_liveGlucose.toStringAsFixed(1)} mmol/l',
                                color: _neonPurple,
                                desc: 'Sample curve, not your glucose'.tr(),
                                indicator: SizedBox(
                                  height: 20,
                                  width: double.infinity,
                                  child: RepaintBoundary(
                                    child: Semantics(
                                      image: true,
                                      label: 'Live glucose trend sparkline',
                                      child: ExcludeSemantics(
                                        child: CustomPaint(
                                          painter: _GlucoseSparklinePainter(
                                            _glucoseHistory,
                                            _neonPurple,
                                            tick,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (_moxyConnected) ...[
                              _buildLiveTelemetryBox(
                                title: 'Muscle oxygen SmO2 (simulated)'.tr(),
                                value: '${_liveSmO2.toStringAsFixed(1)} %',
                                color: _neonGold,
                                desc: 'Muscle oxygen flow stable'.tr(),
                                indicator: LinearProgressIndicator(
                                  value: (_liveSmO2 / 100.0).clamp(0.0, 1.0),
                                  color: _neonGold,
                                  backgroundColor: Colors.white10,
                                  minHeight: 4,
                                  semanticsLabel:
                                      'Simulated muscle oxygen SmO2',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 3. Anomaly simulation switch and log
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'RUNNING ANOMALY SIMULATION'.tr(),
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Semantics(
                          label: 'Running anomaly simulation'.tr(),
                          child: Switch.adaptive(
                            value: _simulateAnomaly,
                            activeThumbColor: _neonPink,
                            activeTrackColor: _neonPink.withValues(alpha: 0.5),
                            onChanged: (val) {
                              setState(() {
                                _simulateAnomaly = val;
                                _recalculateFidelity();
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _simulateAnomaly
                              ? _neonPink.withValues(alpha: 0.2)
                              : Colors.white10,
                        ),
                      ),
                      child: Text(
                        _anomalyLog.tr(),
                        style: TextStyle(
                          color: _simulateAnomaly ? _neonPink : _textMuted,
                          fontSize: 10,
                          height: 1.4,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Expert Biometric review
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.radar_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'AI BIOMETRIC FIDELITY REVIEW'.tr(),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      (_dataFidelityIndex > 95
                              ? 'Example scenario: an ECG chest strap paired with a footpod yields the most accurate RR intervals and running power. This shows expected stream quality once paired.'
                              : 'Example scenario: an optical wrist sensor introduces noticeable error in high-frequency HRV from motion artifacts. External sensors improve accuracy once pairing is implemented.')
                          .tr(),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 11,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      radius: 24,
      glow: _neonCyan.withValues(alpha: 0.08),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Widget _buildDeviceConnectionRow({
    required String name,
    required String desc,
    required bool connected,
    required String typeCode,
    required Color color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                desc,
                style: const TextStyle(color: _textMuted, fontSize: 10),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: connected
                    ? color.withValues(alpha: 0.1)
                    : Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: connected
                      ? color.withValues(alpha: 0.3)
                      : Colors.white10,
                ),
              ),
              child: Text(
                (connected ? 'CONNECTED' : 'DISCONNECTED').tr(),
                style: TextStyle(
                  color: connected ? color : _textMuted,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: _isScanning
                  ? null
                  : (connected
                        ? () => _disconnectDevice(typeCode)
                        : () => _startBleScan(typeCode)),
              style: ElevatedButton.styleFrom(
                backgroundColor: connected
                    ? color.withValues(alpha: 0.1)
                    : color,
                foregroundColor: connected ? color : const Color(0xFF05070B),
                elevation: 0,
                minimumSize: const Size(80, 44),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: color),
                ),
              ),
              child: Text(
                (connected ? 'DISCONNECT' : 'CONNECT').tr(),
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLiveTelemetryBox({
    required String title,
    required String value,
    required Color color,
    required String desc,
    required Widget indicator,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = (constraints.maxWidth / 2 - 6).clamp(140.0, 300.0);
        return Container(
          width: boxWidth,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 8),
              indicator,
              const SizedBox(height: 6),
              Text(
                desc,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 9,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GlucoseSparklinePainter extends CustomPainter {
  final List<double> data;
  final Color color;
  final int revision;

  _GlucoseSparklinePainter(this.data, this.color, this.revision);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;
    final path = Path();
    final double dx = size.width / (data.length - 1);
    final double minVal = data.reduce(math.min);
    final double maxVal = data.reduce(math.max);
    final double range = maxVal - minVal == 0 ? 1.0 : maxVal - minVal;

    final double firstY =
        size.height - ((data[0] - minVal) / range * size.height);
    path.moveTo(0, firstY);

    for (int i = 1; i < data.length; i++) {
      final double x = i * dx;
      final double y = size.height - ((data[i] - minVal) / range * size.height);
      path.lineTo(x, y);
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _GlucoseSparklinePainter oldDelegate) {
    return oldDelegate.revision != revision ||
        oldDelegate.color != color ||
        oldDelegate.data.length != data.length;
  }
}

class _SensorConstellationPainter extends CustomPainter {
  final double streamPhase;
  final String heartRateSource;
  final String powerSource;
  final String gpsSource;
  final Color colorCyan;
  final Color colorPurple;
  final Color colorGold;
  final Color colorPink;

  _SensorConstellationPainter({
    required this.streamPhase,
    required this.heartRateSource,
    required this.powerSource,
    required this.gpsSource,
    required this.colorCyan,
    required this.colorPurple,
    required this.colorGold,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Core node (RunCyra Fusion Engine) in center
    final coreOffset = Offset(width / 2, height / 2);

    // Sensor satellites
    final Map<String, Offset> satellites = {
      'GARMIN': Offset(width * 0.2, height * 0.25),
      'POLAR': Offset(width * 0.8, height * 0.25),
      'STRYD': Offset(width * 0.25, height * 0.75),
      'WHOOP': Offset(width * 0.75, height * 0.75),
    };

    // Draw grid connection lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (var offset in satellites.values) {
      canvas.drawLine(offset, coreOffset, gridPaint);
    }

    // Draw connection waves representing data streams
    for (var entry in satellites.entries) {
      final double distance = (entry.value - coreOffset).distance;
      final double angle = math.atan2(
        coreOffset.dy - entry.value.dy,
        coreOffset.dx - entry.value.dx,
      );

      // Determine stream color based on priority
      Color streamColor = Colors.white24;
      if (entry.key == 'POLAR' && heartRateSource == 'POLAR') {
        streamColor = colorCyan;
      }
      if (entry.key == 'GARMIN' &&
          (heartRateSource == 'GARMIN' || gpsSource == 'GARMIN_GPS')) {
        streamColor = colorGold;
      }
      if (entry.key == 'STRYD' && powerSource == 'STRYD') {
        streamColor = colorPurple;
      }
      if (entry.key == 'WHOOP') streamColor = colorPink;

      final double pulseOffset = streamPhase * 25.0;
      final int dashes = (distance / 12.0).toInt();

      for (int i = 0; i < dashes; i++) {
        final double ratio = (i * 12.0 + (pulseOffset % 12.0)) / distance;
        if (ratio <= 1.0) {
          final Offset dashOffset = Offset(
            entry.value.dx + ratio * distance * math.cos(angle),
            entry.value.dy + ratio * distance * math.sin(angle),
          );

          final streamPaint = Paint()
            ..color = streamColor.withValues(alpha: 0.6)
            ..style = PaintingStyle.fill;
          canvas.drawCircle(dashOffset, 2.5, streamPaint);
        }
      }
    }

    // Draw satellites cards
    satellites.forEach((name, offset) {
      final nodePaint = Paint()
        ..color = _cardBgColor(name)
        ..style = PaintingStyle.fill;

      final nodeBorder = Paint()
        ..color = _nodeColor(name)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      canvas.drawCircle(offset, 18.0, nodePaint);
      canvas.drawCircle(offset, 18.0, nodeBorder);

      // Glowing dot inside
      final dotPaint = Paint()
        ..color = _nodeColor(name)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(offset, 4.0, dotPaint);
    });

    // Draw central Fusion Core
    final corePaint = Paint()
      ..color = colorCyan.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;

    final coreBorder = Paint()
      ..color = colorCyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    // Radial gradient halo replaces MaskFilter.blur on the pulsing core.
    final coreGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          colorCyan.withValues(alpha: 0.32),
          colorCyan.withValues(alpha: 0.12),
          colorCyan.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: coreOffset, radius: 38.0));

    canvas.drawCircle(coreOffset, 38.0, coreGlow);
    canvas.drawCircle(coreOffset, 22.0, corePaint);
    canvas.drawCircle(coreOffset, 22.0, coreBorder);

    // Dynamic inner core pulsing ring
    final double pulseRad = 10.0 + (math.sin(streamPhase * 3) * 3.0);
    final pulsePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(coreOffset, pulseRad, pulsePaint);
  }

  Color _nodeColor(String name) {
    if (name == 'POLAR') return colorCyan;
    if (name == 'GARMIN') return colorGold;
    if (name == 'STRYD') return colorPurple;
    return colorPink;
  }

  Color _cardBgColor(String name) {
    return const Color(0xFF0D121F);
  }

  @override
  bool shouldRepaint(covariant _SensorConstellationPainter oldDelegate) {
    return oldDelegate.streamPhase != streamPhase ||
        oldDelegate.heartRateSource != heartRateSource ||
        oldDelegate.powerSource != powerSource ||
        oldDelegate.gpsSource != gpsSource ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorPurple != colorPurple ||
        oldDelegate.colorGold != colorGold ||
        oldDelegate.colorPink != colorPink;
  }
}
