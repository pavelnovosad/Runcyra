import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/challenge_hub_models.dart';
import '../models/game_leaderboard.dart';
import '../models/game_mode_athlete.dart';
import '../models/nutrition_models.dart';
import '../models/social_engagement_models.dart';
import '../models/training_session.dart';
import '../models/user_profile.dart';
import '../models/wellness_functional_age.dart';
import '../models/wellness_snapshot.dart';
import '../screens/game_mode/achievements_screen.dart';
import '../screens/game_mode/ai_shadow_duel_screen.dart';
import '../screens/game_mode/calendar_screen.dart';
import '../screens/game_mode/career_hub_screen.dart';
import '../screens/game_mode/ekg_guild_raid_screen.dart';
import '../screens/game_mode/equipment_shop_screen.dart';
import '../screens/game_mode/guild_fortress_screen.dart';
import '../screens/game_mode/p2p_wager_duels_screen.dart';
import '../screens/game_mode/physio_rehab_screen.dart';
import '../screens/game_mode/rhythm_runner_screen.dart';
import '../screens/game_mode/sponsor_screen.dart';
import '../screens/game_mode/stats_screen.dart';
import '../screens/game_mode/talent_tree_screen.dart';
import '../screens/game_mode/training_screen.dart';
import '../screens/map/mapy_route_planner_screen.dart';
import '../screens/nutrition/add_food_screen.dart';
import '../screens/nutrition/barcode_scanner_screen.dart';
import '../screens/nutrition/custom_food_screen.dart';
import '../screens/nutrition/nutrition_command_center_screen.dart';
import '../screens/nutrition/nutrition_screen.dart';
import '../screens/nutrition/nutrition_tips_screen.dart';
import '../screens/nutrition/recipe_builder_screen.dart';
import '../screens/nutrition/recipe_hub_screen.dart';
import '../screens/nutrition/recommendation_screen.dart';
import '../screens/profile/challenge_control_center_screen.dart';
import '../screens/profile/device_signal_command_screen.dart';
import '../screens/profile/review_inbox_command_screen.dart';
import '../screens/profile/wellness_detail_screen.dart';
import '../screens/social/weekly_aura_share_screen.dart';
import '../screens/social_hub_screen.dart';
import '../screens/training/activity_recording_screen.dart';
import '../screens/training/add_edit_training_session_screen.dart';
import '../screens/training/cardio_drift_screen.dart';
import '../screens/training/chronic_load_screen.dart';
import '../screens/training/race_predictor_screen.dart';
import '../screens/training/supercompensation_taper_screen.dart';
import '../screens/training/training_calendar_screen.dart';
import '../screens/training/training_plan_screen.dart';
import '../screens/training/zone_calibration_screen.dart';
import '../screens/unity_world_screen.dart';
import '../screens/wellness/gym_anatomy_atlas_screen.dart';
import '../screens/widget_studio_screen.dart';
import '../services/challenges/challenge_hub_service.dart';
import '../services/game_leaderboard_service.dart';
import '../services/game_mode_service.dart';
import '../services/setup/athlete_identity_service.dart';
import '../services/social/social_engagement_service.dart';
import '../services/streak_service.dart';
import '../services/training/training_service.dart';
import '../services/training/vo2max_estimation_service.dart';
import '../services/wellness/wellness_functional_age_service.dart';
import '../services/wellness/wellness_service.dart';
import '../widgets/cyra/cyra_route_title.dart';

class AppScreenItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Widget Function(BuildContext context, UserProfile? profile) builder;
  final List<String> searchTags;
  final String onTapName; // To match and track in command deck

  const AppScreenItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.builder,
    this.searchTags = const [],
    required this.onTapName,
  });
}

