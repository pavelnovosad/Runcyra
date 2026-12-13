/// A comprehensive data model containing the 100 User Profile & Context parameters (101-200)
/// designed to drive the dynamic adaptations in the Coach engine.
class UserContext {
  // === LIFESTYLE & PATTERNS (101-105) ===
  final String
  chronotype; // 101: 'morning' (ranní), 'evening' (sova), 'neutral'
  final String
  shiftWorkPattern; // 102: 'none', 'rotating' (směnný), 'night' (noční), 'custom'
  final int numberOfKids; // 103: Počet dětí doma
  final int workStressScore; // 104: Stres v práci score (1-10)
  final int dailyCommuteMinutes; // 105: Čas dojíždění denně v minutách

  // === INFRASTRUCTURE & ACCESS (106-110) ===
  final bool gymAvailability; // 106: Dostupnost posilovny
  final bool trackAvailability; // 107: Dostupnost oválu
  final bool hillsAvailability; // 108: Dostupnost kopců
  final bool treadmillAccess; // 109: Přístup k trenažeru
  final bool safeRoutesNearby; // 110: Bezpečné trasy v okolí

  // === SCHEDULING FLEXIBILITY (111-118) ===
  final String
  preferredTrainingTime; // 111: Preferovaný čas: 'earlyMorning', 'morning', 'midday', 'afternoon', 'evening', 'night'
  final List<int>
  availableWindows; // 112: Okna tréninku (e.g. 20, 40, 60, 90 min)
  final int weekendFlexibility; // 113: Víkendová flexibilita (1-10)
  final String
  doubleSessionTolerance; // 114: Tolerance dvojfází: 'high', 'medium', 'low'
  final int earlyWakeUpWillingness; // 115: Ochota vstávat dřív (1-10)
  final String workPeakPeriods; // 116: Období pracovních špiček
  final String
  travelFrequency; // 117: Cestovní frekvence: 'high', 'medium', 'low'
  final bool frequentJetlag; // 118: Časté jetlag období

  // === ENVIRONMENTAL SENSITIVITY & ALTITUDE (119-123) ===
  final String
  seasonalAllergies; // 119: Sezónní alergie: 'none', 'spring', 'summer', 'autumn', 'winter'
  final int heatSensitivity; // 120: Citlivost na horko (1-10)
  final int coldSensitivity; // 121: Citlivost na zimu (1-10)
  final int residenceAltitude; // 122: Nadmořská výška bydliště (m)
  final int raceAltitude; // 123: Nadmořská výška závodu (m)

  // === TRAINING PREFERENCES & TOLERANCE (124-130) ===
  final String
  surfacePreference; // 124: Typ povrchu preference: 'road', 'trail', 'track', 'mixed'
  final String
  trailTechnicalLevel; // 125: Trail technická úroveň: 'none', 'beginner', 'intermediate', 'advanced', 'expert'
  final int asphaltTolerance; // 126: Tolerance asfaltu (1-10)
  final int volumeTolerance; // 127: Tolerance objemu běhu (1-10)
  final int sprintTolerance; // 128: Tolerance sprintů (1-10)
  final int downhillTolerance; // 129: Tolerance downhillu (1-10)
  final int strengthTolerance; // 130: Tolerance silového tréninku (1-10)

  // === INJURY HISTORY (131-136) ===
  final String
  injuryAnkle; // 131: Historie zranění kotník: 'none', 'past', 'active'
  final String
  injuryKnee; // 132: Historie zranění koleno: 'none', 'past', 'active'
  final String
  injuryHamstring; // 133: Historie zranění hamstring: 'none', 'past', 'active'
  final String
  injuryAchilles; // 134: Historie zranění achilovka: 'none', 'past', 'active'
  final String
  injuryBack; // 135: Historie zranění záda: 'none', 'past', 'active'
  final String
  injuryHip; // 136: Historie zranění kyčel: 'none', 'past', 'active'

  // === TRAINING CUSTOMIZATION (137-140) ===
  final List<String>
  favoriteWorkouts; // 137: Oblíbené typy tréninku (e.g. 'intervals', 'longrun', 'tempo', 'hillRepeats')
  final List<String> dislikedWorkouts; // 138: Neoblíbené typy tréninku
  final String
  racePsychology; // 139: Psychologie závodu: 'process', 'outcome', 'anxious', 'confident'
  final int needExternalControl; // 140: Potřeba externí kontroly (1-10)

  // === MOTIVATION & COGNITIVE (141-150) ===
  final int motivationPerformance; // 141: Motivace výkonová (1-10)
  final int motivationHealth; // 142: Motivace zdravotní (1-10)
  final int motivationSocial; // 143: Motivace sociální (1-10)
  final int motivationAesthetic; // 144: Motivace estetická (1-10)
  final int motivationRoutine; // 145: Motivace rutinní (1-10)
  final int monotonyTolerance; // 146: Tolerance monotónnosti (1-10)
  final int varietyNeed; // 147: Potřeba variability (1-10)
  final String
  reactionToPraise; // 148: Reakce na pochvalu: 'motivated', 'indifferent', 'embarrassed'
  final String
  reactionToPressure; // 149: Reakce na tlak: 'thrives', 'chokes', 'neutral'
  final String
  reactionToFailure; // 150: Reakce na neúspěch: 'resilient', 'discouraged', 'analytical'

