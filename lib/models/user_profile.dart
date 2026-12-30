import 'dart:convert';
import 'dart:math' as math;
// ignore_for_file: constant_identifier_names

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'training_session.dart';
import 'user_zones.dart';
import 'xp_transaction.dart';
import 'user_context.dart';
import '../services/aws/aws_backup_service.dart';
import '../services/effects/celebration_service.dart';
import '../services/security/secure_storage_service.dart';

UserProfile _decodeUserProfileIsolate(String raw) {
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  decoded['pinnedChallenges'] ??= <String>[];
  decoded['unlockedChallenges'] ??= <String>[];
  return UserProfile.fromJson(decoded);
}

String _encodeUserProfileIsolate(Map<String, dynamic> map) => jsonEncode(map);

enum UserRank { bronze, silver, gold, diamond, legendary }

enum SubscriptionTier { free, plus, pro, elite }

extension SubscriptionTierEntitlements on SubscriptionTier {
  bool get isPaid => this != SubscriptionTier.free;
  bool get isProOrHigher =>
      this == SubscriptionTier.pro || this == SubscriptionTier.elite;
  bool get isElite => this == SubscriptionTier.elite;
}

enum AthleteGender { female, male, nonBinary, undisclosed }

enum AthleteLevel {
  beginner,
  seriousAmateur,
  performanceOptimizer,
  dataNerd,
  gameFirstExplorer,
}

enum AthleteCare {
  speed,
  endurance,
  consistency,
  recovery,
  nutrition,
  raceOutcomes,
}

enum AthleteAppMode { simple, athlete, experimental }

extension AthleteLevelExtension on AthleteLevel {
  String get displayName {
    switch (this) {
      case AthleteLevel.beginner:
        return 'Beginner';
      case AthleteLevel.seriousAmateur:
        return 'Serious Amateur';
      case AthleteLevel.performanceOptimizer:
        return 'Performance Optimizer';
      case AthleteLevel.dataNerd:
        return 'Data Nerd';
      case AthleteLevel.gameFirstExplorer:
        return 'Game-First Explorer';
    }
  }
}

extension AthleteCareExtension on AthleteCare {
  String get displayName {
    switch (this) {
      case AthleteCare.speed:
        return 'Speed';
      case AthleteCare.endurance:
        return 'Endurance';
      case AthleteCare.consistency:
        return 'Consistency';
      case AthleteCare.recovery:
        return 'Recovery';
      case AthleteCare.nutrition:
        return 'Nutrition & Fueling';
      case AthleteCare.raceOutcomes:
        return 'Race Outcomes';
    }
  }
}

extension AthleteAppModeExtension on AthleteAppMode {
  String get displayName {
    switch (this) {
      case AthleteAppMode.simple:
        return 'Simple';
      case AthleteAppMode.athlete:
        return 'Athlete';
      case AthleteAppMode.experimental:
        return 'Experimental';
    }
  }
}

enum ChallengeCategory {
  speed,
  distance,
  streak,
  elevation,
  nutrition,
  elite,
  lifestyle,
}

extension ChallengeCategoryExtension on ChallengeCategory {
  String get displayName {
    switch (this) {
      case ChallengeCategory.speed:
        return 'Speed & Performance';
      case ChallengeCategory.distance:
        return 'Distance & Milestones';
      case ChallengeCategory.streak:
        return 'Streaks & Consistency';
      case ChallengeCategory.elevation:
        return 'Elevation & Intensity';
      case ChallengeCategory.nutrition:
        return 'Nutrition & Recovery';
      case ChallengeCategory.elite:
        return 'Elite & Extreme';
      case ChallengeCategory.lifestyle:
        return 'Lifestyle & Creative';
    }
  }

  IconData get icon {
    switch (this) {
      case ChallengeCategory.speed:
        return Icons.bolt;
      case ChallengeCategory.distance:
        return Icons.route;
      case ChallengeCategory.streak:
        return Icons.repeat;
      case ChallengeCategory.elevation:
        return Icons.terrain;
      case ChallengeCategory.nutrition:
        return Icons.local_dining;
      case ChallengeCategory.elite:
        return Icons.workspace_premium;
      case ChallengeCategory.lifestyle:
        return Icons.auto_awesome;
    }
  }
}

extension UserRankExtension on UserRank {
  String get name {
    switch (this) {
      case UserRank.bronze:
        return 'Bronze';
      case UserRank.silver:
        return 'Silver';
      case UserRank.gold:
        return 'Gold';
      case UserRank.diamond:
        return 'Diamond';
      case UserRank.legendary:
        return 'Legendary';
    }
  }

  Color get color {
    switch (this) {
      case UserRank.bronze:
        return const Color(0xFFCD7F32);
      case UserRank.silver:
        return const Color(0xFFC0C0C0);
      case UserRank.gold:
        return const Color(0xFFFFD700);
      case UserRank.diamond:
        return const Color(0xFF00BFFF);
      case UserRank.legendary:
        return const Color(0xFFFF4500);
    }
  }
}

extension AthleteGenderExtension on AthleteGender {
  String get label {
    switch (this) {
      case AthleteGender.female:
        return 'Female';
      case AthleteGender.male:
        return 'Male';
      case AthleteGender.nonBinary:
        return 'Non-binary';
      case AthleteGender.undisclosed:
        return 'Undisclosed';
    }
  }
}

class Challenge {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final List<Color> gradient;
  final ChallengeCategory category;

  const Challenge({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.gradient,
    required this.category,
  });
}

class AppChallenges {
  static const streak_daily_5 = Challenge(
    id: 'streak_daily_5',
    title: '5-Day Starter',
    description: 'Complete a 5-day daily training streak.',
    icon: Icons.local_fire_department,
    color: Colors.orange,
    gradient: [Colors.orangeAccent, Colors.deepOrange],
    category: ChallengeCategory.streak,
  );

  static const streak_daily_7 = Challenge(
    id: 'streak_daily_7',
    title: 'Iron Week',
    description: 'Complete a 7-day daily training streak.',
    icon: Icons.whatshot,
    color: Color(0xFFC0C0C0),
    gradient: [Color(0xFFE5E4E2), Color(0xFFC0C0C0)],
    category: ChallengeCategory.streak,
  );

  static const streak_daily_30 = Challenge(
    id: 'streak_daily_30',
    title: 'Monthly Hero',
    description: 'Complete a 30-day daily training streak.',
    icon: Icons.star,
    color: Color(0xFFFFD700),
    gradient: [Color(0xFFFFDF00), Color(0xFFDAA520)],
    category: ChallengeCategory.streak,
  );

  static const streak_weekly_4 = Challenge(
    id: 'streak_weekly_4',
    title: 'Month of Consistency',
    description: 'Train at least once a week for 4 consecutive weeks.',
    icon: Icons.calendar_month,
    color: Color(0xFF00BFFF),
    gradient: [Color(0xFF00BFFF), Color(0xFF1E90FF)],
    category: ChallengeCategory.streak,
  );

  static const streak_weekly_12 = Challenge(
    id: 'streak_weekly_12',
    title: 'Quarterly Beast',
    description: 'Train at least once a week for 12 weeks.',
    icon: Icons.diamond,
    color: Colors.purple,
    gradient: [Colors.purpleAccent, Colors.deepPurple],
    category: ChallengeCategory.streak,
  );

  static const streak_daily_365 = Challenge(
    id: 'streak_daily_365',
    title: 'THE IMPOSSIBLE',
    description:
        'Train every single day for a full year. 365 days of pure dedication.',
    icon: Icons.auto_awesome,
    color: Color(0xFFFF6B00),
    gradient: [
      Color(0xFFFF0080),
      Color(0xFFAA00FF),
      Color(0xFF6600FF),
      Color(0xFF0057FF),
    ],
    category: ChallengeCategory.streak,
  );

  // New Challenges
  static const dist_5k = Challenge(
    id: 'dist_5k',
    title: '5K Runner',
    description: 'Complete a 5km run in a single session.',
    icon: Icons.directions_run,
    color: Colors.blue,
    gradient: [Colors.lightBlueAccent, Colors.blue],
    category: ChallengeCategory.distance,
  );

  static const dist_10k = Challenge(
    id: 'dist_10k',
    title: '10K Warrior',
    description: 'Complete a 10km run in a single session.',
    icon: Icons.military_tech,
    color: Colors.deepPurple,
    gradient: [Colors.purpleAccent, Colors.deepPurple],
    category: ChallengeCategory.distance,
  );

  static const dist_21k = Challenge(
    id: 'dist_21k',
    title: 'Half-Marathoner',
    description: 'Complete a 21.1km run in a single session.',
    icon: Icons.workspace_premium,
    color: Color(0xFFFFD700),
    gradient: [Color(0xFFFFDF00), Color(0xFFDAA520)],
    category: ChallengeCategory.distance,
  );

  static const dist_42k = Challenge(
    id: 'dist_42k',
    title: 'Marathon Legend',
    description: 'Complete a full 42.2km marathon run.',
    icon: Icons.emoji_events,
    color: Color(0xFFD32F2F),
    gradient: [Color(0xFFEF5350), Color(0xFFB71C1C)],
    category: ChallengeCategory.distance,
  );

  static const total_dist_100 = Challenge(
    id: 'total_dist_100',
    title: 'Distance Century',
    description: 'Log a total of 100km across all your activities.',
    icon: Icons.route,
    color: Colors.green,
    gradient: [Colors.lightGreenAccent, Colors.green],
    category: ChallengeCategory.distance,
  );

  static const total_dist_500 = Challenge(
    id: 'total_dist_500',
    title: 'Distance Titan',
    description: 'Reach a massive 500km total distance milestone.',
    icon: Icons.explore,
    color: Colors.indigo,
    gradient: [Colors.blueAccent, Colors.indigo],
    category: ChallengeCategory.distance,
  );

