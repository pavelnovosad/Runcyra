import '../../services/crash_reporting_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import '../../localization/app_strings.dart';
import '../../services/api/api_client.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../widgets/cyra/semantic_heading.dart';
import '../../services/native/metrickit_telemetry_service.dart';
import 'analytics_dashboard_screen.dart';
import '../../theme/app_motion.dart';
import '../../widgets/cyra/cyra_route_title.dart';

class SystemHealthScreen extends StatefulWidget {
  const SystemHealthScreen({super.key});

  @override
  State<SystemHealthScreen> createState() => _SystemHealthScreenState();
}

class _SystemHealthScreenState extends State<SystemHealthScreen>
    with WidgetsBindingObserver {
  final ApiClient _apiClient = ApiClient.shared;
  bool _isLoading = true;
  bool _isPollingInFlight = false;
  bool _isAppResumed = true;
  Timer? _refreshTimer;

  // MetricKit native iOS outbox summary
  MetricKitSummary _metricKitSummary = const MetricKitSummary.unsupported();
  bool _isClearingMetricKit = false;

  // Telemetry State
  bool _dbConnected = false;
  bool _isDegradedSimulation = false;
  String _systemVersion = '2.0.0';
  String _timestamp = '';

  // Stats Table Counts
  Map<String, int> _tableCounts = {
    'users': 0,
    'activities': 0,
    'syncJobs': 0,
    'featureUsage': 0,
    'nutritionLogs': 0,
    'leaderboard': 0,
  };

  // Sync Queue Stats
  int _syncQueueLength = 0;
  int _activeJobs = 0;
  String _syncStatus = 'idle';

  // Request History
  List<dynamic> _requestHistory = [];
  bool _autoRefreshPaused = AppMotion.pauseLiveUpdates.value;

  // Theme Accent Colors (Apple Fitness+ × WHOOP 4.0 Palette, AA light-surface)
  static const Color _neonGreen = AppTheme.accessibleGreen;
  static const Color _neonPink = Color(0xFFB91C1C);
  static const Color _neonCyan = AppTheme.accessibleBlue;
  static const Color _neonGold = AppTheme.accessibleAmber;
  static const Color _textMuted = AppTheme.shellMuted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetchTelemetryData();
    // Auto-refresh stats every 4 seconds only while active, visible, and idle
    _refreshTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted ||
          !_isAppResumed ||
          _autoRefreshPaused ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      _fetchTelemetryData(silent: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    if (_isAppResumed && mounted) {
      final route = ModalRoute.of(context);
      if (route == null || route.isCurrent) {
        _fetchTelemetryData(silent: true);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _apiClient.dispose();
    super.dispose();
  }

  Future<void> _clearMetricKitOutbox() async {
    if (_isClearingMetricKit) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        scrollable: true,
        title: Text('Clear MetricKit outbox?'.tr(dlgCtx)),
        content: Text(
          'This action permanently deletes the local queue of telemetry records.'
              .tr(dlgCtx),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: Text('Cancel'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, true),
            style: TextButton.styleFrom(foregroundColor: _neonPink),
            child: Text('Clear'.tr(dlgCtx)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isClearingMetricKit = true);
    try {
      await HapticService.selection();
      await MetricKitTelemetryService.instance.clearOutbox();
      final refreshed = await MetricKitTelemetryService.instance.getSummary();
      if (!mounted) return;
      setState(() => _metricKitSummary = refreshed);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('MetricKit outbox cleared'.tr())));
    } finally {
      if (mounted) {
        setState(() => _isClearingMetricKit = false);
      }
    }
  }

  Future<void> _fetchTelemetryData({bool silent = false}) async {
    if (_isPollingInFlight) return;
    _isPollingInFlight = true;
    if (!silent) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      // Run all 5 independent telemetry reads concurrently and commit ONE setState.
      final metricKitFuture = MetricKitTelemetryService.instance
          .getSummary()
          .then<MetricKitSummary?>(
            (v) => v,
            onError: (Object e, StackTrace st) {
              unawaited(
                CrashReportingService.instance.recordError(
                  e,
                  st,
                  reason: 'system_health_screen_error',
                ),
              );
              return null;
            },
          );
      final healthFuture = _apiClient
          .get('/health', requiresAuth: false)
          .then<dynamic>((v) => v, onError: (Object _) => null);
      final statsFuture = _apiClient
          .get('/api/v1/dev/control/stats', requiresAuth: false)
          .then<dynamic>((v) => v, onError: (Object _) => null);
      final syncFuture = _apiClient
          .get('/api/v1/dev/control/inspect-sync', requiresAuth: false)
          .then<dynamic>((v) => v, onError: (Object _) => null);
      final historyFuture = _apiClient
          .get('/api/v1/dev/control/request-history', requiresAuth: false)
          .then<dynamic>((v) => v, onError: (Object _) => null);

      final metricKitSummary = await metricKitFuture;
      final healthRes = await healthFuture;
      final statsRes = await statsFuture;
      final syncRes = await syncFuture;
      final historyRes = await historyFuture;

      if (!mounted) return;
      setState(() {
        if (metricKitSummary != null) {
          _metricKitSummary = metricKitSummary;
        }
        if (healthRes != null) {
          _dbConnected = healthRes['services']?['database'] == 'connected';
          _systemVersion = healthRes['version'] ?? '2.0.0';
          _timestamp = healthRes['timestamp'] ?? '';
        } else {
          _dbConnected = false;
        }
        if (statsRes != null) {
          _isDegradedSimulation = statsRes['degraded'] ?? false;
          final counts = statsRes['tableCounts'];
          if (counts != null) {
            _tableCounts = {
              'users': counts['users'] ?? 0,
              'activities': counts['activities'] ?? 0,
              'syncJobs': counts['syncJobs'] ?? 0,
              'featureUsage': counts['featureUsage'] ?? 0,
              'nutritionLogs': counts['nutritionLogs'] ?? 0,
              'leaderboard': counts['leaderboard'] ?? 0,
            };
          }
        }
        if (syncRes != null) {
          _syncQueueLength = syncRes['syncQueueLength'] ?? 0;
          _activeJobs = syncRes['activeJobs'] is int
              ? syncRes['activeJobs']
              : 0;
          _syncStatus = syncRes['status'] ?? 'idle';
        }
        if (historyRes != null && historyRes is List) {
          _requestHistory = List.from(historyRes.reversed); // latest first
        }
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _dbConnected = false;
          _isLoading = false;
        });
      }
    } finally {
      _isPollingInFlight = false;
    }
  }

  Future<void> _toggleDegradedSimulation(bool value) async {
    HapticService.medium();
    setState(() {
      _isDegradedSimulation = value;
    });

    try {
      await _apiClient.post(
        '/api/v1/dev/control/force-degrade',
        body: {'enable': value},
        requiresAuth: false,
      );
      _fetchTelemetryData(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'Failed to set degradation simulation: {error}'.trWith({
            'error': e,
          }),
          backgroundColor: _neonPink,
        ),
      );
    }
  }

  Future<void> _replayRequest(String requestId) async {
    HapticService.heavy();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Replaying API Request...'.tr()),
        duration: const Duration(seconds: 5),
        showCloseIcon: true,
      ),
    );

    try {
      final res = await _apiClient.post(
        '/api/v1/dev/control/replay-request',
        body: {'requestId': requestId},
        requiresAuth: false,
      );

      if (res != null && mounted) {
        final code = res['statusCode'] ?? 500;
        final success = code >= 200 && code < 300;

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: AppTheme.shellSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(
                color: success
                    ? _neonGreen.withValues(alpha: 0.3)
                    : _neonPink.withValues(alpha: 0.3),
              ),
            ),
            title: Row(
              children: [
                Icon(
                  success ? Icons.check_circle_rounded : Icons.error_rounded,
                  color: success ? _neonGreen : _neonPink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'REPLAY RESULT: {code}'.trWith({'code': code}),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
            content: Container(
              constraints: const BoxConstraints(maxHeight: 250),
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Text(
                  res['data'] != null
                      ? res['data'].toString()
                      : 'No response content returned.',
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontFamily: 'monospace',
                    fontSize: 11,
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('CLOSE'.tr(), style: TextStyle(color: _neonCyan)),
              ),
            ],
          ),
        );
      }
      _fetchTelemetryData(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'Replay failed: {error}'.trWith({'error': e}),
          backgroundColor: _neonPink,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      routeTitle: 'System Health',
      body: SafeArea(
        child: Column(
          children: [
            // Cyber Custom Header
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back'.tr(),
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      color: AppTheme.shellText,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Semantics(
                      header: true,
                      headingLevel: 1,
                      child: Text(
                        'CYBER DECK: SYSTEM HEALTH'.tr(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    toggled: _autoRefreshPaused,
                    child: IconButton(
                      tooltip: _autoRefreshPaused
                          ? 'Resume auto-refresh'.tr()
                          : 'Pause auto-refresh'.tr(),
                      icon: Icon(
                        _autoRefreshPaused
                            ? Icons.play_circle_outline_rounded
                            : Icons.pause_circle_outline_rounded,
                        color: _autoRefreshPaused ? _neonGold : _textMuted,
                        size: 22,
                      ),
                      onPressed: () => setState(
                        () => _autoRefreshPaused = !_autoRefreshPaused,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh'.tr(),
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: _neonCyan,
                      size: 22,
                    ),
                    onPressed: () => _fetchTelemetryData(),
                  ),
                ],
              ),
            ),

            Expanded(
              child: _isLoading
                  ? Center(
                      child: Semantics(
                        liveRegion: true,
                        child: CircularProgressIndicator(
                          color: _neonCyan,
                          semanticsLabel: 'Loading'.tr(),
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 8.0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Core Health Diagnostics Panel
                          _buildCoreDiagnosticsPanel(),
                          const SizedBox(height: 16),

                          // MetricKit iOS Outbox Diagnostics
                          _buildMetricKitPanel(),
                          const SizedBox(height: 16),

                          // NEW: Analytics & Decision Metrics Navigation Card
                          _buildAnalyticsMetricsCard(),
                          const SizedBox(height: 16),

                          // 2. Postgres Tables Monitoring
                          _buildDatabaseMetricsPanel(),
                          const SizedBox(height: 16),

                          // 3. Sync Queue Stats
                          _buildSyncQueuePanel(),
                          const SizedBox(height: 16),

                          // 4. Live API Tracing Buffer
                          _buildTelemetryBufferPanel(),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricKitPanel() {
    final summary = _metricKitSummary;
    final hasAnyData =
        summary.metricReportCount > 0 || summary.diagnosticReportCount > 0;
    final badgeColor = summary.hasDiagnostics
        ? _neonPink
        : (summary.isSupported ? _neonGreen : _textMuted);

    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    'APPLE METRICKIT DIAGNOSTICS'.tr(),
                    style: const TextStyle(
                      color: _neonCyan,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  summary.isSupported ? 'ACTIVE' : 'UNAVAILABLE',
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildMetricKitCell(
                'Metrics',
                '${summary.metricReportCount}',
                _neonCyan,
              ),
              _buildMetricKitCell(
                'Crashes',
                '${summary.crashDiagnosticCount}',
                _neonPink,
              ),
              _buildMetricKitCell(
                'Hangs',
                '${summary.hangDiagnosticCount}',
                _neonGold,
              ),
              _buildMetricKitCell(
                'CPU / Disk',
                '${summary.cpuExceptionCount + summary.diskWriteExceptionCount}',
                _textMuted,
              ),
            ],
          ),
          if (summary.lastReceivedAt != null) ...[
            const SizedBox(height: 10),
            Text(
              'Last report: ${summary.lastReceivedAt!.toIso8601String()}',
              style: const TextStyle(
                color: _textMuted,
                fontSize: 10,
                fontFamily: 'monospace',
              ),
            ),
          ],
          if (hasAnyData) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _isClearingMetricKit ? null : _clearMetricKitOutbox,
                icon: _isClearingMetricKit
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: Semantics(
                          liveRegion: true,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Loading'.tr(),
                          ),
                        ),
                      )
                    : const Icon(Icons.cleaning_services_rounded, size: 16),
                label: Text('Clear Outbox'.tr()),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricKitCell(String label, String value, Color accent) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: _textMuted, fontSize: 10)),
        ],
      ),
    );
  }

  Widget _buildCoreDiagnosticsPanel() {
    final statusColor = _dbConnected ? _neonGreen : _neonPink;
    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SemanticHeading(
                    level: 2,
                    child: Text(
                      'CORE SYSTEM CONNECTIVITY'.tr(),
                      style: TextStyle(
                        color: _neonCyan,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _dbConnected
                            ? 'DATABASE STATUS: ONLINE'
                            : 'DATABASE STATUS: DISCONNECTED',
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.shellBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.shellBorder),
                ),
                child: Text(
                  'v$_systemVersion',
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 10,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
          const Divider(color: AppTheme.hairline, height: 24),

          // Switch to simulate database outage / degraded mode
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Simulate DB Outage (Degraded Mode)'.tr(),
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Toggles client-side and server-side fallback resilience mechanisms.'
                          .tr(),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              Semantics(
                label: 'Simulate DB Outage (Degraded Mode)'.tr(),
                child: Switch(
                  value: _isDegradedSimulation,
                  activeThumbColor: _neonPink,
                  activeTrackColor: _neonPink.withValues(alpha: 0.2),
                  inactiveThumbColor: AppTheme.shellMuted,
                  inactiveTrackColor: AppTheme.shellBorder,
                  onChanged: _toggleDegradedSimulation,
                ),
              ),
            ],
          ),

          if (_timestamp.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Server Time: {time}'.trWith({
                'time': _timestamp.substring(0, 19).replaceAll("T", " "),
              }),
              style: const TextStyle(
                color: _textMuted,
                fontSize: 9,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDatabaseMetricsPanel() {
    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SemanticHeading(
            level: 2,
            child: Text(
              'POSTGRES DATA METRICS'.tr(),
              style: TextStyle(
                color: _neonCyan,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1.25,
                      child: _buildMetricTile(
                        'USERS',
                        _tableCounts['users']!,
                        Icons.people_outline,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1.25,
                      child: _buildMetricTile(
                        'ACTIVITIES',
                        _tableCounts['activities']!,
                        Icons.directions_run_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1.25,
                      child: _buildMetricTile(
                        'SYNC JOBS',
                        _tableCounts['syncJobs']!,
                        Icons.sync_problem_outlined,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1.25,
                      child: _buildMetricTile(
                        'FEATURE USE',
                        _tableCounts['featureUsage']!,
                        Icons.insights_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1.25,
                      child: _buildMetricTile(
                        'MEALS LOG',
                        _tableCounts['nutritionLogs']!,
                        Icons.restaurant_menu_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1.25,
                      child: _buildMetricTile(
                        'RANKINGS',
                        _tableCounts['leaderboard']!,
                        Icons.emoji_events_outlined,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile(String label, int val, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: _textMuted),
          const SizedBox(height: 4),
          Text(
            val.toString(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: _textMuted,
              fontSize: 7,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncQueuePanel() {
    final statusColor = _syncStatus == 'processing' ? _neonGold : _neonCyan;
    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SemanticHeading(
                level: 2,
                child: Text(
                  'BACKGROUND SYNC QUEUE MONITOR'.tr(),
                  style: TextStyle(
                    color: _neonCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: statusColor.withValues(alpha: 0.2)),
                ),
                child: Text(
                  _syncStatus.toUpperCase(),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildSyncStatCard(
                  'QUEUE LENGTH',
                  _syncQueueLength.toString(),
                  'Total items in Postgres queue',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSyncStatCard(
                  'ACTIVE JOBS',
                  _activeJobs.toString(),
                  'Concurrent running sync routines',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSyncStatCard(String label, String value, String desc) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _textMuted,
              fontSize: 8,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 2),
          Text(desc, style: const TextStyle(color: _textMuted, fontSize: 7)),
        ],
      ),
    );
  }

  Widget _buildTelemetryBufferPanel() {
    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SemanticHeading(
                level: 2,
                child: Text(
                  'LIVE API TRACING BUFFER (CIRCULAR LOG)'.tr(),
                  style: TextStyle(
                    color: _neonCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Text(
                '{count} IN BUFFER'.trWith({'count': _requestHistory.length}),
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_requestHistory.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 24.0),
              child: Center(
                child: Text(
                  'No POST request traces captured in circular buffer yet.'
                      .tr(),
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            )
          else
            Column(
              children: [
                for (
                  int index = 0;
                  index <
                      (_requestHistory.length > 10
                          ? 10
                          : _requestHistory.length);
                  index++
                ) ...[
                  if (index > 0)
                    const Divider(color: AppTheme.hairline, height: 16),
                  Builder(
                    builder: (context) {
                      final req = _requestHistory[index];
                      final String method = req['method'] ?? 'POST';
                      final String path = req['path'] ?? '/';
                      final String timestamp = req['timestamp'] ?? '';
                      final String formattedTime =
                          timestamp.isNotEmpty && timestamp.contains('T')
                          ? timestamp.split('T')[1].substring(0, 8)
                          : '';

                      return Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _neonCyan.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _neonCyan.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              method,
                              style: const TextStyle(
                                color: _neonCyan,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  path,
                                  style: const TextStyle(
                                    color: AppTheme.shellText,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'monospace',
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Time: {time}'.trWith({
                                    'time': formattedTime,
                                  }),
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 8,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.play_circle_outline_rounded,
                              color: _neonGreen,
                              size: 20,
                            ),
                            onPressed: () => _replayRequest(req['id']),
                            tooltip: 'Replay request',
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildAnalyticsMetricsCard() {
    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _neonCyan.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.bar_chart_rounded,
              color: _neonCyan,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SemanticHeading(
                  level: 2,
                  child: Text(
                    'ANALYTICS & PRODUCT HEALTH'.tr(),
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Inspect feature popularity, live latency budgets, and health scores.'
                      .tr(),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Forward'.tr(),
            icon: const Icon(
              Icons.arrow_forward_ios_rounded,
              color: _neonCyan,
              size: 18,
            ),
            onPressed: () {
              HapticService.selection();
              Navigator.push(
                context,
                cyraPageRoute(
                  routeName: '/analytics_dashboard_screen',
                  title: 'Analytics Dashboard',
                  builder: (context) => const AnalyticsDashboardScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
