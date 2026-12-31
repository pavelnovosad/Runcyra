import 'dart:math' as math;
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_selector_group.dart';

/// Flutter Diamond League Circuit Standings & Trophy Cup Screen.
class DiamondLeagueScreen extends StatefulWidget {
  const DiamondLeagueScreen({super.key});

  @override
  State<DiamondLeagueScreen> createState() => _DiamondLeagueScreenState();
}

class _MeetItem {
  _MeetItem({
    required this.city,
    required this.stadium,
    required this.date,
    required this.pts,
    required this.done,
    required this.prize,
    required this.finishPlace,
    this.isFinal = false,
  });

  final String city;
  final String stadium;
  final String date;
  int pts;
  bool done;
  String prize;
  String finishPlace;
  final bool isFinal;
}

class _RivalItem {
  _RivalItem({
    required this.name,
    required this.country,
    required this.points,
    required this.prizeMoney,
    this.isUser = false,
  });

  final String name;
  final String country;
  int points;
  int prizeMoney;
  final bool isUser;
}

class _DiamondLeagueScreenState extends State<DiamondLeagueScreen> {
  static const primaryCyan = AppTheme.accessibleCyan;
  static const goldAccent = AppTheme.accessibleAmber;
  static const successEmerald = Color(0xFF059669);
  static final RegExp _nonDigitRe = RegExp(r'[^0-9]');

  int _selectedTab = 0; // 0: Meets, 1: Standings

  late List<_MeetItem> _meets;
  late List<_RivalItem> _rivals;

  @override
  void initState() {
    super.initState();
    _meets = [
      _MeetItem(
        city: 'Doha',
        stadium: 'Qatar SC Stadium',
        date: 'May 10',
        pts: 8,
        done: true,
        prize: '\$10,000',
        finishPlace: '1st',
      ),
      _MeetItem(
        city: 'Eugene',
        stadium: 'Hayward Field',
        date: 'May 25',
        pts: 7,
        done: true,
        prize: '\$6,000',
        finishPlace: '2nd',
      ),
      _MeetItem(
        city: 'Oslo',
        stadium: 'Bislett Stadium',
        date: 'Jun 12',
        pts: 8,
        done: true,
        prize: '\$10,000',
        finishPlace: '1st',
      ),
      _MeetItem(
        city: 'Stockholm',
        stadium: 'Olympic Stadium',
        date: 'Jun 30',
        pts: 0,
        done: false,
        prize: '\$10,000',
        finishPlace: '-',
      ),
      _MeetItem(
        city: 'Monaco',
        stadium: 'Stade Louis II',
        date: 'Jul 12',
        pts: 0,
        done: false,
        prize: '\$10,000',
        finishPlace: '-',
      ),
      _MeetItem(
        city: 'Zurich',
        stadium: 'Letzigrund',
        date: 'Aug 28',
        pts: 0,
        done: false,
        prize: '\$10,000',
        finishPlace: '-',
      ),
      _MeetItem(
        city: 'Brussels (FINAL)',
        stadium: 'King Baudouin Stadium',
        date: 'Sep 13',
        pts: 0,
        done: false,
        prize: '\$30,000',
        finishPlace: '-',
        isFinal: true,
      ),
    ];

    _rivals = [
      _RivalItem(
        name: 'Noah Lyles',
        country: 'USA',
        points: 22,
        prizeMoney: 22000,
      ),
      _RivalItem(
        name: 'Letsile Tebogo',
        country: 'BOT',
        points: 19,
        prizeMoney: 18000,
      ),
      _RivalItem(
        name: 'Fred Kerley',
        country: 'USA',
        points: 15,
        prizeMoney: 14000,
      ),
      _RivalItem(
        name: 'Kenny Bednarek',
        country: 'USA',
        points: 13,
        prizeMoney: 11000,
      ),
      _RivalItem(
        name: 'Zharnel Hughes',
        country: 'GBR',
        points: 10,
        prizeMoney: 8000,
      ),
      _RivalItem(
        name: 'Akani Simbine',
        country: 'RSA',
        points: 9,
        prizeMoney: 7000,
      ),
      _RivalItem(
        name: 'Marcell Jacobs',
        country: 'ITA',
        points: 6,
        prizeMoney: 4000,
      ),
    ];
  }

  int get _totalPoints => _meets.fold(0, (acc, m) => acc + m.pts);

  int get _totalPrizeMoney {
    int total = 0;
    for (final m in _meets) {
      if (m.done) {
        final clean = m.prize.replaceAll(_nonDigitRe, '');
        total += int.tryParse(clean) ?? 0;
      }
    }
    return total;
  }

  bool get _isQualified => _totalPoints >= 14;