  // === HISTORICAL TRAINING CONTEXT (151-156) ===
  final String
  historyUnfinishedPlans; // 151: Historie nedokončených plánů: 'none', 'few', 'many'
  final String
  reasonStoppingPlans; // 152: Důvod ukončení plánů: 'injury', 'time', 'motivation', 'sickness', 'none'
  final String bestTrainingBlock; // 153: Nejlepší tréninkový blok (description)
  final String
  worstTrainingBlock; // 154: Nejhorší tréninkový blok (description)
  final String whatWorkedBefore; // 155: Co fungovalo dřív (description)
  final String whatDidNotWorkBefore; // 156: Co nefungovalo dřív (description)

  // === GOAL ORIENTATION & EQUIPMENT (157-163) ===
  final String seasonalGoalA; // 157: Sezónní cíl A
  final String seasonalGoalB; // 158: Sezónní cíl B
  final String seasonalGoalC; // 159: Sezónní cíl C
  final String
  healthVsPerformance; // 160: Priorita zdraví vs výkon: 'health_100', 'performance_100', 'balanced'
  final String
  homeEquipmentConstraints; // 161: Omezení vybavení doma (description)
  final int gymAversion; // 162: Odpor k posilovně (1-10)
  final int mobilityWillingness; // 163: Ochota dělat mobilitu (1-10)

  // === ATTITUDINAL & WILLINGNESS (164-170) ===
  final int logDataWillingness; // 164: Ochota logovat data (1-10)
  final int writeNotesWillingness; // 165: Ochota psát poznámky (1-10)
  final int wearSensorWillingness; // 166: Ochota nosit senzor (1-10)
  final int testWillingness; // 167: Ochota testovat (1-10)
  final int raceFrequentlyWillingness; // 168: Ochota závodit často (1-10)
  final int raceRarelyWillingness; // 169: Ochota závodit málo (1-10)
  final int crossTrainWillingness; // 170: Ochota cross-trainovat (1-10)

  // === TEMPORAL & TRAVEL CONSTRAINTS (171-176) ===
  final List<int>
  specificWorkDays; // 171: Specifické pracovní dny (1 = Monday, 7 = Sunday)
  final List<int> specificFamilyDays; // 172: Specifické rodinné dny
  final List<int> mandatoryRestDays; // 173: Dny bez tréninku povinně
  final double carCommuteHours; // 174: Přesuny autem týdně (hodiny)
  final double flightCommuteHours; // 175: Přesuny letadlem týdně (hodiny)
  final int badSleepDaysPerWeek; // 176: Dny se špatným spánkem týdně

  // === BIO-PHYSIOLOGICAL & CONTEXT (177-185) ===
  final String
  caffeineSensitivity; // 177: Kofeinová citlivost: 'high', 'medium', 'low'
  final String giSensitivity; // 178: GI citlivost: 'high', 'medium', 'low'
  final String
  menstrualTracking; // 179: Menstruační fáze tracking: 'yes', 'no', 'na'
  final String hormonalContext; // 180: Hormonální kontext (description)
  final String
  weightTrend; // 181: Tělesná hmotnost trend: 'losing', 'gaining', 'stable'
  final bool redSRiskHistory; // 182: Historie RED-S rizika
  final String bloodPressureContext; // 183: Krevní tlak kontext (description)
  final bool asthmaContext; // 184: Astma kontext
  final String medicationContext; // 185: Léky ovlivňující výkon

  // === NUTRITIONAL & METABOLIC (186-190) ===
  final bool vegetarianDiet; // 186: Vegetariánský režim
  final bool veganDiet; // 187: Veganský režim
  final bool religiousFasting; // 188: Náboženský půst
  final int overeatingSusceptibility; // 189: Náchylnost k přejedení (1-10)
  final int undereatingSusceptibility; // 190: Náchylnost k podjídání (1-10)

  // === COPE STRENGTHS & RACE READINESS (191-193) ===
  final int raceInRainReadiness; // 191: Připravenost závodit v dešti (1-10)
  final int raceInHeatReadiness; // 192: Připravenost závodit v horku (1-10)
  final int raceInWindReadiness; // 193: Připravenost závodit ve větru (1-10)

  // === COACHING CHANNELS & TONES (194-200) ===
  final String
  preferredLanguage; // 194: Preferovaný jazyk coachingu (e.g. 'cs', 'en')
  final String
  coachingTone; // 195: Tón coachingu: 'supportive', 'direct', 'elite', 'calm', 'minimalist'
  final String
  instructionLength; // 196: Krátké vs dlouhé instrukce: 'short', 'medium', 'long'
  final String
  expertiseMode; // 197: Expert vs simple mód: 'simple', 'expert', 'scientific'
  final int visualAidsNeed; // 198: Potřeba vizuálních pomůcek (1-10)
  final int audioCoachingNeed; // 199: Potřeba audio coachingu (1-10)
  final int accountabilityNeed; // 200: Potřeba accountability partnera (1-10)

