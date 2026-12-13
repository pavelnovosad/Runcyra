import 'package:athletics_app/models/athlete_identity_profile.dart';
import 'package:athletics_app/services/setup/onboarding_dashboard_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OnboardingDashboardService', () {
    test('builds race-driven preview for race-focused athlete', () {
      final service = OnboardingDashboardService();

      final preview = service.build(
        identity: AthleteIdentityProfile(
          athleteName: 'Pavel',
          primaryGoal: 'Prepare for racing',
          primaryFocus: 'Athletics',
          experienceLevel: 'Competitive',
          athleteType: 'Explosive sprinter',
          seasonTarget: 'Peak for a target race',
          weeklyCadence: '6 days / week',
          socialMode: 'Rival pressure',
          createdAt: DateTime(2026, 5, 22),
        ),
      );

      expect(preview.modeTitle, 'Race-runway dashboard');
      expect(preview.dailyRitualLine, contains('runway'));
      expect(preview.modules.first.title, 'Today brief');
      expect(preview.modules[1].title, 'Race companion');
      expect(preview.modules[2].title, 'Rival pulse');
      expect(preview.returnHookLine, contains('rival gap'));
    });

    test('builds recovery-protected preview for comeback athlete', () {
      final service = OnboardingDashboardService();

      final preview = service.build(
        identity: AthleteIdentityProfile(
          athleteName: 'Pavel',
          primaryGoal: 'Return after a break',
          primaryFocus: 'Recovery first',
          experienceLevel: 'Building',
          athleteType: 'Comeback athlete',
          seasonTarget: 'Rebuild without setbacks',
          weeklyCadence: '2 days / week',
          socialMode: 'Private focus',
          createdAt: DateTime(2026, 5, 22),
        ),
      );

      expect(preview.modeTitle, 'Recovery-protected dashboard');
      expect(preview.heroSummary, contains('protect recovery'));
      expect(preview.modules[1].title, 'Recovery center');
      expect(preview.modules[2].title, 'Momentum pulse');
      expect(preview.firstWeekFocus.first, contains('first week light enough'));
    });
  });
}
