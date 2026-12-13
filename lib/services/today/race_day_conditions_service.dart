import 'dart:math' as math;
import '../../models/athlete_identity_profile.dart';
import '../../models/training_session.dart';
import '../weather/weather_service.dart';

enum HeatRiskLevel {
  low,
  moderate,
  high,
  extreme;

  String get labelCs {
    switch (this) {
      case HeatRiskLevel.low:
        return 'Nízké riziko přehřátí (optimální podmínky)';
      case HeatRiskLevel.moderate:
        return 'Střední zátěž teplem (zvýšený výdej tekutin)';
      case HeatRiskLevel.high:
        return 'Vysoké riziko (zhoršené odpařování potu, nutné elektrolyty)';
      case HeatRiskLevel.extreme:
        return 'Extrémní nebezpečí (hrozí úpal, redukujte tempo či odložte start)';
    }
  }
}

class RaceDayConditionsCue {
  const RaceDayConditionsCue({
    required this.conditionsLine,
    required this.gearLine,
    this.dewPoint,
    this.wbgt,
    this.heatRiskLevel,
    this.paceAdjustmentPercent,
    this.hydrationRecommendation,
  });

  final String conditionsLine;
  final String gearLine;
  final double? dewPoint;
  final double? wbgt;
  final HeatRiskLevel? heatRiskLevel;
  final double? paceAdjustmentPercent;
  final String? hydrationRecommendation;
}

class RaceDayConditionsService {
  const RaceDayConditionsService();

  Future<RaceDayConditionsCue> buildWithRealWeather({
    required AthleteIdentityProfile identity,
    required TrainingSession race,
    WeatherData? weather,
  }) async {
    final resolvedWeather =
        weather ?? await WeatherService.instance.getCurrentWeather();

    final temp = resolvedWeather.temperature;
    final wind = resolvedWeather.windSpeed;
    final hum = resolvedWeather.humidity;
    final cond = resolvedWeather.condition;

    final dewPoint = calculateDewPoint(temp, hum.toDouble());
    final wbgt = calculateWBGT(temp, hum.toDouble(), windSpeedKmH: wind);
    final heatRisk = evaluateHeatRisk(wbgt);
    final paceAdjustment = calculatePaceAdjustment(
      temperatureC: temp,
      relativeHumidityPercent: hum.toDouble(),
      windSpeedKmH: wind,
    );

    final hydrationTip = switch (heatRisk) {
      HeatRiskLevel.low =>
        'Standardní hydratace (cca 400–500 ml/h vody podle žízně).',
      HeatRiskLevel.moderate =>
        'Navýšit příjem tekutin na 600–750 ml/h s obsahem minerálů.',
      HeatRiskLevel.high =>
        'Kritické doplňování tekutin (750–1000 ml/h) včetně sodíku (500–700 mg/l) k prevenci křečí a hyponatrémie.',
      HeatRiskLevel.extreme =>
        'Maximální hydratační a chladicí protokol (led, iontové nápoje, zkrácení intervalů).',
    };

    String weatherLabel;
    if (temp >= 26) {
      weatherLabel =
          'Aktuální teplota je vysoká (${temp.toStringAsFixed(1)}°C, $cond). Hrozí přehřátí: zvyšte příjem tekutin a sodíku před tréninkem o 30-50%.';
    } else if (temp <= 5) {
      weatherLabel =
          'Aktuální počasí je chladné (${temp.toStringAsFixed(1)}°C, $cond). Prodlužte rozcvičení a udržujte svaly v teple vrstveným oblečením.';
    } else {
      weatherLabel =
          'Aktuální podmínky jsou ideální (${temp.toStringAsFixed(1)}°C, $cond, vlhkost $hum%). Využijte toho k stabilnímu tempu.';
    }

    String windLabel;
    if (wind > 20) {
      windLabel =
          'Silný vítr (${wind.toStringAsFixed(0)} km/h). Pro delší běhy se snažte schovat v balíku (drafting) a držte uvolněný rytmus.';
    } else {
      windLabel = _windCue(identity.focusEvent);
    }

    final surfaceCue = switch (_resolveSurfaceProfile(race, identity)) {
      _RaceSurfaceProfile.track =>
        'Doporučení na stadion: tretry připravené, rozcvičení a první rychlé rovinky dokončete před startem.',
      _RaceSurfaceProfile.trail =>
        'Doporučení na trail: dbejte na trakci, stabilní krok a rozložení sil v kopcích spíše než na čisté tempo.',
      _RaceSurfaceProfile.road =>
        'Doporučení na silnici: obujte závodní boty, naplánujte gely a zkontrolujte trať, ať máte čistou hlavu.',
    };

    return RaceDayConditionsCue(
      conditionsLine: '$weatherLabel $windLabel',
      gearLine: surfaceCue,
      dewPoint: dewPoint,
      wbgt: wbgt,
      heatRiskLevel: heatRisk,
      paceAdjustmentPercent: paceAdjustment,
      hydrationRecommendation: hydrationTip,
    );
  }

