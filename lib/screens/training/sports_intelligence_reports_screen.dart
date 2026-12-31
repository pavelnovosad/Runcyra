import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import '../../services/haptic_service.dart';
import '../../services/training/training_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../services/ai/ai_chat_service.dart';
import '../../widgets/three_d_progress_ring.dart';
import 'ai_coach_chat_screen.dart';
import '../../localization/app_strings.dart';

class SportsIntelligenceReportsScreen extends StatefulWidget {
  const SportsIntelligenceReportsScreen({super.key});

  @override
  State<SportsIntelligenceReportsScreen> createState() =>
      _SportsIntelligenceReportsScreenState();
}

class _SportsIntelligenceReportsScreenState
    extends State<SportsIntelligenceReportsScreen>
    with SingleTickerProviderStateMixin {
  final TrainingService _trainingService = TrainingService();
  final AiChatService _chatService = AiChatService();
  bool _isLoading = true;
  SportsIntelligenceAnalysis? _analysis;
  String _storyText = '';
  late TabController _tabController;
  bool _showDrivers = false;

  // Design Aesthetics
  static const Color _neonGreen = Color(0xFF00FF88);
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonPink = Color(0xFFFF2A85);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final analysisFuture = _trainingService.analyzeSportsIntelligence();
      // The narrative section is tied to the signed-in athlete; without an
      // account there is no story to fetch, and asking for a demo user's one
      // would put someone else's training in this athlete's report.
      final storyFuture = () async {
        final userId = await AiChatService.resolveUserId();
        if (userId == null) return '';
        try {
          final storyResponse = await _chatService.getAthleteStory(userId);
          return storyResponse.story;
        } on AiConsentRequiredException {
          return '';
        } catch (e) {
          debugPrint('Chyba pri nacitani Athlete Story: $e');
          return '';
        }
      }();

      final analysis = await analysisFuture;
      final story = await storyFuture;

      if (mounted) {
        setState(() {
          _analysis = analysis;
          _storyText = story;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'Error loading analysis: {error}'.trWith({'error': '$e'}),
            backgroundColor: _neonPink,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      routeTitle: 'Intelligence Reports',
      body: SafeArea(
        child: _isLoading
            ? Center(
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    color: AppTheme.accessibleBlue,
                    semanticsLabel: 'Loading'.tr(),
                  ),
                ),
              )
            : _analysis == null
            ? Center(
                child: Text(
                  'Data not available.'.tr(),
                  style: const TextStyle(color: AppTheme.shellText),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Back'.tr(),
                          icon: const Icon(
                            Icons.arrow_back_ios_new,
                            color: AppTheme.shellText,
                            size: 20,
                          ),
                          onPressed: () {
                            HapticService.selection();
                            Navigator.of(context).pop();
                          },
                        ),
                        const SizedBox(width: 8),
                        Semantics(
                          header: true,
                          headingLevel: 1,
                          child: Text(
                            'Sports Intelligence'.tr(),
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Section 1: Next-day Readiness Predictor
                    _buildReadinessCard(),
                    const SizedBox(height: 16),

                    // Section 2: ACWR & Overload Gauge
                    _buildAcwrCard(),
                    const SizedBox(height: 16),

                    // Section 3: Stagnation Monitor
                    _buildStagnationCard(),
                    const SizedBox(height: 16),

                    // Section 4: Weekly & Monthly Reports Text
                    _buildReportsTextCard(),
                    const SizedBox(height: 16),

                    // Section 5: Chat with Coach CTA
                    _buildChatCtaButton(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildReadinessCard() {
    final score = _analysis!.nextDayReadiness;
    Color scoreColor = _neonGreen;
    if (score < 55) {
      scoreColor = _neonPink;
    } else if (score < 75) {
      scoreColor = _neonGold;
    }

    return CyraCard(
      tone: CyraCardTone.dark,
      elevation: CyraElevation.e2,
      glow: scoreColor.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              'NEXT-DAY READINESS (PREDICTOR)'.tr(),
              style: const TextStyle(
                color: _neonCyan,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // Radial Gauge
              ThreeDProgressRing(
                progress: score / 100,
                size: 100,
                strokeWidth: 8,
                accentColor: scoreColor,
                showTicks: true,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            score.toStringAsFixed(0),
                            style: AppType.metricLarge(color: _textWhite)
                                .copyWith(
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 4, left: 1),
                            child: Text(
                              '%',
                              style: TextStyle(
                                color: scoreColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),
              // Description
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      score >= 82
                          ? 'Ready for load'.tr()
                          : score >= 68
                          ? 'Slightly fatigued'.tr()
                          : score >= 55
                          ? 'Caution needed'.tr()
                          : 'Rest required'.tr(),
                      style: TextStyle(
                        color: scoreColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Prediction factors in HRV, sleep debt, training load (ACWR), and muscle fatigue (RPE).'
                          .tr(context),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Drivers Dropdown
          CyraFocusableTap(
            useMaterialInk: true,
            expand: true,
            expanded: _showDrivers,
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              HapticService.selection();
              setState(() {
                _showDrivers = !_showDrivers;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Show calculation factors ({count})'.trWith({
                      'count': _analysis!.readinessDrivers.length.toString(),
                    }),
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  Icon(
                    _showDrivers
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: _neonCyan,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
          if (_showDrivers) ...[
            const SizedBox(height: 12),
            Column(
              children: _analysis!.readinessDrivers.map((driver) {
                final isNegative = driver.startsWith('-');
                final isPositive = driver.startsWith('+');
                Color iconColor = _textMuted;
                IconData iconData = Icons.info_outline;
                if (isNegative) {
                  iconColor = _neonPink;
                  iconData = Icons.trending_down;
                } else if (isPositive) {
                  iconColor = _neonGreen;
                  iconData = Icons.trending_up;
                }

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    children: [
                      Icon(iconData, color: iconColor, size: 14),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          driver,
                          style: const TextStyle(
                            color: _textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAcwrCard() {
    final acwr = _analysis!.acwr;
    final isOverloaded = _analysis!.isOverloaded;
    final status = _analysis!.overloadStatusLabel;
    // The analysis reports this label when there is not enough history for the
    // ratio to mean anything; a 0.00 shown in "under-training" blue would read
    // as a verdict instead of a gap in the data.
    final hasRatio = status != 'Not enough data';

    Color acwrColor = _neonGreen;
    if (!hasRatio) {
      acwrColor = _textMuted;
    } else if (acwr > 1.5) {
      acwrColor = _neonPink;
    } else if (acwr > 1.3) {
      acwrColor = _neonGold;
    } else if (acwr < 0.8) {
      acwrColor = _neonCyan;
    }

    return CyraCard(
      tone: CyraCardTone.dark,
      elevation: CyraElevation.e2,
      glow: acwrColor.withValues(alpha: 0.10),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SemanticHeading(
                level: 2,
                child: Text(
                  'LOAD RATIO (ACWR)'.tr(),
                  style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              CyraBadge(
                label: (hasRatio ? status : 'NOT ENOUGH DATA YET'.tr())
                    .toUpperCase(),
                accent: acwrColor,
                variant: CyraBadgeVariant.subtle,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Load ratio (ACWR)'.tr(context),
                    style: const TextStyle(color: _textMuted, fontSize: 10),
                  ),
                  Text(
                    hasRatio ? acwr.toStringAsFixed(2) : '—',
                    style: AppType.metricMedium(
                      color: Colors.white,
                    ).copyWith(fontFeatures: [ui.FontFeature.tabularFigures()]),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Acute / Chronic Load'.tr(),
                    style: TextStyle(color: _textMuted, fontSize: 10),
                  ),
                  Text(
                    '${_analysis!.acuteLoad.toStringAsFixed(0)} / ${_analysis!.chronicLoad.toStringAsFixed(0)} TSS',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          // ACWR Slider Gauge Indicator
          _buildAcwrProgressTrack(acwr),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '0.8 (Undertrained)'.tr(),
                style: TextStyle(color: _textMuted, fontSize: 8),
              ),
              Text(
                '1.3 (Sweet Spot)'.tr(),
                style: TextStyle(color: _textMuted, fontSize: 8),
              ),
              Text(
                '1.5 (Danger)'.tr(),
                style: TextStyle(color: _textMuted, fontSize: 8),
              ),
            ],
          ),
          if (isOverloaded) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _neonPink.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _neonPink.withValues(alpha: 0.15)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: _neonPink,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Weekly load rose more than 50% above the monthly average. Reduce volume.'
                          .tr(context),
                      style: const TextStyle(color: _neonPink, fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAcwrProgressTrack(double acwr) {
    // Normalised position on a track between 0.0 and 2.0 ACWR
    final double progress = (acwr / 2.0).clamp(0.0, 1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double trackWidth = constraints.maxWidth;
        final double blipPosition = progress * trackWidth;

        return Stack(
          alignment: Alignment.centerLeft,
          children: [
            // Track Gradient (Blue -> Green -> Orange -> Red)
            Container(
              height: 8,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF38BDF8), // Undertrained
                    Color(0xFF10B981), // Sweet Spot
                    Color(0xFFF59E0B), // Overreach
                    Color(0xFFEF4444), // Overloaded
                  ],
                  stops: [0.35, 0.55, 0.70, 0.85],
                ),
              ),
            ),
            // Blip Pointer
            Transform.translate(
              offset: Offset(blipPosition - 6, 0),
              child: Container(
                width: 12,
                height: 12,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black45,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStagnationCard() {
    final isStagnating = _analysis!.isStagnating;

    return CyraCard(
      tone: CyraCardTone.dark,
      elevation: CyraElevation.e2,
      glow: (isStagnating ? _neonGold : _neonGreen).withValues(alpha: 0.08),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SemanticHeading(
            level: 2,
            child: Text(
              'ADAPTACE & MONITOR STAGNACE'.tr(),
              style: const TextStyle(
                color: _neonCyan,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(
                isStagnating
                    ? Icons.pause_circle_filled_rounded
                    : Icons.offline_bolt_rounded,
                color: isStagnating ? _neonGold : _neonGreen,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isStagnating
                          ? 'WARNING: Stagnation detected'.tr(context)
                          : 'Effective training progression'.tr(context),
                      style: TextStyle(
                        color: isStagnating ? _neonGold : _neonGreen,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isStagnating
                          ? 'Performance over the last 21 days is not scaling with load.'
                                .tr(context)
                          : 'Your body is responding to load with healthy supercompensation.'
                                .tr(context),
                      style: const TextStyle(color: _textMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
            ),
            child: Text(
              _analysis!.stagnationReason,
              style: const TextStyle(
                color: _textMuted,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportsTextCard() {
    return CyraCard(
      tone: CyraCardTone.dark,
      elevation: CyraElevation.e2,
      padding: const EdgeInsets.all(6),
      child: Column(
        children: [
          // Segmented Tabs Header
          Container(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: TabBar(
              controller: _tabController,
              onTap: (_) => HapticService.selection(),
              indicatorColor: _neonCyan,
              labelColor: Colors.white,
              unselectedLabelColor: _textMuted,
              labelStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
              tabs: [
                Tab(text: 'MICROCYCLE STORY'.tr()),
                Tab(text: 'WEEKLY AI REPORT'.tr()),
                Tab(text: 'MONTHLY SUMMARY'.tr()),
              ],
            ),
          ),
          // Tab Content
          Container(
            height: 250,
            padding: const EdgeInsets.all(16.0),
            child: TabBarView(
              controller: _tabController,
              children: [
                SingleChildScrollView(
                  child: Text(
                    _storyText.isNotEmpty
                        ? _storyText
                        : 'Loading your microcycle story...'.tr(context),
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  child: Text(
                    _analysis!.weeklySummaryReport,
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 12,
                      height: 1.5,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                SingleChildScrollView(
                  child: Text(
                    _analysis!.monthlySummaryReport,
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 12,
                      height: 1.5,
                      fontFamily: 'monospace',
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

  Widget _buildChatCtaButton() {
    return CyraButton(
      label: 'START CHAT WITH AI COACH'.tr(),
      icon: Icons.forum_rounded,
      accent: _neonCyan,
      expand: true,
      onPressed: () {
        HapticService.selection();
        Navigator.of(context).push(
          cyraPageRoute(
            routeName: '/ai_coach_chat_screen',
            title: 'AI Coach Chat',
            builder: (context) => const AiCoachChatScreen(),
          ),
        );
      },
    );
  }
}