  static const total_dist_1000 = Challenge(
    id: 'total_dist_1000',
    title: 'Distance God',
    description: 'The ultimate miles milestone: 1000km total distance.',
    icon: Icons.public,
    color: Colors.deepOrange,
    gradient: [Colors.orangeAccent, Colors.deepOrange],
    category: ChallengeCategory.distance,
  );

  static const dur_60 = Challenge(
    id: 'dur_60',
    title: 'Power Hour',
    description: 'Show your stamina with a workout longer than 60 minutes.',
    icon: Icons.timer,
    color: Colors.teal,
    gradient: [Color(0xFF30D158), Colors.teal],
    category: ChallengeCategory.lifestyle,
  );

  static const dur_120 = Challenge(
    id: 'dur_120',
    title: 'Endurance King',
    description:
        'A true endurance test: workout for more than 2 hours straight.',
    icon: Icons.hourglass_full,
    color: Colors.brown,
    gradient: [Color(0xFFD7CCC8), Colors.brown],
    category: ChallengeCategory.distance,
  );

  static const pace_430 = Challenge(
    id: 'pace_430',
    title: 'Speed Demon',
    description: 'Average pace under 4:30 min/km for at least 3km.',
    icon: Icons.speed,
    color: Colors.lightBlue,
    gradient: [Color(0xFF5AC8FA), Colors.lightBlue],
    category: ChallengeCategory.speed,
  );

  static const pace_400 = Challenge(
    id: 'pace_400',
    title: 'Sub-4 Elite',
    description: 'Elite speed! Maintain an average pace under 4:00 min/km.',
    icon: Icons.bolt,
    color: Colors.yellow,
    gradient: [Colors.yellowAccent, Colors.orange],
    category: ChallengeCategory.speed,
  );

  static const time_morning = Challenge(
    id: 'time_morning',
    title: 'Early Bird',
    description: 'Complete 5 workouts before 8:00 AM.',
    icon: Icons.wb_sunny,
    color: Colors.amber,
    gradient: [Colors.yellow, Colors.amber],
    category: ChallengeCategory.lifestyle,
  );

  static const time_night = Challenge(
    id: 'time_night',
    title: 'Night Owl',
    description: 'Complete 5 workouts after 9:00 PM.',
    icon: Icons.dark_mode,
    color: Colors.blueGrey,
    gradient: [Colors.blueGrey, Color(0xFF263238)],
    category: ChallengeCategory.lifestyle,
  );

  static const consistency_weekend = Challenge(
    id: 'consistency_weekend',
    title: 'Weekend Warrior',
    description: 'Log a workout on both Saturday and Sunday in the same week.',
    icon: Icons.weekend,
    color: Colors.pink,
    gradient: [Colors.pinkAccent, Colors.redAccent],
    category: ChallengeCategory.lifestyle,
  );

  static const elevation_100 = Challenge(
    id: 'elevation_100',
    title: 'Hill Climber',
    description: 'Gain 100 meters of elevation in a single session.',
    icon: Icons.terrain,
    color: Colors.green,
    gradient: [Colors.lightGreen, Colors.brown],
    category: ChallengeCategory.elevation,
  );

  static const elevation_500 = Challenge(
    id: 'elevation_500',
    title: 'Mountain Master',
    description: 'Conquer the peaks! 500m elevation gain in one session.',
    icon: Icons.landscape,
    color: Colors.grey,
    gradient: [Colors.grey, Colors.white],
    category: ChallengeCategory.elevation,
  );

  static const volume_10 = Challenge(
    id: 'volume_10',
    title: 'Workhorse',
    description: 'Extreme volume: Log 10 workouts in a 7-day period.',
    icon: Icons.fitness_center,
    color: Colors.blue,
    gradient: [Colors.blueGrey, Colors.blue],
    category: ChallengeCategory.streak,
  );

  static const volume_month_20 = Challenge(
    id: 'volume_month_20',
    title: 'Monthly Beast',
    description: 'Dedication! Log 20 workouts in a single calendar month.',
    icon: Icons.calendar_month,
    color: Colors.red,
    gradient: [Colors.red, Colors.deepPurple],
    category: ChallengeCategory.streak,
  );

  static const variety_2 = Challenge(
    id: 'variety_2',
    title: 'Activity Explorer',
    description: 'Diversity is key: Log both running and cycling in one week.',
    icon: Icons.category,
    color: Colors.lime,
    gradient: [Colors.lime, Colors.green],
    category: ChallengeCategory.lifestyle,
  );

  static const intensity_8 = Challenge(
    id: 'intensity_8',
    title: 'Heart of Iron',
    description:
        'Intensity test! Log 5 sessions with perceived exertion (RPE) >= 8.',
    icon: Icons.priority_high,
    color: Colors.orange,
    gradient: [Colors.orange, Colors.red],
    category: ChallengeCategory.elevation,
  );

  // Elite & Creative Challenges
  static const ultra_50k = Challenge(
    id: 'ultra_50k',
    title: 'Ultra Marathoner',
    description: 'Go beyond the limit: Run 50km or more in a single session.',
    icon: Icons.directions_run,
    color: Color(0xFF2C3E50),
    gradient: [Color(0xFF2C3E50), Color(0xFF000000)],
    category: ChallengeCategory.distance,
  );

  static const elev_1000 = Challenge(
    id: 'elev_1000',
    title: 'Vertical Kilometer',
    description: 'Ascent master: Gain 1000m elevation in one session.',
    icon: Icons.filter_hdr,
    color: Color(0xFF34495E),
    gradient: [Color(0xFF34495E), Color(0xFFBDC3C7)],
    category: ChallengeCategory.elevation,
  );

  static const total_elev_8848 = Challenge(
    id: 'total_elev_8848',
    title: 'Everest Quest',
    description:
        'Conquer the Earth! Reach 8,848m total elevation gain (cumulative).',
    icon: Icons.landscape,
    color: Color(0xFF2980B9),
    gradient: [Color(0xFF2980B9), Color(0xFFFFFFFF)],
    category: ChallengeCategory.elite,
  );

  static const pace_330 = Challenge(
    id: 'pace_330',
    title: 'The Flash',
    description: 'God-like speed: Run 1km at a pace under 3:30 min/km.',
    icon: Icons.flash_on,
    color: Color(0xFFF1C40F),
    gradient: [Color(0xFFF1C40F), Color(0xFFE67E22)],
    category: ChallengeCategory.speed,
  );

  static const pace_m_10 = Challenge(
    id: 'pace_m_10',
    title: 'Marathon Pace Pro',
    description:
        'Run 10km at a pace under 4:15 min/km (sub-3 marathon candidate).',
    icon: Icons.timer,
    color: Color(0xFFE74C3C),
    gradient: [Color(0xFFC0392B), Color(0xFF8E44AD)],
    category: ChallengeCategory.speed,
  );

  static const intensity_z5_10 = Challenge(
    id: 'intensity_z5_10',
    title: 'Zone 5 Beast',
    description: 'Push your heart: Spend 10+ minutes in Heart Rate Zone 5.',
    icon: Icons.favorite,
    color: Color(0xFFC0392B),
    gradient: [Color(0xFFE74C3C), Color(0xFF000000)],
    category: ChallengeCategory.elevation,
  );

  static const dur_z4_90 = Challenge(
    id: 'dur_z4_90',
    title: 'Iron Lungs',
    description:
        'High-intensity endurance: 90 min session with avg HR in Zone 4.',
    icon: Icons.air,
    color: Color(0xFF2ECC71),
    gradient: [Color(0xFF2ECC71), Color(0xFF27AE60)],
    category: ChallengeCategory.elevation,
  );

  static const streak_100 = Challenge(
    id: 'streak_100',
    title: 'The Century Streak',
    description:
        'Legendary discipline: Complete a 100-day daily training streak.',
    icon: Icons.auto_awesome,
    color: Color(0xFF9B59B6),
    gradient: [Color(0xFF9B59B6), Color(0xFF8E44AD), Color(0xFF2C3E50)],
    category: ChallengeCategory.elite,
  );

  static const dawn_patrol = Challenge(
    id: 'dawn_patrol',
    title: 'Dawn Patrol',
    description:
        'Before the world wakes up: 10 workouts finished before 6:00 AM.',
    icon: Icons.brightness_5,
    color: Color(0xFFE67E22),
    gradient: [Color(0xFF2C3E50), Color(0xFFFD746C)],
    category: ChallengeCategory.lifestyle,
  );

  static const total_dist_2000 = Challenge(
    id: 'total_dist_2000',
    title: 'Lunar Voyager',
    description: 'Out of this world! Reach 2,000km total distance milestone.',
    icon: Icons.nights_stay,
    color: Color(0xFF34495E),
    gradient: [Color(0xFF000000), Color(0xFF34495E), Color(0xFFBDC3C7)],
    category: ChallengeCategory.elite,
  );

  static const neg_split = Challenge(
    id: 'neg_split',
    title: 'Negative Split',
    description:
        'Perfect pacing: Finish the second half of a workout faster than the first.',
    icon: Icons.trending_down,
    color: Color(0xFF1ABC9C),
    gradient: [Color(0xFF1ABC9C), Color(0xFF16A085)],
    category: ChallengeCategory.speed,
  );

  static const daily_double = Challenge(
    id: 'daily_double',
    title: 'Double Down',
    description:
        'Elite day: Log 2 different activities (Run & Cycle) in one day.',
    icon: Icons.repeat,
    color: Color(0xFF3498DB),
    gradient: [Color(0xFF3498DB), Color(0xFF2980B9)],
    category: ChallengeCategory.lifestyle,
  );

  static const total_cal_100k = Challenge(
    id: 'total_cal_100k',
    title: 'Calorie Millionaire',
    description: 'Burn master: Reach 100,000 estimated calories burned total.',
    icon: Icons.local_fire_department,
    color: Color(0xFFE67E22),
    gradient: [Color(0xFFD35400), Color(0xFF000000)],
    category: ChallengeCategory.elite,
  );