  const UserContext({
    this.chronotype = 'neutral',
    this.shiftWorkPattern = 'none',
    this.numberOfKids = 0,
    this.workStressScore = 5,
    this.dailyCommuteMinutes = 30,
    this.gymAvailability = false,
    this.trackAvailability = false,
    this.hillsAvailability = false,
    this.treadmillAccess = false,
    this.safeRoutesNearby = true,
    this.preferredTrainingTime = 'afternoon',
    this.availableWindows = const [40, 60],
    this.weekendFlexibility = 5,
    this.doubleSessionTolerance = 'medium',
    this.earlyWakeUpWillingness = 5,
    this.workPeakPeriods = '',
    this.travelFrequency = 'low',
    this.frequentJetlag = false,
    this.seasonalAllergies = 'none',
    this.heatSensitivity = 5,
    this.coldSensitivity = 5,
    this.residenceAltitude = 100,
    this.raceAltitude = 100,
    this.surfacePreference = 'road',
    this.trailTechnicalLevel = 'none',
    this.asphaltTolerance = 5,
    this.volumeTolerance = 5,
    this.sprintTolerance = 5,
    this.downhillTolerance = 5,
    this.strengthTolerance = 5,
    this.injuryAnkle = 'none',
    this.injuryKnee = 'none',
    this.injuryHamstring = 'none',
    this.injuryAchilles = 'none',
    this.injuryBack = 'none',
    this.injuryHip = 'none',
    this.favoriteWorkouts = const ['intervals', 'longrun'],
    this.dislikedWorkouts = const [],
    this.racePsychology = 'process',
    this.needExternalControl = 5,
    this.motivationPerformance = 5,
    this.motivationHealth = 5,
    this.motivationSocial = 5,
    this.motivationAesthetic = 5,
    this.motivationRoutine = 5,
    this.monotonyTolerance = 5,
    this.varietyNeed = 5,
    this.reactionToPraise = 'motivated',
    this.reactionToPressure = 'neutral',
    this.reactionToFailure = 'analytical',
    this.historyUnfinishedPlans = 'none',
    this.reasonStoppingPlans = 'none',
    this.bestTrainingBlock = '',
    this.worstTrainingBlock = '',
    this.whatWorkedBefore = '',
    this.whatDidNotWorkBefore = '',
    this.seasonalGoalA = '',
    this.seasonalGoalB = '',
    this.seasonalGoalC = '',
    this.healthVsPerformance = 'balanced',
    this.homeEquipmentConstraints = '',
    this.gymAversion = 5,
    this.mobilityWillingness = 5,
    this.logDataWillingness = 5,
    this.writeNotesWillingness = 5,
    this.wearSensorWillingness = 5,
    this.testWillingness = 5,
    this.raceFrequentlyWillingness = 5,
    this.raceRarelyWillingness = 5,
    this.crossTrainWillingness = 5,
    this.specificWorkDays = const [1, 2, 3, 4, 5],
    this.specificFamilyDays = const [6, 7],
    this.mandatoryRestDays = const [],
    this.carCommuteHours = 2.0,
    this.flightCommuteHours = 0.0,
    this.badSleepDaysPerWeek = 1,
    this.caffeineSensitivity = 'medium',
    this.giSensitivity = 'medium',
    this.menstrualTracking = 'na',
    this.hormonalContext = '',
    this.weightTrend = 'stable',
    this.redSRiskHistory = false,
    this.bloodPressureContext = '',
    this.asthmaContext = false,
    this.medicationContext = '',
    this.vegetarianDiet = false,
    this.veganDiet = false,
    this.religiousFasting = false,
    this.overeatingSusceptibility = 3,
    this.undereatingSusceptibility = 3,
    this.raceInRainReadiness = 5,
    this.raceInHeatReadiness = 5,
    this.raceInWindReadiness = 5,
    this.preferredLanguage = 'cs',
    this.coachingTone = 'supportive',
    this.instructionLength = 'medium',
    this.expertiseMode = 'simple',
    this.visualAidsNeed = 5,
    this.audioCoachingNeed = 5,
    this.accountabilityNeed = 5,
  });

  factory UserContext.withDefaults() {
    return const UserContext();
  }

