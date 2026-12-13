import 'package:athletics_app/models/athlete_identity_profile.dart';
import 'package:athletics_app/models/shell_experience_models.dart';
import 'package:athletics_app/services/setup/shell_experience_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ShellExperienceService', () {
    test('uses starter mode for new starter identity', () {
      final service = ShellExperienceService();

      final snapshot = service.build(
        identity: AthleteIdentityProfile(
          athleteName: 'Pavel',
          primaryGoal: 'Build consistency',
          primaryFocus: 'Running',
          experienceLevel: 'New starter',
          athleteType: 'All-round builder',
          seasonTarget: 'Stay healthy all season',
          weeklyCadence: '2 days / week',
          socialMode: 'Private focus',
          createdAt: DateTime(2026, 5, 22),
        ),
      );

      expect(snapshot.mode, ShellExperienceMode.starter);
      expect(snapshot.workspaceTitle, 'More lanes');
      expect(snapshot.commandDeckLabel, 'Coach guide');
    });

    test('uses full mode for competitive identity', () {
      final service = ShellExperienceService();

      final snapshot = service.build(
        identity: AthleteIdentityProfile(
          athleteName: 'Pavel',
          primaryGoal: 'Chase performance',
          primaryFocus: 'Athletics',
          experienceLevel: 'Competitive',
          athleteType: 'Explosive sprinter',
          seasonTarget: 'Set a breakthrough PB',
          weeklyCadence: '6 days / week',
          socialMode: 'Rival pressure',
          createdAt: DateTime(2026, 5, 22),
        ),
      );

      expect(snapshot.mode, ShellExperienceMode.full);
      expect(snapshot.commandDeckLabel, 'Command Deck');
      expect(snapshot.workspaceTitle, 'Performance workspace');
      expect(
        snapshot.workspaceSummary,
        contains(
          'Today, training, and one calmer workspace entry stay primary',
        ),
      );
    });
  });
}