  static const streak_weekly_52 = Challenge(
    id: 'streak_weekly_52',
    title: 'Decade of Weeks',
    description:
        'Infinite consistency: Log a workout every single week for a full year.',
    icon: Icons.verified,
    color: Color(0xFF2ECC71),
    gradient: [Color(0xFF2ECC71), Color(0xFFF1C40F)],
    category: ChallengeCategory.elite,
  );

  static const level_50 = Challenge(
    id: 'level_50',
    title: 'Titan of Athletics',
    description: 'Maximum power: Reach Level 50.',
    icon: Icons.military_tech,
    color: Color(0xFF000000),
    gradient: [Color(0xFF000000), Color(0xFFF1C40F), Color(0xFF000000)],
    category: ChallengeCategory.elite,
  );

  static const variety_5 = Challenge(
    id: 'variety_5',
    title: 'Activity Polymath',
    description:
        'Variety is key! Use 3 different pieces of equipment for your workouts.',
    icon: Icons.auto_graph,
    color: Color(0xFF9B59B6),
    gradient: [Color(0xFF9B59B6), Color(0xFF3498DB)],
    category: ChallengeCategory.lifestyle,
  );

  static const weekend_30k = Challenge(
    id: 'weekend_30k',
    title: 'Weekend Overload',
    description:
        'Volume king: Log 30km distance over a single Saturday-Sunday period.',
    icon: Icons.weekend,
    color: Color(0xFFE74C3C),
    gradient: [Color(0xFFE74C3C), Color(0xFFF1C40F)],
    category: ChallengeCategory.lifestyle,
  );

  static const intensity_10_10 = Challenge(
    id: 'intensity_10_10',
    title: 'Heart of Diamond',
    description:
        'Raw power: Log 10 sessions with perceived exertion (RPE) of 10.',
    icon: Icons.diamond,
    color: Color(0xFFBDC3C7),
    gradient: [Color(0xFFBDC3C7), Color(0xFF00BFFF), Color(0xFFFFFFFF)],
    category: ChallengeCategory.elite,
  );

  static const recovery_z1_60 = Challenge(
    id: 'recovery_z1_60',
    title: 'Recovery Master',
    description:
        'Patience pays: Log 5 sessions of 60+ min in Heart Rate Zone 1.',
    icon: Icons.self_improvement,
    color: Color(0xFF1ABC9C),
    gradient: [Color(0xFF1ABC9C), Color(0xFF3498DB)],
    category: ChallengeCategory.elevation,
  );

  static const records_10 = Challenge(
    id: 'records_10',
    title: 'Goal Hunter',
    description: 'Constant improvement: Break 10 personal records (PRs) total.',
    icon: Icons.flag,
    color: Color(0xFFE67E22),
    gradient: [Color(0xFFF1C40F), Color(0xFFE67E22), Color(0xFFD35400)],
    category: ChallengeCategory.speed,
  );

  static List<Challenge> get all => _all;

  static final List<Challenge> _all = _buildAll();

  static final Map<String, Challenge> byId = {
    for (final challenge in _all) challenge.id: challenge,
  };

  static List<Challenge> _buildAll() {
    final base = <Challenge>[
      streak_daily_5,
      streak_daily_7,
      streak_daily_30,
      streak_weekly_4,
      streak_weekly_12,
      streak_daily_365,
      dist_5k,
      dist_10k,
      dist_21k,
      dist_42k,
      total_dist_100,
      total_dist_500,
      total_dist_1000,
      dur_60,
      dur_120,
      pace_430,
      pace_400,
      time_morning,
      time_night,
      consistency_weekend,
      elevation_100,
      elevation_500,
      volume_10,
      volume_month_20,
      variety_2,
      intensity_8,
      ultra_50k,
      elev_1000,
      total_elev_8848,
      pace_330,
      pace_m_10,
      intensity_z5_10,
      dur_z4_90,
      streak_100,
      dawn_patrol,
      total_dist_2000,
      neg_split,
      daily_double,
      total_cal_100k,
      streak_weekly_52,
      level_50,
      variety_5,
      weekend_30k,
      intensity_10_10,
      recovery_z1_60,
      records_10,
    ];

    final used = base.map((c) => c.id).toSet();
    final generated = _buildGeneratedChallenges(used);
    final merged = <Challenge>[...base, ...generated];

    assert(
      merged.length >= 500,
      'Challenge catalog must contain at least 500 entries.',
    );

    return merged;
  }

  static List<Challenge> _buildGeneratedChallenges(Set<String> usedIds) {
    final generated = <Challenge>[];

    void add(Challenge challenge) {
      if (usedIds.contains(challenge.id)) return;
      usedIds.add(challenge.id);
      generated.add(challenge);
    }

    List<Color> gradientFor(ChallengeCategory category) {
      switch (category) {
        case ChallengeCategory.streak:
          return const <Color>[Color(0xFF00BFFF), Color(0xFF2155F5)];
        case ChallengeCategory.distance:
          return const <Color>[Color(0xFF2ECC71), Color(0xFF0EA5E9)];
        case ChallengeCategory.speed:
          return const <Color>[Color(0xFFFFB703), Color(0xFFFF5A5F)];
        case ChallengeCategory.elevation:
          return const <Color>[Color(0xFF6F42C1), Color(0xFF00BFFF)];
        case ChallengeCategory.nutrition:
          return const <Color>[Color(0xFF157347), Color(0xFF2ED6FF)];
        case ChallengeCategory.elite:
          return const <Color>[Color(0xFF000000), Color(0xFFFFB703)];
        case ChallengeCategory.lifestyle:
          return const <Color>[Color(0xFFAA00FF), Color(0xFF0057FF)];
      }
    }

    Color colorFor(ChallengeCategory category) {
      switch (category) {
        case ChallengeCategory.streak:
          return const Color(0xFF2155F5);
        case ChallengeCategory.distance:
          return const Color(0xFF2ECC71);
        case ChallengeCategory.speed:
          return const Color(0xFFFF5A5F);
        case ChallengeCategory.elevation:
          return const Color(0xFF6F42C1);
        case ChallengeCategory.nutrition:
          return const Color(0xFF157347);
        case ChallengeCategory.elite:
          return const Color(0xFF000000);
        case ChallengeCategory.lifestyle:
          return const Color(0xFFAA00FF);
      }
    }

    String slug(String raw) {
      final lower = raw.toLowerCase().trim();
      final cleaned = lower.replaceAll(RegExp(r'[^a-z0-9]+'), '_');
      return cleaned
          .replaceAll(RegExp(r'_+'), '_')
          .replaceAll(RegExp(r'^_|_$'), '');
    }

    List<int> buildThresholds({
      required int count,
      required int start,
      required double growth,
      required int minStep,
      int? maxValue,
    }) {
      final result = <int>[];
      var current = start;
      while (result.length < count) {
        if (result.isEmpty || current > result.last) {
          result.add(current);
        }
        final next = (current * growth).round() + minStep;
        current = next <= current ? current + minStep : next;
        if (maxValue != null && current > maxValue) {
          current = maxValue;
        }
        if (maxValue != null && result.isNotEmpty && result.last >= maxValue) {
          break;
        }
      }
      return result;
    }

    void addSeries({
      required String prefix,
      required String titlePrefix,
      required String descriptionPrefix,
      required ChallengeCategory category,
      required IconData icon,
      required List<int> thresholds,
      String unitSuffix = '',
    }) {
      for (final target in thresholds) {
        final suffix = unitSuffix.isEmpty ? '$target' : '$target$unitSuffix';
        add(
          Challenge(
            id: '${prefix}_$target',
            title: '$titlePrefix $suffix',
            description: '$descriptionPrefix $suffix.',
            icon: icon,
            color: colorFor(category),
            gradient: gradientFor(category),
            category: category,
          ),
        );
      }
    }

    // --- Streak ladders (long-term) ---
    addSeries(
      prefix: 'streak_daily',
      titlePrefix: 'Daily Streak',
      descriptionPrefix: 'Train for',
      category: ChallengeCategory.streak,
      icon: Icons.local_fire_department,
      thresholds: buildThresholds(
        count: 60,
        start: 3,
        growth: 1.12,
        minStep: 1,
        maxValue: 2000,
      ),
      unitSuffix: ' days',
    );

    addSeries(
      prefix: 'streak_weekly',
      titlePrefix: 'Weekly Streak',
      descriptionPrefix: 'Train every week for',
      category: ChallengeCategory.streak,
      icon: Icons.calendar_month,
      thresholds: buildThresholds(
        count: 60,
        start: 2,
        growth: 1.12,
        minStep: 1,
        maxValue: 2000,
      ),
      unitSuffix: ' weeks',
    );

    // --- Activity logging ladders ---
    addSeries(
      prefix: 'sessions_total',
      titlePrefix: 'Sessions Logged',
      descriptionPrefix: 'Log',
      category: ChallengeCategory.lifestyle,
      icon: Icons.event_available,
      thresholds: buildThresholds(
        count: 70,
        start: 5,
        growth: 1.14,
        minStep: 1,
        maxValue: 5000,
      ),
      unitSuffix: ' workouts',
    );

    addSeries(
      prefix: 'distance_total_km',
      titlePrefix: 'Total Distance',
      descriptionPrefix: 'Accumulate',
      category: ChallengeCategory.distance,
      icon: Icons.route,
      thresholds: buildThresholds(
        count: 70,
        start: 10,
        growth: 1.16,
        minStep: 2,
        maxValue: 50000,
      ),
      unitSuffix: ' km',
    );

    addSeries(
      prefix: 'elevation_total_m',
      titlePrefix: 'Total Elevation',
      descriptionPrefix: 'Climb',
      category: ChallengeCategory.elevation,
      icon: Icons.terrain,
      thresholds: buildThresholds(
        count: 60,
        start: 200,
        growth: 1.15,
        minStep: 50,
        maxValue: 1000000,
      ),
      unitSuffix: ' m',
    );

    // --- Nutrition ladders (days + goals) ---
    addSeries(
      prefix: 'nutrition_days_logged',
      titlePrefix: 'Nutrition Logged',
      descriptionPrefix: 'Log nutrition for',
      category: ChallengeCategory.nutrition,
      icon: Icons.local_dining,
      thresholds: buildThresholds(
        count: 70,
        start: 3,
        growth: 1.12,
        minStep: 1,
        maxValue: 5000,
      ),
      unitSuffix: ' days',
    );

    addSeries(
      prefix: 'hydration_total_l',
      titlePrefix: 'Hydration Total',
      descriptionPrefix: 'Drink',
      category: ChallengeCategory.nutrition,
      icon: Icons.water_drop,
      thresholds: buildThresholds(
        count: 60,
        start: 10,
        growth: 1.14,
        minStep: 2,
        maxValue: 200000,
      ),
      unitSuffix: ' L',
    );

    addSeries(
      prefix: 'protein_goal_days',
      titlePrefix: 'Protein Discipline',
      descriptionPrefix: 'Hit your protein goal for',
      category: ChallengeCategory.nutrition,
      icon: Icons.fitness_center,
      thresholds: buildThresholds(
        count: 60,
        start: 3,
        growth: 1.12,
        minStep: 1,
        maxValue: 5000,
      ),
      unitSuffix: ' days',
    );

    addSeries(
      prefix: 'calories_goal_days',
      titlePrefix: 'Calorie Balance',
      descriptionPrefix: 'Stay close to your calorie goal for',
      category: ChallengeCategory.nutrition,
      icon: Icons.insights,
      thresholds: buildThresholds(
        count: 60,
        start: 3,
        growth: 1.12,
        minStep: 1,
        maxValue: 5000,
      ),
      unitSuffix: ' days',
    );

    addSeries(
      prefix: 'supplement_days_taken',
      titlePrefix: 'Routine Locked',
      descriptionPrefix: 'Take supplements on',
      category: ChallengeCategory.nutrition,
      icon: Icons.medication,
      thresholds: buildThresholds(
        count: 60,
        start: 3,
        growth: 1.12,
        minStep: 1,
        maxValue: 5000,
      ),
      unitSuffix: ' days',
    );

    // --- PR ladders ---
    addSeries(
      prefix: 'pr_total',
      titlePrefix: 'Personal Records',
      descriptionPrefix: 'Set',
      category: ChallengeCategory.speed,
      icon: Icons.flag,
      thresholds: buildThresholds(
        count: 60,
        start: 1,
        growth: 1.13,
        minStep: 1,
        maxValue: 2000,
      ),
      unitSuffix: ' PRs',
    );

    // --- Discipline mastery ladders (per discipline, long-term) ---
    final disciplineTiers = <int>[1, 2, 3, 5, 8, 13, 21, 34];
    for (final discipline in AthleticsDisciplines.all) {
      final key = slug(discipline);
      for (final tier in disciplineTiers) {
        add(
          Challenge(
            id: 'discipline_${key}_entries_$tier',
            title: '$discipline • Log $tier',
            description:
                'Add at least $tier record entries for $discipline (progressive mastery ladder).',
            icon: Icons.emoji_events,
            color: const Color(0xFF2155F5),
            gradient: const <Color>[Color(0xFF2155F5), Color(0xFF2ED6FF)],
            category: ChallengeCategory.speed,
          ),
        );
      }
    }

    return generated;
  }
}