  List<_RivalItem> _getCombinedLeaderboard() {
    final list = List<_RivalItem>.from(_rivals);
    list.add(
      _RivalItem(
        name: 'You',
        country: 'WORLD',
        points: _totalPoints,
        prizeMoney: _totalPrizeMoney,
        isUser: true,
      ),
    );
    list.sort((a, b) {
      final cmp = b.points.compareTo(a.points);
      if (cmp != 0) return cmp;
      return b.prizeMoney.compareTo(a.prizeMoney);
    });
    return list;
  }

  void _simulateMeet(_MeetItem meet) {
    HapticService.medium();
    final random = math.Random();
    final roll = random.nextDouble();

    int awardedPts;
    String place;
    String prizeStr;

    if (meet.isFinal) {
      if (roll > 0.35) {
        place = '1st';
        awardedPts = 16;
        prizeStr = '\$30,000';
      } else if (roll > 0.15) {
        place = '2nd';
        awardedPts = 12;
        prizeStr = '\$12,000';
      } else {
        place = '3rd';
        awardedPts = 8;
        prizeStr = '\$7,000';
      }
    } else {
      if (roll > 0.30) {
        place = '1st';
        awardedPts = 8;
        prizeStr = '\$10,000';
      } else if (roll > 0.10) {
        place = '2nd';
        awardedPts = 7;
        prizeStr = '\$6,000';
      } else {
        place = '3rd';
        awardedPts = 6;
        prizeStr = '\$3,500';
      }
    }

    setState(() {
      meet.pts = awardedPts;
      meet.done = true;
      meet.finishPlace = place;
      meet.prize = prizeStr;
    });

    HapticService.success();

    if (meet.isFinal && place == '1st') {
      _showChampionDialog();
    }
  }

