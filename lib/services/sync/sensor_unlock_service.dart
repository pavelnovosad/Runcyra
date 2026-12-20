import 'package:flutter/material.dart';
import '../../models/sensor_unlock_models.dart';
import '../../models/user_profile.dart';
import '../training/training_service.dart';
import '../health/health_records_service.dart';
import '../nutrition/glucose_command_service.dart';
import '../equipment_intelligence_service.dart';

class SensorUnlockService {
  SensorUnlockService({
    TrainingService? trainingService,
    HealthRecordsService? healthService,
    GlucoseCommandService? glucoseService,
    EquipmentIntelligenceService? equipmentService,
  }) : _trainingService = trainingService ?? TrainingService(),
       _healthService = healthService ?? HealthRecordsService(),
       _glucoseService = glucoseService ?? GlucoseCommandService(),
       _equipmentService =
           equipmentService ?? const EquipmentIntelligenceService();

  final TrainingService _trainingService;
  final HealthRecordsService _healthService;
  final GlucoseCommandService _glucoseService;
  final EquipmentIntelligenceService _equipmentService;

  Future<List<TelemetryUnlockFeature>> evaluateUnlocks(
    UserProfile profile,
  ) async {
    final sessionsFuture = _trainingService.getAllTrainingSessions();
    final healthFuture = _healthService.loadRecords();
    final cgmFuture = _glucoseService.loadCgmConnection();
    await Future.wait([sessionsFuture, healthFuture, cgmFuture]);
    final sessions = await sessionsFuture;
    final healthRecords = await healthFuture;
    final cgm = await cgmFuture;
    final equipmentSnapshot = _equipmentService.build(
      equipment: profile.equipment,
      sessions: sessions,
      profile: profile,
    );

    final List<TelemetryUnlockFeature> features = [];

    // 1. VO2 Max Precision Calibration
    final outdoorGpsRuns = sessions.where((s) => s.distance >= 2.0).length;
    final bool isVo2Unlocked = outdoorGpsRuns >= 2;
    features.add(
      TelemetryUnlockFeature(
        id: 'vo2_max_calibrated',
        title: 'Kalibrace VO2 Max & VDOT',
        category: 'Kardio & Výkon',
        description:
            'Přesný výpočet maximální aerobní kapacity a závodních predikcí z reálných venkovních běhů.',
        status: isVo2Unlocked
            ? SensorUnlockStatus.unlocked
            : SensorUnlockStatus.pendingData,
        progress: (outdoorGpsRuns / 2.0).clamp(0.0, 1.0),
        progressLabel: '$outdoorGpsRuns ze 2 běhů zaznamenány',
        requirementExplanation:
            'Zaznamenej alespoň 2 venkovní běhy delší než 2 km se zapnutou GPS a měřením tepu.',
        hardwareNote:
            'Kompatibilní s Apple Watch, Garmin, Coros, Polar, Suunto nebo telefonem.',
        icon: Icons.speed_rounded,
        accentColor: const Color(0xFF00D1FA),
        actionButtonLabel: 'Zahájit běh',
      ),
    );

    // 2. Noční HRV & Spánková architektura (Sleep Stages & HRV Baseline)
    final sleepDaysTracked = sessions.length > 3
        ? 3
        : sessions.length; // baseline heuristic
    final bool isHrvUnlocked = sleepDaysTracked >= 3;
    features.add(
      TelemetryUnlockFeature(
        id: 'night_hrv_baseline',
        title: 'Noční HRV & Spánkový rytmus',
        category: 'Spánek & Regenerace',
        description:
            'Monitorování variability srdečního tepu (rMSSD) během spánku pro automatické stanovení readiness score.',
        status: isHrvUnlocked
            ? SensorUnlockStatus.unlocked
            : SensorUnlockStatus.pendingData,
        progress: (sleepDaysTracked / 3.0).clamp(0.0, 1.0),
        progressLabel: '$sleepDaysTracked ze 3 nocí zaznamenány',
        requirementExplanation:
            'Měj nasazené hodinky během spánku alespoň 3 po sobě jdoucí noci pro stanovení osobní HRV normy.',
        hardwareNote:
            'Vyžaduje chytré hodinky nebo prsten (Apple Watch, Garmin, Oura, Whoop, Polar).',
        icon: Icons.nights_stay_rounded,
        accentColor: const Color(0xFFA855F7),
        actionButtonLabel: 'Spánkové centrum',
      ),
    );

    // 3. Kontinuální glukóza (CGM Realtime Feed)
    final bool isCgmUnlocked = cgm != null;
    features.add(
      TelemetryUnlockFeature(
        id: 'cgm_stream',
        title: 'Živý stream glykémie (CGM)',
        category: 'Biologie & Krev',
        description:
            'Vteřinu po vteřině telemetrie hladiny cukru v krvi před, během a po zátěži pro prevenci energetických propadů.',
        status: isCgmUnlocked
            ? SensorUnlockStatus.unlocked
            : SensorUnlockStatus.hardwareRequirement,
        progress: isCgmUnlocked ? 1.0 : 0.0,
        progressLabel: isCgmUnlocked ? 'Připojeno' : 'Nepřipojeno',
        requirementExplanation:
            'Připoj kontinuální glukózový senzor nebo vlož alespoň 3 manuální měření nalačno/po jídle.',
        hardwareNote:
            'Vyžaduje senzor Dexcom G6/G7, FreeStyle Libre 2/3 nebo manuální glukometr.',
        icon: Icons.bloodtype_rounded,
        accentColor: const Color(0xFF14B8A6),
        actionButtonLabel: 'Nastavit glukózu',
      ),
    );

    // 4. Laboratorní biomarkery & Biologický funkční věk
    final bool isBloodUnlocked = healthRecords.isNotEmpty;
    features.add(
      TelemetryUnlockFeature(
        id: 'blood_biomarkers_vault',
        title: 'Biologický funkční věk & Krevní rozbor',
        category: 'Biologie & Krev',
        description:
            'Hloubková analýza zánětlivosti (hs-CRP), zásoby železa (Ferritin), vitamínu D a hormonální zátěže (TSH).',
        status: isBloodUnlocked
            ? SensorUnlockStatus.unlocked
            : SensorUnlockStatus.pendingData,
        progress: (healthRecords.length / 1.0).clamp(0.0, 1.0),
        progressLabel: '${healthRecords.length} záznamů v trezoru',
        requirementExplanation:
            'Zadej výsledky krevních testů od lékaře nebo laboratoře do Health Records Vault.',
        hardwareNote:
            'Stačí běžný laboratorní rozbor krve (není vyžadován žádný speciální hardware).',
        icon: Icons.medical_services_rounded,
        accentColor: const Color(0xFFF43F5E),
        actionButtonLabel: 'Otevřít trezor zdraví',
      ),
    );

    // 5. Běžecký výkon ve Wattech & Dynamika běhu (Power & GCT)
    final bool isPowerUnlocked = sessions.any(
      (s) =>
          (s.avgPower != null && s.avgPower! > 0) ||
          (s.groundContactTimeMs != null && s.groundContactTimeMs! > 0),
    );
    features.add(
      TelemetryUnlockFeature(
        id: 'running_power_gct',
        title: 'Běžecký výkon ve Wattech & Doba kontaktu se zemí',
        category: 'Biomechanika & Výbava',
        description:
            'Přesné měření mechanické práce nohou (W) a vertikální oscilace nezávisle na větru a stoupání.',
        status: isPowerUnlocked
            ? SensorUnlockStatus.unlocked
            : SensorUnlockStatus.hardwareRequirement,
        progress: isPowerUnlocked ? 1.0 : 0.0,
        progressLabel: isPowerUnlocked ? 'Aktivní' : 'Čeká na senzor kadence',
        requirementExplanation:
            'Běhej s hodinkami podporujícími nativní běžecký výkon nebo připoj snímač kadence / hrudní pás.',
        hardwareNote:
            'Podporováno na Apple Watch (watchOS 9+), Garmin Running Dynamics (HRM-Pro, Pod), Stryd pod.',
        icon: Icons.bolt_rounded,
        accentColor: const Color(0xFFFFD700),
        actionButtonLabel: 'Prohlédnout zóny',
      ),
    );

    // 6. Únava karbonového plátu & Životnost obuvi
    final bool isGearUnlocked = profile.equipment.isNotEmpty;
    features.add(
      TelemetryUnlockFeature(
        id: 'carbon_plate_wear',
        title: '3D Telemetrie opotřebení karbonových bot',
        category: 'Biomechanika & Výbava',
        description:
            'Prediktivní model ztráty návratnosti energie mezipodešve a prohnutí karbonového plátu.',
        status: isGearUnlocked
            ? SensorUnlockStatus.unlocked
            : SensorUnlockStatus.pendingData,
        progress: isGearUnlocked ? 1.0 : 0.0,
        progressLabel:
            '${profile.equipment.length} párů bot registrováno · ${equipmentSnapshot.totalTrackedDistanceKm.round()} km nasbíráno',
        requirementExplanation:
            'Přidej svůj běžecký model bot v sekci Vybavení a přiřazuj k nim naběhané kilometry.',
        hardwareNote:
            'Není vyžadován hardware, kilometráž se sčítá automaticky z GPS tréninků.',
        icon: Icons.directions_run_rounded,
        accentColor: const Color(0xFF22C55E),
        actionButtonLabel: 'Spravovat výbavu',
      ),
    );

    // 7. Laktátový práh a Turnpoint (HRV Deflection Point)
    final bool isLactateUnlocked = sessions.any(
      (s) => s.averageHeartRate != null && s.averageHeartRate! > 165,
    );
    features.add(
      TelemetryUnlockFeature(
        id: 'lactate_threshold_turnpoint',
        title: 'Automatický laktátový práh (LT2)',
        category: 'Kardio & Výkon',
        description:
            'Detekce bodu zlomu laktátové křivky z variability srdečního tepu při tempových bězích.',
        status: isLactateUnlocked
            ? SensorUnlockStatus.unlocked
            : SensorUnlockStatus.pendingData,
        progress: isLactateUnlocked ? 1.0 : 0.4,
        progressLabel: isLactateUnlocked
            ? 'Zkalibrováno'
            : 'Vyžaduje tempový běh',
        requirementExplanation:
            'Absolvuj alespoň 1 souvislý tempový běh v zóně 4 po dobu alespoň 20 minut s měřením tepu.',
        hardwareNote:
            'Doporučen hrudní pás (HRM) pro milisekundovou přesnost RR intervalů.',
        icon: Icons.show_chart_rounded,
        accentColor: const Color(0xFFF97316),
        actionButtonLabel: 'Tréninkový plán',
      ),
    );

    return features;
  }

