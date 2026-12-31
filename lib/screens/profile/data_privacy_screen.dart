import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/crash_reporting_service.dart';
import '../../services/privacy/privacy_consent_service.dart';
import '../../services/aws/aws_auth_service.dart';
import '../../services/security/app_security_service.dart';
import '../../services/training/training_service.dart';
import '../../services/training/training_plan_service.dart';
import '../../services/training/volume_goal_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../services/habits/habit_service.dart';
import '../../services/health/health_records_service.dart';
import '../../services/map/saved_routes_service.dart';
import '../../services/map/territory_capture_service.dart';
import '../../models/user_profile.dart';
import '../../localization/app_strings.dart';
import '../../services/privacy/local_backup_restore_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

/// GDPR / Privacy management screen.
///
/// Lets the user:
///  - Review and toggle consent for each data category
///  - Export their data (download as a .json file)
///  - Restore data from a .json backup
///  - Permanently delete their account and all data (right to erasure)
String _decodeUtf8Isolate(Uint8List bytes) =>
    utf8.decode(bytes, allowMalformed: true);

String _serializeAndEncodeExportIsolate(
  ({
    String exportDate,
    String gdprNotice,
    Map<String, bool> consents,
    UserProfile profile,
    List<dynamic> trainingSessions,
    List<dynamic> trainingPlans,
    List<dynamic> meals,
    List<dynamic> hydration,
    List<dynamic> supplements,
    List<dynamic> goals,
    List<dynamic> habits,
    List<dynamic> recoveryCheckIns,
    List<dynamic> savedRoutes,
    List<dynamic> territories,
    List<dynamic> healthRecords,
    double? weeklyGoalKm,
    double? monthlyGoalKm,
    Map<String, dynamic>? serverData,
    String? serverDataUnavailableReason,
  })
  args,
) {
  final exportPayload = <String, dynamic>{
    'schemaVersion': 2,
    'exportDate': args.exportDate,
    'gdprNotice': args.gdprNotice,
    'consents': args.consents,
    'profile': args.profile.toJson(),
    'trainingSessions': [
      for (final s in args.trainingSessions) (s as dynamic).toJson(),
    ],
    'trainingPlans': [
      for (final p in args.trainingPlans) (p as dynamic).toJson(),
    ],
    'nutritionMeals': [for (final m in args.meals) (m as dynamic).toJson()],
    'nutritionHydration': [
      for (final h in args.hydration) (h as dynamic).toJson(),
    ],
    'nutritionSupplements': [
      for (final sup in args.supplements) (sup as dynamic).toJson(),
    ],
    'nutritionGoals': [for (final g in args.goals) (g as dynamic).toJson()],
    'habits': [for (final h in args.habits) (h as dynamic).toJson()],
    'recoveryCheckIns': [
      for (final c in args.recoveryCheckIns) (c as dynamic).toJson(),
    ],
    'savedRoutes': [for (final r in args.savedRoutes) (r as dynamic).toJson()],
    'territories': [for (final t in args.territories) (t as dynamic).toJson()],
    'healthRecords': [
      for (final hr in args.healthRecords) (hr as dynamic).toJson(),
    ],
    'volumeGoals': {
      if (args.weeklyGoalKm != null) 'weeklyGoalKm': args.weeklyGoalKm,
      if (args.monthlyGoalKm != null) 'monthlyGoalKm': args.monthlyGoalKm,
    },
    if (args.serverData != null) 'serverData': args.serverData,
    if (args.serverDataUnavailableReason != null)
      'serverDataUnavailableReason': args.serverDataUnavailableReason,
  };
  return const JsonEncoder.withIndent('  ').convert(exportPayload);
}

class DataPrivacyScreen extends StatefulWidget {
  const DataPrivacyScreen({super.key});

  @override
  State<DataPrivacyScreen> createState() => _DataPrivacyScreenState();
}

