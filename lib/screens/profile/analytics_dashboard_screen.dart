import 'dart:async';
import 'package:flutter/material.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../widgets/cyra/semantic_heading.dart';
import '../../services/api/api_client.dart';
import '../../theme/app_theme.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_motion.dart';

class AnalyticsDashboardScreen extends StatefulWidget {
  const AnalyticsDashboardScreen({super.key});

  @override
  State<AnalyticsDashboardScreen> createState() =>
      _AnalyticsDashboardScreenState();
}

class _AnalyticsDashboardScreenState extends State<AnalyticsDashboardScreen>
    with WidgetsBindingObserver {
  final ApiClient _apiClient = ApiClient.shared;
  bool _isLoading = true;
  bool _isPollingInFlight = false;
  bool _isAppResumed = true;
  Timer? _refreshTimer;

  // Telemetry Metrics
  int _productHealthScore = 100;
  String _databaseStatus = 'online';
  int _recentAlertsCount = 0;

  List<dynamic> _featurePopularity = [];
  Map<String, dynamic> _syncStats = {};

  int _averageLatencyMs = 0;
  Map<String, dynamic> _latencyBreakdown = {};
  int _latencySampleCount = 0;

  // List of all features to identify unused pruning opportunities
  static const List<String> _allSystemFeatures = [
    'auth',
    'activities',
    'stats',
    'webhook',
    'ai',
    'gamification',
    'nutrition',
    'dev_control',
    'strava_sync',
    'leaderboard',
    'unity_world',
  ];

  bool _autoRefreshPaused = AppMotion.pauseLiveUpdates.value;

  // Apple & WHOOP Semantic Palette
  static const Color _neonGreen = Color(0xFF30D158);
  static const Color _neonPink = Color(0xFFFF453A);
  static const Color _neonCyan = Color(0xFF0A84FF);
  static const Color _neonGold = Color(0xFFFF9F0A);
  static const Color _textMuted = Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fetchAnalyticsData();
    // Auto-refresh metrics every 5 seconds only while active, visible, and idle
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted ||
          !_isAppResumed ||
          _autoRefreshPaused ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      _fetchAnalyticsData(silent: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    if (_isAppResumed && mounted) {
      final route = ModalRoute.of(context);
      if (route == null || route.isCurrent) {
        _fetchAnalyticsData(silent: true);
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

  Future<void> _fetchAnalyticsData({bool silent = false}) async {
    if (_isPollingInFlight) return;
    _isPollingInFlight = true;
    if (!silent) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final res = await _apiClient.get(
        '/api/v1/dev/control/stats',
        requiresAuth: false,
      );
      if (res != null && mounted) {
        setState(() {
          _productHealthScore = res['productHealthScore'] ?? 100;
          _databaseStatus = res['databaseStatus'] ?? 'online';
          _recentAlertsCount = res['recentUnresolvedAlerts'] ?? 0;

          // Remove unused tableCounts set to avoid warning

          _featurePopularity = res['featurePopularity'] ?? [];
          _syncStats = res['syncStats'] ?? {};

          final latency = res['latencyStats'];
          if (latency != null) {
            _averageLatencyMs = latency['averageMs'] ?? 0;
            _latencyBreakdown = latency['breakdownMs'] ?? {};
            _latencySampleCount = latency['sampleCount'] ?? 0;
          }

          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } finally {
      _isPollingInFlight = false;
    }
  }

  Color _getHealthColor(int score) {
    if (score >= 80) return _neonGreen;
    if (score >= 50) return _neonGold;
    return _neonPink;
  }

  List<String> _getUnusedFeatures() {
    final used = _featurePopularity
        .map((f) => f['name'].toString().toLowerCase())
        .toSet();
    return _allSystemFeatures.where((f) => !used.contains(f)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      routeTitle: 'Analytics Dashboard',
      body: SafeArea(
        child: Column(
          children: [
            // Dashboard Header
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
                        'Product Intel & Metrics'.tr(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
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
                        color: _autoRefreshPaused
                            ? AppTheme.accessibleAmber
                            : AppTheme.shellMuted,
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
                      color: AppTheme.accessibleBlue,
                      size: 22,
                    ),
                    onPressed: () => _fetchAnalyticsData(),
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
                          // 1. Overview row: Health Score, Latency, Alerts
                          _buildOverviewGrid(),
                          const SizedBox(height: 16),

                          // 2. Feature Popularity Bar Chart
                          _buildFeaturePopularityCard(),
                          const SizedBox(height: 16),

                          // 3. Sync Success Donut Chart
                          _buildSyncSuccessCard(),
                          const SizedBox(height: 16),

                          // 4. Live Latency Breakdown vs Budgets
                          _buildLatencyBudgetCard(),
                          const SizedBox(height: 16),

                          // 5. Unused Features (Pruning Opportunities)
                          _buildPruningOpportunitiesCard(),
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

  Widget _buildOverviewGrid() {
    final healthColor = _getHealthColor(_productHealthScore);

    return Row(
      children: [
        // Health Score Orb Card
        Expanded(
          flex: 4,
          child: CyraCard(
            tone: CyraCardTone.dark,
            radius: 24,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  'HEALTH SCORE'.tr(),
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 12),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 70,
                      height: 70,
                      child: CircularProgressIndicator(
                        value: _productHealthScore / 100.0,
                        semanticsLabel: 'Progress'.tr(),
                        strokeWidth: 6,
                        backgroundColor: AppTheme.progressTrack,
                        valueColor: AlwaysStoppedAnimation<Color>(healthColor),
                      ),
                    ),
                    Text(
                      '$_productHealthScore%',
                      style: TextStyle(
                        color: healthColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _databaseStatus == 'offline'
                      ? 'DATABASE OFFLINE'
                      : 'SYSTEM HEALTHY',
                  style: TextStyle(
                    color: _databaseStatus == 'offline'
                        ? _neonPink
                        : Colors.white70,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Mini Stats Cards
        Expanded(
          flex: 5,
          child: Column(
            children: [
              _buildMiniOverviewCard(
                'AVG LATENCY',
                '${_averageLatencyMs}ms',
                'Based on $_latencySampleCount requests',
                _averageLatencyMs > 150 ? _neonGold : _neonCyan,
                Icons.speed_rounded,
              ),
              const SizedBox(height: 12),
              _buildMiniOverviewCard(
                'UNRESOLVED ALERTS',
                _recentAlertsCount.toString(),
                'Active operational issues',
                _recentAlertsCount > 0 ? _neonPink : _neonGreen,
                Icons.warning_amber_rounded,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMiniOverviewCard(
    String label,
    String value,
    String subtitle,
    Color accentColor,
    IconData icon,
  ) {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 16,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(icon, color: accentColor, size: 20),
          const SizedBox(width: 12),
          Expanded(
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
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: const TextStyle(color: _textMuted, fontSize: 7),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturePopularityCard() {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              'FEATURE POPULARITY (ACCESS COUNT)'.tr(),
              style: TextStyle(
                color: _neonCyan,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_featurePopularity.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 24.0),
              child: Center(
                child: Text(
                  'No feature access events recorded yet.'.tr(),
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
                      (_featurePopularity.length > 5
                          ? 5
                          : _featurePopularity.length);
                  index++
                ) ...[
                  if (index > 0) const SizedBox(height: 10),
                  Builder(
                    builder: (context) {
                      final feat = _featurePopularity[index];
                      final String name = feat['name'] ?? 'Unknown';
                      final int count = (feat['count'] as num?)?.toInt() ?? 0;
                      final int maxCount =
                          (_featurePopularity[0]['count'] as num?)?.toInt() ??
                          1;
                      final double percent = maxCount > 0
                          ? (count / maxCount).clamp(0.0, 1.0)
                          : 0.0;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                name.toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '{n} call|{n} calls|{n} calls'.trPlural(count),
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 9,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: percent,
                              minHeight: 6,
                              backgroundColor: AppTheme.progressTrack,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                _neonGreen,
                              ),
                              semanticsLabel: name,
                            ),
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

  Widget _buildSyncSuccessCard() {
    final completed = _syncStats['completed'] ?? 0;
    final failed = _syncStats['failed'] ?? 0;
    final queued = _syncStats['queued'] ?? 0;
    final running = _syncStats['running'] ?? 0;

    final total = completed + failed + queued + running;

    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SemanticHeading(
            level: 2,
            child: Text(
              'SYNC RUN RESILIENCY RATIO'.tr(),
              style: TextStyle(
                color: _neonCyan,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (total == 0)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 24.0),
              child: Center(
                child: Text(
                  'No background sync jobs registered yet.'.tr(),
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                // Donut Chart
                Semantics(
                  image: true,
                  label:
                      'Task status chart: $completed completed, $failed failed, $running running, $queued queued',
                  child: SizedBox(
                    width: 110,
                    height: 110,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 3,
                        centerSpaceRadius: 35,
                        sections: [
                          if (completed > 0)
                            PieChartSectionData(
                              color: _neonGreen,
                              value: completed.toDouble(),
                              title: 'OK $completed',
                              titleStyle: const TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.black,
                              ),
                              badgeWidget: _statusBadge(
                                Icons.check_circle_rounded,
                                _neonGreen,
                              ),
                              badgePositionPercentageOffset: 1.25,
                              radius: 18,
                            ),
                          if (failed > 0)
                            PieChartSectionData(
                              color: _neonPink,
                              value: failed.toDouble(),
                              title: 'ERR $failed',
                              titleStyle: const TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                              badgeWidget: _statusBadge(
                                Icons.error_rounded,
                                _neonPink,
                              ),
                              badgePositionPercentageOffset: 1.25,
                              radius: 18,
                            ),
                          if (running > 0)
                            PieChartSectionData(
                              color: _neonCyan,
                              value: running.toDouble(),
                              title: 'RUN $running',
                              titleStyle: const TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.black,
                              ),
                              badgeWidget: _statusBadge(
                                Icons.sync_rounded,
                                _neonCyan,
                              ),
                              badgePositionPercentageOffset: 1.25,
                              radius: 18,
                            ),
                          if (queued > 0)
                            PieChartSectionData(
                              color: _neonGold,
                              value: queued.toDouble(),
                              title: 'Q $queued',
                              titleStyle: const TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.black,
                              ),
                              badgeWidget: _statusBadge(
                                Icons.schedule_rounded,
                                _neonGold,
                              ),
                              badgePositionPercentageOffset: 1.25,
                              radius: 18,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                // Legend with icon + text (SC 1.4.1)
                Expanded(
                  child: Column(
                    children: [
                      _buildLegendRow(
                        'Completed',
                        completed,
                        _neonGreen,
                        Icons.check_circle_rounded,
                      ),
                      const SizedBox(height: 6),
                      _buildLegendRow(
                        'Failed',
                        failed,
                        _neonPink,
                        Icons.error_rounded,
                      ),
                      const SizedBox(height: 6),
                      _buildLegendRow(
                        'Running',
                        running,
                        _neonCyan,
                        Icons.sync_rounded,
                      ),
                      const SizedBox(height: 6),
                      _buildLegendRow(
                        'Queued',
                        queued,
                        _neonGold,
                        Icons.schedule_rounded,
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _statusBadge(IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(
        color: Color(0xFF0B1220),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 12, color: color),
    );
  }

  Widget _buildLegendRow(String title, int count, Color color, IconData icon) {
    return Row(
      children: [
        AccessibleLegendItem(
          swatch: Icon(icon, size: 13, color: color),
          label: title,
          textStyle: const TextStyle(color: Colors.white70, fontSize: 11),
          spacing: 6,
        ),
        const Spacer(),
        Text(
          count.toString(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }

  Widget _buildLatencyBudgetCard() {
    // Standard latency budget references
    final budgets = {
      'auth': 150,
      'activities': 50,
      'gamification': 50,
      'ai': 300,
      'other': 50,
    };

    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SemanticHeading(
            level: 2,
            child: Text(
              'LIVE LATENCY VS PERFORMANCE BUDGETS'.tr(),
              style: TextStyle(
                color: _neonCyan,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_latencySampleCount == 0)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 24.0),
              child: Center(
                child: Text(
                  'Waiting for live HTTP requests to populate latency metrics...'
                      .tr(),
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 10,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            )
          else
            Column(
              children: budgets.keys.map((category) {
                final latency = _latencyBreakdown[category];
                final budget = budgets[category]!;
                final hasData = latency != null;

                final double ratio = hasData ? (latency as num) / budget : 0.0;
                final barColor = ratio > 1.0
                    ? _neonPink
                    : ratio > 0.8
                    ? _neonGold
                    : _neonGreen;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            category.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            hasData
                                ? '${latency}ms / ${budget}ms'
                                : 'NO DATA / ${budget}ms',
                            style: TextStyle(
                              color: hasData && (latency as num) > budget
                                  ? _neonPink
                                  : _textMuted,
                              fontSize: 9,
                              fontFamily: 'monospace',
                              fontWeight: hasData && (latency as num) > budget
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: hasData ? ratio.clamp(0.0, 1.0) : 0.0,
                          minHeight: 5,
                          backgroundColor: AppTheme.progressTrack,
                          valueColor: AlwaysStoppedAnimation<Color>(barColor),
                          semanticsLabel: hasData
                              ? 'Latency budget: ${latency}ms / ${budget}ms'
                              : 'Latency budget: NO DATA',
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildPruningOpportunitiesCard() {
    final unused = _getUnusedFeatures();

    return CyraCard(
      tone: CyraCardTone.dark,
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
                  'UNUSED FEATURES (PRUNING OPPORTUNITIES)'.tr(),
                  style: TextStyle(
                    color: _neonCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Icon(
                Icons.cleaning_services_rounded,
                color: unused.isNotEmpty ? _neonGold : _neonGreen,
                size: 14,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (unused.isEmpty)
            Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  color: _neonGreen,
                  size: 14,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '100% feature engagement! All registered features have active usage logs.'
                        .tr(),
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'The following features have recorded 0 events and can be pruned or prioritized for retention campaigns:'
                      .tr(),
                  style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: unused
                      .map(
                        (f) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _neonPink.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _neonPink.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Text(
                            f,
                            style: const TextStyle(
                              color: _neonPink,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
