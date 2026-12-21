import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/challenge_hub_models.dart';
import '../../models/coach_ops_models.dart';
import '../../models/habit_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/user_profile.dart';
import '../challenges/challenge_hub_service.dart';
import '../community/community_command_service.dart';
import '../habits/habit_service.dart';
import '../nutrition/nutrition_command_service.dart';
import '../review/review_inbox_service.dart';
import '../aws/aws_backup_service.dart';

class CoachOpsService {
  CoachOpsService({
    HabitService? habitService,
    NutritionCommandService? nutritionService,
    ChallengeHubService? challengeService,
    CommunityCommandService? communityService,
    ReviewInboxService? reviewService,
  }) : _habitService = habitService ?? HabitService(),
       _nutritionService = nutritionService ?? NutritionCommandService(),
       _challengeService = challengeService ?? ChallengeHubService(),
       _communityService = communityService ?? CommunityCommandService(),
       _reviewService = reviewService ?? ReviewInboxService();

  static const String _seatsKey = 'coach_ops_seats_v1';
  static const String _revenueKey = 'coach_ops_revenue_lanes_v1';

  final HabitService _habitService;
  final NutritionCommandService _nutritionService;
  final ChallengeHubService _challengeService;
  final CommunityCommandService _communityService;
  final ReviewInboxService _reviewService;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static CoachOpsSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<CoachOpsSnapshot>? _inFlightBuild;
  static String? _inFlightProfileKey;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cachedAt = null;
    _cachedProfileKey = null;
    _inFlightBuild = null;
    _inFlightProfileKey = null;
  }

  Future<CoachOpsSnapshot> build({
    required UserProfile profile,
    bool forceRefresh = false,
  }) {
    final profileKey =
        '${profile.name}|${profile.totalXp}|${profile.unlockedChallenges.length}';
    if (!forceRefresh &&
        _cachedSnapshot != null &&
        _cachedAt != null &&
        _cachedProfileKey == profileKey &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl) {
      return Future.value(_cachedSnapshot!);
    }
    if (!forceRefresh &&
        _inFlightBuild != null &&
        _inFlightProfileKey == profileKey) {
      return _inFlightBuild!;
    }
    final epoch = _cacheEpoch;
    final future = _computeBuild(profile: profile)
        .then((snapshot) {
          if (_cacheEpoch == epoch) {
            _cachedSnapshot = snapshot;
            _cachedAt = DateTime.now();
            _cachedProfileKey = profileKey;
          }
          return snapshot;
        })
        .whenComplete(() {
          if (_cacheEpoch == epoch && _inFlightProfileKey == profileKey) {
            _inFlightBuild = null;
            _inFlightProfileKey = null;
          }
        });
    _inFlightBuild = future;
    _inFlightProfileKey = profileKey;
    return future;
  }

  Future<CoachOpsSnapshot> _computeBuild({required UserProfile profile}) async {
    final habitsFuture = _habitService.getDashboardSnapshot();
    final nutritionFuture = _nutritionService.build();
    final challengesFuture = _challengeService.build(profile: profile);
    final communityFuture = _communityService.build(profile: profile);
    final seatsFuture = _loadSeats();
    final revenueLanesFuture = _loadRevenueLanes();
    await Future.wait([
      habitsFuture,
      nutritionFuture,
      challengesFuture,
      communityFuture,
      seatsFuture,
      revenueLanesFuture,
    ]);
    final habits = await habitsFuture;
    final nutrition = await nutritionFuture;
    final challenges = await challengesFuture;
    final community = await communityFuture;
    final seats = await seatsFuture;
    final revenueLanes = await revenueLanesFuture;
    final review = await _reviewService.build(communitySnapshot: community);

    final followThroughScore = _followThroughScore(
      habits: habits,
      nutrition: nutrition,
      challenges: challenges,
      reviewCount: review.pendingSubmissions.length,
    );
    final seatLoadScore = seats.isEmpty
        ? 64
        : seats.map((seat) => seat.loadScore).reduce((a, b) => a + b) ~/
              seats.length;
    final renewalPressureScore = _renewalPressureScore(revenueLanes);
    final communityScore = community.commandScore;

    final workspaceScore =
        ((followThroughScore * 0.34) +
                (seatLoadScore * 0.22) +
                (renewalPressureScore * 0.22) +
                (communityScore * 0.22))
            .round()
            .clamp(0, 100);

    final metrics = <CoachOpsMetric>[
      CoachOpsMetric(
        label: 'Follow-through quality',
        value: '$followThroughScore',
        unit: '/100',
        status: followThroughScore >= 80
            ? 'Tight'
            : followThroughScore >= 62
            ? 'Working'
            : 'Leaking',
        summary:
            'This is where coach ops becomes superior to a simple CRM. It measures whether behaviour, fuel, and review actually close the loop.',
        progress: followThroughScore / 100,
        accent: const Color(0xFF38BDF8),
      ),
      CoachOpsMetric(
        label: 'Team load health',
        value: '$seatLoadScore',
        unit: '/100',
        status: seatLoadScore >= 78
            ? 'Balanced'
            : seatLoadScore >= 60
            ? 'Watch'
            : 'Crowded',
        summary:
            'A premium ops layer makes coach capacity visible before review quality drops or clients start waiting too long.',
        progress: seatLoadScore / 100,
        accent: const Color(0xFFF59E0B),
      ),
      CoachOpsMetric(
        label: 'Renewal pressure',
        value: '$renewalPressureScore',
        unit: '/100',
        status: renewalPressureScore >= 72
            ? 'Contained'
            : renewalPressureScore >= 56
            ? 'Watch'
            : 'High',
        summary:
            'Shows whether package mix and renewal timing are stable or whether the workspace is carrying revenue fragility.',
        progress: renewalPressureScore / 100,
        accent: const Color(0xFF22C55E),
      ),
      CoachOpsMetric(
        label: 'Community carry',
        value: '$communityScore',
        unit: '/100',
        status: community.commandLabel,
        summary:
            'When community is healthy, coach attention scales further because accountability is shared instead of manually recreated.',
        progress: communityScore / 100,
        accent: const Color(0xFF8B5CF6),
      ),
    ];

    final riskBoard = _buildRiskBoard(
      habits: habits,
      nutrition: nutrition,
      challenges: challenges,
      reviewCount: review.pendingSubmissions.length,
      seats: seats,
      revenueLanes: revenueLanes,
    );

    return CoachOpsSnapshot(
      workspaceScore: workspaceScore,
      workspaceLabel: workspaceScore >= 82
          ? 'Ops Engine Strong'
          : workspaceScore >= 64
          ? 'Ops Engine Active'
          : 'Ops Engine Under Pressure',
      workspaceSummary:
          'This layer is better than a typical coaching backend because it ties clients, team load, renewal risk, and behavioural follow-through into one operating view.',
      metrics: metrics,
      seats: seats,
      riskBoard: riskBoard,
      revenueLanes: revenueLanes,
    );
  }

  Future<void> addSeat({
    required String name,
    required String role,
    required int activeClients,
    required String focusLabel,
  }) async {
    final seats = await _loadSeats();
    final loadScore = (100 - (activeClients * 3)).clamp(34, 92);
    seats.add(
      CoachSeatCard(
        id: 'seat_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        role: role,
        activeClients: activeClients,
        loadScore: loadScore,
        focusLabel: focusLabel,
        accent: _seatAccent(role),
      ),
    );
    await _storeSeats(seats);
    clearCache();
  }

  Future<void> addRevenueLane({
    required String title,
    required int clients,
    required int monthlyValue,
    required String renewalPressure,
  }) async {
    final lanes = await _loadRevenueLanes();
    lanes.add(
      RevenueLaneCard(
        title: title,
        clients: clients,
        monthlyValue: monthlyValue,
        renewalPressure: renewalPressure,
        accent: _revenueAccent(renewalPressure),
      ),
    );
    await _storeRevenueLanes(lanes);
    clearCache();
  }

  List<ClientRiskCard> _buildRiskBoard({
    required HabitsDashboardSnapshot habits,
    required NutritionCommandSnapshot nutrition,
    required ChallengeHubSnapshot challenges,
    required int reviewCount,
    required List<CoachSeatCard> seats,
    required List<RevenueLaneCard> revenueLanes,
  }) {
    final cards = <ClientRiskCard>[
      ClientRiskCard(
        name: 'Consistency-drift cohort',
        riskLabel: habits.completionRate >= 0.75 ? 'Contained' : 'Rising',
        summary: habits.completionRate >= 0.75
            ? 'Behavioural closure is strong enough that daily clients are unlikely to drift silently.'
            : 'Habit closure is dropping, which usually means client follow-through is weakening before formal churn signals appear.',
        priorityLabel: habits.completionRate >= 0.75 ? 'Monitor' : 'Coach next',
        accent: habits.completionRate >= 0.75
            ? const Color(0xFF22C55E)
            : const Color(0xFFEF4444),
      ),
      ClientRiskCard(
        name: 'Fuel-support cohort',
        riskLabel: nutrition.fuelScore >= 70 ? 'Stable' : 'Fragile',
        summary: nutrition.fuelScore >= 70
            ? 'Nutrition support is strong enough that recovery complaints should be easier to interpret.'
            : 'Low fuel readiness usually creates avoidable recovery noise and makes coaching less efficient.',
        priorityLabel: nutrition.fuelScore >= 70 ? 'Normal' : 'Intervene',
        accent: nutrition.fuelScore >= 70
            ? const Color(0xFFF59E0B)
            : const Color(0xFFF97316),
      ),
      ClientRiskCard(
        name: 'Review queue',
        riskLabel: reviewCount <= 2 ? 'Clear' : 'Backlog',
        summary: reviewCount <= 2
            ? 'Review inbox is not carrying enough friction to threaten response quality.'
            : 'Pending reviews are stacking up, which means the next bottleneck is response speed, not new acquisition.',
        priorityLabel: reviewCount <= 2 ? 'Contained' : 'Clear today',
        accent: reviewCount <= 2
            ? const Color(0xFF38BDF8)
            : const Color(0xFFEF4444),
      ),
      ClientRiskCard(
        name: 'Momentum cohort',
        riskLabel: challenges.momentumScore >= 68
            ? challenges.momentumLabel
            : 'Low pull',
        summary: challenges.momentumScore >= 68
            ? 'Challenge energy is strong enough that engagement has its own propulsion.'
            : 'Low mission momentum means coaches will need more manual prompting unless loops are tightened.',
        priorityLabel: challenges.momentumScore >= 68 ? 'Leverage' : 'Reignite',
        accent: const Color(0xFFEAB308),
      ),
      if (seats.isNotEmpty)
        ClientRiskCard(
          name: 'Coach load distribution',
          riskLabel: seats.any((seat) => seat.loadScore < 58)
              ? 'Uneven'
              : 'Balanced',
          summary: seats.any((seat) => seat.loadScore < 58)
              ? 'One or more seats are overloaded enough that quality drift is more likely than missed revenue.'
              : 'Seat allocation looks healthy, so the workspace can absorb follow-up without panic.',
          priorityLabel: seats.any((seat) => seat.loadScore < 58)
              ? 'Reassign'
              : 'Stable',
          accent: seats.any((seat) => seat.loadScore < 58)
              ? const Color(0xFFEF4444)
              : const Color(0xFF22C55E),
        ),
      if (revenueLanes.isNotEmpty)
        ClientRiskCard(
          name: 'Renewal belt',
          riskLabel: revenueLanes.any((lane) => lane.renewalPressure == 'High')
              ? 'Tight'
              : 'Stable',
          summary: revenueLanes.any((lane) => lane.renewalPressure == 'High')
              ? 'At least one package lane is approaching renewal pressure and should be protected with stronger results visibility.'
              : 'Current package mix is not showing urgent renewal fragility.',
          priorityLabel:
              revenueLanes.any((lane) => lane.renewalPressure == 'High')
              ? 'Protect renewals'
              : 'Healthy',
          accent: revenueLanes.any((lane) => lane.renewalPressure == 'High')
              ? const Color(0xFFEF4444)
              : const Color(0xFF22C55E),
        ),
    ];
    return cards;
  }

  int _followThroughScore({
    required HabitsDashboardSnapshot habits,
    required NutritionCommandSnapshot nutrition,
    required ChallengeHubSnapshot challenges,
    required int reviewCount,
  }) {
    final reviewScore = (100 - reviewCount * 12).clamp(34, 100);
    return ((habits.completionRate * 100 * 0.34) +
            (nutrition.fuelScore * 0.28) +
            (challenges.momentumScore * 0.22) +
            (reviewScore * 0.16))
        .round()
        .clamp(0, 100);
  }

  int _renewalPressureScore(List<RevenueLaneCard> lanes) {
    if (lanes.isEmpty) {
      return 58;
    }
    final total = lanes.fold<int>(0, (sum, lane) {
      final score = switch (lane.renewalPressure) {
        'Low' => 88,
        'Stable' => 72,
        'Watch' => 56,
        'High' => 40,
        _ => 62,
      };
      return sum + score;
    });
    return (total / lanes.length).round().clamp(0, 100);
  }

  Future<List<CoachSeatCard>> _loadSeats() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_seatsKey);
    if (raw == null || raw.isEmpty) {
      return _defaultSeats;
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => CoachSeatCard.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
    } catch (_) {
      return _defaultSeats;
    }
  }

  Future<void> _storeSeats(List<CoachSeatCard> seats) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _seatsKey,
      jsonEncode(seats.map((seat) => seat.toJson()).toList(growable: false)),
    );
    AwsBackupService.instance.scheduleSync();
  }

  Future<List<RevenueLaneCard>> _loadRevenueLanes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_revenueKey);
    if (raw == null || raw.isEmpty) {
      return _defaultRevenueLanes;
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => RevenueLaneCard.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
    } catch (_) {
      return _defaultRevenueLanes;
    }
  }

  Future<void> _storeRevenueLanes(List<RevenueLaneCard> lanes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _revenueKey,
      jsonEncode(lanes.map((lane) => lane.toJson()).toList(growable: false)),
    );
    AwsBackupService.instance.scheduleSync();
  }

  Color _seatAccent(String role) {
    switch (role) {
      case 'Head Coach':
        return const Color(0xFF38BDF8);
      case 'Nutrition Lead':
        return const Color(0xFF22C55E);
      case 'Accountability Coach':
        return const Color(0xFF8B5CF6);
      default:
        return const Color(0xFFF59E0B);
    }
  }

  Color _revenueAccent(String renewalPressure) {
    switch (renewalPressure) {
      case 'Low':
        return const Color(0xFF22C55E);
      case 'Stable':
        return const Color(0xFF38BDF8);
      case 'Watch':
        return const Color(0xFFF59E0B);
      case 'High':
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF38BDF8);
    }
  }

  List<CoachSeatCard> get _defaultSeats => const <CoachSeatCard>[
    CoachSeatCard(
      id: 'seat_head',
      name: 'Alex',
      role: 'Head Coach',
      activeClients: 18,
      loadScore: 74,
      focusLabel: 'Programming + key reviews',
      accent: Color(0xFF38BDF8),
    ),
    CoachSeatCard(
      id: 'seat_nutrition',
      name: 'Mia',
      role: 'Nutrition Lead',
      activeClients: 12,
      loadScore: 82,
      focusLabel: 'Fuel compliance + meal strategy',
      accent: Color(0xFF22C55E),
    ),
  ];

  List<RevenueLaneCard> get _defaultRevenueLanes => const <RevenueLaneCard>[
    RevenueLaneCard(
      title: 'Performance coaching',
      clients: 14,
      monthlyValue: 3360,
      renewalPressure: 'Stable',
      accent: Color(0xFF38BDF8),
    ),
    RevenueLaneCard(
      title: 'Nutrition reset',
      clients: 9,
      monthlyValue: 1350,
      renewalPressure: 'Watch',
      accent: Color(0xFFF59E0B),
    ),
  ];
}