class _DataPrivacyScreenState extends State<DataPrivacyScreen> {
  static const Color _restoreGreen = AppTheme.accessibleGreen;

  Map<DataCategory, bool> _consents = {};
  bool _loading = true;
  bool _deleting = false;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _loadConsents();
  }

  Future<void> _loadConsents() async {
    final consents = await PrivacyConsentService.instance.getAllConsents();
    if (mounted) {
      setState(() {
        _consents = consents;
        _loading = false;
      });
    }
  }

  Future<void> _toggleConsent(DataCategory cat, bool value) async {
    await PrivacyConsentService.instance.setConsent(cat, granted: value);
    if (mounted) setState(() => _consents[cat] = value);
  }

  Future<void> _confirmDeleteAccount() async {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        backgroundColor: cs.surface,
        title: Text(
          'Delete account & data?'.tr(ctx),
          style: TextStyle(color: cs.onSurface),
        ),
        content: Text(
          'This action is irreversible. All your data, activities, training plans, and settings will be permanently deleted.'
              .tr(ctx),
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel'.tr(ctx),
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'DELETE EVERYTHING'.tr(ctx),
              style: TextStyle(color: cs.error, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    // Require biometric / PIN confirmation before the irreversible delete
    final biometricPassed = await AppSecurityService.instance
        .authenticateWithBiometrics(
          reason: 'Confirm your identity to permanently delete your account'.tr(
            context,
          ),
        );
    if (!biometricPassed || !mounted) return;

    await _performAccountDeletion();
  }

  Future<void> _performAccountDeletion() async {
    if (!mounted) return;
    setState(() => _deleting = true);
    try {
      final deleted = await AwsAuthService.instance.deleteAccount();
      if (!deleted) {
        if (!mounted) return;
        final reason =
            AwsAuthService.instance.lastDeleteFailureReason ??
            'unknown error'.tr(context);
        setState(() => _deleting = false);
        final cs = Theme.of(context).colorScheme;
        final shouldRetry = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            scrollable: true,
            backgroundColor: cs.surface,
            title: Text(
              'Cloud data deletion failed'.tr(ctx),
              style: TextStyle(color: cs.onSurface),
            ),
            content: Text(
              'Could not permanently delete remote data ({reason}). Local data was kept so you do not lose access without complete removal. Check your connection and try again.'
                  .trWith({'reason': reason}, ctx),
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  'Close'.tr(ctx),
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  'Try again'.tr(ctx),
                  style: TextStyle(
                    color: AppTheme.accessibleBlue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
        if (shouldRetry == true && mounted) {
          await _performAccountDeletion();
        }
        return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Your account and data have been permanently deleted.'.tr(
                context,
              ),
            ),
          ),
        );
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'gdpr_account_deletion_failed',
        ),
      );
      if (mounted) {
        setState(() => _deleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Deletion error: {error}'.trWith({'error': '$e'}, context),
            ),
          ),
        );
      }
    }
  }

  Future<void> _importData() async {
    if (_importing) return;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const <String>['json'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;

      final file = picked.files.first;
      final String rawJson;
      if (file.bytes != null) {
        rawJson = await compute(_decodeUtf8Isolate, file.bytes!);
      } else if (file.path != null) {
        rawJson = await File(file.path!).readAsString();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not read the selected file.'.tr(context)),
          ),
        );
        return;
      }

      const service = LocalBackupRestoreService();
      final preview = await service.parseAndPreviewAsync(rawJson);
      if (!mounted) return;

      final cs = Theme.of(context).colorScheme;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          backgroundColor: cs.surface,
          title: Text(
            'Restore data from backup?'.tr(ctx),
            style: TextStyle(color: cs.onSurface),
          ),
          content: Text(
            <String>[
              if (preview.profileName != null &&
                  preview.profileName!.trim().isNotEmpty)
                'Profile: {name}'.trWith({'name': preview.profileName!}, ctx),
              'Workouts: {count}'.trWith({
                'count': '${preview.sessionCount}',
              }, ctx),
              'Equipment (shoes): {count}'.trWith({
                'count': '${preview.equipmentCount}',
              }, ctx),
              'Nutrition & goals: {count}'.trWith({
                'count': '${preview.mealCount + preview.goalCount}',
              }, ctx),
              'GDPR consents: {count}'.trWith({
                'count': '${preview.consentCount}',
              }, ctx),
              '',
              'Existing data will be kept — only missing records will be added.'
                  .tr(ctx),
            ].join('\n'),
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'Cancel'.tr(ctx),
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'Restore'.tr(ctx),
                style: const TextStyle(
                  color: _restoreGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      setState(() => _importing = true);
      final result = await service.applyRestore(preview);
      await _loadConsents();
      if (!mounted) return;

      final dupNote = result.skippedDuplicateSessions > 0
          ? ' (skipped duplicates: {count})'.trWith({
              'count': '${result.skippedDuplicateSessions}',
            }, context)
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E3A2F),
          content: Text(
            'Restored: {sessions} workouts, {equipment} equipment, {nutrition} nutrition{duplicates}'
                .trWith({
                  'sessions': '${result.importedSessions}',
                  'equipment': '${result.importedEquipment}',
                  'nutrition': '${result.importedMeals + result.importedGoals}',
                  'duplicates': dupNote,
                }, context),
          ),
        ),
      );
    } on FormatException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backup restore failed: {error}'.trWith({'error': '$e'}, context),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _importing = false);
      }
    }
  }

  Future<void> _exportData() async {
    // Require biometric / PIN authentication before exporting sensitive personal data
    final biometricPassed = await AppSecurityService.instance
        .authenticateWithBiometrics(
          reason: 'Confirm your identity to export sensitive data'.tr(context),
        );
    if (!biometricPassed || !mounted) return;

    final gdprNotice =
        'Export of personal data under GDPR Article 20 (Right to data portability).'
            .tr(context);
    setState(() => _loading = true);
    try {
      final consentsFuture = PrivacyConsentService.instance.getAllConsents();
      final profileFuture = UserProfileService().getProfile();
      final sessionsFuture = TrainingService().getAllTrainingSessions();
      final trainingPlansFuture = TrainingPlanService().getAllWeeklyPlans();
      final nutritionFuture = NutritionService.init().then(
        (service) async => (
          meals: await service.getMealEntries(),
          hydration: await service.getHydrationEntries(),
          supplements: await service.getSupplementEntries(),
          goals: await service.getGoals(),
        ),
      );
      final habitService = HabitService();
      final habitsFuture = habitService.getHabits();
      final recoveryCheckInsFuture = habitService.getRecoveryCheckIns();
      final savedRoutesFuture = SavedRoutesService().loadAll();
      final territoriesFuture = TerritoryCaptureService.instance.loadSnapshot();
      final healthRecordsFuture = HealthRecordsService().loadRecords();
      final volumeGoalsFuture = const VolumeGoalService().load();
      final serverExportFuture = AwsAuthService.instance.fetchPrivacyExport();

      final consents = await consentsFuture;
      final profile = await profileFuture;
      final trainingSessions = await sessionsFuture;
      final trainingPlans = await trainingPlansFuture;
      final nutritionData = await nutritionFuture;
      final habits = await habitsFuture;
      final recoveryCheckIns = await recoveryCheckInsFuture;
      final savedRoutes = await savedRoutesFuture;
      final territorySnapshot = await territoriesFuture;
      final healthRecords = await healthRecordsFuture;
      final volumeGoals = await volumeGoalsFuture;
      final serverExport = await serverExportFuture;

      final consentMap = consents.map((k, v) => MapEntry(k.name, v));
      final jsonStr = await compute(_serializeAndEncodeExportIsolate, (
        exportDate: DateTime.now().toUtc().toIso8601String(),
        gdprNotice: gdprNotice,
        consents: consentMap,
        profile: profile,
        trainingSessions: trainingSessions,
        trainingPlans: trainingPlans,
        meals: nutritionData.meals,
        hydration: nutritionData.hydration,
        supplements: nutritionData.supplements,
        goals: nutritionData.goals,
        habits: habits,
        recoveryCheckIns: recoveryCheckIns,
        savedRoutes: savedRoutes,
        territories: territorySnapshot.playerTerritories,
        healthRecords: healthRecords,
        weeklyGoalKm: volumeGoals.weeklyGoalKm,
        monthlyGoalKm: volumeGoals.monthlyGoalKm,
        serverData: serverExport.data,
        serverDataUnavailableReason: serverExport.unavailableReason,
      ));
      final tempDir = await getTemporaryDirectory();
      final fileName =
          'RUNCYRA_Data_Export_${DateTime.now().millisecondsSinceEpoch}.json';
      final exportFile = File('${tempDir.path}/$fileName');
      await exportFile.writeAsString(jsonStr, flush: true);

      if (mounted) {
        setState(() => _loading = false);
        if (serverExport.unavailableReason != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Exported local data only (server data unavailable).'.tr(
                  context,
                ),
              ),
            ),
          );
        }
      }

      try {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile(
                exportFile.path,
                mimeType: 'application/json',
                name: fileName,
              ),
            ],
            subject: fileName,
          ),
        );
      } finally {
        try {
          if (await exportFile.exists()) {
            await exportFile.delete();
          }
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'data_privacy_export_temp_cleanup',
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Data export error: {error}'.trWith({'error': '$e'}, context),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final scaffoldBg = theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: scaffoldBg,
        elevation: 0,
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Privacy & Data'.tr(context),
            style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.bold),
          ),
        ),
        leading: IconButton(
          tooltip: 'Back'.tr(context),
          icon: Icon(Icons.arrow_back_ios, color: cs.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? Center(
              child: Semantics(
                liveRegion: true,
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading'.tr(),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _sectionHeader(
                  'External & cloud processing (active)'.tr(context),
                ),
                const SizedBox(height: 8),
                _consentTile(
                  DataCategory.healthMetrics,
                  'Health metrics'.tr(context),
                  (defaultTargetPlatform == TargetPlatform.iOS
                          ? 'Reads and writes heart rate, HRV, sleep, steps and workouts with Apple Health'
                          : 'Reads and writes heart rate, HRV, sleep, steps and workouts with Health Connect')
                      .tr(context),
                  Icons.favorite,
                ),
                _consentTile(
                  DataCategory.aiPersonalisation,
                  'AI personalization'.tr(context),
                  'Controls cloud AI Coach and Athlete Story requests'.tr(
                    context,
                  ),
                  Icons.psychology,
                ),
                _consentTile(
                  DataCategory.analytics,
                  'Analytics'.tr(context),
                  'Controls workout telemetry, remote crash reports and MetricKit diagnostics'
                      .tr(context),
                  Icons.bar_chart,
                ),
                const SizedBox(height: 20),
                _sectionHeader(
                  'On-device tracking (Phase 2 gating)'.tr(context),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'These categories are stored encrypted on this device so core logging keeps working. Full local-storage gating is scheduled for a follow-up update.'
                        .tr(context),
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
                _deferredLocalCategoryTile(
                  'Activity tracking'.tr(context),
                  'GPS routes, distance, pace — required for core app features'
                      .tr(context),
                  Icons.directions_run,
                ),
                _deferredLocalCategoryTile(
                  'Nutrition'.tr(context),
                  'Meals, barcode scans, daily intake'.tr(context),
                  Icons.restaurant,
                ),
                _deferredLocalCategoryTile(
                  'Sensitive health data'.tr(context),
                  'Body weight, menstrual cycle, biomarkers'.tr(context),
                  Icons.health_and_safety,
                ),
                const SizedBox(height: 24),
                _sectionHeader('GDPR Rights'.tr(context)),
                const SizedBox(height: 8),
                _actionTile(
                  'Export my data'.tr(context),
                  'Download a JSON file with your activities, nutrition, goals, and profile (Art. 20)'
                      .tr(context),
                  Icons.download,
                  AppTheme.accessibleBlue,
                  _exportData,
                ),
                const SizedBox(height: 8),
                _actionTile(
                  (_importing
                          ? 'Restoring backup...'
                          : 'Restore data from backup')
                      .tr(context),
                  'Upload a JSON backup to restore missing workouts, goals, and gear'
                      .tr(context),
                  Icons.upload_file_rounded,
                  _restoreGreen,
                  _importData,
                ),
                const SizedBox(height: 8),
                _deleteTile(),
              ],
            ),
    );
  }

  Widget _sectionHeader(String title) {
    return Semantics(
      header: true,
      headingLevel: 2,
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: AppTheme.accessibleBlue,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 2,
        ),
      ),
    );
  }

  Widget _consentTile(
    DataCategory cat,
    String title,
    String subtitle,
    IconData icon,
  ) {
    final granted = _consents[cat] ?? false;
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.ensureContrast(
            cs.outlineVariant,
            cs.surface,
            minRatio: 3.0,
          ),
        ),
      ),
      child: SwitchListTile(
        secondary: Icon(
          icon,
          color: granted ? AppTheme.accessibleBlue : cs.onSurfaceVariant,
          size: 22,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: granted ? cs.onSurface : cs.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        ),
        value: granted,
        activeThumbColor: Colors.white,
        activeTrackColor: AppTheme.accessibleBlue,
        onChanged: (v) => _toggleConsent(cat, v),
      ),
    );
  }

  Widget _deferredLocalCategoryTile(
    String title,
    String subtitle,
    IconData icon,
  ) {
    final cs = Theme.of(context).colorScheme;
    final badgeFg = AppTheme.ensureContrast(
      cs.onSurfaceVariant,
      cs.surfaceContainerHighest,
      minRatio: 4.5,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.ensureContrast(
            cs.outlineVariant,
            cs.surface,
            minRatio: 3.0,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, color: cs.onSurfaceVariant, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'On-device'.tr(context),
              style: TextStyle(
                color: badgeFg,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionTile(
    String title,
    String subtitle,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    final cs = Theme.of(context).colorScheme;
    return CyraFocusableTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppTheme.ensureContrast(color, cs.surface, minRatio: 3.0),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(color: color, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: AppTheme.ensureContrast(color, cs.surface, minRatio: 3.0),
            ),
          ],
        ),
      ),
    );
  }

  Widget _deleteTile() {
    final cs = Theme.of(context).colorScheme;
    final title = 'Delete account & all data'.tr(context);
    final warning =
        'Irreversible — immediately deletes everything (GDPR Art. 17)'.tr(
          context,
        );
    return Stack(
      children: [
        // Live-region announcement sits outside CyraFocusableTap's ExcludeSemantics
        // so assistive tech hears deletion progress automatically (WCAG 2.2 SC 4.1.3).
        if (_deleting)
          Positioned(
            width: 1,
            height: 1,
            child: Semantics(
              liveRegion: true,
              label: 'Loading'.tr(context),
              child: const SizedBox.shrink(),
            ),
          ),
        CyraFocusableTap(
          onTap: _deleting ? null : _confirmDeleteAccount,
          semanticLabel: cyraJoinSemanticParts([title, warning]),
          excludeSemantics: true,
          exposeDisabledSemantics: true,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cs.error.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                _deleting
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: cs.error,
                        ),
                      )
                    : Icon(Icons.delete_forever, color: cs.error, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: cs.error,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        warning,
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