  UserContext copyWith({
    String? chronotype,
    String? shiftWorkPattern,
    int? numberOfKids,
    int? workStressScore,
    int? dailyCommuteMinutes,
    bool? gymAvailability,
    bool? trackAvailability,
    bool? hillsAvailability,
    bool? treadmillAccess,
    bool? safeRoutesNearby,
    String? preferredTrainingTime,
    List<int>? availableWindows,
    int? weekendFlexibility,
    String? doubleSessionTolerance,
    int? earlyWakeUpWillingness,
    String? workPeakPeriods,
    String? travelFrequency,
    bool? frequentJetlag,
    String? seasonalAllergies,
    int? heatSensitivity,
    int? coldSensitivity,
    int? residenceAltitude,
    int? raceAltitude,
    String? surfacePreference,
    String? trailTechnicalLevel,
    int? asphaltTolerance,
    int? volumeTolerance,
    int? sprintTolerance,
    int? downhillTolerance,
    int? strengthTolerance,
    String? injuryAnkle,
    String? injuryKnee,
    String? injuryHamstring,
    String? injuryAchilles,
    String? injuryBack,
    String? injuryHip,
    List<String>? favoriteWorkouts,
    List<String>? dislikedWorkouts,
    String? racePsychology,
    int? needExternalControl,
    int? motivationPerformance,
    int? motivationHealth,
    int? motivationSocial,
    int? motivationAesthetic,
    int? motivationRoutine,
    int? monotonyTolerance,
    int? varietyNeed,
    String? reactionToPraise,
    String? reactionToPressure,
    String? reactionToFailure,
    String? historyUnfinishedPlans,
    String? reasonStoppingPlans,
    String? bestTrainingBlock,
    String? worstTrainingBlock,
    String? whatWorkedBefore,
    String? whatDidNotWorkBefore,
    String? seasonalGoalA,
    String? seasonalGoalB,
    String? seasonalGoalC,
    String? healthVsPerformance,
    String? homeEquipmentConstraints,
    int? gymAversion,
    int? mobilityWillingness,
    int? logDataWillingness,
    int? writeNotesWillingness,
    int? wearSensorWillingness,
    int? testWillingness,
    int? raceFrequentlyWillingness,
    int? raceRarelyWillingness,
    int? crossTrainWillingness,
    List<int>? specificWorkDays,
    List<int>? specificFamilyDays,
    List<int>? mandatoryRestDays,
    double? carCommuteHours,
    double? flightCommuteHours,
    int? badSleepDaysPerWeek,
    String? caffeineSensitivity,
    String? giSensitivity,
    String? menstrualTracking,
    String? hormonalContext,
    String? weightTrend,
    bool? redSRiskHistory,
    String? bloodPressureContext,
    bool? asthmaContext,
    String? medicationContext,
    bool? vegetarianDiet,
    bool? veganDiet,
    bool? religiousFasting,
    int? overeatingSusceptibility,
    int? undereatingSusceptibility,
    int? raceInRainReadiness,
    int? raceInHeatReadiness,
    int? raceInWindReadiness,
    String? preferredLanguage,
    String? coachingTone,
    String? instructionLength,
    String? expertiseMode,
    int? visualAidsNeed,
    int? audioCoachingNeed,
    int? accountabilityNeed,
  }) {
    return UserContext(
      chronotype: chronotype ?? this.chronotype,
      shiftWorkPattern: shiftWorkPattern ?? this.shiftWorkPattern,
      numberOfKids: numberOfKids ?? this.numberOfKids,
      workStressScore: workStressScore ?? this.workStressScore,
      dailyCommuteMinutes: dailyCommuteMinutes ?? this.dailyCommuteMinutes,
      gymAvailability: gymAvailability ?? this.gymAvailability,
      trackAvailability: trackAvailability ?? this.trackAvailability,
      hillsAvailability: hillsAvailability ?? this.hillsAvailability,
      treadmillAccess: treadmillAccess ?? this.treadmillAccess,
      safeRoutesNearby: safeRoutesNearby ?? this.safeRoutesNearby,
      preferredTrainingTime:
          preferredTrainingTime ?? this.preferredTrainingTime,
      availableWindows: availableWindows ?? this.availableWindows,
      weekendFlexibility: weekendFlexibility ?? this.weekendFlexibility,
      doubleSessionTolerance:
          doubleSessionTolerance ?? this.doubleSessionTolerance,
      earlyWakeUpWillingness:
          earlyWakeUpWillingness ?? this.earlyWakeUpWillingness,
      workPeakPeriods: workPeakPeriods ?? this.workPeakPeriods,
      travelFrequency: travelFrequency ?? this.travelFrequency,
      frequentJetlag: frequentJetlag ?? this.frequentJetlag,
      seasonalAllergies: seasonalAllergies ?? this.seasonalAllergies,
      heatSensitivity: heatSensitivity ?? this.heatSensitivity,
      coldSensitivity: coldSensitivity ?? this.coldSensitivity,
      residenceAltitude: residenceAltitude ?? this.residenceAltitude,
      raceAltitude: raceAltitude ?? this.raceAltitude,
      surfacePreference: surfacePreference ?? this.surfacePreference,
      trailTechnicalLevel: trailTechnicalLevel ?? this.trailTechnicalLevel,
      asphaltTolerance: asphaltTolerance ?? this.asphaltTolerance,
      volumeTolerance: volumeTolerance ?? this.volumeTolerance,
      sprintTolerance: sprintTolerance ?? this.sprintTolerance,
      downhillTolerance: downhillTolerance ?? this.downhillTolerance,
      strengthTolerance: strengthTolerance ?? this.strengthTolerance,
      injuryAnkle: injuryAnkle ?? this.injuryAnkle,
      injuryKnee: injuryKnee ?? this.injuryKnee,
      injuryHamstring: injuryHamstring ?? this.injuryHamstring,
      injuryAchilles: injuryAchilles ?? this.injuryAchilles,
      injuryBack: injuryBack ?? this.injuryBack,
      injuryHip: injuryHip ?? this.injuryHip,
      favoriteWorkouts: favoriteWorkouts ?? this.favoriteWorkouts,
      dislikedWorkouts: dislikedWorkouts ?? this.dislikedWorkouts,
      racePsychology: racePsychology ?? this.racePsychology,
      needExternalControl: needExternalControl ?? this.needExternalControl,
      motivationPerformance:
          motivationPerformance ?? this.motivationPerformance,
      motivationHealth: motivationHealth ?? this.motivationHealth,
      motivationSocial: motivationSocial ?? this.motivationSocial,
      motivationAesthetic: motivationAesthetic ?? this.motivationAesthetic,
      motivationRoutine: motivationRoutine ?? this.motivationRoutine,
      monotonyTolerance: monotonyTolerance ?? this.monotonyTolerance,
      varietyNeed: varietyNeed ?? this.varietyNeed,
      reactionToPraise: reactionToPraise ?? this.reactionToPraise,
      reactionToPressure: reactionToPressure ?? this.reactionToPressure,
      reactionToFailure: reactionToFailure ?? this.reactionToFailure,
      historyUnfinishedPlans:
          historyUnfinishedPlans ?? this.historyUnfinishedPlans,
      reasonStoppingPlans: reasonStoppingPlans ?? this.reasonStoppingPlans,
      bestTrainingBlock: bestTrainingBlock ?? this.bestTrainingBlock,
      worstTrainingBlock: worstTrainingBlock ?? this.worstTrainingBlock,
      whatWorkedBefore: whatWorkedBefore ?? this.whatWorkedBefore,
      whatDidNotWorkBefore: whatDidNotWorkBefore ?? this.whatDidNotWorkBefore,
      seasonalGoalA: seasonalGoalA ?? this.seasonalGoalA,
      seasonalGoalB: seasonalGoalB ?? this.seasonalGoalB,
      seasonalGoalC: seasonalGoalC ?? this.seasonalGoalC,
      healthVsPerformance: healthVsPerformance ?? this.healthVsPerformance,
      homeEquipmentConstraints:
          homeEquipmentConstraints ?? this.homeEquipmentConstraints,
      gymAversion: gymAversion ?? this.gymAversion,
      mobilityWillingness: mobilityWillingness ?? this.mobilityWillingness,
      logDataWillingness: logDataWillingness ?? this.logDataWillingness,
      writeNotesWillingness:
          writeNotesWillingness ?? this.writeNotesWillingness,
      wearSensorWillingness:
          wearSensorWillingness ?? this.wearSensorWillingness,
      testWillingness: testWillingness ?? this.testWillingness,
      raceFrequentlyWillingness:
          raceFrequentlyWillingness ?? this.raceFrequentlyWillingness,
      raceRarelyWillingness:
          raceRarelyWillingness ?? this.raceRarelyWillingness,
      crossTrainWillingness:
          crossTrainWillingness ?? this.crossTrainWillingness,
      specificWorkDays: specificWorkDays ?? this.specificWorkDays,
      specificFamilyDays: specificFamilyDays ?? this.specificFamilyDays,
      mandatoryRestDays: mandatoryRestDays ?? this.mandatoryRestDays,
      carCommuteHours: carCommuteHours ?? this.carCommuteHours,
      flightCommuteHours: flightCommuteHours ?? this.flightCommuteHours,
      badSleepDaysPerWeek: badSleepDaysPerWeek ?? this.badSleepDaysPerWeek,
      caffeineSensitivity: caffeineSensitivity ?? this.caffeineSensitivity,
      giSensitivity: giSensitivity ?? this.giSensitivity,
      menstrualTracking: menstrualTracking ?? this.menstrualTracking,
      hormonalContext: hormonalContext ?? this.hormonalContext,
      weightTrend: weightTrend ?? this.weightTrend,
      redSRiskHistory: redSRiskHistory ?? this.redSRiskHistory,
      bloodPressureContext: bloodPressureContext ?? this.bloodPressureContext,
      asthmaContext: asthmaContext ?? this.asthmaContext,
      medicationContext: medicationContext ?? this.medicationContext,
      vegetarianDiet: vegetarianDiet ?? this.vegetarianDiet,
      veganDiet: veganDiet ?? this.veganDiet,
      religiousFasting: religiousFasting ?? this.religiousFasting,
      overeatingSusceptibility:
          overeatingSusceptibility ?? this.overeatingSusceptibility,
      undereatingSusceptibility:
          undereatingSusceptibility ?? this.undereatingSusceptibility,
      raceInRainReadiness: raceInRainReadiness ?? this.raceInRainReadiness,
      raceInHeatReadiness: raceInHeatReadiness ?? this.raceInHeatReadiness,
      raceInWindReadiness: raceInWindReadiness ?? this.raceInWindReadiness,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      coachingTone: coachingTone ?? this.coachingTone,
      instructionLength: instructionLength ?? this.instructionLength,
      expertiseMode: expertiseMode ?? this.expertiseMode,
      visualAidsNeed: visualAidsNeed ?? this.visualAidsNeed,
      audioCoachingNeed: audioCoachingNeed ?? this.audioCoachingNeed,
      accountabilityNeed: accountabilityNeed ?? this.accountabilityNeed,
    );
  }

