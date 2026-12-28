import 'package:athletics_app/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatDuration handles rollover, clamping, and hours', () {
    expect(
      RunCyraFormatters.formatDuration(const Duration(seconds: 65)),
      '01:05',
    );
    expect(
      RunCyraFormatters.formatDuration(
        const Duration(hours: 1, minutes: 2, seconds: 3),
      ),
      '1:02:03',
    );
    expect(
      RunCyraFormatters.formatDuration(const Duration(seconds: -5)),
      '00:00',
    );
    expect(
      RunCyraFormatters.formatDuration(
        const Duration(hours: 1, minutes: 2, seconds: 3),
        padHours: true,
      ),
      '01:02:03',
    );
    expect(
      RunCyraFormatters.formatDuration(
        const Duration(minutes: 4, seconds: 7),
        padMinutes: false,
      ),
      '4:07',
    );
    expect(
      RunCyraFormatters.formatDuration(
        const Duration(hours: 1, minutes: 4, seconds: 7),
        padMinutes: false,
      ),
      '1:04:07',
    );
  });

  test('formatCompactDuration formats hours and minutes cleanly', () {
    expect(
      RunCyraFormatters.formatCompactDuration(const Duration(minutes: 42)),
      '42m',
    );
    expect(
      RunCyraFormatters.formatCompactDuration(
        const Duration(hours: 1, minutes: 5),
      ),
      '1h 5m',
    );
    expect(
      RunCyraFormatters.formatCompactDuration(
        const Duration(hours: 1, minutes: 5),
        padMinutes: true,
        alwaysShowHours: true,
      ),
      '1h 05m',
    );
    expect(
      RunCyraFormatters.formatCompactDuration(
        const Duration(minutes: 5),
        padMinutes: true,
        alwaysShowHours: true,
      ),
      '0h 05m',
    );
  });

  test('formatVerboseDuration formats hours, minutes, and seconds', () {
    expect(
      RunCyraFormatters.formatVerboseDuration(const Duration(seconds: 9)),
      '9s',
    );
    expect(
      RunCyraFormatters.formatVerboseDuration(
        const Duration(minutes: 3, seconds: 14),
      ),
      '3m 14s',
    );
    expect(
      RunCyraFormatters.formatVerboseDuration(
        const Duration(hours: 2, minutes: 10, seconds: 5),
      ),
      '2h 10m 5s',
    );
  });

  test('formatSpacedFuelingDuration formats fueling intervals cleanly', () {
    expect(
      RunCyraFormatters.formatSpacedFuelingDuration(
        const Duration(seconds: -3),
      ),
      '0 min 00 s',
    );
    expect(
      RunCyraFormatters.formatSpacedFuelingDuration(
        const Duration(minutes: 42, seconds: 5),
      ),
      '42 min 05 s',
    );
    expect(
      RunCyraFormatters.formatSpacedFuelingDuration(
        const Duration(hours: 1, minutes: 4, seconds: 30),
      ),
      '1 h 04 min',
    );
  });

  test('formatSpeedToPaceKmh handles valid, slow, and rollover values', () {
    expect(RunCyraFormatters.formatSpeedToPaceKmh(0), '--:-- /km');
    expect(RunCyraFormatters.formatSpeedToPaceKmh(0.4), '--:-- /km');
    expect(RunCyraFormatters.formatSpeedToPaceKmh(double.nan), '--:-- /km');
    expect(RunCyraFormatters.formatSpeedToPaceKmh(12.0), '5:00 /km');
    expect(
      RunCyraFormatters.formatSpeedToPaceKmh(12.0, includeUnit: false),
      '5:00',
    );
    expect(RunCyraFormatters.formatSpeedToPaceKmh(15.0), '4:00 /km');
  });
}
