import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/foundation.dart';

import '../../models/athlete_identity_profile.dart';
import '../../models/onboarding_dashboard_models.dart';
import '../../services/setup/onboarding_dashboard_service.dart';
import '../../widgets/cyra/cyra.dart';
import '../../services/aws/aws_auth_service.dart';
import '../../services/aws/aws_backup_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/auth/google_brand_icon.dart';
import '../profile/privacy_policy_screen.dart';
import '../profile/terms_of_service_screen.dart';

class WelcomeOnboardingScreen extends StatefulWidget {
  const WelcomeOnboardingScreen({
    super.key,
    required this.onComplete,
    this.onRestoreComplete,
    this.initialName,
  });

  final Future<void> Function({
    required String name,
    required String goal,
    required String focus,
    required String experienceLevel,
    required String athleteType,
    required String seasonTarget,
    required String cadence,
    required String socialMode,
  })
  onComplete;
  final VoidCallback? onRestoreComplete;
  final String? initialName;

  @override
  State<WelcomeOnboardingScreen> createState() =>
      _WelcomeOnboardingScreenState();
}

class _WelcomeOnboardingScreenState extends State<WelcomeOnboardingScreen> {
  final TextEditingController _nameController = TextEditingController();
  final OnboardingDashboardService _dashboardService =
      const OnboardingDashboardService();
  final AwsAuthService _authService = AwsAuthService.instance;
  final AwsBackupService _backupService = AwsBackupService.instance;
  String _goal = 'Build consistency';
  String _focus = 'Running';
  String _experienceLevel = 'Building';
  String _athleteType = 'All-round builder';
  String _seasonTarget = 'Stay healthy all season';
  String _cadence = '4 days / week';
  String _socialMode = 'Private focus';
  bool _isSaving = false;
  bool _isGoogleSigningIn = false;
  bool _isAppleSigningIn = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.initialName ?? '';
    _authService.onAuthStateChange.listen((state) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  OnboardingDashboardPreview get _preview {
    final identity = AthleteIdentityProfile(
      athleteName: _nameController.text.trim().isEmpty
          ? 'Athlete'
          : _nameController.text.trim(),
      primaryGoal: _goal,
      primaryFocus: _focus,
      experienceLevel: _experienceLevel,
      athleteType: _athleteType,
      seasonTarget: _seasonTarget,
      weeklyCadence: _cadence,
      socialMode: _socialMode,
      createdAt: DateTime.now(),
    );
    return _dashboardService.build(identity: identity);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_isSaving) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      await widget.onComplete(
        name: _nameController.text.trim().isEmpty
            ? 'Athlete'
            : _nameController.text.trim(),
        goal: _goal,
        focus: _focus,
        experienceLevel: _experienceLevel,
        athleteType: _athleteType,
        seasonTarget: _seasonTarget,
        cadence: _cadence,
        socialMode: _socialMode,
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          children: [
            Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                'Welcome to RUNCYRA'.tr(),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: AppTheme.shellText,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Set the direction once so the app can feel like a daily athlete system instead of a generic dashboard.'
                  .tr(),
              style: const TextStyle(color: AppTheme.shellMuted, height: 1.45),
            ),
            const SizedBox(height: 18),
            _googleSignInSection(),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.shellSurface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.shellBorder, width: 1),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC2410C).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.directions_run_rounded,
                        color: Color(0xFFC2410C),
                        size: 26,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            'Endurance & running system'.tr(context),
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Personalized training, heart rate zone analysis, and recovery tracking.'
                              .tr(context),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            _glass(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _metaPill('8 setup signals'),
                      const SizedBox(width: 8),
                      _metaPill(preview.modeTitle),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Your adaptive dashboard'.tr(),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppTheme.shellText,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    preview.heroSummary,
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _previewNarrative(
                    icon: Icons.wb_sunny_rounded,
                    accent: const Color(0xFF0056CC),
                    text: preview.dailyRitualLine,
                  ),
                  const SizedBox(height: 10),
                  _previewNarrative(
                    icon: Icons.radar_rounded,
                    accent: const Color(0xFF6D28D9),
                    text: preview.returnHookLine,
                  ),
                  const SizedBox(height: 16),
                  ...preview.modules.map(
                    (module) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _previewModule(module),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'First-week focus'.tr(),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...preview.firstWeekFocus.map(_bullet),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _glass(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Athlete name'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    autofillHints: const [AutofillHints.name],
                    onChanged: (_) => setState(() {}),
                    maxLength: 60,
                    style: const TextStyle(color: AppTheme.shellText),
                    cursorColor: AppTheme.accessibleBlue,
                    decoration: InputDecoration(
                      labelText: 'Athlete name'.tr(context),
                      counterText: '',
                      hintText: 'Your athlete name',
                      hintStyle: const TextStyle(color: Color(0xFF52525B)),
                      filled: true,
                      fillColor: AppTheme.shellSurfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _choiceSection(
              title: 'Primary goal',
              subtitle: 'This helps shape what should feel important first.',
              options: const [
                'Build consistency',
                'Chase performance',
                'Return after a break',
                'Prepare for racing',
              ],
              selected: _goal,
              onSelect: (value) => setState(() => _goal = value),
            ),
            const SizedBox(height: 14),
            _choiceSection(
              title: 'Main focus',
              subtitle:
                  'The product can feel more relevant when one lane is dominant.',
              options: const [
                'Running',
                'Athletics',
                'Hybrid training',
                'Recovery first',
              ],
              selected: _focus,
              onSelect: (value) => setState(() => _focus = value),
            ),
            const SizedBox(height: 14),
            _choiceSection(
              title: 'Experience level',
              subtitle:
                  'This changes how forcefully the app should push versus simplify.',
              options: const [
                'New starter',
                'Building',
                'Competitive',
                'Elite-minded',
              ],
              selected: _experienceLevel,
              onSelect: (value) => setState(() => _experienceLevel = value),
            ),
            const SizedBox(height: 14),
            _choiceSection(
              title: 'Athlete type',
              subtitle:
                  'A useful home should feel tuned to how you usually win, not just what sport you like.',
              options: const [
                'Explosive sprinter',
                'Durable engine',
                'All-round builder',
                'Comeback athlete',
              ],
              selected: _athleteType,
              onSelect: (value) => setState(() => _athleteType = value),
            ),
            const SizedBox(height: 14),
            _choiceSection(
              title: 'Season target',
              subtitle:
                  'This becomes the long arc behind the daily dashboard and race companion.',
              options: const [
                'Set a breakthrough PB',
                'Peak for a target race',
                'Stay healthy all season',
                'Rebuild without setbacks',
              ],
              selected: _seasonTarget,
              onSelect: (value) => setState(() => _seasonTarget = value),
            ),
            const SizedBox(height: 14),
            _choiceSection(
              title: 'Weekly rhythm',
              subtitle:
                  'A realistic rhythm is better than an aspirational one the app cannot sustain.',
              options: const [
                '2 days / week',
                '4 days / week',
                '6 days / week',
                'Flexible',
              ],
              selected: _cadence,
              onSelect: (value) => setState(() => _cadence = value),
            ),
            const SizedBox(height: 20),
            _choiceSection(
              title: 'Return trigger',
              subtitle:
                  'Choose the kind of pressure that should pull you back tomorrow.',
              options: const [
                'Private focus',
                'Rival pressure',
                'Team battle',
                'Shareable wins',
              ],
              selected: _socialMode,
              onSelect: (value) => setState(() => _socialMode = value),
            ),
            const SizedBox(height: 20),
            _glass(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'What happens next'.tr(),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _bullet(
                    'Your home opens on a tighter Today Brief with 3 priorities and one win condition.',
                  ),
                  _bullet(
                    'Race companion, season journey, rivals and recovery now adapt to the setup you choose here.',
                  ),
                  _bullet(
                    'You can still change the athlete identity later in Profile or Command Deck.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _isSaving ? null : _finish,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.accessibleBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
              child: _isSaving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: Semantics(
                        liveRegion: true,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Loading'.tr(),
                        ),
                      ),
                    )
                  : Text('Start My Athlete System'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choiceSection({
    required String title,
    required String subtitle,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelect,
  }) {
    return _glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(color: AppTheme.shellMuted, height: 1.4),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: options
                .map(
                  (option) => ChoiceChip(
                    label: Text(option),
                    selected: option == selected,
                    onSelected: (_) => onSelect(option),
                    selectedColor: AppTheme.accessibleBlue,
                    backgroundColor: AppTheme.shellSurfaceAlt,
                    labelStyle: TextStyle(
                      color: option == selected
                          ? Colors.white
                          : AppTheme.shellText,
                      fontWeight: FontWeight.w700,
                    ),
                    side: BorderSide(
                      color: option == selected
                          ? AppTheme.accessibleBlue
                          : const Color(0xFF76767A),
                    ),
                    showCheckmark: false,
                  ),
                )
                .toList(growable: false),
          ),
        ],
      ),
    );
  }

  Widget _metaPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.shellSurfaceAlt,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppTheme.shellText,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _previewNarrative({
    required IconData icon,
    required Color accent,
    required String text,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: accent, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppTheme.shellMuted, height: 1.4),
          ),
        ),
      ],
    );
  }

  Widget _previewModule(OnboardingDashboardModule module) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: module.accent.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: module.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(module.icon, color: module.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  module.title,
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  module.detail,
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _glass({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: AppTheme.shellSurface,
        border: Border.all(color: AppTheme.shellBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: AppTheme.shellText,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Icon(Icons.circle, size: 8, color: Color(0xFF0056CC)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: AppTheme.shellMuted, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isGoogleSigningIn = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final isMobile =
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android;

      if (isMobile) {
        await _authService.signInWithGoogle();
      } else {
        await _authService.signInWithGoogleOAuth(
          redirectTo: AwsAuthService.oauthRedirectUri,
        );
      }

      // Reconcile and restore backup
      final reconcileResult = await _backupService.reconcileAfterSignIn(
        preferCloudRestore: true,
      );

      if (!mounted) return;
      if (reconcileResult.restored) {
        messenger.showSnackBar(
          CyraSnackBar.build(
            message: 'Cloud backup restored!'.tr(context),
            backgroundColor: const Color(0xFF34C759),
          ),
        );
        if (widget.onRestoreComplete != null) {
          widget.onRestoreComplete!();
        }
      } else {
        final user = _authService.currentUser;
        if (user != null) {
          final googleName =
              user.userMetadata['full_name'] ?? user.userMetadata['name'];
          if (googleName != null && googleName.toString().isNotEmpty) {
            _nameController.text = googleName.toString();
          }
        }
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Google account connected. Please complete your profile to continue.'
                  .tr(context),
            ),
            backgroundColor: const Color(0xFF0056CC),
          ),
        );
        setState(() {});
      }
    } on AuthCanceledException {
      // User canceled - no banner needed (Apple HIG)
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        CyraSnackBar.build(
          message: 'Google sign-in failed: {error}'.trWith({'error': '$e'}),
          backgroundColor: const Color(0xFFFF3B30),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isGoogleSigningIn = false);
      }
    }
  }

  Future<void> _handleAppleSignIn() async {
    setState(() => _isAppleSigningIn = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _authService.signInWithApple();

      final reconcileResult = await _backupService.reconcileAfterSignIn(
        preferCloudRestore: true,
      );

      if (!mounted) return;
      if (reconcileResult.restored) {
        messenger.showSnackBar(
          CyraSnackBar.build(
            message: 'Cloud backup restored!'.tr(context),
            backgroundColor: const Color(0xFF34C759),
          ),
        );
        if (widget.onRestoreComplete != null) {
          widget.onRestoreComplete!();
        }
      } else {
        final user = _authService.currentUser;
        if (user != null) {
          final appleName =
              user.userMetadata['full_name'] ?? user.userMetadata['name'];
          if (appleName != null && appleName.toString().isNotEmpty) {
            _nameController.text = appleName.toString();
          }
        }
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Apple account connected. Please complete your profile to continue.'
                  .tr(context),
            ),
            backgroundColor: const Color(0xFF0056CC),
          ),
        );
        setState(() {});
      }
    } on AuthCanceledException {
      // User canceled Apple sheet
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        CyraSnackBar.build(
          message: 'Apple sign-in failed: {error}'.trWith({'error': '$e'}),
          backgroundColor: const Color(0xFFFF3B30),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isAppleSigningIn = false);
      }
    }
  }

  Widget _googleSignInSection() {
    final user = _authService.currentUser;
    final isSignedIn = _authService.isSignedIn;
    final isApple = _authService.isAppleAuth;
    final isApplePlatform =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;

    return _glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isSignedIn && user != null) ...[
            Row(
              children: [
                if (user.userMetadata['avatar_url']?.toString().isNotEmpty ==
                    true) ...[
                  CircleAvatar(
                    backgroundImage: ResizeImage(
                      NetworkImage(user.userMetadata['avatar_url']!.toString()),
                      width: 120,
                      height: 120,
                    ),
                    radius: 20,
                  ),
                  const SizedBox(width: 12),
                ] else ...[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF005FC6), Color(0xFF4745B8)],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                        width: 1,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      (user.userMetadata['full_name']?.toString().isNotEmpty ==
                                  true
                              ? user.userMetadata['full_name']!.toString()[0]
                              : 'A')
                          .toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isApple ? Icons.apple : Icons.g_mobiledata_rounded,
                            size: 14,
                            color: AppTheme.shellMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isApple ? 'Apple ID' : 'Google account'.tr(context),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        user.userMetadata['full_name'] ??
                            user.email ??
                            (isApple
                                ? 'Apple User'.tr(context)
                                : 'Google User'.tr(context)),
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dlgCtx) => AlertDialog(
                        scrollable: true,
                        title: Text('Sign out?'.tr()),
                        content: Text(
                          'Are you sure you want to sign out and clear local credentials?'
                              .tr(),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dlgCtx, false),
                            child: Text('Cancel'.tr()),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(dlgCtx, true),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFB91C1C),
                            ),
                            child: Text('Sign out'.tr()),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !mounted) return;
                    setState(() => _isGoogleSigningIn = true);
                    try {
                      await _authService.signOut();
                      _nameController.text = 'Athlete';
                      setState(() {});
                    } finally {
                      setState(() => _isGoogleSigningIn = false);
                    }
                  },
                  tooltip: 'Sign out'.tr(context),
                ),
              ],
            ),
          ] else ...[
            Text(
              'Already have a RUNCYRA account?'.tr(context),
              style: const TextStyle(
                color: AppTheme.shellText,
                fontWeight: FontWeight.bold,
                fontSize: 15,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Sign in with Google or Apple to restore your data or create a new profile.'
                  .tr(context),
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),

            // Apple Sign-In Button (Mandatory for App Store review Guideline 4.8)
            if (isApplePlatform) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 46),
                child: ElevatedButton(
                  onPressed: (_isAppleSigningIn || _isGoogleSigningIn)
                      ? null
                      : _handleAppleSignIn,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1C1C1E),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ).withDualContrastFocus(),
                  child: _isAppleSigningIn
                      ? Semantics(
                          liveRegion: true,
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Loading...'.tr(context),
                              valueColor: const AlwaysStoppedAnimation(
                                Colors.white,
                              ),
                            ),
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.apple,
                              size: 20,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Continue with Apple'.tr(context),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            // Google Sign-In Button
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: OutlinedButton(
                onPressed: (_isGoogleSigningIn || _isAppleSigningIn)
                    ? null
                    : _handleGoogleSignIn,
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppTheme.shellSurface,
                  foregroundColor: AppTheme.shellText,
                  side: const BorderSide(color: Color(0xFF7A7A80), width: 1),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ).withFocusRingSide(),
                child: _isGoogleSigningIn
                    ? Semantics(
                        liveRegion: true,
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Loading...'.tr(context),
                            color: const Color(0xFF005FC6),
                          ),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const GoogleBrandIcon(size: 18),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Continue with Google'.tr(context),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.shellText,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 12),

            // Terms & Privacy Links per App Store Guidelines 5.1.1 & 5.1.2
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'By continuing, you agree to the '.tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 11,
                  ),
                ),
                CyraFocusableTap(
                  semanticLabel: 'Privacy Policy'.tr(context),
                  excludeSemantics: true,
                  borderRadius: BorderRadius.circular(4),
                  onTap: () {
                    Navigator.push(
                      context,
                      cyraPageRoute(
                        routeName: '/privacy_policy_screen',
                        title: 'Privacy Policy',
                        builder: (_) => const PrivacyPolicyScreen(),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 1,
                    ),
                    child: Text(
                      'Privacy Policy'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFF0056CC),
                        fontSize: 11,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
                Text(
                  ' and '.tr(context),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 11,
                  ),
                ),
                CyraFocusableTap(
                  semanticLabel: 'Terms of Service'.tr(context),
                  excludeSemantics: true,
                  borderRadius: BorderRadius.circular(4),
                  onTap: () {
                    Navigator.push(
                      context,
                      cyraPageRoute(
                        routeName: '/terms_of_service_screen',
                        title: 'Terms Of Service',
                        builder: (_) => const TermsOfServiceScreen(),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 1,
                    ),
                    child: Text(
                      'Terms of Service'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFF0056CC),
                        fontSize: 11,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
                const Text(
                  '.',
                  style: TextStyle(color: AppTheme.shellMuted, fontSize: 11),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
