import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../localization/app_strings.dart';
import '../services/accessibility_announcer.dart';

/// Shared numeric parsing, validation, and accessible error announcement helpers
/// (WCAG 2.2 SC 3.3.1, SC 3.3.3, SC 4.1.3).
///
/// Normalizes localized comma decimal separators (`,` -> `.`) and returns
/// localized messages that identify the invalid field and state the required
/// format or numeric range.
class NumericFormValidators {
  NumericFormValidators._();

  /// Parses a finite double after trimming and normalizing `,` to `.`.
  static double? parseDecimal(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || !parsed.isFinite) return null;
    return parsed;
  }

  /// Parses a finite integer after trimming whitespace.
  static int? parseInt(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  /// Parses a pace string in `m:ss` or `mm:ss` format into total seconds.
  static int? parsePaceSeconds(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.trim();
    final parts = cleaned.split(':');
    if (parts.length != 2) return null;
    final mins = int.tryParse(parts[0].trim());
    final secs = int.tryParse(parts[1].trim());
    if (mins == null || secs == null || mins < 0 || secs < 0 || secs >= 60) {
      return null;
    }
    return mins * 60 + secs;
  }

  /// Parses a decathlon mark (`ss.cc` or `m:ss.cc` for time events; decimal
  /// for distance/height events). Returns `null` if malformed or `<= 0`.
  static double? parseDecathlonMark(String? raw, {required bool isTime}) {
    if (raw == null) return null;
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    if (isTime && cleaned.contains(':')) {
      final parts = cleaned.split(':');
      if (parts.length != 2) return null;
      final mins = int.tryParse(parts[0].trim());
      final secs = double.tryParse(parts[1].trim());
      if (mins == null ||
          secs == null ||
          mins < 0 ||
          !secs.isFinite ||
          secs < 0 ||
          secs >= 60) {
        return null;
      }
      final total = mins * 60.0 + secs;
      return total > 0 ? total : null;
    }
    final value = double.tryParse(cleaned);
    if (value == null || !value.isFinite || value <= 0) return null;
    return value;
  }

  /// Validates a required strictly positive decimal (`> 0`).
  static String? positiveDecimal(
    String? raw, {
    required String fieldLabel,
    String? unit,
    double? max,
    BuildContext? context,
  }) {
    final value = parseDecimal(raw);
    final unitSuffix = (unit != null && unit.isNotEmpty) ? ' $unit' : '';
    if (value == null || value <= 0) {
      return 'Enter a number greater than 0 for {field}{unit}.'.trWith({
        'field': fieldLabel,
        'unit': unitSuffix,
      }, context);
    }
    if (max != null && value > max) {
      return 'Enter a value between 0 and {max} for {field}{unit}.'.trWith({
        'field': fieldLabel,
        'max': max.toStringAsFixed(max % 1 == 0 ? 0 : 1),
        'unit': unitSuffix,
      }, context);
    }
    return null;
  }

  /// Validates a required non-negative decimal (`>= 0`).
  static String? nonNegativeDecimal(
    String? raw, {
    required String fieldLabel,
    String? unit,
    double? max,
    BuildContext? context,
  }) {
    final value = parseDecimal(raw);
    final unitSuffix = (unit != null && unit.isNotEmpty) ? ' $unit' : '';
    if (value == null || value < 0) {
      return 'Enter 0 or a positive number for {field}{unit}.'.trWith({
        'field': fieldLabel,
        'unit': unitSuffix,
      }, context);
    }
    if (max != null && value > max) {
      return 'Enter a value between 0 and {max} for {field}{unit}.'.trWith({
        'field': fieldLabel,
        'max': max.toStringAsFixed(max % 1 == 0 ? 0 : 1),
        'unit': unitSuffix,
      }, context);
    }
    return null;
  }

  /// Validates an optional positive decimal (empty is allowed).
  static String? optionalPositiveDecimal(
    String? raw, {
    required String fieldLabel,
    String? unit,
    double? max,
    BuildContext? context,
  }) {
    if (raw == null || raw.trim().isEmpty) return null;
    return positiveDecimal(
      raw,
      fieldLabel: fieldLabel,
      unit: unit,
      max: max,
      context: context,
    );
  }

  /// Validates an optional non-negative decimal (empty is allowed).
  static String? optionalNonNegativeDecimal(
    String? raw, {
    required String fieldLabel,
    String? unit,
    double? max,
    BuildContext? context,
  }) {
    if (raw == null || raw.trim().isEmpty) return null;
    return nonNegativeDecimal(
      raw,
      fieldLabel: fieldLabel,
      unit: unit,
      max: max,
      context: context,
    );
  }

  /// Validates a required bounded integer (`[min, max]`).
  static String? boundedInt(
    String? raw, {
    required String fieldLabel,
    required int min,
    required int max,
    String? unit,
    BuildContext? context,
  }) {
    final value = parseInt(raw);
    final unitSuffix = (unit != null && unit.isNotEmpty) ? ' $unit' : '';
    if (value == null || value < min || value > max) {
      return 'Enter a whole number between {min} and {max} for {field}{unit}.'
          .trWith({
            'min': min,
            'max': max,
            'field': fieldLabel,
            'unit': unitSuffix,
          }, context);
    }
    return null;
  }

  /// Validates an optional bounded integer (empty is allowed).
  static String? optionalBoundedInt(
    String? raw, {
    required String fieldLabel,
    required int min,
    required int max,
    String? unit,
    BuildContext? context,
  }) {
    if (raw == null || raw.trim().isEmpty) return null;
    return boundedInt(
      raw,
      fieldLabel: fieldLabel,
      min: min,
      max: max,
      unit: unit,
      context: context,
    );
  }

  /// Validates an optional bounded decimal (empty is allowed).
  static String? optionalBoundedDecimal(
    String? raw, {
    required String fieldLabel,
    required double min,
    required double max,
    String? unit,
    BuildContext? context,
  }) {
    if (raw == null || raw.trim().isEmpty) return null;
    final value = parseDecimal(raw);
    final unitSuffix = (unit != null && unit.isNotEmpty) ? ' $unit' : '';
    if (value == null || value < min || value > max) {
      return 'Enter a number between {min} and {max} for {field}{unit}.'
          .trWith({
            'min': min.toStringAsFixed(min % 1 == 0 ? 0 : 1),
            'max': max.toStringAsFixed(max % 1 == 0 ? 0 : 1),
            'field': fieldLabel,
            'unit': unitSuffix,
          }, context);
    }
    return null;
  }

  /// Validates an `mm:ss` pace string within `[minSeconds, maxSeconds]`.
  static String? paceMmSs(
    String? raw, {
    int minSeconds = 60,
    int maxSeconds = 600,
    BuildContext? context,
  }) {
    final secs = parsePaceSeconds(raw);
    if (secs == null || secs < minSeconds || secs > maxSeconds) {
      return 'Enter pace as mm:ss between 1:00 and 10:00.'.tr(context);
    }
    return null;
  }

  /// Validates a decathlon discipline mark (`ss.cc` or `m:ss.cc` for time).
  static String? decathlonMark(
    String? raw, {
    required bool isTime,
    required String unit,
    BuildContext? context,
  }) {
    final parsed = parseDecathlonMark(raw, isTime: isTime);
    if (parsed == null) {
      return isTime
          ? 'Enter a valid time greater than 0 (e.g. 10.45 or 4:18.20) in {unit}.'
                .trWith({'unit': unit}, context)
          : 'Enter a valid number greater than 0 (e.g. 7.85) in {unit}.'.trWith(
              {'unit': unit},
              context,
            );
    }
    return null;
  }

  /// Announces a validation error assertively and optionally focuses [focusNode].
  static void reportError(
    BuildContext context,
    String message, {
    FocusNode? focusNode,
  }) {
    if (focusNode != null && focusNode.canRequestFocus) {
      focusNode.requestFocus();
    }
    AccessibilityAnnouncer.announce(
      context,
      message,
      assertiveness: Assertiveness.assertive,
    );
  }
}