  factory UserContext.fromJson(Map<String, dynamic> json) {
    List<int> parseIntList(dynamic value) {
      if (value is List) {
        return value.map((e) => (e as num).toInt()).toList();
      }
      return const <int>[];
    }

    List<String> parseStringList(dynamic value) {
      if (value is List) {
        return value.map((e) => e.toString()).toList();
      }
      return const <String>[];
    }

    return UserContext(
      chronotype: json['chronotype']?.toString() ?? 'neutral',
      shiftWorkPattern: json['shiftWorkPattern']?.toString() ?? 'none',
      numberOfKids: (json['numberOfKids'] as num?)?.toInt() ?? 0,
      workStressScore: (json['workStressScore'] as num?)?.toInt() ?? 5,
      dailyCommuteMinutes: (json['dailyCommuteMinutes'] as num?)?.toInt() ?? 30,
      gymAvailability: json['gymAvailability'] as bool? ?? false,
      trackAvailability: json['trackAvailability'] as bool? ?? false,
      hillsAvailability: json['hillsAvailability'] as bool? ?? false,
      treadmillAccess: json['treadmillAccess'] as bool? ?? false,
      safeRoutesNearby: json['safeRoutesNearby'] as bool? ?? true,
      preferredTrainingTime:
          json['preferredTrainingTime']?.toString() ?? 'afternoon',
      availableWindows: parseIntList(json['availableWindows'] ?? [40, 60]),
      weekendFlexibility: (json['weekendFlexibility'] as num?)?.toInt() ?? 5,
      doubleSessionTolerance:
          json['doubleSessionTolerance']?.toString() ?? 'medium',
      earlyWakeUpWillingness:
          (json['earlyWakeUpWillingness'] as num?)?.toInt() ?? 5,
      workPeakPeriods: json['workPeakPeriods']?.toString() ?? '',
      travelFrequency: json['travelFrequency']?.toString() ?? 'low',
      frequentJetlag: json['frequentJetlag'] as bool? ?? false,
      seasonalAllergies: json['seasonalAllergies']?.toString() ?? 'none',
      heatSensitivity: (json['heatSensitivity'] as num?)?.toInt() ?? 5,
      coldSensitivity: (json['coldSensitivity'] as num?)?.toInt() ?? 5,
      residenceAltitude: (json['residenceAltitude'] as num?)?.toInt() ?? 100,
      raceAltitude: (json['raceAltitude'] as num?)?.toInt() ?? 100,
      surfacePreference: json['surfacePreference']?.toString() ?? 'road',
      trailTechnicalLevel: json['trailTechnicalLevel']?.toString() ?? 'none',
      asphaltTolerance: (json['asphaltTolerance'] as num?)?.toInt() ?? 5,
      volumeTolerance: (json['volumeTolerance'] as num?)?.toInt() ?? 5,
      sprintTolerance: (json['sprintTolerance'] as num?)?.toInt() ?? 5,
      downhillTolerance: (json['downhillTolerance'] as num?)?.toInt() ?? 5,
      strengthTolerance: (json['strengthTolerance'] as num?)?.toInt() ?? 5,
      injuryAnkle: json['injuryAnkle']?.toString() ?? 'none',
      injuryKnee: json['injuryKnee']?.toString() ?? 'none',
      injuryHamstring: json['injuryHamstring']?.toString() ?? 'none',
      injuryAchilles: json['injuryAchilles']?.toString() ?? 'none',
      injuryBack: json['injuryBack']?.toString() ?? 'none',
      injuryHip: json['injuryHip']?.toString() ?? 'none',
      favoriteWorkouts: parseStringList(
        json['favoriteWorkouts'] ?? ['intervals', 'longrun'],
      ),
      dislikedWorkouts: parseStringList(json['dislikedWorkouts']),
      racePsychology: json['racePsychology']?.toString() ?? 'process',
      needExternalControl: (json['needExternalControl'] as num?)?.toInt() ?? 5,
      motivationPerformance:
          (json['motivationPerformance'] as num?)?.toInt() ?? 5,
      motivationHealth: (json['motivationHealth'] as num?)?.toInt() ?? 5,
      motivationSocial: (json['motivationSocial'] as num?)?.toInt() ?? 5,
      motivationAesthetic: (json['motivationAesthetic'] as num?)?.toInt() ?? 5,
      motivationRoutine: (json['motivationRoutine'] as num?)?.toInt() ?? 5,
      monotonyTolerance: (json['monotonyTolerance'] as num?)?.toInt() ?? 5,
      varietyNeed: (json['varietyNeed'] as num?)?.toInt() ?? 5,
      reactionToPraise: json['reactionToPraise']?.toString() ?? 'motivated',
      reactionToPressure: json['reactionToPressure']?.toString() ?? 'neutral',
      reactionToFailure: json['reactionToFailure']?.toString() ?? 'analytical',
      historyUnfinishedPlans:
          json['historyUnfinishedPlans']?.toString() ?? 'none',
      reasonStoppingPlans: json['reasonStoppingPlans']?.toString() ?? 'none',
      bestTrainingBlock: json['bestTrainingBlock']?.toString() ?? '',
      worstTrainingBlock: json['worstTrainingBlock']?.toString() ?? '',
      whatWorkedBefore: json['whatWorkedBefore']?.toString() ?? '',
      whatDidNotWorkBefore: json['whatDidNotWorkBefore']?.toString() ?? '',
      seasonalGoalA: json['seasonalGoalA']?.toString() ?? '',
      seasonalGoalB: json['seasonalGoalB']?.toString() ?? '',
      seasonalGoalC: json['seasonalGoalC']?.toString() ?? '',
      healthVsPerformance:
          json['healthVsPerformance']?.toString() ?? 'balanced',
      homeEquipmentConstraints:
          json['homeEquipmentConstraints']?.toString() ?? '',
      gymAversion: (json['gymAversion'] as num?)?.toInt() ?? 5,
      mobilityWillingness: (json['mobilityWillingness'] as num?)?.toInt() ?? 5,
      logDataWillingness: (json['logDataWillingness'] as num?)?.toInt() ?? 5,
      writeNotesWillingness:
          (json['writeNotesWillingness'] as num?)?.toInt() ?? 5,
      wearSensorWillingness:
          (json['wearSensorWillingness'] as num?)?.toInt() ?? 5,
      testWillingness: (json['testWillingness'] as num?)?.toInt() ?? 5,
      raceFrequentlyWillingness:
          (json['raceFrequentlyWillingness'] as num?)?.toInt() ?? 5,
      raceRarelyWillingness:
          (json['raceRarelyWillingness'] as num?)?.toInt() ?? 5,
      crossTrainWillingness:
          (json['crossTrainWillingness'] as num?)?.toInt() ?? 5,
      specificWorkDays: parseIntList(
        json['specificWorkDays'] ?? [1, 2, 3, 4, 5],
      ),
      specificFamilyDays: parseIntList(json['specificFamilyDays'] ?? [6, 7]),
      mandatoryRestDays: parseIntList(json['mandatoryRestDays']),
      carCommuteHours: (json['carCommuteHours'] as num?)?.toDouble() ?? 2.0,
      flightCommuteHours:
          (json['flightCommuteHours'] as num?)?.toDouble() ?? 0.0,
      badSleepDaysPerWeek: (json['badSleepDaysPerWeek'] as num?)?.toInt() ?? 1,
      caffeineSensitivity: json['caffeineSensitivity']?.toString() ?? 'medium',
      giSensitivity: json['giSensitivity']?.toString() ?? 'medium',
      menstrualTracking: json['menstrualTracking']?.toString() ?? 'na',
      hormonalContext: json['hormonalContext']?.toString() ?? '',
      weightTrend: json['weightTrend']?.toString() ?? 'stable',
      redSRiskHistory: json['redSRiskHistory'] as bool? ?? false,
      bloodPressureContext: json['bloodPressureContext']?.toString() ?? '',
      asthmaContext: json['asthmaContext'] as bool? ?? false,
      medicationContext: json['medicationContext']?.toString() ?? '',
      vegetarianDiet: json['vegetarianDiet'] as bool? ?? false,
      veganDiet: json['veganDiet'] as bool? ?? false,
      religiousFasting: json['religiousFasting'] as bool? ?? false,
      overeatingSusceptibility:
          (json['overeatingSusceptibility'] as num?)?.toInt() ?? 3,
      undereatingSusceptibility:
          (json['undereatingSusceptibility'] as num?)?.toInt() ?? 3,
      raceInRainReadiness: (json['raceInRainReadiness'] as num?)?.toInt() ?? 5,
      raceInHeatReadiness: (json['raceInHeatReadiness'] as num?)?.toInt() ?? 5,
      raceInWindReadiness: (json['raceInWindReadiness'] as num?)?.toInt() ?? 5,
      preferredLanguage: json['preferredLanguage']?.toString() ?? 'cs',
      coachingTone: json['coachingTone']?.toString() ?? 'supportive',
      instructionLength: json['instructionLength']?.toString() ?? 'medium',
      expertiseMode: json['expertiseMode']?.toString() ?? 'simple',
      visualAidsNeed: (json['visualAidsNeed'] as num?)?.toInt() ?? 5,
      audioCoachingNeed: (json['audioCoachingNeed'] as num?)?.toInt() ?? 5,
      accountabilityNeed: (json['accountabilityNeed'] as num?)?.toInt() ?? 5,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'chronotype': chronotype,
      'shiftWorkPattern': shiftWorkPattern,
      'numberOfKids': numberOfKids,
      'workStressScore': workStressScore,
      'dailyCommuteMinutes': dailyCommuteMinutes,
      'gymAvailability': gymAvailability,
      'trackAvailability': trackAvailability,
      'hillsAvailability': hillsAvailability,
      'treadmillAccess': treadmillAccess,
      'safeRoutesNearby': safeRoutesNearby,
      'preferredTrainingTime': preferredTrainingTime,
      'availableWindows': availableWindows,
      'weekendFlexibility': weekendFlexibility,
      'doubleSessionTolerance': doubleSessionTolerance,
      'earlyWakeUpWillingness': earlyWakeUpWillingness,
      'workPeakPeriods': workPeakPeriods,
      'travelFrequency': travelFrequency,
      'frequentJetlag': frequentJetlag,
      'seasonalAllergies': seasonalAllergies,
      'heatSensitivity': heatSensitivity,
      'coldSensitivity': coldSensitivity,
      'residenceAltitude': residenceAltitude,
      'raceAltitude': raceAltitude,
      'surfacePreference': surfacePreference,
      'trailTechnicalLevel': trailTechnicalLevel,
      'asphaltTolerance': asphaltTolerance,
      'volumeTolerance': volumeTolerance,
      'sprintTolerance': sprintTolerance,
      'downhillTolerance': downhillTolerance,
      'strengthTolerance': strengthTolerance,
      'injuryAnkle': injuryAnkle,
      'injuryKnee': injuryKnee,
      'injuryHamstring': injuryHamstring,
      'injuryAchilles': injuryAchilles,
      'injuryBack': injuryBack,
      'injuryHip': injuryHip,
      'favoriteWorkouts': favoriteWorkouts,
      'dislikedWorkouts': dislikedWorkouts,
      'racePsychology': racePsychology,
      'needExternalControl': needExternalControl,
      'motivationPerformance': motivationPerformance,
      'motivationHealth': motivationHealth,
      'motivationSocial': motivationSocial,
      'motivationAesthetic': motivationAesthetic,
      'motivationRoutine': motivationRoutine,
      'monotonyTolerance': monotonyTolerance,
      'varietyNeed': varietyNeed,
      'reactionToPraise': reactionToPraise,
      'reactionToPressure': reactionToPressure,
      'reactionToFailure': reactionToFailure,
      'historyUnfinishedPlans': historyUnfinishedPlans,
      'reasonStoppingPlans': reasonStoppingPlans,
      'bestTrainingBlock': bestTrainingBlock,
      'worstTrainingBlock': worstTrainingBlock,
      'whatWorkedBefore': whatWorkedBefore,
      'whatDidNotWorkBefore': whatDidNotWorkBefore,
      'seasonalGoalA': seasonalGoalA,
      'seasonalGoalB': seasonalGoalB,
      'seasonalGoalC': seasonalGoalC,
      'healthVsPerformance': healthVsPerformance,
      'homeEquipmentConstraints': homeEquipmentConstraints,
      'gymAversion': gymAversion,
      'mobilityWillingness': mobilityWillingness,
      'logDataWillingness': logDataWillingness,
      'writeNotesWillingness': writeNotesWillingness,
      'wearSensorWillingness': wearSensorWillingness,
      'testWillingness': testWillingness,
      'raceFrequentlyWillingness': raceFrequentlyWillingness,
      'raceRarelyWillingness': raceRarelyWillingness,
      'crossTrainWillingness': crossTrainWillingness,
      'specificWorkDays': specificWorkDays,
      'specificFamilyDays': specificFamilyDays,
      'mandatoryRestDays': mandatoryRestDays,
      'carCommuteHours': carCommuteHours,
      'flightCommuteHours': flightCommuteHours,
      'badSleepDaysPerWeek': badSleepDaysPerWeek,
      'caffeineSensitivity': caffeineSensitivity,
      'giSensitivity': giSensitivity,
      'menstrualTracking': menstrualTracking,
      'hormonalContext': hormonalContext,
      'weightTrend': weightTrend,
      'redSRiskHistory': redSRiskHistory,
      'bloodPressureContext': bloodPressureContext,
      'asthmaContext': asthmaContext,
      'medicationContext': medicationContext,
      'vegetarianDiet': vegetarianDiet,
      'veganDiet': veganDiet,
      'religiousFasting': religiousFasting,
      'overeatingSusceptibility': overeatingSusceptibility,
      'undereatingSusceptibility': undereatingSusceptibility,
      'raceInRainReadiness': raceInRainReadiness,
      'raceInHeatReadiness': raceInHeatReadiness,
      'raceInWindReadiness': raceInWindReadiness,
      'preferredLanguage': preferredLanguage,
      'coachingTone': coachingTone,
      'instructionLength': instructionLength,
      'expertiseMode': expertiseMode,
      'visualAidsNeed': visualAidsNeed,
      'audioCoachingNeed': audioCoachingNeed,
      'accountabilityNeed': accountabilityNeed,
    };
  }
}
