import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../theme/app_theme.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/crash_reporting_service.dart';
import '../../services/privacy/privacy_consent_service.dart';
import '../../services/aws/aws_auth_service.dart';
import '../../services/aws/aws_config.dart';
import '../../services/security/secure_storage_service.dart';
import '../../services/security/app_security_service.dart';
import '../../services/training/training_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../services/strava/strava_auth_service.dart';
import '../../services/api/api_config.dart';
import '../../models/user_profile.dart';
import '../../localization/app_strings.dart';
import '../../services/privacy/local_backup_restore_service.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

/// GDPR / Privacy management screen.
///
/// Lets the user:
///  - Review and toggle consent for each data category
///  - Export their data (download as JSON)
///  - Permanently delete their account and all data (right to erasure)
class DataPrivacyScreen extends StatefulWidget {
  const DataPrivacyScreen({super.key});

  @override
  State<DataPrivacyScreen> createState() => _DataPrivacyScreenState();
}

class _DataPrivacyScreenState extends State<DataPrivacyScreen> {
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonRed = Color(0xFFFF453A);
  static const Color _shell = Color(0xFF0C0C0E);
  static const Color _surface = AppTheme.primaryLightGray;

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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        title: const Text(
          'Smazat účet a data?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Tato akce je nevratná. Všechna vaše data, aktivity, tréninkové plány a nastavení budou trvale odstraněny.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Zrušit',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'SMAZAT VŠE',
              style: TextStyle(color: _neonRed, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    // Require biometric / PIN confirmation before the irreversible delete
    final biometricPassed = await AppSecurityService.instance
        .authenticateWithBiometrics(
          reason: 'Potvrďte svoji identitu pro trvalé smazání účtu',
        );
    if (!biometricPassed || !mounted) return;

    await _performAccountDeletion();
  }

  Future<void> _performAccountDeletion() async {
    if (!mounted) return;
    setState(() => _deleting = true);
    try {
      final userId = AwsAuthService.instance.currentUser?.id;
      final List<String> remoteFailures = <String>[];

      // 1. Delete remote cloud data if signed in (fail-visible: never erase local
      //    keys or claim permanent deletion succeeded when cloud deletion fails).
      if (userId != null && userId.isNotEmpty) {
        try {
          final endpoint = AwsConfig.awsEndpoint;
          final hmacKey = AwsConfig.hmacSecretKey;
          if (endpoint.isNotEmpty && !endpoint.contains('REDACTED')) {
            const path = '/backup';
            final canonical = '$path?user_id=$userId';
            final keyBytes = utf8.encode(hmacKey);
            final hmacSha256 = Hmac(sha256, keyBytes);
            final userKey = hmacSha256.convert(utf8.encode(userId)).toString();
            final sig = Hmac(
              sha256,
              utf8.encode(userKey),
            ).convert(utf8.encode(canonical)).toString();

            final uri = Uri.parse('$endpoint$path?user_id=$userId');
            final res = await http
                .delete(uri, headers: {'x-signature': sig})
                .timeout(const Duration(seconds: 5));
            if (res.statusCode < 200 || res.statusCode >= 300) {
              remoteFailures.add('AWS záloha (HTTP ${res.statusCode})');
              unawaited(
                CrashReportingService.instance.recordError(
                  StateError('AWS backup delete HTTP ${res.statusCode}'),
                  StackTrace.current,
                  reason: 'gdpr_remote_aws_delete_http_error',
                ),
              );
            }
          }
        } catch (remoteErr, st) {
          debugPrint('[GDPR] Remote AWS delete: $remoteErr');
          remoteFailures.add('AWS záloha');
          unawaited(
            CrashReportingService.instance.recordError(
              remoteErr,
              st,
              reason: 'gdpr_remote_aws_delete_failed',
            ),
          );
        }

        try {
          final backendUrl = ApiConfig.baseUrl;
          final token = await StravaAuthService.instance.getAuthToken();
          if (token != null && token.isNotEmpty) {
            final uri = Uri.parse('$backendUrl/privacy/me');
            final res = await http
                .delete(uri, headers: {'Authorization': 'Bearer $token'})
                .timeout(const Duration(seconds: 5));
            if (res.statusCode < 200 || res.statusCode >= 300) {
              remoteFailures.add('serverový profil (HTTP ${res.statusCode})');
              unawaited(
                CrashReportingService.instance.recordError(
                  StateError('Backend privacy delete HTTP ${res.statusCode}'),
                  StackTrace.current,
                  reason: 'gdpr_remote_backend_delete_http_error',
                ),
              );
            }
          }
        } catch (backendErr, st) {
          debugPrint('[GDPR] Remote Backend delete: $backendErr');
          remoteFailures.add('serverový profil');
          unawaited(
            CrashReportingService.instance.recordError(
              backendErr,
              st,
              reason: 'gdpr_remote_backend_delete_failed',
            ),
          );
        }
      }

      if (remoteFailures.isNotEmpty) {
        if (mounted) {
          setState(() => _deleting = false);
          final shouldRetry = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: _surface,
              title: const Text(
                'Smazání cloudových dat selhalo',
                style: TextStyle(color: Colors.white),
              ),
              content: Text(
                'Nepodařilo se trvale odstranit vzdálená data (${remoteFailures.join(', ')}). '
                'Lokální data nebyla smazána, abyste o přístup nepřišli bez úplného odstranění účtu. '
                'Zkontrolujte připojení a zkuste akci znovu.',
                style: const TextStyle(color: Colors.white70),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text(
                    'Zavřít',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text(
                    'Zkusit znovu',
                    style: TextStyle(
                      color: _neonCyan,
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
        }
        return;
      }

      // 2. Erase local consent records, secure storage, and training sessions
      await PrivacyConsentService.instance.eraseAllLocalData();
      await SecureStorageService.instance.clear();
      await TrainingService().clearSessions();

      // 3. Sign out (clears auth session)
      await AwsAuthService.instance.signOut();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Váš účet a data byly trvale smazány.')),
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Chyba při mazání: $e')));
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
        rawJson = utf8.decode(file.bytes!, allowMalformed: true);
      } else if (file.path != null) {
        rawJson = await File(file.path!).readAsString();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vybraný soubor se nepodařilo načíst.')),
        );
        return;
      }

      const service = LocalBackupRestoreService();
      final preview = service.parseAndPreview(rawJson);
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _surface,
          title: const Text(
            'Obnovit data ze zálohy?',
            style: TextStyle(color: Colors.white),
          ),
          content: Text(
            <String>[
              if (preview.profileName != null &&
                  preview.profileName!.trim().isNotEmpty)
                'Profil: ${preview.profileName}',
              'Tréninky: ${preview.sessionCount}',
              'Vybavení (boty): ${preview.equipmentCount}',
              'Výživa a cíle: ${preview.mealCount + preview.goalCount}',
              'Souhlasy GDPR: ${preview.consentCount}',
              '',
              'Stávající data zůstanou zachována — přidají se pouze chybějící záznamy.',
            ].join('\n'),
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(
                'Zrušit',
                style: TextStyle(color: Colors.white54),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                'Obnovit',
                style: TextStyle(
                  color: Color(0xFF30D158),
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
          ? ' (přeskočeno duplicit: ${result.skippedDuplicateSessions})'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E3A2F),
          content: Text(
            'Obnoveno: ${result.importedSessions} tréninků, '
            '${result.importedEquipment} vybavení, '
            '${result.importedMeals + result.importedGoals} výživa$dupNote',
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Obnova ze zálohy selhala: $e')));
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
          reason: 'Potvrďte svoji identitu pro export citlivých dat',
        );
    if (!biometricPassed || !mounted) return;

    setState(() => _loading = true);
    try {
      final consents = await PrivacyConsentService.instance.getAllConsents();
      final consentMap = consents.map((k, v) => MapEntry(k.name, v));

      final profile = await UserProfileService().getProfile();
      final trainingSessions = await TrainingService().getAllTrainingSessions();
      final sessionsJson = trainingSessions.map((s) => s.toJson()).toList();

      final nutritionService = await NutritionService.init();
      final meals = await nutritionService.getMealEntries();
      final goals = await nutritionService.getGoals();

      final exportPayload = {
        'exportDate': DateTime.now().toUtc().toIso8601String(),
        'gdprNotice':
            'Export osobních údajů v souladu s článkem 20 GDPR (Právo na přenositelnost údajů).',
        'consents': consentMap,
        'profile': profile.toJson(),
        'trainingSessions': sessionsJson,
        'nutritionMeals': meals.map((m) => m.toJson()).toList(),
        'nutritionGoals': goals.map((g) => g.toJson()).toList(),
      };

      final jsonStr = const JsonEncoder.withIndent('  ').convert(exportPayload);
      if (mounted) setState(() => _loading = false);

      await Share.share(
        jsonStr,
        subject:
            'RUNCYRA_Data_Export_${DateTime.now().millisecondsSinceEpoch}.json',
      );
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Chyba při exportu dat: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _shell,
      appBar: AppBar(
        backgroundColor: _shell,
        elevation: 0,
        title: const Text(
          'Soukromí & Data',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          tooltip: 'Back'.tr(),
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _sectionHeader('Souhlas se zpracováním dat'),
                const SizedBox(height: 8),
                _consentTile(
                  DataCategory.activityTracking,
                  'Sledování aktivit',
                  'GPS trasy, vzdálenost, tempo — nutné pro základní funkce aplikace',
                  Icons.directions_run,
                ),
                _consentTile(
                  DataCategory.healthMetrics,
                  'Zdravotní metriky',
                  defaultTargetPlatform == TargetPlatform.iOS
                      ? 'Tep, HRV, spánek a kroky z Apple Health'
                      : 'Tep, HRV, spánek a kroky z Health Connect',
                  Icons.favorite,
                ),
                _consentTile(
                  DataCategory.nutritionTracking,
                  'Výživa',
                  'Jídla, skeny čárových kódů, denní příjem',
                  Icons.restaurant,
                ),
                _consentTile(
                  DataCategory.sensitiveHealth,
                  'Citlivé zdravotní údaje',
                  'Tělesná hmotnost, menstruační cyklus, biomarkery',
                  Icons.health_and_safety,
                ),
                _consentTile(
                  DataCategory.aiPersonalisation,
                  'AI personalizace',
                  'Behaviorální data pro tréninkový AI kouč',
                  Icons.psychology,
                ),
                _consentTile(
                  DataCategory.analytics,
                  'Analytika',
                  'Anonymní data o používání funkcí (žádné PII)',
                  Icons.bar_chart,
                ),
                const SizedBox(height: 24),
                _sectionHeader('Práva dle GDPR'),
                const SizedBox(height: 8),
                _actionTile(
                  'Exportovat moje data',
                  'Stáhnout JSON s vašimi aktivitami, nutricí a profilem (čl. 20)',
                  Icons.download,
                  _neonCyan,
                  _exportData,
                ),
                const SizedBox(height: 8),
                _actionTile(
                  _importing ? 'Obnovuji zálohu...' : 'Obnovit data ze zálohy',
                  'Nahrát JSON zálohu a doplnit chybějící tréninky i výbavu',
                  Icons.upload_file_rounded,
                  const Color(0xFF30D158),
                  _importData,
                ),
                const SizedBox(height: 8),
                _deleteTile(),
              ],
            ),
    );
  }

  Widget _sectionHeader(String title) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        color: _neonCyan,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 2,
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
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: SwitchListTile(
        secondary: Icon(
          icon,
          color: granted ? _neonCyan : Colors.white38,
          size: 22,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: granted ? Colors.white : Colors.white54,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: Colors.white38, fontSize: 12),
        ),
        value: granted,
        activeThumbColor: _neonCyan,
        activeTrackColor: _neonCyan.withValues(alpha: 0.4),
        onChanged: (v) => _toggleConsent(cat, v),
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
    return CyraFocusableTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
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
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: color.withValues(alpha: 0.6)),
          ],
        ),
      ),
    );
  }

  Widget _deleteTile() {
    return GestureDetector(
      onTap: _deleting ? null : _confirmDeleteAccount,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _neonRed.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _neonRed.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            _deleting
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _neonRed,
                    ),
                  )
                : const Icon(Icons.delete_forever, color: _neonRed, size: 22),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Smazat účet a všechna data',
                    style: TextStyle(
                      color: _neonRed,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Nevratné — okamžitě odstraní vše (čl. 17 GDPR)',
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
