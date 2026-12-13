import 'dart:math' as math;

/// Translates raw attributes into the numbers an athlete actually cares about.
///
/// The talent tree is otherwise an abstract point sink: this turns "+6 síla"
/// into "-0.07 s na stovce", which is the only unit that means anything on a
/// start line. The model is deliberately simple, monotonic and deterministic —
/// it is a coaching projection, not a physics simulation.
class TalentProjection {
  const TalentProjection({
    required this.sprint100m,
    required this.middle1500m,
    required this.stamina,
    required this.explosiveness,
  });

  /// Projected 100 m time in seconds.
  final double sprint100m;

  /// Projected 1500 m time in seconds.
  final double middle1500m;

  /// 0..100 endurance-weighted index.
  final double stamina;

  /// 0..100 power-weighted index.
  final double explosiveness;

  static const double _sprintBase = 16.2;
  static const double _middleBase = 380;

  factory TalentProjection.from({
    required int speed,
    required int power,
    required int technique,
    required int endurance,
    required int reaction,
    required int mental,
  }) {
    final double sprint =
        _sprintBase -
        speed * 0.035 -
        power * 0.012 -
        technique * 0.010 -
        reaction * 0.008;

    final double middle =
        _middleBase -
        endurance * 0.90 -
        mental * 0.35 -
        technique * 0.25 -
        speed * 0.10;

    return TalentProjection(
      sprint100m: math.max(9.4, sprint),
      middle1500m: math.max(198, middle),
      stamina: (endurance * 0.60 + mental * 0.25 + technique * 0.15).clamp(
        0,
        100,
      ),
      explosiveness: (power * 0.55 + speed * 0.30 + reaction * 0.15).clamp(
        0,
        100,
      ),
    );
  }

  /// `mm:ss.d` for middle distance, `s.dd` for the sprint.
  static String formatSeconds(double seconds) {
    if (seconds < 60) return '${seconds.toStringAsFixed(2)} s';
    final int minutes = seconds ~/ 60;
    final double rest = seconds - minutes * 60;
    return '$minutes:${rest.toStringAsFixed(1).padLeft(4, '0')}';
  }

  /// Signed delta between this projection and [other], as a display string.
  static String formatDelta(
    double value, {
    int decimals = 2,
    String unit = ' s',
  }) {
    final String sign = value > 0 ? '+' : '−';
    return '$sign${value.abs().toStringAsFixed(decimals)}$unit';
  }
}
