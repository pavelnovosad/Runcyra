/// Canonical athletic telemetry formatters shared across RunCyra screens and services.
class RunCyraFormatters {
  const RunCyraFormatters._();

  /// Formats pace in seconds/km into `m:ss` (or `m:ss /km` when [includeUnit] is true).
  /// Rounds cleanly with 60-second rollover so values like 299.8s become `5:00`, never `4:60`.
  static String formatPaceSeconds(
    double? secondsPerKm, {
    String fallback = '--:--',
    bool includeUnit = false,
  }) {
    if (secondsPerKm == null || !secondsPerKm.isFinite || secondsPerKm <= 0) {
      return fallback;
    }
    final roundedSeconds = secondsPerKm.round();
    final mins = roundedSeconds ~/ 60;
    final secs = roundedSeconds % 60;
    final formatted = '$mins:${secs.toString().padLeft(2, '0')}';
    return includeUnit ? '$formatted /km' : formatted;
  }

  /// Formats [duration] as `MM:SS` or `H:MM:SS` with zero-padded components.
  static String formatDuration(
    Duration duration, {
    bool alwaysShowHours = false,
  }) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (alwaysShowHours || hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }

  /// Formats distance in kilometers with fixed decimal precision.
  static String formatDistanceKm(
    double km, {
    int decimals = 2,
    bool includeUnit = true,
  }) {
    final safeKm = (!km.isFinite || km < 0) ? 0.0 : km;
    final value = safeKm.toStringAsFixed(decimals);
    return includeUnit ? '$value km' : value;
  }
}