List<AppScreenItem> getAppScreens() => [
  AppScreenItem(
    title: 'Tréninkové plány',
    subtitle: 'Přehled tvého tréninkového plánu',
    icon: Icons.assignment_rounded,
    accent: const Color(0xFF5AC8FA),
    builder: (context, _) => const TrainingPlanScreen(),
    searchTags: ['plán', 'plan', 'training', 'trénink'],
    onTapName: '_openTrainingPlan',
  ),
  AppScreenItem(
    title: 'Záznam aktivity',
    subtitle: 'Spustit záznam běhu nebo jízdy',
    icon: Icons.play_circle_fill_rounded,
    accent: const Color(0xFF5AC8FA),
    builder: (context, _) => const ActivityRecordingScreen(),
    searchTags: [],
    onTapName: '_openActivityRecorder',
  ),
  AppScreenItem(
    title: 'Ruční zápis',
    subtitle: 'Zadat tréninkovou aktivitu zpětně',
    icon: Icons.add_box_rounded,
    accent: const Color(0xFF5AC8FA),
    builder: (context, _) => const AddEditTrainingSessionScreen(),
    searchTags: [],
    onTapName: '_openManualSessionEntry',
  ),
  AppScreenItem(
    title: 'Tréninkový kalendář',
    subtitle: 'Historie tvých tréninkových dnů',
    icon: Icons.calendar_today_rounded,
    accent: const Color(0xFF5AC8FA),
    builder: (context, _) => const TrainingCalendarScreen(),
    searchTags: ['plán', 'plan', 'training', 'trénink'],
    onTapName: '_openTrainingCalendar',
  ),
  AppScreenItem(
    title: 'Kalibrace zón (Lactate)',
    subtitle: 'Výpočet tréninkových zón z testů',
    icon: Icons.speed_rounded,
    accent: const Color(0xFF5AC8FA),
    builder: (context, _) => const ZoneCalibrationScreen(),
    searchTags: [
      'laktát',
      'kalibrace',
      'zóny',
      'lactate',
      'calibration',
      'zones',
      'srdce',
    ],
    onTapName: '_openZoneCalibration',
  ),
  AppScreenItem(
    title: 'Chronická zátěž & TSB',
    subtitle: 'Kondice, únava a tréninkový stres',
    icon: Icons.insights_rounded,
    accent: const Color(0xFFFFB300),
    builder: (context, _) => const ChronicLoadScreen(),
    searchTags: [],
    onTapName: '_openChronicLoad',
  ),
  AppScreenItem(
    title: 'Kardiovaskulární drift',
    subtitle: 'Skener rozpadu aerobní vazby PW:HR',
    icon: Icons.heart_broken_rounded,
    accent: const Color(0xFFFFB300),
    builder: (context, _) => const CardioDriftScreen(),
    searchTags: [],
    onTapName: '_openCardioDrift',
  ),
  AppScreenItem(
    title: 'AI Superkompenzátor',
    subtitle: 'Vyladění formy a taper před startem',
    icon: Icons.auto_graph_rounded,
    accent: const Color(0xFFFFB300),
    builder: (context, _) => const SupercompensationTaperScreen(),
    searchTags: [],
    onTapName: '_openSupercompensationTaper',
  ),
  AppScreenItem(
    title: 'Běžecká kalkulačka',
    subtitle: 'VDOT predikce temp s vlivem počasí',
    icon: Icons.calculate_rounded,
    accent: const Color(0xFF00C8FF),
    builder: (context, _) => const RacePredictorScreen(),
    searchTags: [],
    onTapName: '_openRacePredictor',
  ),
  AppScreenItem(
    title: 'Plánování trasy (Mapy.cz)',
    subtitle: 'Outdoorové plánování tras, výškový profil a povrchy',
    icon: Icons.alt_route_rounded,
    accent: const Color(0xFF00A300),
    builder: (context, profile) => MapyRoutePlannerScreen(profile: profile),
    searchTags: [
      'mapy',
      'mapy.cz',
      'trasa',
      'plánovač',
      'route',
      'outdoor',
      'výškový profil',
    ],
    onTapName: '_openMapyRoutePlanner',
  ),
  AppScreenItem(
    title: 'Výživový autopilot',
    subtitle: 'Přehled výživy a příjmu živin',
    icon: Icons.dashboard_customize_rounded,
    accent: const Color(0xFFFF9E00),
    builder: (context, _) => NutritionCommandCenterScreen(
      onOpenLog: () => Navigator.push(
        context,
        cyraPageRoute(
          routeName: '/nutrition_screen',
          title: 'Nutrition',
          builder: (_) => const NutritionScreen(),
        ),
      ),
    ),
    searchTags: [
      'jídlo',
      'autopilot',
      'revalidace',
      'kalorie',
      'makra',
      'rozhodnutí',
      'cgm',
      'decision',
      'výživa',
      'nutrition',
      'glukóza',
    ],
    onTapName: '_openNutrition',
  ),
  AppScreenItem(
    title: 'Logování jídla',
    subtitle: 'Rychlé zadání snídaně, oběda či večeře',
    icon: Icons.add_circle_rounded,
    accent: const Color(0xFFFF9E00),
    builder: (context, _) => AddFoodScreen(
      selectedDate: DateTime.now(),
      category: NutritionCategory.meal,
      initialTabIndex: 1,
    ),
    searchTags: [],
    onTapName: '_openNutritionCategorySelector',
  ),
  AppScreenItem(
    title: 'Osobní kuchařka',
    subtitle: 'Procházet zdravé sportovní recepty',
    icon: Icons.menu_book_rounded,
    accent: const Color(0xFFFF7A00),
    builder: (context, _) => RecipeHubScreen(selectedDate: DateTime.now()),
    searchTags: [
      'jídlo',
      'kalorie',
      'makra',
      'cgm',
      'výživa',
      'nutrition',
      'glukóza',
    ],
    onTapName: '_openCookbook',
  ),
  AppScreenItem(
    title: 'Vlastní jídla',
    subtitle: 'Vytvořit si databázi vlastních surovin',
    icon: Icons.restaurant_menu_rounded,
    accent: const Color(0xFFFF7A00),
    builder: (context, _) =>
        const CustomFoodScreen(category: NutritionCategory.meal),
    searchTags: [],
    onTapName: '_openCustomFoodBuilder',
  ),
  AppScreenItem(
    title: 'Stavitel receptů',
    subtitle: 'Skládání a analýza maker vlastních receptů',
    icon: Icons.blender_rounded,
    accent: const Color(0xFFFF7A00),
    builder: (context, _) =>
        const RecipeBuilderScreen(category: NutritionCategory.meal),
    searchTags: [
      'jídlo',
      'kalorie',
      'makra',
      'cgm',
      'výživa',
      'nutrition',
      'glukóza',
    ],
    onTapName: '_openRecipeBuilder',
  ),
  AppScreenItem(
    title: 'Čtečka čárových kódů',
    subtitle: 'Naskenovat potravinu pomocí fotoaparátu',
    icon: Icons.qr_code_scanner_rounded,
    accent: const Color(0xFFFF7A00),
    builder: (context, _) =>
        const BarcodeScannerScreen(category: NutritionCategory.meal),
    searchTags: [],
    onTapName: '_openBarcodeScanner',
  ),
  AppScreenItem(
    title: 'Doporučení příjmu',
    subtitle: 'AI doporučená denní makra a kalorie',
    icon: Icons.analytics_rounded,
    accent: const Color(0xFFFF3D00),
    builder: (context, _) => const RecommendationScreen(),
    searchTags: [],
    onTapName: '_openIntakeRecommendation',
  ),
  AppScreenItem(
    title: 'Výživové tipy',
    subtitle: 'Tipy pro zlepšení regenerace stravou',
    icon: Icons.tips_and_updates_rounded,
    accent: const Color(0xFFFF3D00),
    builder: (context, _) => const NutritionTipsScreen(),
    searchTags: [
      'jídlo',
      'kalorie',
      'makra',
      'cgm',
      'výživa',
      'nutrition',
      'glukóza',
    ],
    onTapName: '_openNutritionTips',
  ),
  AppScreenItem(
    title: 'Wellness přehled',
    subtitle: 'Stav těla, únava, kognitivní testy',
    icon: Icons.health_and_safety_rounded,
    accent: const Color(0xFFFF2A85),
    builder: (context, profile) => WellnessDetailLoader(profile: profile),
    searchTags: [],
    onTapName: '_openWellnessDetail',
  ),
  AppScreenItem(
    title: '3D svalový atlas',
    subtitle: 'Anatomická 3D mapa a trenažér svalové únavy',
    icon: Icons.accessibility_new_rounded,
    accent: const Color(0xFFFF2A85),
    builder: (context, _) => const GymAnatomyAtlasScreen(),
    searchTags: [
      'simulace',
      'stres',
      'sodium',
      'svaly',
      'labs',
      'biometrika',
      'atp',
    ],
    onTapName: '_openGymAnatomyAtlas',
  ),
  AppScreenItem(
    title: '3D Kampus',
    subtitle: 'Spustit 3D Unity svět a pohyb v něm',
    icon: Icons.rocket_launch_rounded,
    accent: const Color(0xFFFFD700),
    builder: (context, profile) => UnityWorldLoader(profile: profile),
    searchTags: [],
    onTapName: '_openGameWorld',
  ),
  AppScreenItem(
    title: 'Kariéra atleta',
    subtitle: 'Správa statistik, fanoušků a prestiže',
    icon: Icons.stars_rounded,
    accent: const Color(0xFFFFD700),
    builder: (context, _) => const CareerHubScreen(),
    searchTags: ['mince', 'hra', 'guild', 'game', 'kariéra', 'cech'],
    onTapName: '_openCareerHub',
  ),
  AppScreenItem(
    title: 'Obchod s vybavením',
    subtitle: 'Nákup bot a doplňků za GET mince',
    icon: Icons.shopping_bag_rounded,
    accent: const Color(0xFFFFD700),
    builder: (context, _) => const EquipmentShopScreen(),
    searchTags: ['mince', 'hra', 'guild', 'game', 'kariéra', 'cech'],
    onTapName: '_openGameShop',
  ),
  AppScreenItem(
    title: 'Manažer sponzorů',
    subtitle: 'Uzavírání kontraktů a plnění cílů sponzorů',
    icon: Icons.business_center_rounded,
    accent: const Color(0xFFFFD700),
    builder: (context, profile) => SponsorScreenLoader(profile: profile),
    searchTags: [],
    onTapName: '_openSponsorScreen',
  ),
  AppScreenItem(
    title: 'Sezónní kalendář',
    subtitle: 'Přehled závodů, mítinků a týdnů sezóny',
    icon: Icons.event_note_rounded,
    accent: const Color(0xFFFFD700),
    builder: (context, profile) => CalendarScreenLoader(profile: profile),
    searchTags: [],
    onTapName: '_openSeasonCalendar',
  ),
  AppScreenItem(
    title: 'P2P Sázkové Duely',
    subtitle: 'Závody o mince s anti-cheat skenerem',
    icon: Icons.military_tech_rounded,
    accent: const Color(0xFFFF0055),
    builder: (context, _) => const P2PWagerDuelsScreen(),
    searchTags: ['mince', 'hra', 'guild', 'game', 'kariéra', 'cech'],
    onTapName: '_openP2PWagerDuels',
  ),
  AppScreenItem(
    title: 'EKG Cechovní Raid',
    subtitle: 'Kooperativní kardio bitvy s klanem live',
    icon: Icons.flash_on_rounded,
    accent: const Color(0xFFFF0055),
    builder: (context, _) => const EkgGuildRaidScreen(),
    searchTags: ['mince', 'hra', 'guild', 'game', 'kariéra', 'cech'],
    onTapName: '_openEkgGuildRaid',
  ),
  AppScreenItem(
    title: 'AI Stínový Duel',
    subtitle: 'Holografické duely s PB stínem',
    icon: Icons.remove_red_eye_rounded,
    accent: const Color(0xFFFF0055),
    builder: (context, _) => const AiShadowDuelScreen(),
    searchTags: ['mince', 'hra', 'guild', 'game', 'kariéra', 'cech'],
    onTapName: '_openAiShadowDuel',
  ),
  AppScreenItem(
    title: 'Cechovní pevnost 3D',
    subtitle: 'Rozvoj základny a klanové síně slávy',
    icon: Icons.fort_rounded,
    accent: const Color(0xFFFF0055),
    builder: (context, _) => const GuildFortressScreen(),
    searchTags: ['mince', 'hra', 'guild', 'game', 'kariéra', 'cech'],
    onTapName: '_openGuildFortress',
  ),
  AppScreenItem(
    title: 'Výzvy a úkoly',
    subtitle: 'Denní a týdenní úkoly o zkušenosti',
    icon: Icons.task_alt_rounded,
    accent: const Color(0xFF00FF99),
    builder: (context, profile) => ChallengeControlCenterScreen(
      profile:
          profile ?? UserProfile(name: 'Athlete', createdAt: DateTime.now()),
    ),
    searchTags: [],
    onTapName: '_openChallenges',
  ),
  AppScreenItem(
    title: 'Talentový strom',
    subtitle: 'Atributy rychlosti, výdrže a síly',
    icon: Icons.account_tree_rounded,
    accent: const Color(0xFF00FF99),
    builder: (context, profile) => TalentTreeScreenLoader(profile: profile),
    searchTags: [],
    onTapName: '_openTalentTree',
  ),
  AppScreenItem(
    title: 'Herní trénink',
    subtitle: 'Výměna energie za zlepšení fyzických atributů',
    icon: Icons.sports_gymnastics_rounded,
    accent: const Color(0xFF00FF99),
    builder: (context, profile) => TrainingScreenLoader(profile: profile),
    searchTags: [
      'mince',
      'hra',
      'guild',
      'training',
      'plán',
      'trénink',
      'game',
      'kariéra',
      'plan',
      'cech',
    ],
    onTapName: '_openGameTraining',
  ),
  AppScreenItem(
    title: 'Physio & Rehab',
    subtitle: 'Léčení únavy a prevence zranění',
    icon: Icons.medical_services_rounded,
    accent: const Color(0xFF00FF99),
    builder: (context, profile) => PhysioRehabScreenLoader(profile: profile),
    searchTags: [],
    onTapName: '_openPhysioRehab',
  ),
  AppScreenItem(
    title: 'Rhythm Runner',
    subtitle: 'Rytmická hudební minihra s kadencí',
    icon: Icons.music_note_rounded,
    accent: const Color(0xFF00FF99),
    builder: (context, profile) => RhythmRunnerScreenLoader(profile: profile),
    searchTags: [],
    onTapName: '_openRhythmRunner',
  ),
  AppScreenItem(
    title: 'Statistiky',
    subtitle: 'Podrobný přehled tvých herních výkonů',
    icon: Icons.query_stats_rounded,
    accent: const Color(0xFF00FF99),
    builder: (context, profile) => StatsScreenLoader(profile: profile),
    searchTags: [],
    onTapName: '_openGameStats',
  ),
  AppScreenItem(
    title: 'Síň slávy',
    subtitle: 'Seznam odemčených trofejí a herních úspěchů',
    icon: Icons.emoji_events_rounded,
    accent: const Color(0xFF00FF99),
    builder: (context, profile) => AchievementsScreenLoader(profile: profile),
    searchTags: [],
    onTapName: '_openAchievementsScreen',
  ),
  AppScreenItem(
    title: 'Týdenní Bio-Aura',
    subtitle: 'Wrapped vizualizace a sdílení aury',
    icon: Icons.star_rounded,
    accent: const Color(0xFFBD00FF),
    builder: (context, _) => const WeeklyAuraShareScreen(),
    searchTags: ['social', 'komunita', 'přátelé', 'aura'],
    onTapName: '_openWeeklyAuraShare',
  ),
  AppScreenItem(
    title: 'Device Signals',
    subtitle: 'Nastavení importu signálů a hodinek',
    icon: Icons.watch_rounded,
    accent: const Color(0xFFFF2A85),
    builder: (context, _) => DeviceSignalCommandScreen(onUpdated: () async {}),
    searchTags: [],
    onTapName: '_openSignals',
  ),
];