  void _showChampionDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        backgroundColor: AppTheme.shellSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppTheme.shellBorder, width: 1.0),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: goldAccent.withValues(alpha: 0.14),
              ),
              child: const Icon(
                Icons.emoji_events,
                color: goldAccent,
                size: 54,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Diamond League Champion'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Congratulations! You won the Diamond Trophy.'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.shellMuted, fontSize: 14),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () {
                HapticService.selection();
                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                foregroundColor: AppTheme.onSurfaceForBackground(
                  const Color(0xFFD97706),
                ),
                iconColor: AppTheme.onSurfaceForBackground(
                  const Color(0xFFD97706),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 12,
                ),
              ).withDualContrastFocus(),
              child: Text(
                'Dismiss'.tr(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openMeetDetails(_MeetItem meet) {
    HapticService.selection();
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: meet.city.trim().isNotEmpty
          ? meet.city.trim()
          : 'Meet details'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(22),
        decoration: const BoxDecoration(
          color: AppTheme.shellSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(color: AppTheme.shellBorder, width: 1.0),
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          meet.isFinal ? Icons.diamond : Icons.location_on,
                          color: meet.isFinal ? goldAccent : primaryCyan,
                          size: 26,
                        ),
                        const SizedBox(width: 10),
                        Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            meet.city,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.shellText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      meet.date,
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  meet.stadium,
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.shellBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.shellBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          Text(
                            'Prize Purse'.tr(),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            meet.prize,
                            style: const TextStyle(
                              color: goldAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          Text(
                            'Points Table'.tr(),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            meet.isFinal ? '16 / 12 / 8' : '8 / 7 / 6',
                            style: const TextStyle(
                              color: primaryCyan,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          Text(
                            'Current Event'.tr(),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            '100m Dash',
                            style: TextStyle(
                              color: AppTheme.shellText,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (meet.done)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: successEmerald.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: successEmerald.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        'Finish: {place} ({pts} pts, {prize})'.trWith({
                          'place': meet.finishPlace,
                          'pts': '${meet.pts}',
                          'prize': meet.prize,
                        }),
                        style: const TextStyle(
                          color: successEmerald,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: double.infinity,
                      minHeight: 48,
                    ),
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _simulateMeet(meet);
                      },
                      icon: const Icon(Icons.flash_on),
                      label: Text(
                        'Simulate Meet'.tr(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryCyan,
                        foregroundColor: AppTheme.onSurfaceForBackground(
                          primaryCyan,
                        ),
                        iconColor: AppTheme.onSurfaceForBackground(primaryCyan),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ).withDualContrastFocus(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final combinedStandings = _getCombinedLeaderboard();

    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      appBar: AppBar(
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'DIAMOND LEAGUE CIRCUIT'.tr(),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ),
        backgroundColor: AppTheme.shellBackground,
        foregroundColor: AppTheme.shellText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Trophy Banner Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20.0),
                    decoration: BoxDecoration(
                      color: AppTheme.shellSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: goldAccent.withValues(alpha: 0.35),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.emoji_events,
                          size: 54,
                          color: goldAccent,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DIAMOND TROPHY RACE'.tr(),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.shellText,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _isQualified
                                    ? 'QUALIFIED FOR BRUSSELS FINAL ({pts} PTS)'
                                          .trWith({'pts': '$_totalPoints'})
                                    : '{pts} pts needed to qualify'.trWith({
                                        'pts':
                                            '${math.max(0, 14 - _totalPoints)}',
                                      }),
                                style: TextStyle(
                                  color: _isQualified
                                      ? successEmerald
                                      : const Color(0xFFC2410C),
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${'Prize Money'.tr()}: \$$_totalPrizeMoney',
                                style: const TextStyle(
                                  color: AppTheme.shellMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Segmented Tabs: Meets / Standings
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.shellSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.shellBorder),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: CyraSelectorGroup.tabBar(
                      semanticLabel: 'Diamond League section'.tr(),
                      child: Row(
                        children: [
                          Expanded(
                            child: CyraFocusableTap(
                              selected: _selectedTab == 0,
                              onTap: () {
                                HapticService.selection();
                                setState(() => _selectedTab = 0);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: _selectedTab == 0
                                      ? primaryCyan.withValues(alpha: 0.12)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _selectedTab == 0
                                        ? primaryCyan.withValues(alpha: 0.5)
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'Meets'.tr(),
                                    style: TextStyle(
                                      color: _selectedTab == 0
                                          ? primaryCyan
                                          : AppTheme.shellMuted,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: CyraFocusableTap(
                              selected: _selectedTab == 1,
                              onTap: () {
                                HapticService.selection();
                                setState(() => _selectedTab = 1);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: _selectedTab == 1
                                      ? primaryCyan.withValues(alpha: 0.12)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _selectedTab == 1
                                        ? primaryCyan.withValues(alpha: 0.5)
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'Standings'.tr(),
                                    style: TextStyle(
                                      color: _selectedTab == 1
                                          ? primaryCyan
                                          : AppTheme.shellMuted,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  if (_selectedTab == 0) ...[
                    Text(
                      'SEASON MEETS'.tr(),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.shellText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ..._meets.map((m) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.shellSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: m.isFinal
                                ? goldAccent.withValues(alpha: 0.5)
                                : AppTheme.shellBorder,
                          ),
                        ),
                        child: ListTile(
                          onTap: () => _openMeetDetails(m),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          leading: CircleAvatar(
                            backgroundColor: m.isFinal
                                ? goldAccent.withValues(alpha: 0.12)
                                : primaryCyan.withValues(alpha: 0.12),
                            child: Icon(
                              m.isFinal ? Icons.diamond : Icons.location_on,
                              color: m.isFinal ? goldAccent : primaryCyan,
                            ),
                          ),
                          title: Text(
                            m.city,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.shellText,
                            ),
                          ),
                          subtitle: Text(
                            '${m.stadium} • ${m.date}',
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                          trailing: Text(
                            m.done ? '+${m.pts} PTS' : 'UPCOMING'.tr(),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: m.done
                                  ? successEmerald
                                  : AppTheme.shellMuted,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ] else ...[
                    Text(
                      'Standings'.tr(),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.shellText,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          if (_selectedTab != 0)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
              sliver: SliverList.builder(
                itemCount: combinedStandings.length,
                itemBuilder: (context, index) {
                  final athlete = combinedStandings[index];
                  final rank = index + 1;
                  final isQualifiedCutoff = rank <= 8;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: athlete.isUser
                          ? primaryCyan.withValues(alpha: 0.08)
                          : AppTheme.shellSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: athlete.isUser
                            ? primaryCyan.withValues(alpha: 0.5)
                            : AppTheme.shellBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 32,
                          child: Text(
                            '#$rank',
                            style: TextStyle(
                              color: athlete.isUser
                                  ? primaryCyan
                                  : rank <= 3
                                  ? goldAccent
                                  : AppTheme.shellMuted,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    athlete.name,
                                    style: TextStyle(
                                      color: athlete.isUser
                                          ? primaryCyan
                                          : AppTheme.shellText,
                                      fontWeight: athlete.isUser
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.shellBackground,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: AppTheme.shellBorder,
                                      ),
                                    ),
                                    child: Text(
                                      athlete.country,
                                      style: const TextStyle(
                                        color: AppTheme.shellMuted,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '\$${athlete.prizeMoney}',
                                style: const TextStyle(
                                  color: AppTheme.shellMuted,
                                  fontSize: 11,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isQualifiedCutoff
                                ? successEmerald.withValues(alpha: 0.12)
                                : AppTheme.shellBackground,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${athlete.points} PTS',
                            style: TextStyle(
                              color: isQualifiedCutoff
                                  ? successEmerald
                                  : AppTheme.shellMuted,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
