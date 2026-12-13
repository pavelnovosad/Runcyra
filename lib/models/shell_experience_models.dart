enum ShellExperienceMode { full, starter }

class ShellExperienceSnapshot {
  const ShellExperienceSnapshot({
    required this.mode,
    required this.primaryLabel,
    required this.workspaceTitle,
    required this.workspaceSummary,
    required this.commandDeckLabel,
    required this.commandDeckSummary,
  });

  final ShellExperienceMode mode;
  final String primaryLabel;
  final String workspaceTitle;
  final String workspaceSummary;
  final String commandDeckLabel;
  final String commandDeckSummary;

  bool get isStarterMode => mode == ShellExperienceMode.starter;
}
