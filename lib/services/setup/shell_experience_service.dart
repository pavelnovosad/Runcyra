import '../../models/athlete_identity_profile.dart';
import '../../models/shell_experience_models.dart';

class ShellExperienceService {
  const ShellExperienceService();

  ShellExperienceSnapshot build({required AthleteIdentityProfile identity}) {
    final starterMode =
        identity.experienceLevel == 'New starter' ||
        identity.experienceLevel == 'Building' ||
        identity.primaryGoal == 'Return after a break';

    if (!starterMode) {
      return const ShellExperienceSnapshot(
        mode: ShellExperienceMode.full,
        primaryLabel: 'Today-first performance mode',
        workspaceTitle: 'Performance workspace',
        workspaceSummary:
            'Today, training, and one calmer workspace entry stay primary while nutrition, game, athletics, profile, and command systems stay grouped behind a single intentional layer.',
        commandDeckLabel: 'Command Deck',
        commandDeckSummary:
            'Open the full command stack from the workspace when you want the deeper operating system, not as a co-equal home tab.',
      );
    }

    return ShellExperienceSnapshot(
      mode: ShellExperienceMode.starter,
      primaryLabel: 'Today-first starter mode',
      workspaceTitle: 'More lanes',
      workspaceSummary:
          'Today stays primary while nutrition, game, athletics, profile, and command systems move behind one calmer workspace entry.',
      commandDeckLabel: 'Coach guide',
      commandDeckSummary: identity.primaryGoal == 'Return after a break'
          ? 'Open the deeper command stack only when the lighter recovery-first flow is not enough.'
          : 'Open the deeper command stack only after Today, training, and the core daily wins are already clear.',
    );
  }
}