  RaceDayConditionsCue build({
    required AthleteIdentityProfile identity,
    required TrainingSession race,
  }) {
    final month = race.dateTime.month;
    final weatherLabel = switch (month) {
      12 || 1 || 2 =>
        'Likely conditions: cooler race-day air. Extend the warm-up and keep one removable layer live until the start.',
      6 || 7 || 8 =>
        'Likely conditions: warmer race-day load. Front-load fluids and sodium instead of trying to rescue hydration late.',
      _ =>
        'Likely conditions: mixed but manageable weather. Check wind and sun exposure before locking your opening pace.',
    };

    final surfaceCue = switch (_resolveSurfaceProfile(race, identity)) {
      _RaceSurfaceProfile.track =>
        'Kit cue: spikes, call-room rhythm, and first-acceleration cues should be settled before arrival.',
      _RaceSurfaceProfile.trail =>
        'Kit cue: traction, carry plan, and terrain discipline matter as much as raw pace on this course.',
      _RaceSurfaceProfile.road =>
        'Kit cue: lock race shoes, gels, and warm-up flow tonight so the morning stays procedural.',
    };

    return RaceDayConditionsCue(
      conditionsLine: '$weatherLabel ${_windCue(identity.focusEvent)}',
      gearLine: surfaceCue,
    );
  }

  _RaceSurfaceProfile _resolveSurfaceProfile(
    TrainingSession race,
    AthleteIdentityProfile identity,
  ) {
    final tag = (race.trainingTag ?? identity.focusEvent).toLowerCase();
    if (race.activityType == ActivityType.trailRunning ||
        tag.contains('trail') ||
        tag.contains('xc') ||
        tag.contains('cross country')) {
      return _RaceSurfaceProfile.trail;
    }
    if (tag.contains('100') ||
        tag.contains('200') ||
        tag.contains('400') ||
        tag.contains('800') ||
        tag.contains('1500') ||
        tag.contains('mile') ||
        tag.contains('hurdle') ||
        tag.contains('steeple') ||
        tag.contains('track')) {
      return _RaceSurfaceProfile.track;
    }
    return _RaceSurfaceProfile.road;
  }

  String _windCue(String focusEvent) {
    final normalized = focusEvent.toLowerCase();
    if (normalized.contains('100') ||
        normalized.contains('200') ||
        normalized.contains('110') ||
        normalized.contains('sprint') ||
        normalized.contains('hurdle')) {
      return 'Wind cue: treat the first check as a conditions read, because tailwind and headwind can change aggression more than fitness does.';
    }
    if (normalized.contains('1500') ||
        normalized.contains('mile') ||
        normalized.contains('3000') ||
        normalized.contains('5000') ||
        normalized.contains('10k') ||
        normalized.contains('marathon')) {
      return 'Wind cue: stay tucked and patient if the course is exposed, then spend effort only when the race actually asks for it.';
    }
    return 'Wind cue: use the first minutes to read resistance and avoid forcing pace before the race picture becomes clear.';
  }

  /// Calculates Dew Point (°C) using the Magnus-Tetens formula.
  double calculateDewPoint(
    double temperatureC,
    double relativeHumidityPercent,
  ) {
    final clampedRh = math.max(0.1, math.min(100.0, relativeHumidityPercent));
    const a = 17.27;
    const b = 237.7;
    final alpha =
        ((a * temperatureC) / (b + temperatureC)) + math.log(clampedRh / 100.0);
    return double.parse(((b * alpha) / (a - alpha)).toStringAsFixed(1));
  }