// ==========================================
// ASYNCHRONOUS WRAPPER LOADERS FOR COMPLEX SCREENS
// ==========================================

class WellnessDetailLoader extends StatefulWidget {
  final UserProfile? profile;
  const WellnessDetailLoader({super.key, this.profile});

  @override
  State<WellnessDetailLoader> createState() => _WellnessDetailLoaderState();
}

WellnessFunctionalAgeInsight? _buildWellnessDetailAgeIsolate(
  ({
    UserProfile profile,
    WellnessSnapshot snapshot,
    List<TrainingSession> sessions,
    DateTime referenceDate,
  })
  args,
) {
  return const WellnessFunctionalAgeService().build(
    profile: args.profile,
    snapshot: args.snapshot,
    sessions: args.sessions,
    referenceDate: args.referenceDate,
    vo2Service: Vo2MaxEstimationService(),
  );
}

class _WellnessDetailLoaderState extends State<WellnessDetailLoader> {
  bool _loading = true;
  late WellnessSnapshot _snapshot;
  late List<WellnessSourceInfo> _sources;
  WellnessFunctionalAgeInsight? _insight;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profileFuture = widget.profile != null
        ? Future<UserProfile>.value(widget.profile!)
        : UserProfileService().getProfile();
    final snapshotFuture = WellnessService.instance.getSnapshot();
    final sourcesFuture = WellnessService.instance.getSources();
    final sessionsFuture = TrainingService().getAllTrainingSessions();

