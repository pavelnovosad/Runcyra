import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/aws/aws_backup_service.dart';
import '../../services/crash_reporting_service.dart';
import 'data_privacy_screen.dart';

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
      question: 'Synchronizace se Stravou nebo Garminem',
      answer:
          'V Nastavení otevřete sekci Připojené služby a vyberte Strava nebo Garmin. '
          'Pokud token vypršel, klepněte na Odpojit a znovu povolte přístup. '
          'Nové tréninky se stahují automaticky po návratu do aplikace.',
    ),
    (
      question: 'Cloudová záloha a obnova dat',
      answer:
          'Vaše tréninky a nastavení se šifrovaně zálohují do AWS při přihlášení účtem Google nebo Apple. '
          'Pokud jste v offline režimu, změny čekají ve frontě a nahrají se po obnovení připojení.',
    ),
    (
      question: 'Live Beacon a sdílení polohy',
      answer:
          'Odkaz na Live Beacon lze sdílet až po potvrzeném nahrání relace na server. '
          'Domovské zóny soukromí automaticky maskují startovní a cílové souřadnice před odesláním.',
    ),
    (
      question: 'Předplatné RunCyra Pro a obnovení nákupu',
      answer:
          'Předplatné spravujete přímo v App Store nebo Google Play. '
          'Pokud se výhody Pro nezobrazí na novém zařízení, použijte tlačítko Obnovit nákupy na obrazovce předplatného.',
    ),
    (
      question: 'Smazání účtu a export osobních údajů (GDPR)',
      answer:
          'V Nastavení -> Soukromí a data (GDPR) můžete exportovat všechna svá data do JSON '
          'nebo po biometrickém ověření trvale odstranit cloudový profil i lokální záznamy.',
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
    final reportCount = CrashReportingService.instance.reportCount;
    final lastError = (_syncStatus?.lastError ?? '').trim();
    final subject = isBugReport
        ? 'RunCyra — Nahlášení chyby'
        : 'RunCyra — Dotaz na podporu';
    final bodyLines = <String>[
      'Popište prosím, co se stalo:',
      '',
      '--- Diagnostika (bez osobních údajů) ---',
      'Zaznamenané chyby v relaci: $reportCount',
      'Čekající změny zálohy: ${_syncStatus?.pendingChanges ?? false}',
      if (lastError.isNotEmpty) 'Poslední chyba synchronizace: $lastError',
    ];
    final uri = Uri(
      scheme: 'mailto',
      path: _supportEmail,
      queryParameters: <String, String>{
        'subject': subject,
        'body': bodyLines.join('\n'),
      },
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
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
        title: const Text(
          'Centrum nápovědy',
          style: TextStyle(
            color: _inkPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w600,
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
                const Text(
                  'Podpora a nahlášení chyby',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _inkPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Potřebujete poradit nebo jste narazili na problém? '
                  'Připojíme souhrn diagnostiky bez osobních údajů '
                  '(hlášení: $reportCount'
                  '${lastError != null && lastError.isNotEmpty ? ', stav zálohy: $lastError' : ''}).',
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
                      label: const Text('Nahlásit chybu'),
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
                          MaterialPageRoute<void>(
                            builder: (_) => const DataPrivacyScreen(),
                          ),
                        );
                      },
                      style: TextButton.styleFrom(foregroundColor: _inkPrimary),
                      icon: const Icon(Icons.shield_outlined, size: 18),
                      label: const Text('Soukromí a data (GDPR)'),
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
                const Text(
                  'Časté dotazy (FAQ)',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _inkPrimary,
                    letterSpacing: -0.2,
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
                        item.question,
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
                            item.answer,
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
