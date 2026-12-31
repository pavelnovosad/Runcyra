import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../utils/safe_url_launcher.dart';

import '../localization/app_strings.dart';
import '../models/top_list_entry.dart';
import '../services/haptic_service.dart';
import '../widgets/app_cinematic_background.dart';
import '../widgets/cyra/cyra.dart';

class AthleteSpotlightScreen extends StatefulWidget {
  const AthleteSpotlightScreen({super.key, required this.entry});

  final TopListEntry entry;

  @override
  State<AthleteSpotlightScreen> createState() => _AthleteSpotlightScreenState();
}

class _AthleteSpotlightScreenState extends State<AthleteSpotlightScreen> {
  static const String _followedAthletesKey = 'athletics_followed_athletes_v1';
  final GlobalKey _shareCardKey = GlobalKey();
  bool _isFollowed = false;
  bool _isLoadingFollowState = true;
  bool _isSharingCard = false;

  TopListEntry get entry => widget.entry;

  @override
  void initState() {
    super.initState();
    _loadFollowState();
  }

  Future<void> _loadFollowState() async {
    final prefs = await SharedPreferences.getInstance();
    final followed = prefs.getStringList(_followedAthletesKey) ?? <String>[];
    if (!mounted) return;
    setState(() {
      _isFollowed = followed.contains(entry.athleteId);
      _isLoadingFollowState = false;
    });
  }

