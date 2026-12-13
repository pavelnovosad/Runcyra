import '../../models/training/exercise_models.dart';

/// Metadata definition for a catalog exercise.
class CatalogExerciseDefinition {
  final String id;
  final String englishName;
  final String czechName;
  final List<String> aliases;
  final MuscleGroup primaryMuscle;
  final List<MuscleGroup> secondaryMuscles;
  final bool isBodyweight;
  final String category;

  const CatalogExerciseDefinition({
    required this.id,
    required this.englishName,
    required this.czechName,
    required this.aliases,
    required this.primaryMuscle,
    this.secondaryMuscles = const [],
    this.isBodyweight = false,
    this.category = 'Síla',
  });
}

/// Offline exercise dictionary with 60+ exercises and fuzzy matching.
class ExerciseCatalog {
  ExerciseCatalog._();

  static final ExerciseCatalog instance = ExerciseCatalog._();
  static final RegExp _punctuationRe = RegExp(r'[,:;\-_/()\[\]+]');
  static final RegExp _whitespaceRe = RegExp(r'\s+');

  /// Comprehensive list of 65+ strength training exercises with Czech & English aliases.
  static const List<CatalogExerciseDefinition> allExercises = [
    // --- CHEST (HRUDNÍK) ---
    CatalogExerciseDefinition(
      id: 'bench_press',
      englishName: 'Bench Press',
      czechName: 'Benchpress (Tlak na rovné lavici)',
      aliases: [
        'bench',
        'bench press',
        'benč',
        'bp',
        'tlak na lavici',
        'tlak s velkou cinkou na rovne',
        'flat bench',
      ],
      primaryMuscle: MuscleGroup.chest,
      secondaryMuscles: [MuscleGroup.triceps, MuscleGroup.frontDelts],
      category: 'Hrudník',
    ),
    CatalogExerciseDefinition(
      id: 'incline_dumbbell_press',
      englishName: 'Incline Dumbbell Press',
      czechName: 'Tlaky jednoručkami na šikmé lavici',
      aliases: [
        'tlaky jr',
        'tlaky jednoručky',
        'sikma lavice jr',
        'incline db press',
        'tlaky na sikme',
        'incline dumbbell',
      ],
      primaryMuscle: MuscleGroup.chest,
      secondaryMuscles: [MuscleGroup.frontDelts, MuscleGroup.triceps],
      category: 'Hrudník',
    ),
    CatalogExerciseDefinition(
      id: 'flat_dumbbell_press',
      englishName: 'Flat Dumbbell Press',
      czechName: 'Tlaky s jednoručkami na rovné lavici',
      aliases: [
        'tlaky rovna jr',
        'db bench',
        'dumbbell bench press',
        'tlaky jednoruckami',
      ],
      primaryMuscle: MuscleGroup.chest,
      secondaryMuscles: [MuscleGroup.triceps, MuscleGroup.frontDelts],
      category: 'Hrudník',
    ),
    CatalogExerciseDefinition(
      id: 'incline_barbell_press',
      englishName: 'Incline Barbell Bench Press',
      czechName: 'Benchpress na šikmé lavici nahoru',
      aliases: [
        'incline bench',
        'bench sikma',
        'incline bp',
        'benchpress sikma',
      ],
      primaryMuscle: MuscleGroup.chest,
      secondaryMuscles: [MuscleGroup.frontDelts, MuscleGroup.triceps],
      category: 'Hrudník',
    ),
    CatalogExerciseDefinition(
      id: 'dips_chest',
      englishName: 'Chest Dips',
      czechName: 'Kliky na bradlech (Dipy)',
      aliases: ['dipy', 'dips', 'bradla', 'kliky na bradlech', 'chest dips'],
      primaryMuscle: MuscleGroup.chest,
      secondaryMuscles: [MuscleGroup.triceps, MuscleGroup.frontDelts],
      isBodyweight: true,
      category: 'Hrudník',
    ),
    CatalogExerciseDefinition(
      id: 'push_ups',
      englishName: 'Push Ups',
      czechName: 'Kliky na zemi',
      aliases: ['kliky', 'pushups', 'push ups', 'klik'],
      primaryMuscle: MuscleGroup.chest,
      secondaryMuscles: [
        MuscleGroup.triceps,
        MuscleGroup.frontDelts,
        MuscleGroup.absCore,
      ],
      isBodyweight: true,
      category: 'Hrudník',
    ),
    CatalogExerciseDefinition(
      id: 'dumbbell_flyes',
      englishName: 'Dumbbell Flyes',
      czechName: 'Rozpažování s jednoručkami na lavici',
      aliases: ['rozpazky', 'rozpazovani', 'db flyes', 'flyes', 'rozpazky jr'],
      primaryMuscle: MuscleGroup.chest,
      secondaryMuscles: [MuscleGroup.frontDelts],
      category: 'Hrudník',
    ),
    CatalogExerciseDefinition(
      id: 'cable_crossover',
      englishName: 'Cable Crossover',
      czechName: 'Protisměrné kladky na prsa',
      aliases: [
        'kladky prsa',
        'cable crossover',
        'crossover',
        'protismerne kladky',
      ],
      primaryMuscle: MuscleGroup.chest,
      secondaryMuscles: [MuscleGroup.frontDelts],
      category: 'Hrudník',
    ),
    CatalogExerciseDefinition(
      id: 'machine_chest_press',
      englishName: 'Machine Chest Press',
      czechName: 'Tlaky na prsním stroji',
      aliases: ['chest press', 'tlaky stroj', 'prsní stroj', 'machine press'],
      primaryMuscle: MuscleGroup.chest,
      secondaryMuscles: [MuscleGroup.triceps, MuscleGroup.frontDelts],
      category: 'Hrudník',
    ),

    // --- BACK (ZÁDA) ---
    CatalogExerciseDefinition(
      id: 'deadlift',
      englishName: 'Barbell Deadlift',
      czechName: 'Mrtvý tah (Deadlift)',
      aliases: [
        'deadlift',
        'mrtvy tah',
        'mrtvola',
        'dl',
        'mrtvy tah velka cinka',
      ],
      primaryMuscle: MuscleGroup.back,
      secondaryMuscles: [
        MuscleGroup.hamstrings,
        MuscleGroup.glutes,
        MuscleGroup.traps,
        MuscleGroup.lowerBack,
        MuscleGroup.forearms,
      ],
      category: 'Záda',
    ),
    CatalogExerciseDefinition(
      id: 'pull_ups',
      englishName: 'Pull Ups',
      czechName: 'Shyby nadhmatem',
      aliases: [
        'shyby',
        'pull ups',
        'pullups',
        'hrazda',
        'shyby nadhmat',
        'nadhmat',
      ],
      primaryMuscle: MuscleGroup.lats,
      secondaryMuscles: [
        MuscleGroup.back,
        MuscleGroup.biceps,
        MuscleGroup.forearms,
      ],
      isBodyweight: true,
      category: 'Záda',
    ),
    CatalogExerciseDefinition(
      id: 'chin_ups',
      englishName: 'Chin Ups',
      czechName: 'Shyby podhmatem',
      aliases: ['chin ups', 'chinups', 'shyby podhmat', 'podhmat'],
      primaryMuscle: MuscleGroup.lats,
      secondaryMuscles: [MuscleGroup.biceps, MuscleGroup.back],
      isBodyweight: true,
      category: 'Záda',
    ),
    CatalogExerciseDefinition(
      id: 'barbell_row',
      englishName: 'Bent-Over Barbell Row',
      czechName: 'Přítahy velké činky v předklonu',
      aliases: [
        'pritahy v predklonu',
        'barbell row',
        'pritahy vc',
        'veslovani v predklonu',
        'bb row',
        'pritahy vc v predklonu',
      ],
      primaryMuscle: MuscleGroup.back,
      secondaryMuscles: [
        MuscleGroup.lats,
        MuscleGroup.biceps,
        MuscleGroup.rearDelts,
        MuscleGroup.lowerBack,
      ],
      category: 'Záda',
    ),
    CatalogExerciseDefinition(
      id: 'lat_pulldown',
      englishName: 'Lat Pulldown',
      czechName: 'Stahování horní kladky na hrudník',
      aliases: [
        'horni kladka',
        'lat pulldown',
        'stahovani kladky',
        'kladka zada',
        'pulldown',
      ],
      primaryMuscle: MuscleGroup.lats,
      secondaryMuscles: [MuscleGroup.back, MuscleGroup.biceps],
      category: 'Záda',
    ),
    CatalogExerciseDefinition(
      id: 'seated_cable_row',
      englishName: 'Seated Cable Row',
      czechName: 'Přítahy spodní kladky v sedě (Veslování)',
      aliases: [
        'veslovani',
        'spodni kladka',
        'cable row',
        'seated row',
        'veslo',
      ],
      primaryMuscle: MuscleGroup.back,
      secondaryMuscles: [
        MuscleGroup.lats,
        MuscleGroup.biceps,
        MuscleGroup.rearDelts,
      ],
      category: 'Záda',
    ),
    CatalogExerciseDefinition(
      id: 'dumbbell_row',
      englishName: 'Single-Arm Dumbbell Row',
      czechName: 'Přítahy jednoručky v předklonu o lavici',
      aliases: [
        'pritahy jr',
        'pritahy jednorucky',
        'db row',
        'dumbbell row',
        'veslovani s jednoruckou',
      ],
      primaryMuscle: MuscleGroup.lats,
      secondaryMuscles: [
        MuscleGroup.back,
        MuscleGroup.biceps,
        MuscleGroup.rearDelts,
      ],
      category: 'Záda',
    ),
    CatalogExerciseDefinition(
      id: 't_bar_row',
      englishName: 'T-Bar Row',
      czechName: 'Přítahy T-osy v předklonu',
      aliases: ['t-bar row', 't bar row', 't osa', 'pritahy t osa'],
      primaryMuscle: MuscleGroup.back,
      secondaryMuscles: [
        MuscleGroup.lats,
        MuscleGroup.biceps,
        MuscleGroup.traps,
      ],
      category: 'Záda',
    ),
    CatalogExerciseDefinition(
      id: 'straight_arm_pulldown',
      englishName: 'Straight-Arm Pulldown',
      czechName: 'Pullover na kladce s napnutýma rukama',
      aliases: [
        'straight arm pulldown',
        'pullover kladka',
        'stahovani kladky natazenyma rukama',
      ],
      primaryMuscle: MuscleGroup.lats,
      secondaryMuscles: [MuscleGroup.chest, MuscleGroup.triceps],
      category: 'Záda',
    ),
    CatalogExerciseDefinition(
      id: 'hyperextension',
      englishName: 'Hyperextensions',
      czechName: 'Hyperextenze (Zanožování / Vzpřimování)',
      aliases: ['hyperextenze', 'back extension', 'vzpřimování', 'zanozovani'],
      primaryMuscle: MuscleGroup.lowerBack,
      secondaryMuscles: [MuscleGroup.glutes, MuscleGroup.hamstrings],
      isBodyweight: true,
      category: 'Záda',
    ),
    CatalogExerciseDefinition(
      id: 'shrugs',
      englishName: 'Barbell/Dumbbell Shrugs',
      czechName: 'Krčení ramen (Trapézy / Šrugy)',
      aliases: ['krceni ramen', 'shrugs', 'trapezy', 'srugs', 'krčení'],
      primaryMuscle: MuscleGroup.traps,
      secondaryMuscles: [MuscleGroup.forearms],
      category: 'Záda',
    ),

    // --- LEGS (NOHY & HÝŽDĚ) ---
    CatalogExerciseDefinition(
      id: 'barbell_back_squat',
      englishName: 'Barbell Back Squat',
      czechName: 'Dřep s velkou činkou na zádech',
      aliases: [
        'drep',
        'drepy',
        'squat',
        'back squat',
        'dřep',
        'dřepy',
        'squats',
        'drepy vc',
      ],
      primaryMuscle: MuscleGroup.quadriceps,
      secondaryMuscles: [
        MuscleGroup.glutes,
        MuscleGroup.hamstrings,
        MuscleGroup.absCore,
        MuscleGroup.lowerBack,
      ],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'front_squat',
      englishName: 'Front Squat',
      czechName: 'Přední dřep s činkou',
      aliases: ['predni drep', 'front squat', 'front squats', 'přední dřep'],
      primaryMuscle: MuscleGroup.quadriceps,
      secondaryMuscles: [MuscleGroup.glutes, MuscleGroup.absCore],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'leg_press',
      englishName: 'Leg Press',
      czechName: 'Legpress (Tlaky nohama na stroji)',
      aliases: ['leg press', 'legpress', 'tlaky nohy', 'leg-press'],
      primaryMuscle: MuscleGroup.quadriceps,
      secondaryMuscles: [MuscleGroup.glutes, MuscleGroup.hamstrings],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'romanian_deadlift',
      englishName: 'Romanian Deadlift (RDL)',
      czechName: 'Rumunský mrtvý tah (RDL)',
      aliases: [
        'rdl',
        'rumunsky mrtvy tah',
        'rumuny',
        'romanian deadlift',
        'rumunsky',
      ],
      primaryMuscle: MuscleGroup.hamstrings,
      secondaryMuscles: [MuscleGroup.glutes, MuscleGroup.lowerBack],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'bulgarian_split_squat',
      englishName: 'Bulgarian Split Squat',
      czechName: 'Bulharské dřepy',
      aliases: [
        'bulharske drepy',
        'bulhary',
        'bulgarian split squat',
        'split squat',
        'bulharsky drep',
      ],
      primaryMuscle: MuscleGroup.quadriceps,
      secondaryMuscles: [MuscleGroup.glutes, MuscleGroup.hamstrings],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'walking_lunges',
      englishName: 'Walking Lunges',
      czechName: 'Výpady v chůzi s jednoručkami',
      aliases: [
        'vypady',
        'vypady v chuzi',
        'lunges',
        'walking lunges',
        'výpady',
      ],
      primaryMuscle: MuscleGroup.quadriceps,
      secondaryMuscles: [MuscleGroup.glutes, MuscleGroup.hamstrings],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'leg_extension',
      englishName: 'Leg Extensions',
      czechName: 'Předkopávání na stroji',
      aliases: [
        'predkopavani',
        'leg extension',
        'predkopy',
        'předkopávání',
        'leg extensions',
      ],
      primaryMuscle: MuscleGroup.quadriceps,
      secondaryMuscles: [],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'leg_curl',
      englishName: 'Leg Curls (Hamstring Curls)',
      czechName: 'Zakopávání na stroji v leže/sedě',
      aliases: [
        'zakopavani',
        'leg curl',
        'zakopy',
        'zakopávání',
        'hamstring curls',
      ],
      primaryMuscle: MuscleGroup.hamstrings,
      secondaryMuscles: [MuscleGroup.glutes],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'hip_thrust',
      englishName: 'Barbell Hip Thrust',
      czechName: 'Hip Thrust (Zvedání pánve s velkou činkou)',
      aliases: [
        'hip thrust',
        'hipthrust',
        'zvedani panve',
        'thrust',
        'glute bridges',
      ],
      primaryMuscle: MuscleGroup.glutes,
      secondaryMuscles: [MuscleGroup.hamstrings, MuscleGroup.absCore],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'standing_calf_raise',
      englishName: 'Standing Calf Raises',
      czechName: 'Výpony na lýtka ve stoje',
      aliases: ['vypony', 'lytka', 'calf raises', 'vypony ve stoje', 'výpony'],
      primaryMuscle: MuscleGroup.calves,
      secondaryMuscles: [],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'seated_calf_raise',
      englishName: 'Seated Calf Raises',
      czechName: 'Výpony na lýtka v sedě',
      aliases: ['vypony v sede', 'seated calf', 'lytka v sede'],
      primaryMuscle: MuscleGroup.calves,
      secondaryMuscles: [],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'hack_squat',
      englishName: 'Hack Squat',
      czechName: 'Hack dřep na stroji',
      aliases: ['hack drep', 'hack squat', 'hacksquat', 'hacken'],
      primaryMuscle: MuscleGroup.quadriceps,
      secondaryMuscles: [MuscleGroup.glutes],
      category: 'Nohy',
    ),
    CatalogExerciseDefinition(
      id: 'goblet_squat',
      englishName: 'Goblet Squat',
      czechName: 'Goblet dřep s jednoručkou/kettlebellem',
      aliases: ['goblet drep', 'goblet squat', 'goblet'],
      primaryMuscle: MuscleGroup.quadriceps,
      secondaryMuscles: [MuscleGroup.glutes, MuscleGroup.absCore],
      category: 'Nohy',
    ),

    // --- SHOULDERS (RAMENA) ---
    CatalogExerciseDefinition(
      id: 'overhead_press',
      englishName: 'Overhead Press (OHP)',
      czechName: 'Military press (Tlaky nad hlavu s velkou činkou)',
      aliases: [
        'military press',
        'ohp',
        'overhead press',
        'tlak nad hlavu',
        'tlaky vc nad hlavu',
        'military',
      ],
      primaryMuscle: MuscleGroup.shoulders,
      secondaryMuscles: [
        MuscleGroup.frontDelts,
        MuscleGroup.triceps,
        MuscleGroup.traps,
        MuscleGroup.absCore,
      ],
      category: 'Ramena',
    ),
    CatalogExerciseDefinition(
      id: 'dumbbell_shoulder_press',
      englishName: 'Dumbbell Shoulder Press',
      czechName: 'Tlaky s jednoručkami na ramena v sedě',
      aliases: [
        'tlaky ramena jr',
        'db shoulder press',
        'tlaky na ramena',
        'ramena jr',
        'dumbbell press',
      ],
      primaryMuscle: MuscleGroup.shoulders,
      secondaryMuscles: [MuscleGroup.frontDelts, MuscleGroup.triceps],
      category: 'Ramena',
    ),
    CatalogExerciseDefinition(
      id: 'lateral_raises',
      englishName: 'Dumbbell Lateral Raises',
      czechName: 'Upažování s jednoručkami ve stoje (Střední ramena)',
      aliases: [
        'upazovani',
        'lateral raises',
        'upazky',
        'strední ramena',
        'upažování',
        'side lateral',
      ],
      primaryMuscle: MuscleGroup.sideDelts,
      secondaryMuscles: [MuscleGroup.shoulders, MuscleGroup.traps],
      category: 'Ramena',
    ),
    CatalogExerciseDefinition(
      id: 'face_pulls',
      englishName: 'Face Pulls',
      czechName: 'Face pulls na kladce s lanem',
      aliases: [
        'face pulls',
        'face pull',
        'facepulls',
        'facepull',
        'pritahy k obliceji',
      ],
      primaryMuscle: MuscleGroup.rearDelts,
      secondaryMuscles: [MuscleGroup.traps, MuscleGroup.back],
      category: 'Ramena',
    ),
    CatalogExerciseDefinition(
      id: 'rear_delt_flyes',
      englishName: 'Rear Delt Flyes / Reverse Pec Deck',
      czechName: 'Zapažování na zadní ramena (Reverse Flyes)',
      aliases: [
        'zapazovani',
        'zadni ramena',
        'rear delt flyes',
        'reverse pec deck',
        'zadni delty',
      ],
      primaryMuscle: MuscleGroup.rearDelts,
      secondaryMuscles: [MuscleGroup.traps, MuscleGroup.back],
      category: 'Ramena',
    ),
    CatalogExerciseDefinition(
      id: 'front_raises',
      englishName: 'Front Raises',
      czechName: 'Předpažování s jednoručkami/kotoučem',
      aliases: ['predpazovani', 'front raises', 'predpazky', 'front raise'],
      primaryMuscle: MuscleGroup.frontDelts,
      secondaryMuscles: [MuscleGroup.shoulders],
      category: 'Ramena',
    ),
    CatalogExerciseDefinition(
      id: 'arnold_press',
      englishName: 'Arnold Press',
      czechName: 'Arnoldovy tlaky na ramena',
      aliases: ['arnold press', 'arnoldovy tlaky', 'arnold'],
      primaryMuscle: MuscleGroup.shoulders,
      secondaryMuscles: [MuscleGroup.frontDelts, MuscleGroup.triceps],
      category: 'Ramena',
    ),
    CatalogExerciseDefinition(
      id: 'upright_row',
      englishName: 'Upright Row',
      czechName: 'Přítahy činky k bradě',
      aliases: ['pritahy k brade', 'upright row', 'pritahy brada'],
      primaryMuscle: MuscleGroup.sideDelts,
      secondaryMuscles: [MuscleGroup.traps, MuscleGroup.biceps],
      category: 'Ramena',
    ),

    // --- ARMS: BICEPS & FOREARMS ---
    CatalogExerciseDefinition(
      id: 'barbell_biceps_curl',
      englishName: 'Barbell Biceps Curl',
      czechName: 'Bicepsový zdvih s velkou činkou (EZ)',
      aliases: [
        'biceps zdvih',
        'bicepsovy zdvih',
        'barbell curl',
        'biceps vc',
        'ez zdvih',
        'biceps s velkou cinkou',
      ],
      primaryMuscle: MuscleGroup.biceps,
      secondaryMuscles: [MuscleGroup.forearms],
      category: 'Paže',
    ),
    CatalogExerciseDefinition(
      id: 'dumbbell_biceps_curl',
      englishName: 'Dumbbell Biceps Curl',
      czechName: 'Bicepsový zdvih s jednoručkami',
      aliases: [
        'biceps jr',
        'dumbbell curl',
        'biceps jednorucky',
        'biceps s jednoruckami',
      ],
      primaryMuscle: MuscleGroup.biceps,
      secondaryMuscles: [MuscleGroup.forearms],
      category: 'Paže',
    ),
    CatalogExerciseDefinition(
      id: 'hammer_curl',
      englishName: 'Hammer Curls',
      czechName: 'Kladivové zdvihy (Kladiva)',
      aliases: [
        'kladiva',
        'hammer curl',
        'hammer curls',
        'kladivove zdvihy',
        'kladivovy zdvih',
      ],
      primaryMuscle: MuscleGroup.biceps,
      secondaryMuscles: [MuscleGroup.forearms],
      category: 'Paže',
    ),
    CatalogExerciseDefinition(
      id: 'preacher_curl',
      englishName: 'Preacher Curl (Scott Bench)',
      czechName: 'Bicepsový zdvih na Scottově lavici',
      aliases: [
        'scottova lavice',
        'preacher curl',
        'scottovka',
        'biceps na scotta',
      ],
      primaryMuscle: MuscleGroup.biceps,
      secondaryMuscles: [MuscleGroup.forearms],
      category: 'Paže',
    ),
    CatalogExerciseDefinition(
      id: 'incline_dumbbell_curl',
      englishName: 'Incline Dumbbell Curl',
      czechName: 'Bicepsový zdvih v sedě na šikmé lavici',
      aliases: ['incline curl', 'biceps na sikme', 'incline db curl'],
      primaryMuscle: MuscleGroup.biceps,
      secondaryMuscles: [MuscleGroup.forearms],
      category: 'Paže',
    ),
    CatalogExerciseDefinition(
      id: 'concentration_curl',
      englishName: 'Concentration Curl',
      czechName: 'Koncentrovaný bicepsový zdvih s oporou lokte',
      aliases: ['koncentrovany zdvih', 'concentration curl', 'koncentrak'],
      primaryMuscle: MuscleGroup.biceps,
      secondaryMuscles: [],
      category: 'Paže',
    ),
    CatalogExerciseDefinition(
      id: 'wrist_curls',
      englishName: 'Wrist Curls',
      czechName: 'Klopení zápěstí na předloktí',
      aliases: [
        'predlokti',
        'wrist curl',
        'klopeni zapesti',
        'predlokti cinka',
      ],
      primaryMuscle: MuscleGroup.forearms,
      secondaryMuscles: [],
      category: 'Paže',
    ),

    // --- ARMS: TRICEPS ---
    CatalogExerciseDefinition(
      id: 'triceps_pushdown',
      englishName: 'Cable Triceps Pushdown',
      czechName: 'Stahování tricepsové kladky (Lano / Tyč)',
      aliases: [
        'triceps kladka',
        'triceps pushdown',
        'stahovani kladky triceps',
        'tricepsove stahovani',
        'triceps lano',
      ],
      primaryMuscle: MuscleGroup.triceps,
      secondaryMuscles: [],
      category: 'Paže',
    ),
    CatalogExerciseDefinition(
      id: 'skull_crushers',
      englishName: 'Skull Crushers (Lying Triceps Extension)',
      czechName: 'Francouzský tlak na lavici (EZ činka)',
      aliases: [
        'francouzsky tlak',
        'francouz',
        'skull crushers',
        'skull crusher',
        'triceps ez na lavici',
        'francouzske tlaky',
      ],
      primaryMuscle: MuscleGroup.triceps,
      secondaryMuscles: [MuscleGroup.forearms],
      category: 'Paže',
    ),
    CatalogExerciseDefinition(
      id: 'overhead_triceps_extension',
      englishName: 'Overhead Dumbbell/Cable Triceps Extension',
      czechName: 'Tricepsový tlak za hlavou s jednoručkou',
      aliases: [
        'triceps za hlavou',
        'overhead triceps',
        'tlak za hlavu triceps',
        'francouz za hlavou',
      ],
      primaryMuscle: MuscleGroup.triceps,
      secondaryMuscles: [],
      category: 'Paže',
    ),
    CatalogExerciseDefinition(
      id: 'close_grip_bench_press',
      englishName: 'Close-Grip Bench Press (CGBP)',
      czechName: 'Benchpress s úzkým úchopem',
      aliases: ['uzky bench', 'close grip bench', 'cgbp', 'bench na uzko'],
      primaryMuscle: MuscleGroup.triceps,
      secondaryMuscles: [MuscleGroup.chest, MuscleGroup.frontDelts],
      category: 'Paže',
    ),
    CatalogExerciseDefinition(
      id: 'bench_dips',
      englishName: 'Bench Dips',
      czechName: 'Kliky na lavičce vzad (Tricepsové dipy)',
      aliases: [
        'bench dipy',
        'bench dips',
        'kliky o lavicku',
        'triceps lavicka',
      ],
      primaryMuscle: MuscleGroup.triceps,
      secondaryMuscles: [MuscleGroup.frontDelts],
      isBodyweight: true,
      category: 'Paže',
    ),

    // --- CORE & ABS (BŘICHO & STŘED TĚLA) ---
    CatalogExerciseDefinition(
      id: 'plank',
      englishName: 'Plank',
      czechName: 'Plank (Prkno)',
      aliases: ['plank', 'prkno', 'drzeni v prkne', 'core plank'],
      primaryMuscle: MuscleGroup.absCore,
      secondaryMuscles: [MuscleGroup.shoulders, MuscleGroup.glutes],
      isBodyweight: true,
      category: 'Core',
    ),
    CatalogExerciseDefinition(
      id: 'hanging_leg_raises',
      englishName: 'Hanging Leg Raises',
      czechName: 'Přednožování ve visu na hrazdě',
      aliases: [
        'prednozovani',
        'hanging leg raises',
        'nohy ve visu',
        'bricho na hrazde',
        'leg raises',
      ],
      primaryMuscle: MuscleGroup.absCore,
      secondaryMuscles: [MuscleGroup.forearms],
      isBodyweight: true,
      category: 'Core',
    ),
    CatalogExerciseDefinition(
      id: 'ab_wheel_rollout',
      englishName: 'Ab Wheel Rollout',
      czechName: 'Rolování s kolečkem na břicho',
      aliases: ['ab wheel', 'kolecko', 'rolovani', 'ab rollout'],
      primaryMuscle: MuscleGroup.absCore,
      secondaryMuscles: [MuscleGroup.lats, MuscleGroup.shoulders],
      isBodyweight: true,
      category: 'Core',
    ),
    CatalogExerciseDefinition(
      id: 'crunches',
      englishName: 'Crunches / Sit-Ups',
      czechName: 'Zkracovačky / Sedy-lehy',
      aliases: [
        'zkracovacky',
        'sedy lehy',
        'crunches',
        'sit ups',
        'leh sedy',
        'zkracovačky',
      ],
      primaryMuscle: MuscleGroup.absCore,
      secondaryMuscles: [],
      isBodyweight: true,
      category: 'Core',
    ),
    CatalogExerciseDefinition(
      id: 'cable_woodchoppers',
      englishName: 'Cable Woodchoppers',
      czechName: 'Rotace s kladkou na šikmé břišní svaly',
      aliases: [
        'woodchopper',
        'rotace kladka',
        'woodchoppers',
        'sikme bricho kladka',
      ],
      primaryMuscle: MuscleGroup.absCore,
      secondaryMuscles: [MuscleGroup.shoulders],
      category: 'Core',
    ),
    CatalogExerciseDefinition(
      id: 'russian_twists',
      englishName: 'Russian Twists',
      czechName: 'Ruský twist s kotoučem',
      aliases: ['russian twist', 'rusky twist', 'twist', 'rotace v sede'],
      primaryMuscle: MuscleGroup.absCore,
      secondaryMuscles: [],
      category: 'Core',
    ),

    // --- ATHLETIC / COMPOUND MOVEMENTS ---
    CatalogExerciseDefinition(
      id: 'power_clean',
      englishName: 'Power Clean',
      czechName: 'Přemístění (Power Clean)',
      aliases: ['power clean', 'premisteni', 'clean', 'vzpírání přemístění'],
      primaryMuscle: MuscleGroup.back,
      secondaryMuscles: [
        MuscleGroup.traps,
        MuscleGroup.quadriceps,
        MuscleGroup.hamstrings,
        MuscleGroup.glutes,
        MuscleGroup.shoulders,
      ],
      category: 'Atletika',
    ),
    CatalogExerciseDefinition(
      id: 'kettlebell_swing',
      englishName: 'Kettlebell Swing',
      czechName: 'Kettlebell švih (Swing)',
      aliases: ['kettlebell swing', 'kb swing', 'swing', 'svih s kettlebellem'],
      primaryMuscle: MuscleGroup.glutes,
      secondaryMuscles: [
        MuscleGroup.hamstrings,
        MuscleGroup.lowerBack,
        MuscleGroup.absCore,
        MuscleGroup.shoulders,
      ],
      category: 'Atletika',
    ),
    CatalogExerciseDefinition(
      id: 'farmers_walk',
      englishName: 'Farmer\'s Walk',
      czechName: 'Farmářská chůze s činkami',
      aliases: ['farmers walk', 'farmarska chuze', 'farmer carry', 'farmari'],
      primaryMuscle: MuscleGroup.traps,
      secondaryMuscles: [
        MuscleGroup.forearms,
        MuscleGroup.absCore,
        MuscleGroup.calves,
      ],
      category: 'Atletika',
    ),
  ];