enum EquipmentCategory { runningShoes, spikes, bike }

// What type of activity this equipment is default for
enum EquipmentDefaultFor { none, running, cycling }

enum EquipmentBrand {
  // Running Shoes / Spikes
  nike(
    'Nike',
    'https://upload.wikimedia.org/wikipedia/commons/a/a6/Logo_NIKE.svg',
  ),
  adidas(
    'Adidas',
    'https://upload.wikimedia.org/wikipedia/commons/2/2f/Adidas_Logo.svg',
  ),
  asics(
    'ASICS',
    'https://upload.wikimedia.org/wikipedia/commons/4/42/Asics_logo.svg',
  ),
  newBalance(
    'New Balance',
    'https://upload.wikimedia.org/wikipedia/commons/e/e3/New_Balance_Logo.svg',
  ),
  saucony(
    'Saucony',
    'https://upload.wikimedia.org/wikipedia/commons/d/d3/Saucony_Logo.svg',
  ),
  hoka(
    'Hoka',
    'https://upload.wikimedia.org/wikipedia/commons/4/4a/Hoka_One_One_logo.svg',
  ),
  brooks(
    'Brooks',
    'https://upload.wikimedia.org/wikipedia/commons/9/94/Brooks_Sport_Logo.svg',
  ),
  underArmour(
    'Under Armour',
    'https://upload.wikimedia.org/wikipedia/commons/7/7c/Under_armour_logo.svg',
  ),
  mizuno(
    'Mizuno',
    'https://upload.wikimedia.org/wikipedia/commons/e/e3/Mizuno_logo.svg',
  ),
  onRunning(
    'On',
    'https://upload.wikimedia.org/wikipedia/commons/d/d5/On_Running_logo.svg',
  ),
  fila(
    'FILA',
    'https://upload.wikimedia.org/wikipedia/commons/3/36/Fila_logo.svg',
  ),
  puma(
    'Puma',
    'https://upload.wikimedia.org/wikipedia/commons/0/0a/Puma_logo.svg',
  ),
  reebok(
    'Reebok',
    'https://upload.wikimedia.org/wikipedia/commons/6/66/Reebok_logo.svg',
  ),
  liNing(
    'Li-Ning',
    'https://upload.wikimedia.org/wikipedia/commons/0/07/Li-Ning_logo.svg',
  ),
  anta(
    'Anta',
    'https://upload.wikimedia.org/wikipedia/commons/8/85/Anta_logo.svg',
  ),
  xtep(
    'Xtep',
    'https://upload.wikimedia.org/wikipedia/commons/c/c1/Xtep_logo.svg',
  ),
  kappa(
    'Kappa',
    'https://upload.wikimedia.org/wikipedia/commons/6/68/Kappa_logo.svg',
  ),
  umbro(
    'Umbro',
    'https://upload.wikimedia.org/wikipedia/commons/6/63/Umbro_logo.svg',
  ),
  newline('Newline', null),
  diadora(
    'Diadora',
    'https://upload.wikimedia.org/wikipedia/commons/9/94/Diadora_logo.svg',
  ),
  mikasa(
    'Mikasa',
    'https://upload.wikimedia.org/wikipedia/commons/e/e3/Mikasa_logo.svg',
  ),

  // Bikes
  trek(
    'Trek',
    'https://upload.wikimedia.org/wikipedia/commons/3/38/Trek_Bicycle_Corporation_Logo.svg',
  ),
  specialized(
    'Specialized',
    'https://upload.wikimedia.org/wikipedia/commons/f/fa/Specialized_Logo.svg',
  ),
  cannondale(
    'Cannondale',
    'https://upload.wikimedia.org/wikipedia/commons/9/95/Cannondale_logo.svg',
  ),
  giant(
    'Giant',
    'https://upload.wikimedia.org/wikipedia/commons/8/85/Giant_Logo.svg',
  ),
  scott(
    'Scott',
    'https://upload.wikimedia.org/wikipedia/commons/f/f5/Scott_Sports_logo.svg',
  ),
  bianchi(
    'Bianchi',
    'https://upload.wikimedia.org/wikipedia/commons/9/95/Bianchi_logo.svg',
  ),
  cervelo(
    'Cervélo',
    'https://upload.wikimedia.org/wikipedia/commons/f/f5/Cervélo_Logo.svg',
  ),
  pinarello(
    'Pinarello',
    'https://upload.wikimedia.org/wikipedia/commons/2/21/Pinarello_Logo.svg',
  ),
  ridley(
    'Ridley',
    'https://upload.wikimedia.org/wikipedia/commons/8/84/Ridley_Bikes_logo.svg',
  ),
  orbea(
    'Orbea',
    'https://upload.wikimedia.org/wikipedia/commons/8/8c/Orbea_logo.svg',
  ),
  merida(
    'Merida',
    'https://upload.wikimedia.org/wikipedia/commons/e/ee/Merida_Bikes_logo.svg',
  ),
  cube(
    'Cube',
    'https://upload.wikimedia.org/wikipedia/commons/6/62/Cube_Logo.svg',
  ),
  focus(
    'Focus',
    'https://upload.wikimedia.org/wikipedia/commons/3/35/Focus_Bikes_logo.svg',
  ),
  canyon(
    'Canyon',
    'https://upload.wikimedia.org/wikipedia/commons/3/37/Canyon_Bicycles_Logo.svg',
  ),
  bmc(
    'BMC',
    'https://upload.wikimedia.org/wikipedia/commons/4/4e/BMC_Logo.svg',
  ),
  factor('Factor', null),
  rose('Rose', null),

  // Generic
  other('Other', null);

  final String displayName;
  final String? logoUrl;

  const EquipmentBrand(this.displayName, this.logoUrl);

  static List<EquipmentBrand> getRunningBrands() {
    return values
        .where(
          (b) => [
            nike,
            adidas,
            asics,
            newBalance,
            saucony,
            hoka,
            brooks,
            underArmour,
            mizuno,
            onRunning,
            fila,
            puma,
            reebok,
            liNing,
            anta,
            xtep,
            kappa,
            umbro,
            newline,
            diadora,
            mikasa,
            other,
          ].contains(b),
        )
        .toList();
  }

  static List<EquipmentBrand> getBikeBrands() {
    return values
        .where(
          (b) => [
            trek,
            specialized,
            cannondale,
            giant,
            scott,
            bianchi,
            cervelo,
            pinarello,
            ridley,
            orbea,
            merida,
            cube,
            focus,
            canyon,
            bmc,
            factor,
            rose,
            other,
          ].contains(b),
        )
        .toList();
  }