    final results = await Future.wait<Object>([
      profileFuture,
      snapshotFuture,
      sourcesFuture,
      sessionsFuture,
    ]);
    final profile = results[0] as UserProfile;
    final snapshot = results[1] as WellnessSnapshot;
    final sources = results[2] as List<WellnessSourceInfo>;
    final sessions = results[3] as List<TrainingSession>;

    final insight = await compute(_buildWellnessDetailAgeIsolate, (
      profile: profile,
      snapshot: snapshot,
      sessions: List<TrainingSession>.unmodifiable(sessions),
      referenceDate: DateTime.now(),
    ));

    if (mounted) {
      setState(() {
        _snapshot = snapshot;
        _sources = sources;
        _insight = insight;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(semanticsLabel: 'Loading screen'),
          ),
        ),
      );
    }
    return WellnessDetailScreen(
      snapshot: _snapshot,
      sources: _sources,
      functionalAgeInsight: _insight,
      onOpenSources: () {
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/device_signal_command_screen',
            title: 'Device Signal Command',
            builder: (context) =>
                DeviceSignalCommandScreen(onUpdated: () async {}),
          ),
        );
      },
    );
  }
}

class UnityWorldLoader extends StatefulWidget {
  final UserProfile? profile;
  final bool isTab;
  final int refreshRevision;
  const UnityWorldLoader({
    super.key,
    this.profile,
    this.isTab = false,
    this.refreshRevision = 0,
  });

