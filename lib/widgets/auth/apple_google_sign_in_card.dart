import 'dart:async';
import '../../services/crash_reporting_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/aws/aws_auth_service.dart';
import '../../services/aws/aws_backup_service.dart';
import '../../services/aws/aws_config.dart';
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

  Future<void> _refreshDiagnostics({
    BackupDiagnostics? preloadedLocal,
    BackupDiagnostics? preloadedCloud,
  }) async {
    try {
      final localFuture = preloadedLocal != null
          ? Future<BackupDiagnostics>.value(preloadedLocal)
          : _backup.getLocalDiagnostics();
      final statusFuture = _backup.getSyncStatus();
      final cloudFuture = preloadedCloud != null
          ? Future<BackupDiagnostics?>.value(preloadedCloud)
          : (_auth.isSignedIn
                ? _backup
                      .getCloudDiagnostics()
                      .timeout(const Duration(seconds: 4))
                      .then<BackupDiagnostics?>((value) => value)
                      .catchError((Object e, StackTrace st) {
                        unawaited(
                          CrashReportingService.instance.recordError(
                            e,
                            st,
                            reason: 'apple_google_sign_in_card_error',
                          ),
                        );
                        return null;
                      })
                : Future<BackupDiagnostics?>.value(null));
      final results = await Future.wait<dynamic>([
        localFuture,
        statusFuture,
        cloudFuture,
      ]);
      final local = results[0] as BackupDiagnostics;
      final status = results[1] as BackupSyncStatus;
      final cloud = results[2] as BackupDiagnostics?;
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

      await _refreshDiagnostics(
        preloadedLocal: reconcile?.local,
        preloadedCloud: reconcile?.cloud,
      );
      if (reconcile?.restored == true) {
        AppRefreshService.instance.bump();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              reconcile?.restored == true
                  ? 'Signed in with Google. Data restored from cloud.'.tr(
                      context,
                    )
                  : 'Google account connected successfully.'.tr(context),
            ),
            backgroundColor: AppTheme.accessibleGreen,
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
            content: Text(
              'Google sign-in failed: {error}'.trWith({'error': '$e'}, context),
            ),
            backgroundColor: const Color(0xFFB91C1C),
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

      await _refreshDiagnostics(
        preloadedLocal: reconcile?.local,
        preloadedCloud: reconcile?.cloud,
      );
      if (reconcile?.restored == true) {
        AppRefreshService.instance.bump();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              reconcile?.restored == true
                  ? 'Signed in with Apple. Data restored from cloud.'.tr(
                      context,
                    )
                  : 'Apple account connected successfully.'.tr(context),
            ),
            backgroundColor: AppTheme.accessibleGreen,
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
            content: Text(
              'Apple sign-in failed: {error}'.trWith({'error': '$e'}, context),
            ),
            backgroundColor: const Color(0xFFB91C1C),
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
      title: 'Sign out of account?'.tr(context),
      message:
          'Signing out clears local data from this device after syncing account settings and allowlisted cloud backup state. Device-only encrypted records (workouts, GPS routes, gym sessions, plan life mode, and health/nutrition logs) are not uploaded to cloud backup and will be removed.'
              .tr(context),
      actions: [
        CyraActionSheetItem<bool>(
          label: 'Sign out'.tr(context),
          icon: Icons.logout_rounded,
          isDestructive: true,
          value: true,
        ),
      ],
    );

    if (confirmed != true || !mounted) return;

    await HapticService.medium();
    var signedOut = await _auth.signOut();
    if (!signedOut && mounted) {
      final forceWipe = await CyraModal.showActionSheet<bool>(
        context: context,
        title: 'Cloud backup incomplete'.tr(context),
        message:
            'Cloud sync could not finish (Offline Mode or unavailable connection). Signing out now will permanently erase unsynced local data on this device.'
                .tr(context),
        actions: [
          CyraActionSheetItem<bool>(
            label: 'Sign out & erase local data'.tr(context),
            icon: Icons.delete_forever_rounded,
            isDestructive: true,
            value: true,
          ),
        ],
      );
      if (forceWipe == true && mounted) {
        signedOut = await _auth.signOut(forceWipeWithoutBackup: true);
      }
    }

    if (!signedOut || !mounted) return;

    AppRefreshService.instance.bump();
    await _refreshDiagnostics();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('You have been signed out.'.tr(context)),
          backgroundColor: AppTheme.accessibleGreen,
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
                ? 'Cloud sync completed successfully.'.tr(context)
                : 'Backup skipped: {reason}'.trWith({
                    'reason': res.error ?? 'no changes'.tr(context),
                  }, context),
          ),
          backgroundColor: res.success
              ? AppTheme.accessibleGreen
              : const Color(0xFFB45309),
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
      title: 'Restore data from cloud?'.tr(context),
      message:
          'Downloads your synced profile, training plans, and settings from cloud backup. Device-only encrypted workouts, GPS routes, and health/nutrition logs are not included.'
              .tr(context),
      actions: [
        CyraActionSheetItem<bool>(
          label: 'Download and restore data'.tr(context),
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
      await _refreshDiagnostics(
        preloadedLocal: res.local,
        preloadedCloud: res.cloud,
      );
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
                ? 'Data successfully restored from cloud.'.tr(context)
                : restoreFailed
                ? ((_syncStatus?.lastError ?? '').isNotEmpty
                      ? 'Backup restore failed: {error}'.trWith({
                          'error': _syncStatus!.lastError!,
                        }, context)
                      : 'Backup restore failed.'.tr(context))
                : res.cloud.exists
                ? 'Cloud backup found, local data is up to date.'.tr(context)
                : 'No cloud backup found.'.tr(context),
          ),
          backgroundColor: res.restored
              ? AppTheme.accessibleGreen
              : restoreFailed
              ? const Color(0xFFB91C1C)
              : (res.cloud.exists
                    ? AppTheme.accessibleBlue
                    : const Color(0xFFB45309)),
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
        scrollable: true,
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFFF3B30),
              size: 24,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Permanently delete account?'.tr(ctx),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'This action is irreversible under Apple Guideline 5.1.1 and GDPR. All cloud data, workouts, personal records, and local storage will be permanently deleted.'
              .tr(ctx),
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 14,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel'.tr(ctx),
              style: const TextStyle(color: Colors.white60),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'DELETE PERMANENTLY'.tr(ctx),
              style: const TextStyle(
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
            SnackBar(
              content: Text(
                'Failed to delete cloud data. Local data was preserved — check your connection and try again.'
                    .tr(context),
              ),
              backgroundColor: const Color(0xFFB91C1C),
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
          SnackBar(
            content: Text(
              'Your account and all associated data were permanently deleted.'
                  .tr(context),
            ),
            backgroundColor: AppTheme.accessibleGreen,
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
            content: Text(
              'Account deletion error: {error}'.trWith({
                'error': '$e',
              }, context),
            ),
            backgroundColor: const Color(0xFFB91C1C),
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
      if (date == null) return 'Not available'.tr(context);
      final l = date.toLocal();
      String two(int n) => n.toString().padLeft(2, '0');
      return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
    }

    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Cloud backup diagnostics'.tr(context),
      backgroundColor: const Color(0xFF161618),
      isScrollControlled: true,
      enableVerticalScroll: true,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'Cloud backup diagnostics'.tr(ctx),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Refresh diagnostics',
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
                'Local storage'.tr(ctx),
                local == null
                    ? 'Loading...'.tr(ctx)
                    : '{keys} keys ({total} entries)'.trWith({
                        'keys': '${local.meaningfulKeys}',
                        'total': '${local.totalKeys}',
                      }, ctx),
                Icons.phone_iphone_rounded,
                const Color(0xFF007AFF),
              ),
              _diagRow(
                'Last cloud backup'.tr(ctx),
                cloud == null
                    ? (_auth.isSignedIn
                          ? 'Verifying...'.tr(ctx)
                          : 'Not signed in'.tr(ctx))
                    : (cloud.exists
                          ? formatDate(cloud.updatedAt)
                          : 'Backup not found'.tr(ctx)),
                Icons.cloud_done_rounded,
                const Color(0xFF34C759),
              ),
              _diagRow(
                'Last data restore'.tr(ctx),
                formatDate(local?.lastRestoredAt),
                Icons.restore_rounded,
                const Color(0xFFAF52DE),
              ),
              _diagRow(
                'Pending outgoing changes'.tr(ctx),
                sync == null
                    ? 'Loading...'.tr(ctx)
                    : (sync.pendingChanges
                          ? 'Changes pending'.tr(ctx)
                          : 'Up to date'.tr(ctx)),
                Icons.sync_rounded,
                const Color(0xFFFF9500),
              ),
              _diagRow(
                'Last sync error'.tr(ctx),
                (sync?.lastError ?? '').trim().isNotEmpty
                    ? sync!.lastError!.trim()
                    : 'No errors'.tr(ctx),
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
                  label: 'Close'.tr(ctx),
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
      header: 'PROFILE & CLOUD ACCOUNT'.tr(context),
      footer:
          'Profile, plans, and settings are encrypted in the cloud. Workouts, GPS routes, and health/nutrition logs stay device-only.'
              .tr(context),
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
                                isApple
                                    ? 'Apple ID'
                                    : 'Google account'.tr(context),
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
                            final isCloudConfigured = AwsConfig.isConfigured;
                            final err = (_syncStatus?.lastError ?? '').trim();
                            final hasError = err.isNotEmpty;
                            final isPending =
                                _syncStatus?.pendingChanges == true;
                            final Color badgeColor = !isCloudConfigured
                                ? const Color(0xFF64748B)
                                : hasError
                                ? const Color(0xFFB91C1C)
                                : isPending
                                ? const Color(0xFF92400E)
                                : const Color(0xFF166534);
                            final IconData badgeIcon = !isCloudConfigured
                                ? Icons.cloud_off_rounded
                                : hasError
                                ? Icons.error_outline_rounded
                                : isPending
                                ? Icons.sync_problem_rounded
                                : Icons.check_circle_rounded;
                            final String badgeLabel = !isCloudConfigured
                                ? 'Cloud unavailable'.tr(context)
                                : hasError
                                ? 'Backup error'.tr(context)
                                : isPending
                                ? 'Sync pending'.tr(context)
                                : 'Backup active'.tr(context);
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
            backgroundColor: AppTheme.accessibleBlue,
          ),
          title: 'Sync now'.tr(context),
          subtitle: AwsConfig.isConfigured
              ? 'Upload profile, plans, and settings to cloud'.tr(context)
              : 'Cloud sync is not configured in this build.'.tr(context),
          trailing: _isSyncing
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: Semantics(
                    liveRegion: true,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: 'Syncing cloud backup',
                    ),
                  ),
                )
              : null,
          onTap: (!AwsConfig.isConfigured || _isSyncing)
              ? null
              : _handleManualSync,
          exposeDisabledSemantics: true,
        ),

        // 3. Action: Cloud Restore
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.cloud_download_rounded,
            backgroundColor: AppTheme.accessibleGreen,
          ),
          title: 'Restore from backup'.tr(context),
          subtitle: AwsConfig.isConfigured
              ? 'Download profile, plans, and settings from cloud'.tr(context)
              : 'Cloud sync is not configured in this build.'.tr(context),
          trailing: _isRestoring
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: Semantics(
                    liveRegion: true,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: 'Restoring cloud backup',
                    ),
                  ),
                )
              : null,
          onTap: (!AwsConfig.isConfigured || _isRestoring)
              ? null
              : _handleManualRestore,
          exposeDisabledSemantics: true,
        ),

        // 4. Action: Diagnostics Sheet
        if (widget.showExtendedDiagnostics)
          CyraGroupedTile(
            leading: const CyraGroupedIcon(
              icon: Icons.analytics_outlined,
              backgroundColor: Color(0xFF64748B),
            ),
            title: 'Cloud backup details'.tr(context),
            valueText: 'View'.tr(context),
            onTap: _showDiagnosticsSheet,
          ),

        // 5. Action: Sign Out
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.logout_rounded,
            backgroundColor: Color(0xFFB45309),
          ),
          title: 'Sign out'.tr(context),
          onTap: _handleSignOut,
        ),

        // 6. Action: Permanent Account Deletion (Required by Apple Review Guideline 5.1.1(v))
        CyraGroupedTile(
          leading: const CyraGroupedIcon(
            icon: Icons.delete_forever_rounded,
            backgroundColor: Color(0xFFB91C1C),
          ),
          title: 'Delete account and personal data'.tr(context),
          subtitle:
              'Irreversible deletion of account and all data under Apple & GDPR rules'
                  .tr(context),
          isDestructive: true,
          trailing: _isDeletingAccount
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: Semantics(
                    liveRegion: true,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: const AlwaysStoppedAnimation(
                        Color(0xFFFF3B30),
                      ),
                      semanticsLabel: 'Deleting account',
                    ),
                  ),
                )
              : null,
          onTap: _isDeletingAccount ? null : _handleDeleteAccount,
          exposeDisabledSemantics: true,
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
            cacheWidth: 156,
            cacheHeight: 156,
            semanticLabel: displayName,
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
      header: 'CLOUD BACKUP & SYNC'.tr(context),
      footer:
          'Sign in to sync your profile, training plans, and settings. Workouts, GPS routes, and health/nutrition logs remain device-only.'
              .tr(context),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header text
              Text(
                'Back up your athlete profile'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Sign in with Google or Apple to keep your athlete profile, plans, and preferences synced across devices.'
                    .tr(context),
                style: const TextStyle(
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
                  Text(
                    'By signing in, you agree to '.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF48484A),
                      fontSize: 11,
                    ),
                  ),
                  CyraFocusableTap(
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
                    child: Text(
                      'Privacy Policy'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFF0056CC),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  const Text(
                    ' & ',
                    style: TextStyle(color: Color(0xFF48484A), fontSize: 11),
                  ),
                  CyraFocusableTap(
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
                    child: Text(
                      'Terms of Service'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFF0056CC),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                      ),
                    ),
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
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: ElevatedButton(
        onPressed: (_isAppleLoading || _isGoogleLoading)
            ? null
            : _handleAppleSignIn,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ).withDualContrastFocus(),
        child: _isAppleLoading
            ? SizedBox(
                width: 20,
                height: 20,
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: const AlwaysStoppedAnimation(Colors.black),
                    semanticsLabel: 'Signing in with Apple',
                  ),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.apple, size: 22, color: Colors.black),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Continue with Apple'.tr(context),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// Google Sign-In Button strictly adhering to Google Identity & Apple HIG Guidelines
  Widget _buildGoogleButton() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: OutlinedButton(
        onPressed: (_isGoogleLoading || _isAppleLoading)
            ? null
            : _handleGoogleSignIn,
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFF1E293B).withValues(alpha: 0.75),
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ).copyWith(side: AppTheme.focusableBorderSide(AppTheme.controlBorder)),
        child: _isGoogleLoading
            ? SizedBox(
                width: 20,
                height: 20,
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: const AlwaysStoppedAnimation(Colors.white),
                    semanticsLabel: 'Signing in with Google',
                  ),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const GoogleBrandIcon(size: 19),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Continue with Google'.tr(context),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