  IconData get icon {
    switch (this) {
      case nike:
      case adidas:
      case asics:
      case newBalance:
      case saucony:
      case hoka:
      case brooks:
      case underArmour:
      case mizuno:
      case onRunning:
      case fila:
      case puma:
      case reebok:
      case liNing:
      case anta:
      case xtep:
      case kappa:
      case umbro:
      case newline:
      case diadora:
      case mikasa:
        return Icons.directions_run;
      case trek:
      case specialized:
      case cannondale:
      case giant:
      case scott:
      case bianchi:
      case cervelo:
      case pinarello:
      case ridley:
      case orbea:
      case merida:
      case cube:
      case focus:
      case canyon:
      case bmc:
      case factor:
      case rose:
        return Icons.directions_bike;
      case other:
        return Icons.category;
    }
  }

  Color get color {
    switch (this) {
      case nike:
        return const Color(0xFF000000);
      case adidas:
        return const Color(0xFF000000);
      case asics:
        return const Color(0xFF0000FF);
      case newBalance:
        return const Color(0xFFFF0000);
      case saucony:
        return const Color(0xFFFF6600);
      case hoka:
        return const Color(0xFFFF0000);
      case brooks:
        return const Color(0xFF00FF00);
      case underArmour:
        return const Color(0xFF0000FF);
      case mizuno:
        return const Color(0xFF0000FF);
      case onRunning:
        return const Color(0xFFFF0000);
      case fila:
        return const Color(0xFFFF0000);
      case puma:
        return const Color(0xFF000000);
      case reebok:
        return const Color(0xFF0000FF);
      case liNing:
        return const Color(0xFFFF0000);
      case anta:
        return const Color(0xFFFF0000);
      case xtep:
        return const Color(0xFFFF0000);
      case kappa:
        return const Color(0xFF0000FF);
      case umbro:
        return const Color(0xFF0000FF);
      case newline:
        return const Color(0xFF0000FF);
      case diadora:
        return const Color(0xFFFF0000);
      case mikasa:
        return const Color(0xFFFF0000);
      case trek:
        return const Color(0xFFFF0000);
      case specialized:
        return const Color(0xFFFF0000);
      case cannondale:
        return const Color(0xFF00FF00);
      case giant:
        return const Color(0xFF00FF00);
      case scott:
        return const Color(0xFFFF0000);
      case bianchi:
        return const Color(0xFF00AAFF);
      case cervelo:
        return const Color(0xFF000000);
      case pinarello:
        return const Color(0xFFFF0000);
      case ridley:
        return const Color(0xFFFF0000);
      case orbea:
        return const Color(0xFFFF6600);
      case merida:
        return const Color(0xFF000000);
      case cube:
        return const Color(0xFFFF0000);
      case focus:
        return const Color(0xFFFF0000);
      case canyon:
        return const Color(0xFFFF6600);
      case bmc:
        return const Color(0xFFFF0000);
      case factor:
        return const Color(0xFF000000);
      case rose:
        return const Color(0xFFFF0000);
      case other:
        return Colors.grey;
    }
  }
}

class EquipmentItem {
  final String id;
  final String name;
  final EquipmentCategory category;
  final EquipmentBrand? brand;
  final double totalDistance; // in km
  final DateTime addedAt;
  final DateTime? retiredAt;
  final bool isRetired;
  final bool isDefault; // automatically used for activities
  final EquipmentDefaultFor defaultFor; // what type of activities
  final double initialDistance; // in km
  final double? maxDistanceKm; // custom retirement threshold in km
  final bool? isCarbonPlated;
  final double? weightGrams;
  final double? heelToeDropMm;
  final String?
  shoeRole; // 'daily', 'tempo', 'race', 'recovery', 'trail', 'track'
  final String? notes;
  final String? externalGearId;

  EquipmentItem({
    required this.id,
    required this.name,
    required this.category,
    this.brand,
    this.totalDistance = 0,
    required this.addedAt,
    this.retiredAt,
    this.isRetired = false,
    this.isDefault = false,
    this.defaultFor = EquipmentDefaultFor.none,
    this.initialDistance = 0,
    this.maxDistanceKm,
    this.isCarbonPlated,
    this.weightGrams,
    this.heelToeDropMm,
    this.shoeRole,
    this.notes,
    this.externalGearId,
  });

  EquipmentItem copyWith({
    String? id,
    String? name,
    EquipmentCategory? category,
    EquipmentBrand? brand,
    double? totalDistance,
    DateTime? addedAt,
    DateTime? retiredAt,
    bool? isRetired,
    bool? isDefault,
    EquipmentDefaultFor? defaultFor,
    double? initialDistance,
    double? maxDistanceKm,
    bool? isCarbonPlated,
    double? weightGrams,
    double? heelToeDropMm,
    String? shoeRole,
    String? notes,
    String? externalGearId,
    bool clearExternalGearId = false,
  }) {
    return EquipmentItem(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      brand: brand ?? this.brand,
      totalDistance: totalDistance ?? this.totalDistance,
      addedAt: addedAt ?? this.addedAt,
      retiredAt: retiredAt ?? this.retiredAt,
      isRetired: isRetired ?? this.isRetired,
      isDefault: isDefault ?? this.isDefault,
      defaultFor: defaultFor ?? this.defaultFor,
      initialDistance: initialDistance ?? this.initialDistance,
      maxDistanceKm: maxDistanceKm ?? this.maxDistanceKm,
      isCarbonPlated: isCarbonPlated ?? this.isCarbonPlated,
      weightGrams: weightGrams ?? this.weightGrams,
      heelToeDropMm: heelToeDropMm ?? this.heelToeDropMm,
      shoeRole: shoeRole ?? this.shoeRole,
      notes: notes ?? this.notes,
      externalGearId: clearExternalGearId
          ? null
          : (externalGearId ?? this.externalGearId),
    );
  }

  double get effectiveMaxDistanceKm {
    if (maxDistanceKm != null && maxDistanceKm! > 0) return maxDistanceKm!;
    if (isCarbonPlated == true || category == EquipmentCategory.spikes) {
      return category == EquipmentCategory.spikes ? 250.0 : 350.0;
    }
    switch (category) {
      case EquipmentCategory.runningShoes:
        return 700.0;
      case EquipmentCategory.spikes:
        return 250.0;
      case EquipmentCategory.bike:
        return 5000.0;
    }
  }

  String get roleDisplayName {
    switch (shoeRole) {
      case 'race':
        return 'Závodní speciál';
      case 'tempo':
        return 'Tempový trénink';
      case 'daily':
        return 'Denní objem';
      case 'recovery':
        return 'Regenerace';
      case 'trail':
        return 'Trailový běh';
      case 'track':
        return 'Dráhové tretry';
      default:
        return category == EquipmentCategory.bike
            ? 'Kolo'
            : (category == EquipmentCategory.spikes
                  ? 'Tretry'
                  : 'Tréninková obuv');
    }
  }

  factory EquipmentItem.fromJson(Map<String, dynamic> json) {
    return EquipmentItem(
      id: json['id'] as String,
      name: json['name'] as String,
      category: EquipmentCategory.values[json['category'] as int],
      brand: json['brand'] != null
          ? EquipmentBrand.values[json['brand'] as int]
          : null,
      totalDistance: (json['totalDistance'] as num?)?.toDouble() ?? 0,
      addedAt: DateTime.parse(json['addedAt'] as String),
      retiredAt: json['retiredAt'] != null
          ? DateTime.parse(json['retiredAt'] as String)
          : null,
      isRetired: json['isRetired'] as bool? ?? false,
      isDefault: json['isDefault'] as bool? ?? false,
      defaultFor: json['defaultFor'] != null
          ? EquipmentDefaultFor.values[json['defaultFor'] as int]
          : EquipmentDefaultFor.none,
      initialDistance: (json['initialDistance'] as num?)?.toDouble() ?? 0,
      maxDistanceKm: (json['maxDistanceKm'] as num?)?.toDouble(),
      isCarbonPlated: json['isCarbonPlated'] as bool?,
      weightGrams: (json['weightGrams'] as num?)?.toDouble(),
      heelToeDropMm: (json['heelToeDropMm'] as num?)?.toDouble(),
      shoeRole: json['shoeRole'] as String?,
      notes: json['notes'] as String?,
      externalGearId: json['externalGearId'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category.index,
      'brand': brand?.index,
      'totalDistance': totalDistance,
      'addedAt': addedAt.toIso8601String(),
      'retiredAt': retiredAt?.toIso8601String(),
      'isRetired': isRetired,
      'isDefault': isDefault,
      'defaultFor': defaultFor.index,
      'initialDistance': initialDistance,
      if (maxDistanceKm != null) 'maxDistanceKm': maxDistanceKm,
      if (isCarbonPlated != null) 'isCarbonPlated': isCarbonPlated,
      if (weightGrams != null) 'weightGrams': weightGrams,
      if (heelToeDropMm != null) 'heelToeDropMm': heelToeDropMm,
      if (shoeRole != null) 'shoeRole': shoeRole,
      if (notes != null) 'notes': notes,
      if (externalGearId != null) 'externalGearId': externalGearId,
    };
  }
}

class DisciplineRecord {
  final String discipline;
  final List<RecordEntry> entries;

  DisciplineRecord({required this.discipline, required this.entries});

  RecordEntry? get current {
    final progression = _personalBestProgression;
    return progression.isNotEmpty ? progression.last : null;
  }

  RecordEntry? get previous {
    final progression = _personalBestProgression;
    return progression.length > 1 ? progression[progression.length - 2] : null;
  }

  List<RecordEntry> get _personalBestProgression {
    if (entries.isEmpty) return const <RecordEntry>[];

    final sortedEntries = [...entries]
      ..sort((a, b) {
        final dateComparison = a.date.compareTo(b.date);
        if (dateComparison != 0) return dateComparison;
        return entries.indexOf(a).compareTo(entries.indexOf(b));
      });

    final progression = <RecordEntry>[];
    for (final entry in sortedEntries) {
      if (progression.isEmpty) {
        progression.add(entry);
        continue;
      }

      final comparison = _comparePerformances(
        entry.performance,
        progression.last.performance,
      );
      if (comparison != null && comparison > 0) {
        progression.add(entry);
      }
    }

    return progression;
  }