  @override
  State<UnityWorldLoader> createState() => _UnityWorldLoaderState();
}

class _UnityWorldLoaderState extends State<UnityWorldLoader> {
  bool _loading = true;
  late GameModeAthlete _athlete;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant UnityWorldLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile?.name != widget.profile?.name ||
        oldWidget.refreshRevision != widget.refreshRevision) {
      _load();
    }
  }

  Future<void> _load() async {
    final profile = widget.profile ?? await UserProfileService().getProfile();
    final athlete = await GameModeService().getAthlete(
      profileName: profile.name,
    );
    if (mounted) {
      setState(() {
        _athlete = athlete;
        _loading = false;
      });
    }
  }

  String _campusAtmosphereKeyNow() {
    final hour = DateTime.now().hour;
    if (hour < 6) return 'night';
    if (hour < 10) return 'dawn';
    if (hour < 17) return 'day';
    if (hour < 21) return 'dusk';
    return 'night';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: Semantics(
                  liveRegion: true,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2.0,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFF007AFF),
                    ),
                    semanticsLabel: 'Loading screen',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'RUNCYRA 3D',
                style: TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return UnityWorldScreen(
      athlete: _athlete,
      initialAtmosphereKey: _campusAtmosphereKeyNow(),
      isTab: widget.isTab,
    );
  }
}

