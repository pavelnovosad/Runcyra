import 'dart:async';
import '../../services/crash_reporting_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../services/aws/aws_auth_service.dart';
import '../../services/aws/aws_backup_service.dart';
import '../../services/haptic_service.dart';
import '../../services/app_refresh_service.dart';
import '../../screens/profile/privacy_policy_screen.dart';
import '../../screens/profile/terms_of_service_screen.dart';
import '../cyra/cyra.dart';
import 'google_brand_icon.dart';

/// Ultra-refined, Apple HIG-compliant authentication and account management card.
/// Supports both Google Sign-In and Sign in with Apple (Mandatory per Guideline 4.8),
/// with in-app Account Deletion (Mandatory per Guideline 5.1.1(v)) and terms links.
class AppleGoogleSignInCard extends StatefulWidget {
  const AppleGoogleSignInCard({
    super.key,
    this.onSignedIn,
    this.onSignedOut,
    this.showExtendedDiagnostics = true,
    this.dense = false,
  });

  final VoidCallback? onSignedIn;
  final VoidCallback? onSignedOut;
  final bool showExtendedDiagnostics;
  final bool dense;

  @override
  State<AppleGoogleSignInCard> createState() => _AppleGoogleSignInCardState();
}

class _AppleGoogleSignInCardState extends State<AppleGoogleSignInCard> {
  final AwsAuthService _auth = AwsAuthService.instance;
  final AwsBackupService _backup = AwsBackupService.instance;

  bool _isGoogleLoading = false;
  bool _isAppleLoading = false;
  bool _isSyncing = false;
  bool _isRestoring = false;
  bool _isDeletingAccount = false;

  BackupDiagnostics? _localDiag;
  BackupDiagnostics? _cloudDiag;
  BackupSyncStatus? _syncStatus;

  @override
  void initState() {
    super.initState();
    _refreshDiagnostics();
  }

  Future<void> _refreshDiagnostics() async {
    try {
      final local = await _backup.getLocalDiagnostics();
      final status = await _backup.getSyncStatus();
      BackupDiagnostics? cloud;
      if (_auth.isSignedIn) {
        try {
          cloud = await _backup.getCloudDiagnostics().timeout(
            const Duration(seconds: 4),
          );
        } catch (e, st) {
          unawaited(
            CrashReportingService.instance.recordError(
              e,
              st,
              reason: 'apple_google_sign_in_card_error',
            ),
          );
        }
      }
      if (mounted) {
        setState(() {
          _localDiag = local;
          _cloudDiag = cloud;
          _syncStatus = status;
        });
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'apple_google_sign_in_card_error',
        ),
      );
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isGoogleLoading || _isAppleLoading) return;
    await HapticService.selection();
    setState(() => _isGoogleLoading = true);