  int? _comparePerformances(String left, String right) {
    final leftValue = _parsePerformanceValue(left);
    final rightValue = _parsePerformanceValue(right);
    if (leftValue == null || rightValue == null) return null;

    if (AthleticsDisciplines.isHigherBetter(discipline)) {
      return leftValue.compareTo(rightValue);
    }
    return rightValue.compareTo(leftValue);
  }

  double? _parsePerformanceValue(String performance) {
    try {
      final normalized = performance
          .trim()
          .replaceAll(',', '.')
          .toLowerCase()
          .replaceAll('watts', '')
          .replaceAll('w', '')
          .trim();
      final parts = normalized.split(':');
      if (parts.length == 3) {
        return double.parse(parts[0]) * 3600 +
            double.parse(parts[1]) * 60 +
            double.parse(parts[2]);
      }
      if (parts.length == 2) {
        return double.parse(parts[0]) * 60 + double.parse(parts[1]);
      }
      return double.tryParse(normalized);
    } catch (_) {
      return null;
    }
  }

  DisciplineRecord addEntry(RecordEntry entry) {
    return DisciplineRecord(
      discipline: discipline,
      entries: [...entries, entry],
    );
  }

  factory DisciplineRecord.fromJson(Map<String, dynamic> json) {
    return DisciplineRecord(
      discipline: json['discipline'] as String,
      entries: _parseEntries(json['entries']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'discipline': discipline,
      'entries': entries.map((e) => e.toJson()).toList(),
    };
  }

  static List<RecordEntry> _parseEntries(dynamic value) {
    if (value is! List) return <RecordEntry>[];
    return value
        .whereType<Map>()
        .map((e) => RecordEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

class RecordEntry {
  final String performance;
  final DateTime date;
  final String? location;
  final String source;
  final String? sessionId;

  RecordEntry({
    required this.performance,
    required this.date,
    this.location,
    this.source = 'manual',
    this.sessionId,
  });

  bool get isManual => source == 'manual';
  bool get isActivityDerived => source == 'activity';

  factory RecordEntry.fromJson(Map<String, dynamic> json) {
    return RecordEntry(
      performance: json['performance'] as String,
      date: DateTime.parse(json['date'] as String),
      location: json['location'] as String?,
      source: json['source'] as String? ?? 'manual',
      sessionId: json['sessionId'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'performance': performance,
      'date': date.toIso8601String(),
      'location': location,
      'source': source,
      'sessionId': sessionId,
    };
  }
}

class PersonalRecord {
  final String discipline;
  final String performance;
  final DateTime date;
  final String? location;

  PersonalRecord({
    required this.discipline,
    required this.performance,
    required this.date,
    this.location,
  });

  factory PersonalRecord.fromJson(Map<String, dynamic> json) {
    return PersonalRecord(
      discipline: json['discipline'] as String,
      performance: json['performance'] as String,
      date: DateTime.parse(json['date'] as String),
      location: json['location'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'discipline': discipline,
      'performance': performance,
      'date': date.toIso8601String(),
      'location': location,
    };
  }
}

// All athletics disciplines organized by category
class AthleticsDisciplines {
  static const Map<String, List<String>> track = {
    'Sprint': ['60m', '100m', '150m', '200m', '300m', '400m'],
    'Middle Distance': ['800m', '1000m', '1500m', 'Mile', '3000m'],
    'Long Distance': ['5000m', '10000m'],
    'Steeplechase': ['3000m SC', '2000m SC'],
  };

  static const Map<String, List<String>> road = {
    'Road Running': ['Half Marathon', 'Marathon'],
    'Race Walking': ['5km Walk', '10km Walk', '20km Walk', '50km Walk'],
  };

  static const Map<String, List<String>> hurdles = {
    'Track Hurdles': [
      '60m Hurdles',
      '100m Hurdles',
      '110m Hurdles',
      '400m Hurdles',
    ],
  };

  static const Map<String, List<String>> relays = {
    'Relays': ['4x100m', '4x200m', '4x400m', '4x800m', 'Distance Medley'],
  };

  static const Map<String, List<String>> jumps = {
    'Jumps': ['Long Jump', 'Triple Jump', 'High Jump', 'Pole Vault'],
  };

  static const Map<String, List<String>> throws = {
    'Throws': ['Shot Put', 'Discus Throw', 'Hammer Throw', 'Javelin Throw'],
  };

  static const Map<String, List<String>> combined = {
    'Combined Events': ['Decathlon', 'Heptathlon', 'Pentathlon'],
  };

  static const Map<String, List<String>> cycling = {
    'Cycling Power': [
      'Bike Power 5s',
      'Bike Power 15s',
      'Bike Power 30s',
      'Bike Power 1m',
      'Bike Power 2m',
      'Bike Power 3m',
      'Bike Power 5m',
      'Bike Power 8m',
      'Bike Power 10m',
      'Bike Power 15m',
      'Bike Power 20m',
      'Bike Power 30m',
      'Bike Power 45m',
      'Bike Power 1h',
      'Bike Power 2h',
    ],
  };

  static List<String> get all => [
    ...track.values.expand((d) => d),
    ...road.values.expand((d) => d),
    ...hurdles.values.expand((d) => d),
    ...relays.values.expand((d) => d),
    ...jumps.values.expand((d) => d),
    ...throws.values.expand((d) => d),
    ...combined.values.expand((d) => d),
    ...cycling.values.expand((d) => d),
  ];

  static bool isHigherBetter(String discipline) {
    // Combine list of all disciplines where higher value is better (distance, height, points)
    final higherBetter = [
      ...jumps.values.expand((d) => d),
      ...throws.values.expand((d) => d),
      ...combined.values.expand((d) => d),
      ...cycling.values.expand((d) => d),
    ];
    return higherBetter.contains(discipline);
  }

  static List<String> get allWithCategories {
    final result = <String>[];
    for (final entry in track.entries) {
      result.addAll(entry.value);
    }
    for (final entry in road.entries) {
      result.addAll(entry.value);
    }
    for (final entry in hurdles.entries) {
      result.addAll(entry.value);
    }
    for (final entry in relays.entries) {
      result.addAll(entry.value);
    }
    for (final entry in jumps.entries) {
      result.addAll(entry.value);
    }
    for (final entry in throws.entries) {
      result.addAll(entry.value);
    }
    for (final entry in combined.entries) {
      result.addAll(entry.value);
    }
    for (final entry in cycling.entries) {
      result.addAll(entry.value);
    }
    return result;
  }
}

class UserProfile {
  final String? photoUrl;
  final String? localPhotoPath; // NEW: Local path for uploaded photo
  final String name;
  final AthleteGender gender;
  final int? birthYear;
  final List<DisciplineRecord> disciplineRecords; // keyed by discipline
  final List<EquipmentItem> equipment;
  final DateTime createdAt;
  final UserZoneConfig zoneConfig;
  final int totalXp;
  final List<XpTransaction> xpHistory;
  final List<String> unlockedChallenges;
  final List<String>? _pinnedChallenges;
  List<String> get pinnedChallenges => _pinnedChallenges ?? <String>[];
  final UserContext context;
  final SubscriptionTier tier;
  bool get isPro => tier.isProOrHigher;
  bool get isPlus => tier == SubscriptionTier.plus;
  bool get isElite => tier.isElite;
  bool get isAdFree => tier.isPaid;
  final AthleteLevel athleteLevel;
  final AthleteCare primaryCare;
  final AthleteAppMode appMode;

  UserProfile({
    this.photoUrl,
    this.localPhotoPath,
    required this.name,
    this.gender = AthleteGender.undisclosed,
    this.birthYear,
    this.disciplineRecords = const [],
    this.equipment = const [],
    required this.createdAt,
    UserZoneConfig? zoneConfig,
    this.totalXp = 0,
    this.xpHistory = const [],
    this.unlockedChallenges = const [],
    List<String>? pinnedChallenges,
    UserContext? context,
    bool? isPro,
    SubscriptionTier? tier,
    this.athleteLevel = AthleteLevel.seriousAmateur,
    this.primaryCare = AthleteCare.consistency,
    this.appMode = AthleteAppMode.simple,
  }) : _pinnedChallenges = pinnedChallenges,
       zoneConfig = zoneConfig ?? UserZoneConfig.withDefaults(),
       context = context ?? UserContext.withDefaults(),
       tier =
           tier ??
           (isPro == true ? SubscriptionTier.pro : SubscriptionTier.free);

  int get level {
    if (totalXp <= 0) return 1;
    return math.pow(totalXp / 100, 1 / 1.1).floor() + 1;
  }

  int? ageOn(DateTime date) {
    final year = birthYear;
    if (year == null) return null;
    return date.year - year;
  }

  UserRank get rank {
    if (level < 10) return UserRank.bronze;
    if (level < 25) return UserRank.silver;
    if (level < 50) return UserRank.gold;
    if (level < 100) return UserRank.diamond;
    return UserRank.legendary;
  }

  int get xpForNextLevel {
    return (100 * math.pow(level, 1.1)).round();
  }

  int get xpForCurrentLevel {
    if (level == 1) return 0;
    return (100 * math.pow(level - 1, 1.1)).round();
  }

  UserProfile copyWith({
    String? photoUrl,
    String? localPhotoPath,
    String? name,
    AthleteGender? gender,
    int? birthYear,
    List<DisciplineRecord>? disciplineRecords,
    List<EquipmentItem>? equipment,
    DateTime? createdAt,
    UserZoneConfig? zoneConfig,
    int? totalXp,
    List<XpTransaction>? xpHistory,
    List<String>? unlockedChallenges,
    List<String>? pinnedChallenges,
    UserContext? context,
    bool? isPro,
    SubscriptionTier? tier,
    AthleteLevel? athleteLevel,
    AthleteCare? primaryCare,
    AthleteAppMode? appMode,
  }) {
    return UserProfile(
      photoUrl: photoUrl ?? this.photoUrl,
      localPhotoPath: localPhotoPath ?? this.localPhotoPath,
      name: name ?? this.name,
      gender: gender ?? this.gender,
      birthYear: birthYear ?? this.birthYear,
      disciplineRecords: disciplineRecords ?? this.disciplineRecords,
      equipment: equipment ?? this.equipment,
      createdAt: createdAt ?? this.createdAt,
      zoneConfig: zoneConfig ?? this.zoneConfig,
      totalXp: totalXp ?? this.totalXp,
      xpHistory: xpHistory ?? this.xpHistory,
      unlockedChallenges: unlockedChallenges ?? this.unlockedChallenges,
      pinnedChallenges: pinnedChallenges ?? this.pinnedChallenges,
      context: context ?? this.context,
      tier:
          tier ??
          (isPro != null
              ? (isPro ? SubscriptionTier.pro : SubscriptionTier.free)
              : this.tier),
      athleteLevel: athleteLevel ?? this.athleteLevel,
      primaryCare: primaryCare ?? this.primaryCare,
      appMode: appMode ?? this.appMode,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      photoUrl: json['photoUrl'] as String?,
      localPhotoPath: json['localPhotoPath'] as String?,
      name: json['name'] as String? ?? 'Athlete',
      gender: AthleteGender
          .values[json['gender'] as int? ?? AthleteGender.undisclosed.index],
      birthYear: json['birthYear'] as int?,
      disciplineRecords: _parseDisciplineRecords(json['disciplineRecords']),
      equipment: _parseEquipment(json['equipment']),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      zoneConfig: json['zoneConfig'] != null
          ? UserZoneConfig.fromJson(json['zoneConfig'] as Map<String, dynamic>)
          : null,
      totalXp: json['totalXp'] as int? ?? 0,
      xpHistory: _parseXpHistory(json['xpHistory']),
      unlockedChallenges: _parseStringList(json['unlockedChallenges']),
      pinnedChallenges: _parseStringList(json['pinnedChallenges']),
      context: json['context'] != null
          ? UserContext.fromJson(json['context'] as Map<String, dynamic>)
          : null,
      tier: json['tier'] != null
          ? SubscriptionTier.values[(json['tier'] as int).clamp(
              0,
              SubscriptionTier.values.length - 1,
            )]
          : (json['isPro'] as bool? ?? false)
          ? SubscriptionTier.pro
          : SubscriptionTier.free,
      athleteLevel: json['athleteLevel'] != null
          ? AthleteLevel.values[json['athleteLevel'] as int]
          : AthleteLevel.seriousAmateur,
      primaryCare: json['primaryCare'] != null
          ? AthleteCare.values[json['primaryCare'] as int]
          : AthleteCare.consistency,
      appMode: json['appMode'] != null
          ? AthleteAppMode.values[json['appMode'] as int]
          : AthleteAppMode.simple,
    );
  }

  static List<DisciplineRecord> _parseDisciplineRecords(dynamic value) {
    if (value is! List) return <DisciplineRecord>[];
    return value
        .whereType<Map>()
        .map((e) => DisciplineRecord.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static List<EquipmentItem> _parseEquipment(dynamic value) {
    if (value is! List) return <EquipmentItem>[];
    return value
        .whereType<Map>()
        .map((e) => EquipmentItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static List<XpTransaction> _parseXpHistory(dynamic value) {
    if (value is! List) return <XpTransaction>[];
    return value
        .whereType<Map>()
        .map((e) => XpTransaction.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static List<String> _parseStringList(dynamic value) {
    if (value == null) return <String>[];
    if (value is List) return value.map((e) => e.toString()).toList();
    return <String>[];
  }

  Map<String, dynamic> toJson() {
    return {
      'photoUrl': photoUrl,
      'localPhotoPath': localPhotoPath,
      'name': name,
      'gender': gender.index,
      'birthYear': birthYear,
      'disciplineRecords': disciplineRecords.map((e) => e.toJson()).toList(),
      'equipment': equipment.map((e) => e.toJson()).toList(),
      'createdAt': createdAt.toIso8601String(),
      'zoneConfig': zoneConfig.toJson(),
      'totalXp': totalXp,
      'xpHistory': xpHistory.map((e) => e.toJson()).toList(),
      'unlockedChallenges': unlockedChallenges,
      'pinnedChallenges': pinnedChallenges,
      'context': context.toJson(),
      'isPro': isPro,
      'tier': tier.index,
      'athleteLevel': athleteLevel.index,
      'primaryCare': primaryCare.index,
      'appMode': appMode.index,
    };
  }

  DisciplineRecord? getRecordFor(String discipline) {
    try {
      return disciplineRecords.firstWhere((r) => r.discipline == discipline);
    } catch (_) {
      return null;
    }
  }
}

class UserProfileService {
  static const String _profileKey = 'user_profile';
  static UserProfile? _profileCache;
  static Future<UserProfile>? _inFlightProfileLoad;
  static int _cacheEpoch = 0;

  static int get cacheEpoch => _cacheEpoch;

  static void clearCache() {
    _cacheEpoch++;
    _profileCache = null;
    _inFlightProfileLoad = null;
  }

  UserProfile _fallbackProfile() {
    return UserProfile(name: 'Athlete', createdAt: DateTime.now());
  }

  Future<UserProfile> getProfile() {
    final cached = _profileCache;
    if (cached != null) {
      return Future.value(cached);
    }
    final existing = _inFlightProfileLoad;
    if (existing != null) {
      return existing;
    }
    final epoch = _cacheEpoch;
    final future = _loadProfile(epoch).whenComplete(() {
      if (_cacheEpoch == epoch) {
        _inFlightProfileLoad = null;
      }
    });
    _inFlightProfileLoad = future;
    return future;
  }

  Future<UserProfile> _loadProfile(int epoch) async {
    try {
      await SecureStorageService.instance.init();
      final json = SecureStorageService.instance.getString(_profileKey);
      if (json == null) {
        final fallback = _fallbackProfile();
        if (_cacheEpoch == epoch) _profileCache = fallback;
        return fallback;
      }
      final profile = json.length >= 16384
          ? await compute(_decodeUserProfileIsolate, json)
          : _decodeUserProfileIsolate(json);
      if (_cacheEpoch == epoch) _profileCache = profile;
      return profile;
    } catch (e) {
      // Return default profile on any error
      final fallback = _fallbackProfile();
      if (_cacheEpoch == epoch) _profileCache = fallback;
      return fallback;
    }
  }

  Future<void> saveProfile(
    UserProfile profile, {
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch ||
        SecureStorageService.instance.clearEpoch != storageEpoch) {
      return;
    }
    await SecureStorageService.instance.init();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch ||
        SecureStorageService.instance.clearEpoch != storageEpoch) {
      return;
    }
    final totalItems =
        profile.xpHistory.length +
        profile.disciplineRecords.length +
        profile.equipment.length +
        profile.unlockedChallenges.length;
    final map = profile.toJson();
    final encoded = totalItems >= 30
        ? await compute(_encodeUserProfileIsolate, map)
        : _encodeUserProfileIsolate(map);
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch ||
        SecureStorageService.instance.clearEpoch != storageEpoch) {
      return;
    }
    await SecureStorageService.instance.put(
      _profileKey,
      encoded,
      expectedEpoch: storageEpoch,
    );
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch ||
        SecureStorageService.instance.clearEpoch != storageEpoch) {
      return;
    }
    _profileCache = profile;
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
  }

  Future<void> updateEquipmentDistance(
    String equipmentId,
    double additionalDistance,
  ) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final equipment = profile.equipment.map((e) {
      if (e.id == equipmentId) {
        return e.copyWith(totalDistance: e.totalDistance + additionalDistance);
      }
      return e;
    }).toList();
    await saveProfile(profile.copyWith(equipment: equipment));
  }

  Future<void> addEquipment(EquipmentItem item) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final equipment = [...profile.equipment, item];
    await saveProfile(profile.copyWith(equipment: equipment));
  }

  Future<void> updateEquipment(EquipmentItem updatedItem) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final equipment = profile.equipment.map((e) {
      if (e.id == updatedItem.id) {
        return updatedItem;
      }
      return e;
    }).toList();
    await saveProfile(profile.copyWith(equipment: equipment));
  }

  Future<void> retireEquipment(String equipmentId) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final equipment = profile.equipment.map((e) {
      if (e.id == equipmentId) {
        return e.copyWith(
          isRetired: true,
          retiredAt: DateTime.now(),
          isDefault: false,
          defaultFor: EquipmentDefaultFor.none,
        );
      }
      return e;
    }).toList();
    await saveProfile(profile.copyWith(equipment: equipment));
  }

  Future<void> reactivateEquipment(String equipmentId) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final equipment = profile.equipment.map((e) {
      if (e.id == equipmentId) {
        return e.copyWith(isRetired: false, retiredAt: null);
      }
      return e;
    }).toList();
    await saveProfile(profile.copyWith(equipment: equipment));
  }

  Future<void> deleteEquipment(String equipmentId) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final equipment = profile.equipment
        .where((e) => e.id != equipmentId)
        .toList();
    await saveProfile(profile.copyWith(equipment: equipment));
  }

  Future<void> setEquipmentTotalDistance(
    String equipmentId,
    double newDistance,
  ) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final equipment = profile.equipment.map((e) {
      if (e.id == equipmentId) {
        return e.copyWith(totalDistance: math.max(0.0, newDistance));
      }
      return e;
    }).toList();
    await saveProfile(profile.copyWith(equipment: equipment));
  }

  Future<void> addRecordEntry(String discipline, RecordEntry entry) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final records = List<DisciplineRecord>.from(profile.disciplineRecords);

    final existingIndex = records.indexWhere((r) => r.discipline == discipline);
    bool isImprovement = false;

    if (existingIndex >= 0) {
      final existing = records[existingIndex];
      // Compare with the best existing entry
      final currentBest = _parsePerformanceToSeconds(
        existing.current?.performance,
      );
      final newPerf = _parsePerformanceToSeconds(entry.performance);

      if (newPerf != null) {
        if (AthleticsDisciplines.isHigherBetter(discipline)) {
          // Field events/Combined: Higher is better
          if (currentBest == null || newPerf > currentBest) {
            isImprovement = true;
          }
        } else {
          // Track/Road: Lower (time) is better
          if (currentBest == null || newPerf < currentBest) {
            isImprovement = true;
          }
        }
      }
      records[existingIndex] = records[existingIndex].addEntry(entry);
    } else {
      // First entry is always a PR milestone
      isImprovement = true;
      records.add(DisciplineRecord(discipline: discipline, entries: [entry]));
    }

    await saveProfile(profile.copyWith(disciplineRecords: records));
    if (_cacheEpoch != epoch) return;

    if (isImprovement) {
      CelebrationService.instance.trigger(CelebrationType.personalRecord);
      await addXpTransaction(
        XpTransaction(
          id: '${DateTime.now().microsecondsSinceEpoch}_pr_${discipline.replaceAll(' ', '_')}',
          amount: 100,
          title: 'New $discipline PR!',
          timestamp: DateTime.now(),
          type: XpTransactionType.personalRecord,
        ),
      );
    }
  }

  double? _parsePerformanceToSeconds(String? performance) {
    if (performance == null) return null;
    try {
      final normalized = performance
          .trim()
          .replaceAll(',', '.')
          .toLowerCase()
          .replaceAll('watts', '')
          .replaceAll('w', '')
          .trim();
      final parts = normalized.split(':');
      if (parts.length == 3) {
        return double.parse(parts[0]) * 3600 +
            double.parse(parts[1]) * 60 +
            double.parse(parts[2]);
      } else if (parts.length == 2) {
        return double.parse(parts[0]) * 60 + double.parse(parts[1]);
      }
      return double.tryParse(normalized);
    } catch (_) {
      return null;
    }
  }

  Future<void> addXpTransaction(
    XpTransaction transaction, {
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final profile = await getProfile();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    // Unique check to prevent double-award during rapid clicks if for some reason IDs match
    if (profile.xpHistory.any((t) => t.id == transaction.id)) return;

    final updatedHistory = [transaction, ...profile.xpHistory];
    final updatedXp = profile.totalXp + transaction.amount;
    await saveProfile(
      profile.copyWith(totalXp: updatedXp, xpHistory: updatedHistory),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
  }

  Future<bool> spendXp({
    required int amount,
    required String title,
    XpTransactionType type = XpTransactionType.gameUpgrade,
  }) async {
    if (amount <= 0) return true;

    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return false;
    if (profile.totalXp < amount) return false;

    final sanitizedTitle = title.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '_',
    );
    final updatedHistory = [
      XpTransaction(
        id: '${DateTime.now().microsecondsSinceEpoch}_spend_$sanitizedTitle',
        amount: -amount,
        title: title,
        timestamp: DateTime.now(),
        type: type,
      ),
      ...profile.xpHistory,
    ];

    await saveProfile(
      profile.copyWith(
        totalXp: math.max(0, profile.totalXp - amount),
        xpHistory: updatedHistory,
      ),
    );

    return true;
  }

  Future<void> unlockChallenge(
    String challengeId, {
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final profile = await getProfile();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    if (!profile.unlockedChallenges.contains(challengeId)) {
      final updatedChallenges = [...profile.unlockedChallenges, challengeId];
      await saveProfile(
        profile.copyWith(unlockedChallenges: updatedChallenges),
        expectedEpoch: epoch,
        expectedWipeEpoch: wipeEpoch,
      );
    }
  }

  /// Applies multiple XP transactions and challenge unlocks in a single
  /// encrypted profile write, avoiding repeated JSON encodes and Hive rewrites.
  Future<void> applyXpBatch({
    List<XpTransaction> transactions = const [],
    Iterable<String> unlockedChallenges = const [],
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    if (transactions.isEmpty && unlockedChallenges.isEmpty) return;

    final epoch = expectedEpoch ?? _cacheEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final profile = await getProfile();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final existingTxIds = profile.xpHistory.map((t) => t.id).toSet();
    final addedTransactions = <XpTransaction>[];
    var addedXp = 0;
    for (final tx in transactions) {
      if (existingTxIds.add(tx.id)) {
        addedTransactions.add(tx);
        addedXp += tx.amount;
      }
    }

    final existingChallenges = profile.unlockedChallenges.toSet();
    final addedChallenges = <String>[];
    for (final id in unlockedChallenges) {
      if (existingChallenges.add(id)) {
        addedChallenges.add(id);
      }
    }

    if (addedTransactions.isEmpty && addedChallenges.isEmpty) return;

    await saveProfile(
      profile.copyWith(
        totalXp: profile.totalXp + addedXp,
        xpHistory: addedTransactions.isEmpty
            ? profile.xpHistory
            : [...addedTransactions.reversed, ...profile.xpHistory],
        unlockedChallenges: addedChallenges.isEmpty
            ? profile.unlockedChallenges
            : [...profile.unlockedChallenges, ...addedChallenges],
      ),
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
  }

  Future<void> updatePinnedChallenges(List<String> pinned) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    await saveProfile(profile.copyWith(pinnedChallenges: pinned));
  }

  Future<void> updateRecordEntry(
    String discipline,
    RecordEntry oldEntry,
    RecordEntry newEntry,
  ) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final records = List<DisciplineRecord>.from(profile.disciplineRecords);

    bool isImprovement = false;
    final existingIndex = records.indexWhere((r) => r.discipline == discipline);
    if (existingIndex >= 0) {
      final existing = records[existingIndex];

      // Detection: if we are editing an entry and it becomes our new BEST
      final prevBestSeconds = _parsePerformanceToSeconds(
        existing.current?.performance,
      );
      final newPerfSeconds = _parsePerformanceToSeconds(newEntry.performance);

      if (newPerfSeconds != null) {
        if (AthleticsDisciplines.isHigherBetter(discipline)) {
          if (prevBestSeconds == null || newPerfSeconds > prevBestSeconds) {
            isImprovement = true;
          }
        } else {
          if (prevBestSeconds == null || newPerfSeconds < prevBestSeconds) {
            isImprovement = true;
          }
        }
      }

      final entries = existing.entries.map((e) {
        if (e.performance == oldEntry.performance && e.date == oldEntry.date) {
          return newEntry;
        }
        return e;
      }).toList();
      records[existingIndex] = DisciplineRecord(
        discipline: discipline,
        entries: entries,
      );
    }

    await saveProfile(profile.copyWith(disciplineRecords: records));
    if (_cacheEpoch != epoch) return;

    if (isImprovement) {
      CelebrationService.instance.trigger(CelebrationType.personalRecord);
      await addXpTransaction(
        XpTransaction(
          id: '${DateTime.now().microsecondsSinceEpoch}_edit_pr_${discipline.replaceAll(' ', '_')}',
          amount: 100,
          title: 'Updated $discipline PR!',
          timestamp: DateTime.now(),
          type: XpTransactionType.personalRecord,
        ),
      );
    }
  }

  Future<void> deleteRecordEntry(
    String discipline,
    RecordEntry entryToDelete,
  ) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final records = List<DisciplineRecord>.from(profile.disciplineRecords);

    final existingIndex = records.indexWhere((r) => r.discipline == discipline);
    if (existingIndex >= 0) {
      final existing = records[existingIndex];
      final entries = existing.entries
          .where(
            (e) =>
                !(e.performance == entryToDelete.performance &&
                    e.date == entryToDelete.date),
          )
          .toList();

      if (entries.isEmpty) {
        // Remove the entire discipline if no entries left
        records.removeAt(existingIndex);
      } else {
        records[existingIndex] = DisciplineRecord(
          discipline: discipline,
          entries: entries,
        );
      }
    }

    await saveProfile(profile.copyWith(disciplineRecords: records));
  }

  Future<void> setDefaultEquipment(
    String equipmentId,
    EquipmentDefaultFor defaultFor,
  ) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;

    // First, remove default status from all equipment of same category
    final equipment = profile.equipment.map((e) {
      // If this is the one being set as default
      if (e.id == equipmentId) {
        return e.copyWith(isDefault: true, defaultFor: defaultFor);
      }
      // If it was previously default for this same defaultFor type, remove it
      if (e.defaultFor == defaultFor) {
        return e.copyWith(
          isDefault: false,
          defaultFor: EquipmentDefaultFor.none,
        );
      }
      return e;
    }).toList();

    await saveProfile(profile.copyWith(equipment: equipment));
  }

  Future<void> removeDefaultEquipment(String equipmentId) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final equipment = profile.equipment.map((e) {
      if (e.id == equipmentId) {
        return e.copyWith(
          isDefault: false,
          defaultFor: EquipmentDefaultFor.none,
        );
      }
      return e;
    }).toList();
    await saveProfile(profile.copyWith(equipment: equipment));
  }

  EquipmentItem? getDefaultEquipmentForActivity(ActivityType activityType) {
    // This should be called from a sync method that has profile loaded.
    // Use the async variant when a real lookup is needed.
    return null; // Override in async context
  }

  Future<EquipmentItem?> getDefaultEquipmentForActivityAsync(
    ActivityType activityType,
  ) async {
    final profile = await getProfile();
    final defaultFor = activityType.isCyclingLike
        ? EquipmentDefaultFor.cycling
        : EquipmentDefaultFor.running;

    try {
      return profile.equipment.firstWhere(
        (e) => e.defaultFor == defaultFor && !e.isRetired,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> addDistanceToEquipment(
    String equipmentId,
    double distance,
  ) async {
    final epoch = _cacheEpoch;
    final profile = await getProfile();
    if (_cacheEpoch != epoch) return;
    final equipment = profile.equipment.map((e) {
      if (e.id == equipmentId) {
        return e.copyWith(totalDistance: e.totalDistance + distance);
      }
      return e;
    }).toList();
    await saveProfile(profile.copyWith(equipment: equipment));
  }
}