  /// Find matching catalog exercise using exact alias, substring, or Levenshtein distance.
  CatalogExerciseDefinition? findExercise(String rawInput) {
    if (rawInput.trim().isEmpty) return null;

    final normalized = _normalizeText(rawInput);

    // 1. Exact match on ID
    for (final def in allExercises) {
      if (def.id == normalized) return def;
    }

    // 2. Exact match on any alias or name
    for (final def in allExercises) {
      if (_normalizeText(def.czechName) == normalized ||
          _normalizeText(def.englishName) == normalized) {
        return def;
      }
      for (final alias in def.aliases) {
        if (_normalizeText(alias) == normalized) {
          return def;
        }
      }
    }

    // 3. Substring match (e.g. input "Bench 80kg" contains "bench")
    CatalogExerciseDefinition? bestSubstringMatch;
    int longestAliasLen = 0;

    for (final def in allExercises) {
      for (final alias in def.aliases) {
        final normAlias = _normalizeText(alias);
        if (normAlias.length >= 3 && normalized.contains(normAlias)) {
          if (normAlias.length > longestAliasLen) {
            longestAliasLen = normAlias.length;
            bestSubstringMatch = def;
          }
        }
      }
    }
    if (bestSubstringMatch != null) {
      return bestSubstringMatch;
    }

    // 4. Fuzzy Levenshtein match across input tokens and aliases
    CatalogExerciseDefinition? bestFuzzyMatch;
    double highestSimilarity = 0.0;

    final inputTokens = normalized.split(RegExp(r'\s+'));

    for (final def in allExercises) {
      for (final alias in def.aliases) {
        final normAlias = _normalizeText(alias);
        final sim = _stringSimilarity(normalized, normAlias);
        if (sim > highestSimilarity) {
          highestSimilarity = sim;
          bestFuzzyMatch = def;
        }

        // Also check similarity against first 1-2 words of input
        for (final token in inputTokens) {
          if (token.length >= 4) {
            final tokenSim = _stringSimilarity(token, normAlias);
            if (tokenSim > highestSimilarity) {
              highestSimilarity = tokenSim;
              bestFuzzyMatch = def;
            }
          }
        }
      }
    }

    // Threshold of 0.62 for fuzzy match
    if (highestSimilarity >= 0.62) {
      return bestFuzzyMatch;
    }

    return null;
  }

