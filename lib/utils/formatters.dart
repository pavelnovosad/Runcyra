import '../services/preferences/unit_preferences_service.dart';

/// Canonical athletic telemetry formatters shared across RunCyra screens and services.
class RunCyraFormatters {
  const RunCyraFormatters._();

  /// Formats pace in seconds/km into `m:ss` (or `m:ss /km` / `m:ss /mi` when [includeUnit] is true).
  /// Rounds cleanly with 60-second rollover so values like 299.8s become `5:00`, never `4:60`.
  /// Honors [UnitPreferencesService.instance.isImperial] when [respectUnitPreference] is true.
  static String formatPaceSeconds(
    double? secondsPerKm, {
    String fallback = '--:--',
    bool includeUnit = false,
    bool respectUnitPreference = true,
  }) {
    if (secondsPerKm == null || !secondsPerKm.isFinite || secondsPerKm <= 0) {
      return fallback;
    }
    final isImperial =
        respectUnitPreference && UnitPreferencesService.instance.isImperial;
    final adjusted = isImperial
        ? secondsPerKm / UnitPreferencesService.kmToMiles
        : secondsPerKm;
    final roundedSeconds = adjusted.round();
    final mins = roundedSeconds ~/ 60;
    final secs = roundedSeconds % 60;
    final formatted = '$mins:${secs.toString().padLeft(2, '0')}';
    final unit = isImperial ? '/mi' : '/km';
    return includeUnit ? '$formatted $unit' : formatted;
  }

  /// Formats [duration] as `MM:SS` or `H:MM:SS` with zero-padded components.
  static String formatDuration(
    Duration duration, {
    bool alwaysShowHours = false,
    bool padHours = false,
    bool padMinutes = true,
  }) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final ss = seconds.toString().padLeft(2, '0');
    if (alwaysShowHours || hours > 0) {
      final hh = padHours ? hours.toString().padLeft(2, '0') : '$hours';
      final mm = minutes.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    final mm = padMinutes ? minutes.toString().padLeft(2, '0') : '$minutes';
    return '$mm:$ss';
  }

  /// Formats [duration] compactly as `Xh Ym` or `Ym` (e.g. `1h 25m`, `42m`).
  static String formatCompactDuration(
    Duration duration, {
    bool padMinutes = false,
    bool alwaysShowHours = false,
  }) {
    final totalMinutes = duration.inMinutes < 0 ? 0 : duration.inMinutes;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    final minText = padMinutes
        ? minutes.toString().padLeft(2, '0')
        : '$minutes';
    if (alwaysShowHours || hours > 0) {
      return '${hours}h ${minText}m';
    }
    return '${minutes}m';
  }

  /// Formats [duration] verbosely as `Xh Ym Zs`, `Ym Zs`, or `Zs`.
  static String formatVerboseDuration(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m ${seconds}s';
    }
    if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    }
    return '${seconds}s';
  }

  /// Formats [duration] with spaced fueling units (`1 h 25 min` or `42 min 05 s`).
  static String formatSpacedFuelingDuration(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '$hours h ${minutes.toString().padLeft(2, '0')} min';
    }
    return '$minutes min ${seconds.toString().padLeft(2, '0')} s';
  }

  /// Converts speed in km/h to metric pace (`M:SS /km` or `M:SS`).
  static String formatSpeedToPaceKmh(
    double speedKmh, {
    String fallback = '--:-- /km',
    bool includeUnit = true,
  }) {
    if (!speedKmh.isFinite || speedKmh <= 0.5) {
      return fallback;
    }
    return formatPaceSeconds(
      3600.0 / speedKmh,
      fallback: fallback,
      includeUnit: includeUnit,
      respectUnitPreference: false,
    );
  }

  /// Formats distance in kilometers with fixed decimal precision.
  /// Honors [UnitPreferencesService.instance.isImperial] when [respectUnitPreference] is true.
  static String formatDistanceKm(
    double km, {
    int decimals = 2,
    bool includeUnit = true,
    bool respectUnitPreference = true,
  }) {
    final safeKm = (!km.isFinite || km < 0) ? 0.0 : km;
    final isImperial =
        respectUnitPreference && UnitPreferencesService.instance.isImperial;
    final display = isImperial
        ? safeKm * UnitPreferencesService.kmToMiles
        : safeKm;
    final value = display.toStringAsFixed(decimals);
    final unit = isImperial ? 'mi' : 'km';
    return includeUnit ? '$value $unit' : value;
  }
}