class SponsorScreenLoader extends StatefulWidget {
  final UserProfile? profile;
  const SponsorScreenLoader({super.key, this.profile});

  @override
  State<SponsorScreenLoader> createState() => _SponsorScreenLoaderState();
}

class _SponsorScreenLoaderState extends State<SponsorScreenLoader> {
  bool _loading = true;
  late GameModeAthlete _athlete;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = widget.profile ?? await UserProfileService().getProfile();
    final athlete = await GameModeService().getAthlete(
      profileName: profile.name,
    );
    if (mounted) {
      setState(() {
        _athlete = athlete;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(semanticsLabel: 'Loading screen'),
          ),
        ),
      );
    }
    return SponsorScreen(
      state: SponsorState(
        contractId: '',
        prestige: _athlete.prestige,
        fans: _athlete.fans,
        raceWins: _athlete.wins,
      ),
    );
  }
}

class CalendarScreenLoader extends StatefulWidget {
  final UserProfile? profile;
  const CalendarScreenLoader({super.key, this.profile});

  @override
  State<CalendarScreenLoader> createState() => _CalendarScreenLoaderState();
}

class _CalendarScreenLoaderState extends State<CalendarScreenLoader> {
  bool _loading = true;
  late GameModeAthlete _athlete;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = widget.profile ?? await UserProfileService().getProfile();
    final athlete = await GameModeService().getAthlete(
      profileName: profile.name,
    );
    if (mounted) {
      setState(() {
        _athlete = athlete;
        _loading = false;
      });
    }
  }

  String _careerTierRouteValue(GameModeAthlete athlete) {
    final overall = athlete.overall;
    if (overall >= 92) return 'world';
    if (overall >= 82) return 'continental';
    if (overall >= 72) return 'national';
    if (overall >= 62) return 'regional';
    return 'local';
  }

  CalendarData _buildSeasonCalendarData(GameModeAthlete athlete) {
    const meetLabels = <String>[
      'Academy Opener',
      'Regional Test',
      'National Window',
      'Diamond Night',
      'Continental Finals',
      'Season Championship',
    ];
    final currentWeek = athlete.seasonWeek.clamp(1, meetLabels.length).toInt();
    final weeks = List<CalendarWeek>.generate(meetLabels.length, (index) {
      final week = index + 1;
      return CalendarWeek(
        week: week,
        hasMeet: true,
        meetId: '${meetLabels[index].toLowerCase().replaceAll(' ', '_')}_$week',
        eventName: athlete.focusEvent,
        round: index == meetLabels.length - 1 ? 'championship' : 'final',
        completed: week < currentWeek,
        tier: _careerTierRouteValue(athlete),
        isActive: week == currentWeek,
        isFuture: week > currentWeek,
        weekLabel: 'Week $week',
      );
    });
    return CalendarData(
      season: athlete.season,
      currentWeek: currentWeek,
      tier: _careerTierRouteValue(athlete),
      weeks: weeks,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(semanticsLabel: 'Loading screen'),
          ),
        ),
      );
    }
    return CalendarScreen(data: _buildSeasonCalendarData(_athlete));
  }
}

class TalentTreeScreenLoader extends StatefulWidget {
  final UserProfile? profile;
  const TalentTreeScreenLoader({super.key, this.profile});

  @override
  State<TalentTreeScreenLoader> createState() => _TalentTreeScreenLoaderState();
}

class _TalentTreeScreenLoaderState extends State<TalentTreeScreenLoader> {
  bool _loading = true;
  late GameModeAthlete _athlete;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = widget.profile ?? await UserProfileService().getProfile();
    final athlete = await GameModeService().getAthlete(
      profileName: profile.name,
    );
    if (mounted) {
      setState(() {
        _athlete = athlete;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(semanticsLabel: 'Loading screen'),
          ),
        ),
      );
    }
    return TalentTreeScreen(athlete: _athlete);
  }
}

class TrainingScreenLoader extends StatefulWidget {
  final UserProfile? profile;
  const TrainingScreenLoader({super.key, this.profile});

