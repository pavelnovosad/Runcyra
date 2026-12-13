import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/training/activity_recording_service.dart';

void main() {
  group('Grade Adjusted Pace (GAP) - Minetti (2002) Model Tests', () {
    test('Flat gradient (0%) has cost factor of 1.0', () {
      final factor = ActivityRecordingService.calculateGradeCostFactor(0.0);
      expect(factor, closeTo(1.0, 0.01));
    });

    test('Uphill gradient (+5%) increases energetic cost (> 1.0)', () {
      final factor = ActivityRecordingService.calculateGradeCostFactor(0.05);
      expect(factor, greaterThan(1.0));
      expect(factor, closeTo(1.84, 0.15));
    });

    test('Steep uphill (+10%) significantly increases cost factor', () {
      final factor = ActivityRecordingService.calculateGradeCostFactor(0.10);
      expect(factor, greaterThan(1.8));
      expect(factor, lessThanOrEqualTo(2.5));
    });

    test('Gentle downhill (-5%) reduces energetic cost (< 1.0)', () {
      final factor = ActivityRecordingService.calculateGradeCostFactor(-0.05);
      expect(factor, lessThan(1.0));
      expect(factor, greaterThanOrEqualTo(0.55));
    });

    test('Extreme slopes clamp to safe physiological bounds [0.55, 2.50]', () {
      final extremeClimb = ActivityRecordingService.calculateGradeCostFactor(
        0.50,
      );
      expect(extremeClimb, lessThanOrEqualTo(2.50));

      final extremeDrop = ActivityRecordingService.calculateGradeCostFactor(
        -0.50,
      );
      expect(extremeDrop, greaterThanOrEqualTo(0.55));
    });
  });
}
