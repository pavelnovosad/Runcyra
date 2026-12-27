import '../../widgets/common/apple_metric_score_card.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/glucose_command_models.dart';
import '../../services/haptic_service.dart';
import '../../services/nutrition/glucose_command_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../localization/app_strings.dart';

class GlucoseCommandCenterScreen extends StatefulWidget {
  const GlucoseCommandCenterScreen({super.key});

  @override
  State<GlucoseCommandCenterScreen> createState() =>
      _GlucoseCommandCenterScreenState();
}

class _GlucoseCommandCenterScreenState
    extends State<GlucoseCommandCenterScreen> {
  final GlucoseCommandService _service = GlucoseCommandService();

  GlucoseCommandSnapshot? _snapshot;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    final snapshot = await _service.build(forceRefresh: forceRefresh);
    if (!mounted) {
      return;
    }
    setState(() {
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final accent = _accentFor(snapshot?.stabilityScore ?? 0);

    return AppSectionScaffold(
      variant: AppBackgroundVariant.nutrition,
      onRefresh: () => _load(forceRefresh: true),
      body: SafeArea(
        child: _isLoading
            ? const CyraSkeletonList(count: 6)
            : RefreshIndicator(
                onRefresh: () => _load(forceRefresh: true),
                child: ListView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  children: [
                    _buildTopBar(),
                    const SizedBox(height: 16),
                    if (snapshot != null) ...[
                      _buildHero(snapshot, accent),
                      const SizedBox(height: 18),
                      _buildQuickActions(),
                      const SizedBox(height: 18),
                      _buildCgmLayer(snapshot),
                      const SizedBox(height: 18),
                      _buildMetrics(snapshot),
                      const SizedBox(height: 18),
                      _buildMealImpacts(snapshot),
                      const SizedBox(height: 18),
                      _buildActionBoard(snapshot),
                      const SizedBox(height: 18),
                      _buildRecentChecks(snapshot),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        _ghostButton(
          icon: Icons.arrow_back_rounded,
          label: 'Back'.tr(),
          onTap: () => Navigator.of(context).pop(),
        ),
        const Spacer(),
        Flexible(
          child: Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              'Glucose & Glycemic Response'.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.shellText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const Spacer(),
        CyraRefreshButton(
          onRefresh: () => _load(forceRefresh: true),
          visualSize: 36,
        ),
      ],
    );
  }

  Widget _buildHero(GlucoseCommandSnapshot snapshot, Color accent) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF131A29).withValues(alpha: 0.85),
            const Color(0xFF0C101D).withValues(alpha: 0.95),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: accent.withValues(alpha: 0.05),
            blurRadius: 20,
            spreadRadius: -2,
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Glykémie & stabilita',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  snapshot.stabilitySummary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.68),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _infoChip(
                      icon: Icons.monitor_heart_rounded,
                      label: '${snapshot.checkpointsToday} ${'měření dnes'}',
                    ),
                    _infoChip(
                      icon: Icons.verified_rounded,
                      label:
                          '${snapshot.signalTrustScore}/100 ${'spolehlivost'.tr()}',
                    ),
                    _infoChip(
                      icon: Icons.sensors_rounded,
                      label: snapshot.cgmConnection == null
                          ? 'CGM offline'
                          : '${snapshot.cgmTrustScore}/100 CGM trust',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          _scoreOrb(snapshot.stabilityScore, snapshot.stabilityLabel, accent),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _actionTile(
          icon: Icons.wb_sunny_rounded,
          title: 'Add fasting check',
          subtitle: 'Morning baseline checkpoint',
          color: const Color(0xFF14B8A6),
          onTap: () => _addCheck(GlucoseTemplateKind.fastingCheck),
        ),
        _actionTile(
          icon: Icons.lunch_dining_rounded,
          title: 'Add post-meal check',
          subtitle: 'One-hour spot check after carbs',
          color: const Color(0xFFF97316),
          onTap: () => _addCheck(GlucoseTemplateKind.postMealCheck),
        ),
        _actionTile(
          icon: Icons.waves_rounded,
          title: 'Add steady-day check',
          subtitle: 'Mid-day calm control marker',
          color: const Color(0xFF38BDF8),
          onTap: () => _addCheck(GlucoseTemplateKind.steadyDay),
        ),
        _actionTile(
          icon: Icons.edit_note_rounded,
          title: 'Add manual check',
          subtitle: 'Enter exact mg/dL reading',
          color: const Color(0xFFA855F7),
          onTap: _openManualCheckDialog,
        ),
        _actionTile(
          icon: Icons.sensors_rounded,
          title: 'Connect CGM',
          subtitle: 'Turn glucose into live telemetry',
          color: const Color(0xFF6366F1),
          onTap: _openCgmSheet,
        ),
      ],
    );
  }

  Widget _buildCgmLayer(GlucoseCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'CGM signal layer',
          'This is the added-value jump: the app shows when glucose is being inferred from meal logic and when it is backed by a live continuous sensor stream.',
        ),
        const SizedBox(height: 12),
        if (snapshot.cgmConnection != null)
          CyraCard(
            radius: 24,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        snapshot.cgmConnection!.provider.label,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${snapshot.cgmConnection!.sensorLabel} · connected ${DateFormat('d MMM, HH:mm').format(snapshot.cgmConnection!.connectedAt)}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _disconnectCgm,
                  child: Text('Disconnect'.tr()),
                ),
              ],
            ),
          ),
        ...snapshot.cgmCards.map(
          (card) => CyraCard(
            radius: 24,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        card.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    Text(
                      card.primaryValue,
                      style: TextStyle(
                        color: card.accent,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  card.secondaryValue,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.62),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  card.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMetrics(GlucoseCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Glucose operating signals',
          'This layer is better than a raw CGM clone because it translates readings and meals into usable decisions about stability, trust, and crash risk.',
        ),
        const SizedBox(height: 12),
        ...snapshot.metrics.map(
          (metric) => CyraCard(
            radius: 24,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            glow: metric.accent.withValues(alpha: 0.12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      metric.label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      metric.status,
                      style: TextStyle(
                        color: metric.accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      metric.value,
                      style: AppType.metricLarge().copyWith(
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    if (metric.unit.isNotEmpty) ...[
                      const SizedBox(width: 5),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          metric.unit,
                          style: AppType.metricSmall(color: metric.accent),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: metric.progress.clamp(0.0, 1.0),
                    minHeight: 8,
                    color: metric.accent,
                    backgroundColor: Colors.white.withValues(alpha: 0.10),
                    semanticsLabel: metric.label,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  metric.summary,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMealImpacts(GlucoseCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Meal impact decoding',
          'This is the real upgrade: the app interprets your logged meals as likely glucose behavior instead of making you reverse-engineer a line chart yourself.',
        ),
        const SizedBox(height: 12),
        if (snapshot.mealImpacts.isEmpty)
          _emptyState(
            'No meals decoded yet',
            'Log meals in Nutrition Command and this board will immediately score likely stability, fast rises, and crash risk.',
          )
        else
          ...snapshot.mealImpacts.map(
            (impact) => CyraCard(
              radius: 24,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              glow: impact.accent.withValues(alpha: 0.1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          impact.title,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      Text(
                        impact.timeLabel,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    impact.impactLabel,
                    style: TextStyle(
                      color: impact.accent,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    impact.summary,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.72),
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildActionBoard(GlucoseCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Action board',
          'A better product does not just score the day. It tells you what lever to pull next to smooth the signal.',
        ),
        const SizedBox(height: 12),
        ...snapshot.actionCards.map(
          (card) => CyraCard(
            radius: 22,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            glow: card.accent.withValues(alpha: 0.1),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: card.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    card.positive
                        ? Icons.north_east_rounded
                        : Icons.warning_amber_rounded,
                    color: card.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        card.summary,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.78),
                          height: 1.45,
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

  Widget _buildRecentChecks(GlucoseCommandSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Recent checkpoints',
          'Spot checks stay visible as context, not isolated numbers. That means your day starts to build a glucose memory.',
        ),
        const SizedBox(height: 12),
        if (snapshot.recentCheckpoints.isEmpty)
          _emptyState(
            'No checkpoints stored yet',
            'Add one of the quick checks above and this board will start building a real glucose history.',
          )
        else
          ...snapshot.recentCheckpoints.map(
            (item) => CyraCard(
              radius: 24,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.contextLabel,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${DateFormat('d MMM, HH:mm').format(item.timestamp)} • ${item.note}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Colors.white.withValues(alpha: 0.64),
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: _accentForReading(
                        item.mgDl,
                      ).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${item.mgDl} mg/dL',
                      style: TextStyle(
                        color: _accentForReading(item.mgDl),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _addCheck(GlucoseTemplateKind kind) async {
    await _service.addTemplateCheckpoint(kind);
    await _load();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Glucose checkpoint added'.tr())));
  }

  Future<void> _openManualCheckDialog() async {
    final TextEditingController valueController = TextEditingController();
    final TextEditingController labelController = TextEditingController(
      text: 'Manual spot check',
    );
    final TextEditingController noteController = TextEditingController();
    final FocusNode valueFocus = FocusNode();
    String? readingError;

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) => AlertDialog(
              backgroundColor: const Color(0xF20F172A),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
              ),
              title: Text(
                'Log Glucose Value'.tr(dialogContext),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: valueController,
                      focusNode: valueFocus,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(
                        color: Colors.white,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                      onChanged: (_) {
                        if (readingError != null) {
                          setDialogState(() => readingError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Glucose Reading (mg/dL)'.tr(dialogContext),
                        labelStyle: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                        hintText: 'e.g. 98',
                        hintStyle: TextStyle(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                        errorText: readingError,
                        errorMaxLines: 2,
                        errorStyle: const TextStyle(color: Color(0xFFFCA5A5)),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.06),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFF6366F1),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: labelController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Context / Label'.tr(dialogContext),
                        labelStyle: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                        hintText: 'e.g. Pre-workout, Fasting',
                        hintStyle: TextStyle(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.06),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFF6366F1),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: noteController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Notes'.tr(dialogContext),
                        labelStyle: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                        hintText: 'Any extra context...',
                        hintStyle: TextStyle(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.06),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFF6366F1),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                CyraButton(
                  label: 'Cancel'.tr(dialogContext),
                  variant: CyraButtonVariant.ghost,
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
                CyraButton(
                  label: 'Save'.tr(dialogContext),
                  variant: CyraButtonVariant.primary,
                  accent: const Color(0xFF6366F1),
                  onPressed: () async {
                    final int? mgDl = int.tryParse(valueController.text.trim());
                    if (mgDl == null || mgDl < 40 || mgDl > 400) {
                      setDialogState(() {
                        readingError =
                            'Enter a whole number between 40 and 400 mg/dL.'.tr(
                              dialogContext,
                            );
                      });
                      valueFocus.requestFocus();
                      return;
                    }
                    final navigator = Navigator.of(dialogContext);
                    final messenger = ScaffoldMessenger.of(dialogContext);

                    await _service.addCustomCheckpoint(
                      mgDl: mgDl,
                      contextLabel: labelController.text.trim().isEmpty
                          ? 'Manual spot check'
                          : labelController.text.trim(),
                      note: noteController.text.trim(),
                    );

                    navigator.pop();
                    await _load();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text('Manual glucose checkpoint added'.tr()),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      );
    } finally {
      valueController.dispose();
      labelController.dispose();
      noteController.dispose();
      valueFocus.dispose();
    }
  }

  Future<void> _disconnectCgm() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Disconnect CGM?'.tr(dialogContext)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel'.tr(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFB91C1C),
            ),
            child: Text('Disconnect'.tr(dialogContext)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _service.disconnectCgm();
    await _load();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('CGM disconnected'.tr())));
  }

  Future<void> _openCgmSheet() async {
    await showCyraModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xF20F172A),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        'Connect CGM layer'.tr(),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Choose a sensor path. This app uses CGM as a trust multiplier for meal decoding, not just as another raw graph.'
                          .tr(),
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    ...CgmProvider.values.map(
                      (provider) => CyraCard(
                        radius: 18,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        elevation: CyraElevation.e1,
                        onTap: () async {
                          HapticService.success();
                          final navigator = Navigator.of(context);
                          await _service.connectCgm(provider);
                          if (!mounted) {
                            return;
                          }
                          navigator.pop();
                          await _load();
                        },
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF6366F1,
                                ).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.sensors_rounded,
                                color: Color(0xFF6366F1),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    provider.label,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _providerSubtitle(provider),
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.64,
                                      ),
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white38,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _sectionHeader(String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          headingLevel: 2,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.68),
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _ghostButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.shellSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF64748B)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: AppTheme.shellText, size: 18),
              const SizedBox(width: 8),
              Text(
                label.tr(),
                style: const TextStyle(
                  color: AppTheme.shellText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.88), size: 16),
          const SizedBox(width: 8),
          Text(
            label.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontWeight: FontWeight.w700,
              fontSize: 12,
              fontFeatures: const <ui.FontFeature>[
                ui.FontFeature.tabularFigures(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 220,
      child: CyraCard(
        radius: 24,
        elevation: CyraElevation.e1,
        glow: color.withValues(alpha: 0.18),
        padding: const EdgeInsets.all(16),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 12),
            Text(
              title.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle.tr(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(String title, String body) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.7),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _scoreOrb(int score, String label, Color accent) {
    return AppleScoreOrb(score: score, label: label, accent: accent, size: 118);
  }

  Color _accentFor(int score) {
    if (score >= 80) {
      return const Color(0xFF22C55E);
    }
    if (score >= 62) {
      return const Color(0xFF14B8A6);
    }
    return const Color(0xFFF97316);
  }

  Color _accentForReading(int mgDl) {
    if (mgDl <= 100) {
      return const Color(0xFF22C55E);
    }
    if (mgDl <= 120) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }

  String _providerSubtitle(CgmProvider provider) {
    switch (provider) {
      case CgmProvider.dexcom:
        return 'Best for high-frequency live trust and fast drift visibility.';
      case CgmProvider.libre:
        return 'Strong all-day continuity with stable wear support.';
      case CgmProvider.stelo:
        return 'Lightweight metabolic tracking path with simple setup.';
      case CgmProvider.lingo:
        return 'Lifestyle-forward CGM lane for response and routine insight.';
    }
  }
}