  @override
  State<TrainingScreenLoader> createState() => _TrainingScreenLoaderState();
}

class _TrainingScreenLoaderState extends State<TrainingScreenLoader> {
  bool _loading = true;
  late GameModeAthlete _athlete;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = widget.profile ?? await UserProfileService().getProfile();
    final athlete = await GameModeService().getAthlete(
      profileName: profile.name,
    );
    if (mounted) {
      setState(() {
        _athlete = athlete;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(semanticsLabel: 'Loading screen'),
          ),
        ),
      );
    }
    return TrainingScreen(
      energy: _athlete.energy,
      morale: _athlete.morale,
      coins: 0,
      trainingLoad: (_athlete.trainingSessions * 12).clamp(0, 100),
      injuryStatus: 'healthy',
    );
  }
}

class PhysioRehabScreenLoader extends StatefulWidget {
  final UserProfile? profile;
  const PhysioRehabScreenLoader({super.key, this.profile});

  @override
  State<PhysioRehabScreenLoader> createState() =>
      _PhysioRehabScreenLoaderState();
}

class _PhysioRehabScreenLoaderState extends State<PhysioRehabScreenLoader> {
  bool _loading = true;
  late GameModeAthlete _athlete;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = widget.profile ?? await UserProfileService().getProfile();
    final athlete = await GameModeService().getAthlete(
      profileName: profile.name,
    );
    if (mounted) {
      setState(() {
        _athlete = athlete;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(semanticsLabel: 'Loading screen'),
          ),
        ),
      );
    }
    return PhysioRehabScreen(athlete: _athlete);
  }
}

class RhythmRunnerScreenLoader extends StatefulWidget {
  final UserProfile? profile;
  const RhythmRunnerScreenLoader({super.key, this.profile});

  @override
  State<RhythmRunnerScreenLoader> createState() =>
      _RhythmRunnerScreenLoaderState();
}

class _RhythmRunnerScreenLoaderState extends State<RhythmRunnerScreenLoader> {
  bool _loading = true;
  late GameModeAthlete _athlete;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = widget.profile ?? await UserProfileService().getProfile();
    final athlete = await GameModeService().getAthlete(
      profileName: profile.name,
    );
    if (mounted) {
      setState(() {
        _athlete = athlete;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(semanticsLabel: 'Loading screen'),
          ),
        ),
      );
    }
    return RhythmRunnerScreen(athlete: _athlete);
  }
}

class StatsScreenLoader extends StatefulWidget {
  final UserProfile? profile;
  const StatsScreenLoader({super.key, this.profile});

  @override
  State<StatsScreenLoader> createState() => _StatsScreenLoaderState();
}

class _StatsScreenLoaderState extends State<StatsScreenLoader> {
  bool _loading = true;
  late GameModeAthlete _athlete;
  late GameLeaderboardSnapshot _leaderboard;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = widget.profile ?? await UserProfileService().getProfile();
    final athlete = await GameModeService().getAthlete(
      profileName: profile.name,
    );
    final leaderboard = await GameLeaderboardService().getSnapshot(
      profile: profile,
      athlete: athlete,
    );
    if (mounted) {
      setState(() {
        _athlete = athlete;
        _leaderboard = leaderboard;
        _loading = false;
      });
    }
  }

  AthleteStatsData _buildAthleteStatsData(
    GameModeAthlete athlete,
    GameLeaderboardSnapshot leaderboard,
  ) {
    final current = leaderboard.currentUser;
    int xpForLevel(int level) => math.max(40, level * 120);
    int xpNextForLevel(int level) => math.max(200, level * 200);
    final personalBests = current.bestByEvent.entries
        .where((entry) => entry.value > 0)
        .map(
          (entry) => PBEntry(
            event: entry.key,
            time: entry.value,
            season: athlete.season,
          ),
        )
        .toList(growable: false);
    return AthleteStatsData(
      speedLevel: athlete.speed,
      speedXP: xpForLevel(athlete.speed),
      speedXPNext: xpNextForLevel(athlete.speed),
      enduranceLevel: athlete.endurance,
      enduranceXP: xpForLevel(athlete.endurance),
      enduranceXPNext: xpNextForLevel(athlete.endurance),
      strengthLevel: athlete.power,
      strengthXP: xpForLevel(athlete.power),
      strengthXPNext: xpNextForLevel(athlete.power),
      techniqueLevel: athlete.technique,
      techniqueXP: xpForLevel(athlete.technique),
      techniqueXPNext: xpNextForLevel(athlete.technique),
      mentalLevel: athlete.mental,
      mentalXP: xpForLevel(athlete.mental),
      mentalXPNext: xpNextForLevel(athlete.mental),
      prestige: athlete.prestige,
      racesRun: athlete.raceCount,
      raceWins: athlete.wins,
      podiumFinishes: athlete.podiums,
      goldMedals: athlete.raceHistory
          .where((result) => result.place == 1)
          .length,
      silverMedals: athlete.raceHistory
          .where((result) => result.place == 2)
          .length,
      bronzeMedals: athlete.raceHistory
          .where((result) => result.place == 3)
          .length,
      nationalRank: current.rank ?? 999,
      worldRank: current.rank ?? 999,
      fans: athlete.fans,
      personalBests: personalBests,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(semanticsLabel: 'Loading screen'),
          ),
        ),
      );
    }
    return StatsScreen(data: _buildAthleteStatsData(_athlete, _leaderboard));
  }
}