    try {
      await _auth.signInWithGoogle();

      // Automatically reconcile cloud backup
      BackupReconcileResult? reconcile;
      try {
        final shouldRestore = await _backup.hasPendingRestoreAfterSignOut();
        reconcile = await _backup.reconcileAfterSignIn(
          preferCloudRestore: shouldRestore,
        );
        if (shouldRestore) {
          await _backup.clearPendingRestoreAfterSignOut();
        }
      } catch (err) {
        debugPrint('Backup reconcile error: $err');
      }

      await _refreshDiagnostics();
      if (reconcile?.restored == true) {
        AppRefreshService.instance.bump();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              reconcile?.restored == true
                  ? 'Přihlášeno přes Google. Data obnovena z cloudu.'
                  : 'Účet Google byl úspěšně připojen.',
            ),
            backgroundColor: const Color(0xFF34C759),
            behavior: SnackBarBehavior.floating,
          ),
        );
        widget.onSignedIn?.call();
      }
    } on AuthCanceledException {
      // Intentional user cancellation — no error banner needed (Apple HIG)
      debugPrint('Google sign-in canceled by user.');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Přihlášení přes Google se nezdařilo: $e'),
            backgroundColor: const Color(0xFFFF3B30),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  Future<void> _handleAppleSignIn() async {
    if (_isGoogleLoading || _isAppleLoading) return;
    await HapticService.selection();
    setState(() => _isAppleLoading = true);

    try {
      await _auth.signInWithApple();

      // Automatically reconcile cloud backup
      BackupReconcileResult? reconcile;
      try {
        final shouldRestore = await _backup.hasPendingRestoreAfterSignOut();
        reconcile = await _backup.reconcileAfterSignIn(
          preferCloudRestore: shouldRestore,
        );
        if (shouldRestore) {
          await _backup.clearPendingRestoreAfterSignOut();
        }
      } catch (err) {
        debugPrint('Apple backup reconcile error: $err');
      }

      await _refreshDiagnostics();
      if (reconcile?.restored == true) {
        AppRefreshService.instance.bump();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              reconcile?.restored == true
                  ? 'Přihlášeno přes Apple. Data obnovena z cloudu.'
                  : 'Účet Apple byl úspěšně připojen.',
            ),
            backgroundColor: const Color(0xFF34C759),
            behavior: SnackBarBehavior.floating,
          ),
        );
        widget.onSignedIn?.call();
      }
    } on AuthCanceledException {
      // User canceled Apple sheet — clean silent exit
      debugPrint('Apple sign-in canceled by user.');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Přihlášení přes Apple se nezdařilo: $e'),
            backgroundColor: const Color(0xFFFF3B30),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isAppleLoading = false);
      }
    }
  }

  Future<void> _handleSignOut() async {
    final confirmed = await CyraModal.showActionSheet<bool>(
      context: context,
      title: 'Odhlásit se z účtu?',
      message:
          'Data zůstanou bezpečně uložena v cloudu i na zařízení. Cloudová synchronizace bude pozastavena do příštího přihlášení.',
      actions: [
        const CyraActionSheetItem<bool>(
          label: 'Odhlásit se',
          icon: Icons.logout_rounded,
          isDestructive: true,
          value: true,
        ),
      ],
    );

    if (confirmed != true || !mounted) return;

    await HapticService.medium();
    await _auth.signOut();
    AppRefreshService.instance.bump();
    await _refreshDiagnostics();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Byli jste úspěšně odhlášeni.'),
          backgroundColor: Color(0xFF34C759),
          behavior: SnackBarBehavior.floating,
        ),
      );
      widget.onSignedOut?.call();
      setState(() {});
    }
  }

  Future<void> _handleManualSync() async {
    if (_isSyncing) return;
    await HapticService.light();
    setState(() => _isSyncing = true);

    try {
      final res = await _backup.syncNowDetailed(
        reason: 'manual_user_action',
        force: true,
      );
      await _refreshDiagnostics();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.success
                ? 'Cloudová synchronizace proběhla úspěšně.'
                : 'Záloha byla přeskočena: ${res.error ?? "žádné změny"}',
          ),
          backgroundColor: res.success
              ? const Color(0xFF34C759)
              : const Color(0xFFFF9500),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _handleManualRestore() async {
    if (_isRestoring) return;

    final confirmed = await CyraModal.showActionSheet<bool>(
      context: context,
      title: 'Obnovit data z cloudu?',
      message:
          'Stáhne vaše uložené aktivity, osobní rekordy a nastavení z cloudové zálohy.',
      actions: [
        const CyraActionSheetItem<bool>(
          label: 'Stáhnout a obnovit data',
          icon: Icons.cloud_download_rounded,
          value: true,
        ),
      ],
    );

    if (confirmed != true || !mounted) return;

    await HapticService.medium();
    setState(() => _isRestoring = true);

    try {
      final res = await _backup.reconcileAfterSignIn(preferCloudRestore: true);
      await _refreshDiagnostics();
      if (res.restored) {
        AppRefreshService.instance.bump();
      }

      if (!mounted) return;
      final bool restoreFailed =
          res.action == 'restore_attempt_failed' ||
          res.action == 'newer_cloud_restore_failed' ||
          res.action == 'not_signed_in';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.restored
                ? 'Data byla úspěšně obnovena z cloudu.'
                : restoreFailed
                ? 'Obnova ze zálohy se nezdařila${(_syncStatus?.lastError ?? '').isNotEmpty ? ': ${_syncStatus!.lastError}' : '.'}'
                : res.cloud.exists
                ? 'Cloudová záloha nalezena, lokální data jsou aktuální.'
                : 'V cloudu nebyla nalezena žádná záloha.',
          ),
          backgroundColor: res.restored
              ? const Color(0xFF34C759)
              : restoreFailed
              ? const Color(0xFFFF3B30)
              : (res.cloud.exists
                    ? const Color(0xFF007AFF)
                    : const Color(0xFFFF9500)),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  Future<void> _handleDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFFF3B30),
              size: 24,
            ),
            SizedBox(width: 8),
            Text(
              'Trvale smazat účet?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: const Text(
          'Tato akce je nevratná podle směrnic Apple (Guideline 5.1.1) a GDPR. '
          'Všechna vaše data v cloudu, tréninky, osobní rekordy i místní databáze budou trvale a kompletně odstraněny.',
          style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Zrušit',
              style: TextStyle(color: Colors.white60),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'TRVALE SMAZAT',
              style: TextStyle(
                color: Color(0xFFFF3B30),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await HapticService.heavy();
    setState(() => _isDeletingAccount = true);

    try {
      final deleted = await _auth.deleteAccount();
      if (!deleted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Smazání cloudových dat selhalo. Lokální data nebyla odstraněna — zkontrolujte připojení a zkuste to znovu.',
              ),
              backgroundColor: Color(0xFFFF3B30),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
      AppRefreshService.instance.bump();
      await _refreshDiagnostics();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Váš účet i veškerá související data byla trvale smazána.',
            ),
            backgroundColor: Color(0xFF34C759),
            behavior: SnackBarBehavior.floating,
          ),
        );
        widget.onSignedOut?.call();
        setState(() {});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Chyba při mazání účtu: $e'),
            backgroundColor: const Color(0xFFFF3B30),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeletingAccount = false);
    }
  }

  void _showDiagnosticsSheet() {
    final local = _localDiag;
    final cloud = _cloudDiag;
    final sync = _syncStatus;

    String formatDate(DateTime? date) {
      if (date == null) return 'Není k dispozici';
      final l = date.toLocal();
      String two(int n) => n.toString().padLeft(2, '0');
      return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161618),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Diagnostika cloudové zálohy',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: Colors.white70,
                      size: 20,
                    ),
                    onPressed: () async {
                      await _refreshDiagnostics();
                      if (ctx.mounted) Navigator.pop(ctx);
                      _showDiagnosticsSheet();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _diagRow(
                'Lokální úložiště',
                local == null
                    ? 'Načítání...'
                    : '${local.meaningfulKeys} klíčů (${local.totalKeys} záznamů)',
                Icons.phone_iphone_rounded,
                const Color(0xFF007AFF),
              ),
              _diagRow(
                'Poslední cloudová záloha',
                cloud == null
                    ? (_auth.isSignedIn ? 'Ověřování...' : 'Nepřihlášen')
                    : (cloud.exists
                          ? formatDate(cloud.updatedAt)
                          : 'Záloha nenalezena'),
                Icons.cloud_done_rounded,
                const Color(0xFF34C759),
              ),
              _diagRow(
                'Poslední obnova dat',
                formatDate(local?.lastRestoredAt),
                Icons.restore_rounded,
                const Color(0xFFAF52DE),
              ),
              _diagRow(
                'Čekající změny k odeslání',
                sync == null
                    ? 'Načítání...'
                    : (sync.pendingChanges ? 'Ano' : 'Ne'),
                Icons.sync_rounded,
                const Color(0xFFFF9500),
              ),
              _diagRow(
                'Poslední chyba synchronizace',
                (sync?.lastError ?? '').trim().isNotEmpty
                    ? sync!.lastError!.trim()
                    : 'Žádná',
                (sync?.lastError ?? '').trim().isNotEmpty
                    ? Icons.error_outline_rounded
                    : Icons.verified_outlined,
                (sync?.lastError ?? '').trim().isNotEmpty
                    ? const Color(0xFFFF3B30)
                    : const Color(0xFF34C759),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: CyraButton(
                  label: 'Zavřít',
                  variant: CyraButtonVariant.secondary,
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _diagRow(String title, String val, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 12,
                  ),
                ),
                Text(
                  val,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSignedIn = _auth.isSignedIn;
    final user = _auth.currentUser;
    final isApple = _auth.isAppleAuth;

    if (isSignedIn && user != null) {
      return _buildSignedInView(user, isApple);
    } else {
      return _buildSignedOutView();
    }
  }

  /// Minimalist Signed-In Apple Profile Card
  Widget _buildSignedInView(User user, bool isApple) {
    final displayName =
        user.userMetadata['full_name'] ??
        user.userMetadata['name'] ??
        _auth.displayName;
    final email = user.email ?? _auth.email ?? '';
    final avatarUrl = user.userMetadata['avatar_url'] as String?;

    return CyraGroupedSection(
      header: 'PROFIL & CLOUDOVÝ ÚČET',
      footer:
          'Data tréninků, osobních rekordů a biometrie jsou bezpečně šifrována v cloudu.',
      children: [
        // 1. Profile Banner Tile
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Avatar with fallback to monogram
              _buildAvatar(avatarUrl, displayName),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Verified pill
                        const Icon(
                          Icons.verified_rounded,
                          size: 16,
                          color: Color(0xFF0056CC),
                        ),
                      ],
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        email,
                        style: const TextStyle(
                          color: Color(0xFF48484A),
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        // Provider pill
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F2F7),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.08),
                              width: 0.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isApple)
                                const Icon(
                                  Icons.apple,
                                  size: 13,
                                  color: Color(0xFF1C1C1E),
                                )
                              else
                                const GoogleBrandIcon(size: 12),
                              const SizedBox(width: 5),
                              Text(
                                isApple ? 'Apple ID' : 'Google účet',
                                style: const TextStyle(
                                  color: Color(0xFF1C1C1E),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Dynamic sync status pill (reflects real errors and pending changes)
                        Builder(
                          builder: (_) {
                            final err = (_syncStatus?.lastError ?? '').trim();
                            final hasError = err.isNotEmpty;
                            final isPending =
                                _syncStatus?.pendingChanges == true;
                            final Color badgeColor = hasError
                                ? const Color(0xFFB91C1C)
                                : isPending
                                ? const Color(0xFF92400E)
                                : const Color(0xFF166534);
                            final IconData badgeIcon = hasError
                                ? Icons.error_outline_rounded
                                : isPending
                                ? Icons.sync_problem_rounded
                                : Icons.check_circle_rounded;
                            final String badgeLabel = hasError
                                ? 'Chyba zálohy'
                                : isPending
                                ? 'Čeká na sync'
                                : 'Záloha aktivní';
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: badgeColor.withValues(alpha: 0.30),
                                  width: 0.5,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(badgeIcon, size: 11, color: badgeColor),
                                  const SizedBox(width: 4),
                                  Text(
                                    badgeLabel,
                                    style: TextStyle(
                                      color: badgeColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 2. Action: Cloud Sync
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.sync_rounded,
            backgroundColor: Color(0xFF007AFF),
          ),
          title: 'Synchronizovat nyní',
          subtitle: 'Odeslat nejnovější tréninky do cloudu',
          trailing: _isSyncing
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
          onTap: _isSyncing ? null : _handleManualSync,
        ),

        // 3. Action: Cloud Restore
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.cloud_download_rounded,
            backgroundColor: Color(0xFF34C759),
          ),
          title: 'Obnovit data ze zálohy',
          subtitle: 'Stáhnout tréninky a osobní rekordy z cloudu',
          trailing: _isRestoring
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
          onTap: _isRestoring ? null : _handleManualRestore,
        ),

        // 4. Action: Diagnostics Sheet
        if (widget.showExtendedDiagnostics)
          CyraGroupedTile(
            leading: const CyraGroupedIcon(
              icon: Icons.analytics_outlined,
              backgroundColor: Color(0xFF64748B),
            ),
            title: 'Podrobnosti cloudové zálohy',
            valueText: 'Zobrazit',
            onTap: _showDiagnosticsSheet,
          ),

        // 5. Action: Sign Out
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.logout_rounded,
            backgroundColor: Color(0xFFFF9500),
          ),
          title: 'Odhlásit se',
          onTap: _handleSignOut,
        ),

        // 6. Action: Permanent Account Deletion (Required by Apple Review Guideline 5.1.1(v))
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.delete_forever_rounded,
            backgroundColor: Color(0xFFFF3B30),
          ),
          title: 'Smazat účet a osobní data',
          subtitle:
              'Nevratné odstranění účtu a všech dat dle pravidel Apple a GDPR',
          isDestructive: true,
          trailing: _isDeletingAccount
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(Color(0xFFFF3B30)),
                  ),
                )
              : null,
          onTap: _isDeletingAccount ? null : _handleDeleteAccount,
        ),
      ],
    );
  }

  Widget _buildAvatar(String? avatarUrl, String displayName) {
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      return Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.15),
            width: 1.5,
          ),
        ),
        child: ClipOval(
          child: Image.network(
            avatarUrl,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                _buildMonogram(displayName),
          ),
        ),
      );
    }
    return _buildMonogram(displayName);
  }

  Widget _buildMonogram(String displayName) {
    final initials = displayName.trim().isNotEmpty
        ? displayName
              .trim()
              .split(' ')
              .map((e) => e.isNotEmpty ? e[0] : '')
              .take(2)
              .join()
        : 'A';

    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initials.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  /// Minimalist Modern Apple-Style Signed-Out Card
  Widget _buildSignedOutView() {
    final isApplePlatform =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;

    return CyraGroupedSection(
      header: 'CLOUD ZÁLOHA A SYNCHRONIZACE',
      footer:
          'Přihlášením získáte automatické šifrované zálohování tréninků, biometrie a synchronizaci mezi zařízeními.',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header text
              const Text(
                'Zálohujte svůj atletický profil',
                style: TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Přihlaste se přes Google nebo Apple pro bezpečné uchování tréninkových dat, '
                'osobních rekordů a biomechanických analýz.',
                style: TextStyle(
                  color: Color(0xFF48484A),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),

              // 1. Apple Sign-In Button (Prominently offered per Apple Guideline 4.8)
              if (isApplePlatform) ...[
                _buildAppleButton(),
                const SizedBox(height: 10),
              ],

              // 2. Google Sign-In Button (Modern Minimalist Google Identity)
              _buildGoogleButton(),

              const SizedBox(height: 14),

              // 3. Legal & Privacy Notice with tappable links (Guidelines 5.1.1 & 5.1.2)
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Přihlášením souhlasíte se ',
                    style: TextStyle(color: Color(0xFF48484A), fontSize: 11),
                  ),
                  CyraFocusableTap(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PrivacyPolicyScreen(),
                        ),
                      );
                    },
                    child: const Text(
                      'Zásadami ochrany soukromí',
                      style: TextStyle(
                        color: Color(0xFF0056CC),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  const Text(
                    ' a ',
                    style: TextStyle(color: Color(0xFF48484A), fontSize: 11),
                  ),
                  CyraFocusableTap(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const TermsOfServiceScreen(),
                        ),
                      );
                    },
                    child: const Text(
                      'Podmínkami služby',
                      style: TextStyle(
                        color: Color(0xFF0056CC),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  const Text(
                    '.',
                    style: TextStyle(color: Color(0xFF48484A), fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Apple Sign-In Button strictly adhering to Apple Human Interface Guidelines
  Widget _buildAppleButton() {
    return SizedBox(
      height: 48,
      child: ElevatedButton(
        onPressed: (_isAppleLoading || _isGoogleLoading)
            ? null
            : _handleAppleSignIn,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: _isAppleLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(Colors.black),
                ),
              )
            : const FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.apple, size: 22, color: Colors.black),
                    SizedBox(width: 8),
                    Text(
                      'Pokračovat s Apple',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  /// Google Sign-In Button strictly adhering to Google Identity & Apple HIG Guidelines
  Widget _buildGoogleButton() {
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: (_isGoogleLoading || _isAppleLoading)
            ? null
            : _handleGoogleSignIn,
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFF1E293B).withValues(alpha: 0.75),
          foregroundColor: Colors.white,
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.16),
            width: 1,
          ),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: _isGoogleLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation(Colors.white),
                ),
              )
            : const FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GoogleBrandIcon(size: 19),
                    SizedBox(width: 10),
                    Text(
                      'Pokračovat přes Google',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