  /// Normalizes string: removes diacritics, lowercase, removes punctuation.
  static String _normalizeText(String input) {
    var text = input.toLowerCase().trim();
    const withDiacritics = 'áéíóúýčďěňřšťůž';
    const withoutDiacritics = 'aeiouycdenrstuz';

    for (int i = 0; i < withDiacritics.length; i++) {
      text = text.replaceAll(withDiacritics[i], withoutDiacritics[i]);
    }

    // Replace common punctuation with spaces
    text = text.replaceAll(_punctuationRe, ' ');
    return text.replaceAll(_whitespaceRe, ' ').trim();
  }

  /// Calculates Dice-Sorensen coefficient / character bigram similarity between two strings (0.0 to 1.0).
  static double _stringSimilarity(String s1, String s2) {
    if (s1 == s2) return 1.0;
    if (s1.length < 2 || s2.length < 2) return 0.0;

    final pairs1 = <String>[];
    for (int i = 0; i < s1.length - 1; i++) {
      pairs1.add(s1.substring(i, i + 2));
    }

    final pairs2 = <String>[];
    for (int i = 0; i < s2.length - 1; i++) {
      pairs2.add(s2.substring(i, i + 2));
    }

    int intersection = 0;
    final copy2 = List<String>.from(pairs2);

    for (final p in pairs1) {
      final idx = copy2.indexOf(p);
      if (idx != -1) {
        intersection++;
        copy2.removeAt(idx);
      }
    }

    return (2.0 * intersection) / (pairs1.length + pairs2.length);
  }
}