class AchievementsScreenLoader extends StatefulWidget {
  final UserProfile? profile;
  const AchievementsScreenLoader({super.key, this.profile});

  @override
  State<AchievementsScreenLoader> createState() =>
      _AchievementsScreenLoaderState();
}

class _AchievementsScreenLoaderState extends State<AchievementsScreenLoader> {
  bool _loading = true;
  late GameModeAthlete _athlete;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = widget.profile ?? await UserProfileService().getProfile();
    final athlete = await GameModeService().getAthlete(
      profileName: profile.name,
    );
    if (mounted) {
      setState(() {
        _athlete = athlete;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(semanticsLabel: 'Loading screen'),
          ),
        ),
      );
    }
    final hasPb = _athlete.raceHistory.any(
      (result) => result.summary.toLowerCase().contains('personal best'),
    );
    return AchievementsScreen(
      data: AchievementsData.fromGameState(
        wins: _athlete.wins,
        fans: _athlete.fans,
        prestige: _athlete.prestige,
        hasPb: hasPb,
      ),
    );
  }
}

class SocialHubScreenLoader extends StatefulWidget {
  final UserProfile? profile;
  const SocialHubScreenLoader({super.key, this.profile});

  @override
  State<SocialHubScreenLoader> createState() => _SocialHubScreenLoaderState();
}

class _SocialHubScreenLoaderState extends State<SocialHubScreenLoader> {
  bool _loading = true;
  late UserProfile _profile;
  SocialEngagementSnapshot? _social;
  ChallengeHubSnapshot? _challenges;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _profile = widget.profile ?? await UserProfileService().getProfile();
    final identityFuture = AthleteIdentityService().load(
      fallbackName: _profile.name,
    );
    final athleteFuture = GameModeService().getAthlete(
      profileName: _profile.name,
    );
    final sessionsFuture = TrainingService().getAllTrainingSessions();
    final challengesFuture = ChallengeHubService().build(profile: _profile);
    final streakDaysFuture = StreakService().getCurrentStreak();
    await Future.wait([
      identityFuture,
      athleteFuture,
      sessionsFuture,
      challengesFuture,
      streakDaysFuture,
    ]);
    final identity = await identityFuture;
    final athlete = await athleteFuture;
    final sessions = await sessionsFuture;
    final challenges = await challengesFuture;
    final streakDays = await streakDaysFuture;
    final leaderboard = await GameLeaderboardService().getSnapshot(
      profile: _profile,
      athlete: athlete,
    );

    final social = const SocialEngagementService().build(
      identity: identity,
      profile: _profile,
      athlete: athlete,
      leaderboard: leaderboard,
      sessions: sessions,
      challenges: challenges,
      streakDays: streakDays,
    );

    if (mounted) {
      setState(() {
        _social = social;
        _challenges = challenges;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(semanticsLabel: 'Loading screen'),
          ),
        ),
      );
    }
    return SocialHubScreen(
      social: _social!,
      challenges: _challenges!,
      onOpenChallengeForge: () {
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/challenge_control_center_screen',
            title: 'Challenge Control Center',
            builder: (context) =>
                ChallengeControlCenterScreen(profile: _profile),
          ),
        );
      },
      onOpenGame: () {
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/challenge_control_center_screen',
            title: 'Challenge Control Center',
            builder: (context) =>
                ChallengeControlCenterScreen(profile: _profile),
          ),
        );
      },
      onOpenAthletics: () {
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/review_inbox_command_screen',
            title: 'Review Inbox Command',
            builder: (context) => ReviewInboxCommandScreen(profile: _profile),
          ),
        );
      },
      onOpenShareCards: () {
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/widget_studio_screen',
            title: 'Widget Studio',
            builder: (context) => WidgetStudioScreen(profile: _profile),
          ),
        );
      },
      onForgeMission: () {
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/challenge_control_center_screen',
            title: 'Challenge Control Center',
            builder: (context) =>
                ChallengeControlCenterScreen(profile: _profile),
          ),
        );
      },
    );
  }
}