  Future<void> _toggleFollow() async {
    final prefs = await SharedPreferences.getInstance();
    final followed = (prefs.getStringList(_followedAthletesKey) ?? <String>[])
        .toSet();

    if (_isFollowed) {
      HapticService.light();
      followed.remove(entry.athleteId);
    } else {
      HapticService.selection();
      followed.add(entry.athleteId);
    }

    await prefs.setStringList(_followedAthletesKey, followed.toList()..sort());
    if (!mounted) return;
    setState(() {
      _isFollowed = !_isFollowed;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isFollowed
              ? 'Added to followed athletes'.tr(context)
              : 'Removed from followed athletes'.tr(context),
        ),
      ),
    );
  }

  Future<void> _openWorldAthleticsProfile() async {
    HapticService.selection();
    await SafeUrlLauncher.launch(
      'https://worldathletics.org/athletes/_/${Uri.encodeComponent(entry.athleteId)}',
    );
  }

  void _openAthleteCardStudio() {
    HapticService.selection();
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Athlete Card'.tr(context),
      isScrollControlled: true,
      enableVerticalScroll: true,
      backgroundColor: const Color(0xFF06101D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          'Karta atleta'.tr(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close'.tr(context),
                      onPressed: () {
                        HapticService.selection();
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                Text(
                  'Share a clean spotlight card so athletics feels like a story worth passing on, not only browsing.'
                      .tr(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: RepaintBoundary(
                    key: _shareCardKey,
                    child: _AthleteSpotlightShareCard(entry: entry),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isSharingCard ? null : _shareAthleteCard,
                    icon: _isSharingCard
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: Semantics(
                              liveRegion: true,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: 'Loading'.tr(),
                              ),
                            ),
                          )
                        : const Icon(Icons.ios_share_rounded),
                    label: Text(
                      _isSharingCard
                          ? 'Preparing...'.tr(context)
                          : 'Share athlete card'.tr(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _shareAthleteCard() async {
    if (_isSharingCard) return;

    HapticService.selection();
    setState(() {
      _isSharingCard = true;
    });

    try {
      final bytes = await _captureBoundaryBytes(_shareCardKey);
      final fileName = _athleteCardFileName();
      final result = await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile.fromData(bytes, mimeType: 'image/png', name: fileName),
          ],
          fileNameOverrides: <String>[fileName],
          subject: '${entry.athleteName} spotlight',
          text:
              '${entry.athleteName} is currently ranked #${entry.rank} in ${entry.discipline} with ${entry.mark} from ${entry.venue}.',
          sharePositionOrigin: _sharePositionOrigin(),
        ),
      );

      if (!mounted) return;
      if (result.status == ShareResultStatus.dismissed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Athlete card sharing was dismissed.'.tr())),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Athlete card export failed: {error}'.trWith({'error': error}),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSharingCard = false;
        });
      }
    }
  }

  Future<Uint8List> _captureBoundaryBytes(GlobalKey boundaryKey) async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      throw Exception('Share card is not ready yet.');
    }

    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      throw Exception('PNG rendering failed.');
    }
    return data.buffer.asUint8List();
  }

  Rect? _sharePositionOrigin() {
    if (kIsWeb) return null;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  String _athleteCardFileName() {
    final date = DateFormat('yyyyMMdd').format(DateTime.now());
    final name = entry.athleteName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    final base = name.isEmpty ? 'athlete' : name;
    return '$base-spotlight-card-$date.png';
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentForDiscipline(entry.discipline);
    final age = _ageOnDate(entry.dob, entry.date);
    final storyline = _storyline(entry);

    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: AppTheme.shellText,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: const AppTopChromeVeil(),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              onPressed: _openAthleteCardStudio,
              icon: const Icon(Icons.ios_share_rounded),
              tooltip: 'Share athlete card'.tr(context),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Semantics(
              toggled: _isFollowed,
              child: TextButton.icon(
                onPressed: _isLoadingFollowState ? null : _toggleFollow,
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.shellText,
                  backgroundColor: AppTheme.shellSurface,
                  side: const BorderSide(color: AppTheme.shellBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ).withFocusRingSide(focusedWidth: 2.0),
                icon: Icon(
                  _isFollowed
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 18,
                ),
                label: Text(_isFollowed ? 'Sleduji'.tr() : 'Sledovat'.tr()),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: CyraFocusVisibilityScope(
          topObscuredHeight: MediaQuery.paddingOf(context).top + kToolbarHeight,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + kToolbarHeight + 12,
              16,
              32,
            ),
            children: [
              CyraCard(
                elevation: CyraElevation.e2,
                glow: accent.withValues(alpha: 0.16),
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        CyraBadge(
                          label: entry.discipline.toUpperCase(),
                          accent: accent,
                          variant: CyraBadgeVariant.glow,
                        ),
                        CyraBadge(
                          label: entry.countryCode.toUpperCase(),
                          accent: AppTheme.cyanAccent,
                          variant: CyraBadgeVariant.subtle,
                        ),
                        CyraBadge(
                          label: entry.year,
                          accent: AppTheme.shellMuted,
                          variant: CyraBadgeVariant.subtle,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Semantics(
                      header: true,
                      headingLevel: 1,
                      child: Text(
                        entry.athleteName,
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          height: 1.05,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${entry.mark} • ${entry.venue} • ${DateFormat('d MMM yyyy').format(entry.date)}',
                      style: TextStyle(
                        color: AppTheme.shellText.withValues(alpha: 0.78),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (entry.wind != null &&
                        entry.wind!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Wind {wind}'.trWith({'wind': entry.wind}),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      storyline,
                      style: TextStyle(
                        color: AppTheme.shellText.withValues(alpha: 0.88),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _metricCard(
                      title: 'Rank',
                      value: '#${entry.rank}',
                      accent: accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _metricCard(
                      title: 'Mark',
                      value: entry.mark,
                      accent: AppTheme.cyanAccent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _metricCard(
                      title: 'Age',
                      value: age == null ? '--' : '$age',
                      accent: AppTheme.goldAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _metricCard(
                      title: 'Environment',
                      value: entry.environment.toUpperCase(),
                      accent: AppTheme.greenAccent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              CyraCard(
                elevation: CyraElevation.e1,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Why this profile matters'.tr(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.shellText,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _bullet(
                      'This athlete is currently shaping the ${entry.discipline} story in your selected top-list lane.',
                    ),
                    _bullet(
                      'Following them turns athletics browsing into a recurring watchlist instead of one-off leaderboard checking.',
                    ),
                    _bullet(
                      'Their next notable result can become a future trigger for personalized editorial or rivalry surfaces.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              CyraButton(
                onPressed: _openAthleteCardStudio,
                icon: Icons.ios_share_rounded,
                label: 'Share athlete card'.tr(),
                variant: CyraButtonVariant.primary,
                accent: AppTheme.cyanAccent,
                expand: true,
              ),
              const SizedBox(height: 12),
              CyraButton(
                onPressed: _openWorldAthleticsProfile,
                icon: Icons.open_in_new_rounded,
                label: 'Open World Athletics profile'.tr(),
                variant: CyraButtonVariant.ghost,
                expand: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _storyline(TopListEntry entry) {
    final age = _ageOnDate(entry.dob, entry.date);
    final ageLine = age == null ? '' : ' At $age,';
    return '$ageLine ${entry.athleteName} is carrying a #${entry.rank} mark of ${entry.mark} in ${entry.discipline}, delivered in ${entry.venue}. This is the kind of profile that makes the athletics section feel alive and worth checking again.';
  }

  int? _ageOnDate(DateTime? dob, DateTime reference) {
    if (dob == null) return null;
    var age = reference.year - dob.year;
    final hadBirthday =
        reference.month > dob.month ||
        (reference.month == dob.month && reference.day >= dob.day);
    if (!hadBirthday) {
      age -= 1;
    }
    return age;
  }

  Color _accentForDiscipline(String discipline) {
    final lower = discipline.toLowerCase();
    if (lower.contains('jump')) return AppTheme.purpleAccent;
    if (lower.contains('throw')) return AppTheme.orangeAccent;
    if (lower.contains('hurdles')) return AppTheme.cyanAccent;
    if (lower.contains('800') ||
        lower.contains('1500') ||
        lower.contains('3000')) {
      return AppTheme.greenAccent;
    }
    return AppTheme.goldAccent;
  }

  Widget _metricCard({
    required String title,
    required String value,
    required Color accent,
  }) {
    return CyraCard(
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: AppType.eyebrow(color: AppTheme.shellMuted),
          ),
          const SizedBox(height: 6),
          Text(value, style: AppType.metricMedium(color: accent)),
        ],
      ),
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: AppTheme.cyanAccent,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.cyanAccent.withValues(alpha: 0.6),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AthleteSpotlightShareCard extends StatelessWidget {
  const _AthleteSpotlightShareCard({required this.entry});

  final TopListEntry entry;

  @override
  Widget build(BuildContext context) {
    final accent = _accentForDiscipline(entry.discipline);
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            accent.withValues(alpha: 0.40),
            const Color(0xFF08111F),
            const Color(0xFF040814),
          ],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 28,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.track_changes_rounded,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'RUNCYRA SPOTLIGHT'.tr(),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.athleteName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: accent.withValues(alpha: 0.40)),
                ),
                child: Column(
                  children: <Widget>[
                    Text(
                      '#${entry.rank}',
                      style: TextStyle(
                        color: accent,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      entry.discipline,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '${entry.mark} • ${entry.countryCode} • ${entry.venue}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: _AthleteShareMetric(
                  label: 'Date',
                  value: DateFormat('d MMM').format(entry.date),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AthleteShareMetric(label: 'Year', value: entry.year),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AthleteShareMetric(
                  label: 'Surface',
                  value: entry.environment.toUpperCase(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '{athlete} is one of the live names shaping the {discipline} story right now. This is exactly the kind of athletics signal worth tracking and sharing.'
                  .trWith({
                    'athlete': entry.athleteName,
                    'discipline': entry.discipline,
                  }),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.74),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _accentForDiscipline(String discipline) {
    final lower = discipline.toLowerCase();
    if (lower.contains('jump')) return const Color(0xFF8B5CF6);
    if (lower.contains('throw')) return const Color(0xFFF97316);
    if (lower.contains('hurdles')) return const Color(0xFF06B6D4);
    if (lower.contains('800') ||
        lower.contains('1500') ||
        lower.contains('3000')) {
      return const Color(0xFF22C55E);
    }
    return const Color(0xFF38BDF8);
  }
}

class _AthleteShareMetric extends StatelessWidget {
  const _AthleteShareMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