  /// Estimates Wet-Bulb Temperature (°C) using Stull's (2011) empirical formula.
  double calculateWetBulb(double temperatureC, double relativeHumidityPercent) {
    final rh = math.max(1.0, math.min(100.0, relativeHumidityPercent));
    final tw =
        temperatureC * math.atan(0.151977 * math.sqrt(rh + 8.313659)) +
        math.atan(temperatureC + rh) -
        math.atan(rh - 1.676331) +
        0.00391838 * math.pow(rh, 1.5) * math.atan(0.023101 * rh) -
        4.686035;
    return double.parse(tw.toStringAsFixed(1));
  }

  /// Estimates Wet-Bulb Globe Temperature (WBGT) proxy for outdoor runners.
  double calculateWBGT(
    double temperatureC,
    double relativeHumidityPercent, {
    double windSpeedKmH = 10.0,
  }) {
    final tw = calculateWetBulb(temperatureC, relativeHumidityPercent);
    final windCooling = math.min(3.0, windSpeedKmH / 10.0);
    final tg = temperatureC + math.max(0.0, 3.5 - windCooling);
    final wbgt = (0.7 * tw) + (0.2 * tg) + (0.1 * temperatureC);
    return double.parse(wbgt.toStringAsFixed(1));
  }

  /// Evaluates heat stress risk level based on American College of Sports Medicine (ACSM) standards.
  HeatRiskLevel evaluateHeatRisk(double wbgt) {
    if (wbgt < 18.0) return HeatRiskLevel.low;
    if (wbgt < 22.2) return HeatRiskLevel.moderate;
    if (wbgt < 27.8) return HeatRiskLevel.high;
    return HeatRiskLevel.extreme;
  }

  /// Calculates aerodynamic and VO2max pace degradation due to altitude (>800m).
  double calculateAltitudePacePenalty(double altitudeMeters) {
    if (altitudeMeters <= 800.0) return 0.0;
    final penalty = ((altitudeMeters - 800.0) / 100.0) * 0.5;
    return double.parse(penalty.toStringAsFixed(1));
  }

  /// Computes composite pace adjustment percentage (%) based on heat, dew point, wind, and altitude.
  double calculatePaceAdjustment({
    required double temperatureC,
    required double relativeHumidityPercent,
    double altitudeMeters = 0.0,
    double windSpeedKmH = 10.0,
  }) {
    double penalty = 0.0;
    if (temperatureC > 15.0) {
      penalty += (temperatureC - 15.0) * 0.35;
    } else if (temperatureC < 0.0) {
      penalty += (0.0 - temperatureC) * 0.2;
    }

    final dp = calculateDewPoint(temperatureC, relativeHumidityPercent);
    if (dp > 15.0) {
      penalty += (dp - 15.0) * 0.4;
    }

    if (windSpeedKmH > 15.0) {
      penalty += (windSpeedKmH - 15.0) * 0.15;
    }

    penalty += calculateAltitudePacePenalty(altitudeMeters);
    return double.parse(math.max(0.0, penalty).toStringAsFixed(1));
  }

  /// Adjusts baseline running pace (format 'M:SS' or 'MM:SS') by a given percentage penalty.
  String adjustPace(String basePaceMmSs, double paceAdjustmentPercent) {
    final parts = basePaceMmSs.split(':');
    if (parts.length != 2) return basePaceMmSs;
    final mins = int.tryParse(parts[0]) ?? 0;
    final secs = int.tryParse(parts[1]) ?? 0;
    final totalSeconds = (mins * 60) + secs;
    if (totalSeconds <= 0) return basePaceMmSs;
    final adjusted = (totalSeconds * (1.0 + (paceAdjustmentPercent / 100.0)))
        .round();
    final adjMins = adjusted ~/ 60;
    final adjSecs = adjusted % 60;
    return '$adjMins:${adjSecs.toString().padLeft(2, '0')}';
  }
}

enum _RaceSurfaceProfile { track, road, trail }
