import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../widgets/cyra/semantic_heading.dart';
import '../../services/aws/aws_backup_service.dart';
import '../../services/crash_reporting_service.dart';
import '../../utils/safe_url_launcher.dart';
import 'data_privacy_screen.dart';
import '../../widgets/cyra/cyra_route_title.dart';

/// Clean Apple HIG Help Center with interactive FAQ, bug-report mailto
/// prefilled with non-sensitive diagnostics, and direct privacy navigation.
class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  static const Color _bgGrouped = Color(0xFFF2F2F7);
  static const Color _cardSurface = Colors.white;
  static const Color _inkPrimary = Color(0xFF1C1C1E);
  static const Color _inkSecondary = Color(0xFF6C6C70);
  static const Color _accentBlue = Color(0xFF0056CC);
  static const String _supportEmail = 'support@runcyra.com';

  BackupSyncStatus? _syncStatus;

  static const List<({String question, String answer})> _faqItems = [
    (
      question: 'Syncing with Strava or Garmin',
      answer:
          'Open Connected Services in Settings and select Strava or Garmin. '
          'If your token expired, tap Disconnect and re-authorize access. '
          'New workouts are downloaded automatically when you return to the app.',
    ),
    (
      question: 'Cloud backup and data restore',
      answer:
          'Account settings and allowlisted cloud backups are encrypted and synced to AWS when signed in with Google or Apple. '
          'Workouts, GPS routes, gym sessions, and health or nutrition logs stay encrypted on-device; export them from Settings → Privacy & Data.',
    ),
    (
      question: 'Live Beacon and location sharing',
      answer:
          'A Live Beacon link can only be shared after the session upload is confirmed by the server. '
          'Privacy home zones automatically mask start and finish coordinates before sending.',
    ),
    (
      question: 'RunCyra Pro subscription and restore purchases',
      answer:
          'Manage your subscription directly in the App Store or Google Play. '
          'If Pro benefits do not appear on a new device, use the Restore Purchases button on the subscription screen.',
    ),
    (
      question: 'Account deletion and personal data export (GDPR)',
      answer:
          'In Settings -> Privacy & Data (GDPR) you can export all your data to JSON '
          'or permanently delete your cloud profile and local records after biometric verification.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_loadDiagnostics());
  }

  Future<void> _loadDiagnostics() async {
    try {
      final status = await AwsBackupService.instance.getSyncStatus();
      if (mounted) {
        setState(() => _syncStatus = status);
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'help_center_load_diagnostics_failed',
        ),
      );
    }
  }

  Future<void> _launchSupportEmail({required bool isBugReport}) async {
    final messenger = ScaffoldMessenger.of(context);
    final supportFallback = 'Support: {email}'.trWith({
      'email': _supportEmail,
    }, context);
    final copyLabel = 'Copy'.tr(context);
    final copiedEmailMsg = 'Support email copied to clipboard'.tr(context);
    final reportCount = CrashReportingService.instance.reportCount;
    final lastError = (_syncStatus?.lastError ?? '').trim();
    final subject = isBugReport
        ? 'RunCyra — Bug report'.tr(context)
        : 'RunCyra — Support inquiry'.tr(context);
    final pendingChanges = '${_syncStatus?.pendingChanges ?? false}';
    final bodyLines = <String>[
      'Please describe what happened:'.tr(context),
      '',
      '--- Diagnostics (non-personal data) ---'.tr(context),
      'Recorded session errors: {count}'.trWith({
        'count': '$reportCount',
      }, context),
      'Pending backup changes: {pending}'.trWith({
        'pending': pendingChanges,
      }, context),
      if (lastError.isNotEmpty)
        'Last sync error: {error}'.trWith({'error': lastError}, context),
    ];
    final uri = Uri(
      scheme: 'mailto',
      path: _supportEmail,
      query: SafeUrlLauncher.encodeMailtoQueryParameters(<String, String>{
        'subject': subject,
        'body': bodyLines.join('\n'),
      }),
    );
    final launched = await SafeUrlLauncher.launch(uri.toString());
    if (!launched && mounted) {
      messenger.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(supportFallback),
          duration: const Duration(days: 1),
          showCloseIcon: true,
          action: SnackBarAction(
            label: copyLabel,
            onPressed: () async {
              await Clipboard.setData(const ClipboardData(text: _supportEmail));
              if (!mounted) return;
              messenger.hideCurrentSnackBar();
              messenger.showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  content: Text(copiedEmailMsg),
                  duration: const Duration(seconds: 5),
                  showCloseIcon: true,
                ),
              );
            },
          ),
        ),
      );
    }
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final reportCount = CrashReportingService.instance.reportCount;
    final lastError = _syncStatus?.lastError;

    return Scaffold(
      backgroundColor: _bgGrouped,
      appBar: AppBar(
        backgroundColor: _bgGrouped,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        foregroundColor: _inkPrimary,
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Help Center'.tr(context),
            style: const TextStyle(
              color: _inkPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _buildCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SemanticHeading(
                  level: 2,
                  child: Text(
                    'Support and bug report'.tr(context),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _inkPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  lastError != null && lastError.isNotEmpty
                      ? 'Need help or hit an issue? We attach a non-personal diagnostics summary (reports: {count}, backup status: {error}).'
                            .trWith({
                              'count': '$reportCount',
                              'error': lastError,
                            }, context)
                      : 'Need help or hit an issue? We attach a non-personal diagnostics summary (reports: {count}).'
                            .trWith({'count': '$reportCount'}, context),
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: _inkSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _launchSupportEmail(isBugReport: true),
                      style: FilledButton.styleFrom(
                        backgroundColor: _accentBlue,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.bug_report_outlined, size: 18),
                      label: Text('Report a bug'.tr(context)),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _launchSupportEmail(isBugReport: false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _accentBlue,
                      ),
                      icon: const Icon(Icons.mail_outline_rounded, size: 18),
                      label: const Text(_supportEmail),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          cyraPageRoute<void>(
                            routeName: '/data_privacy_screen',
                            title: 'Data Privacy',
                            builder: (_) => const DataPrivacyScreen(),
                          ),
                        );
                      },
                      style: TextButton.styleFrom(foregroundColor: _inkPrimary),
                      icon: const Icon(Icons.shield_outlined, size: 18),
                      label: Text('Privacy & Data (GDPR)'.tr(context)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _buildCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SemanticHeading(
                  level: 2,
                  child: Text(
                    'Frequently Asked Questions (FAQ)'.tr(context),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _inkPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ..._faqItems.map(
                  (item) => Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.black.withValues(alpha: 0.08),
                    ),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(bottom: 12),
                      title: Text(
                        item.question.tr(context),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _inkPrimary,
                        ),
                      ),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            item.answer.tr(context),
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              color: _inkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
