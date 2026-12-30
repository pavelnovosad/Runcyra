import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../utils/formatters.dart';

/// Persisted global distance/pace/speed unit preference (`metric` vs `imperial`).
///
/// Uses a `ValueNotifier<bool>` so Settings, detail views, and audio coaches
/// update immediately without restarting the app.
class UnitPreferencesService {
  UnitPreferencesService._();

  static final UnitPreferencesService instance = UnitPreferencesService._();

  static const String prefKey = 'unit_system_v1';
  static const String _metricValue = 'metric';
  static const String _imperialValue = 'imperial';

  static const double kmToMiles = 0.621371;
  static const double milesToKm = 1.609344;
  static const double metersToFeet = 3.28084;
  static const double feetToMeters = 0.3048;
  static const double kgToLbs = 2.20462262185;
  static const double lbsToKg = 0.45359237;
  static const double metersToYards = 1.0936132983;

  final ValueNotifier<bool> isImperialNotifier = ValueNotifier<bool>(false);

  bool get isImperial => isImperialNotifier.value;

  String get distanceUnit => isImperial ? 'mi' : 'km';
  String get paceUnit => isImperial ? 'min/mi' : 'min/km';
  String get speedUnit => isImperial ? 'mph' : 'km/h';
  String get elevationUnit => isImperial ? 'ft' : 'm';
  String get weightUnit => isImperial ? 'lb' : 'kg';
  String get temperatureUnit => isImperial ? '°F' : '°C';
  String get shortDistanceUnit => isImperial ? 'ft' : 'm';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefKey);
    isImperialNotifier.value = raw == _imperialValue;
  }

  /// Reads the live value from [SharedPreferences] so test resets never leak stale state.
  Future<bool> loadIsImperial() async {
    final prefs = await SharedPreferences.getInstance();
    final imperial = prefs.getString(prefKey) == _imperialValue;
    isImperialNotifier.value = imperial;
    return imperial;
  }

  Future<void> setImperial(bool value) async {
    isImperialNotifier.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefKey, value ? _imperialValue : _metricValue);
  }

  void clearCache() {
    isImperialNotifier.value = false;
  }

  double distanceInPreferredUnit(double km) {
    return isImperial ? km * kmToMiles : km;
  }

  double distanceToKm(double displayValue) {
    return isImperial ? displayValue * milesToKm : displayValue;
  }

  double elevationInPreferredUnit(double meters) {
    return isImperial ? meters * metersToFeet : meters;
  }

  double elevationToMeters(double displayValue) {
    return isImperial ? displayValue * feetToMeters : displayValue;
  }

  double paceMinPerKmInPreferredUnit(double minPerKm) {
    return isImperial ? minPerKm / kmToMiles : minPerKm;
  }

  double paceToMinPerKm(double displayValue) {
    return isImperial ? displayValue * kmToMiles : displayValue;
  }

  double speedInPreferredUnit(double kmh) {
    return isImperial ? kmh * kmToMiles : kmh;
  }

  double weightInPreferredUnit(double kg) {
    return isImperial ? kg * kgToLbs : kg;
  }

  double weightToKg(double displayValue) {
    return isImperial ? displayValue * lbsToKg : displayValue;
  }

  double temperatureInPreferredUnit(double celsius) {
    return isImperial ? (celsius * 9.0 / 5.0) + 32.0 : celsius;
  }

  String formatDistance(double km, {int decimals = 2}) {
    final value = distanceInPreferredUnit(km);
    return '${value.toStringAsFixed(decimals)} $distanceUnit';
  }

  String formatElevation(double meters, {int decimals = 0}) {
    final value = elevationInPreferredUnit(meters);
    return '${value.toStringAsFixed(decimals)} $elevationUnit';
  }

  String formatShortDistanceMeters(double meters) {
    final value = isImperial ? meters * metersToFeet : meters;
    return '${value.round()} $shortDistanceUnit';
  }

  String formatSpeed(double kmh, {int decimals = 1}) {
    final value = speedInPreferredUnit(kmh);
    return '${value.toStringAsFixed(decimals)} $speedUnit';
  }

  String formatWeight(double kg, {int decimals = 1}) {
    final value = weightInPreferredUnit(kg);
    return '${value.toStringAsFixed(decimals)} $weightUnit';
  }

  String formatTemperature(double celsius, {int decimals = 0}) {
    final value = temperatureInPreferredUnit(celsius);
    return '${value.toStringAsFixed(decimals)}$temperatureUnit';
  }

  String formatTemperatureDelta(double deltaCelsius, {int decimals = 1}) {
    final value = isImperial ? deltaCelsius * 9.0 / 5.0 : deltaCelsius;
    final sign = value >= 0 ? '+' : '';
    return '$sign${value.toStringAsFixed(decimals)} $temperatureUnit';
  }

  String formatPaceSecondsPerKm(double secondsPerKm) {
    if (secondsPerKm <= 0 || !secondsPerKm.isFinite) {
      return '--:-- $paceUnit';
    }
    final adjusted = isImperial ? secondsPerKm / kmToMiles : secondsPerKm;
    return '${RunCyraFormatters.formatPaceSeconds(adjusted, fallback: '--:--', respectUnitPreference: false)} $paceUnit';
  }
}