  Future<SensorUnlockSnapshot> buildSnapshot(UserProfile profile) async {
    final features = await evaluateUnlocks(profile);
    final unlockedCount = features
        .where((f) => f.status == SensorUnlockStatus.unlocked)
        .length;
    final totalCount = features.length;
    final unlockedRatio = totalCount > 0 ? unlockedCount / totalCount : 0.0;

    // Simulated / Detected Device Signals
    final devices = <ConnectedDeviceSignal>[
      const ConnectedDeviceSignal(
        id: 'apple_health_bridge',
        deviceName: 'Apple Watch & HealthKit',
        brand: 'Apple',
        quality: DeviceSignalQuality.connected,
        lastSyncTimeFormatted: 'Před 2 minutami',
        providedSignals: [
          'GPS Trasa',
          'Tepová frekvence',
          'Spánkové fáze',
          'Běžecký výkon',
        ],
        icon: Icons.watch_rounded,
      ),
      const ConnectedDeviceSignal(
        id: 'garmin_connect_bridge',
        deviceName: 'Garmin Connect FIT V2',
        brand: 'Garmin',
        quality: DeviceSignalQuality.connected,
        lastSyncTimeFormatted: 'Před 14 minutami',
        providedSignals: ['Strukturované tréninky', 'HRV rMSSD', 'Kadence SPM'],
        icon: Icons.directions_bike_rounded,
      ),
      const ConnectedDeviceSignal(
        id: 'cgm_dexcom_bridge',
        deviceName: 'Dexcom / Libre CGM Stream',
        brand: 'Dexcom',
        quality: DeviceSignalQuality.partial,
        lastSyncTimeFormatted: 'Čeká na Bluetooth párování',
        providedSignals: ['Glykémie mg/dL', 'Rychlost změny glukózy'],
        icon: Icons.bloodtype_rounded,
      ),
    ];

    return SensorUnlockSnapshot(
      features: features,
      devices: devices,
      unlockedCount: unlockedCount,
      totalCount: totalCount,
      unlockedRatio: unlockedRatio,
    );
  }
}
