import '../../models/nutrition_models.dart';

class PerformanceRulesService {
  static Map<String, dynamic> getSportSpecificAdvice(SportType type) {
    switch (type) {
      case SportType.endurance:
        return {
          'focus': 'Glycogen sparing & ultra-endurance fuel',
          'priority': 'Carbohydrates & Hydration',
          'carbs': '7-12g/kg (High training volume)',
          'protein': '1.4-1.8g/kg',
          'fats': '0.8-1.2g/kg (High quality omegas)',
          'supplements': [
            'Beetroot Juice (Nitrates)',
            'Caffeine',
            'Beta-Alanine',
            'Electrolytes',
          ],
          'insight':
              'Energy availability is the #1 predictor of injury in ultra-endurance.',
          'simpleAdvice':
              'Stay on top of fluids and eat carb-rich staples (rice, pasta, potatoes) so you can go long without fading.',
        };
      case SportType.strength:
        return {
          'focus': 'MPS (Muscle Protein Synthesis) & Power',
          'priority': 'Protein & Creatine',
          'carbs': '3-5g/kg (Moderate training)',
          'protein': '1.8-2.5g/kg',
          'fats': '0.5-1.0g/kg',
          'supplements': [
            'Creatine Monohydrate',
            'Whey/Casein',
            'Caffeine',
            'HMB',
          ],
          'insight':
              'Leucine threshold (2-3g per meal) is required to trigger MPS.',
          'simpleAdvice':
              'Build meals around high-quality protein (meat, eggs, dairy/Greek yogurt) so your muscles have what they need to grow and recover.',
        };
      case SportType.sprint:
        return {
          'focus': 'ATP-PCr System & CNS Output',
          'priority': 'Creatine & Carb-Timing',
          'carbs': '5-8g/kg',
          'protein': '1.6-2.2g/kg',
          'fats': '0.7-1.1g/kg',
          'supplements': [
            'Creatine',
            'Caffeine',
            'Sodium Bicarbonate',
            'Beta-Alanine',
          ],
          'insight':
              'Explosivity requires high glycogen availability for glycolytic bursts.',
          'simpleAdvice':
              'Keep glycogen high with carbs and time them around training so you can hit repeated explosive efforts.',
        };
      case SportType.team:
        return {
          'focus': 'Intermittent Work & Cognitive Focus',
          'priority': 'Mixed Macros & Caffeine',
          'carbs': '6-10g/kg (Match days)',
          'protein': '1.6-2.0g/kg',
          'fats': '0.8-1.0g/kg',
          'supplements': [
            'Caffeine',
            'Creatine',
            'Carbohydrate Rinsing',
            'Electrolytes',
          ],
          'insight':
              'Halftime carb rinsing can trigger central nervous system arousal without GI distress.',
          'simpleAdvice':
              'Eat a balanced plate and plan a simple halftime/bench snack so energy and focus stay high until the final whistle.',
        };
    }
  }

  static Map<String, dynamic> getPhaseAdvice(TrainingPhase phase) {
    switch (phase) {
      case TrainingPhase.offSeason:
        return {
          'goal': 'Foundation & Weakness Correction',
          'focus': 'Caloric balance or slight surplus for growth.',
          'advice':
              'Target body composition changes now, not during the season.',
          'simpleAdvice':
              'Use this phase to dial in habits and body composition—build slowly with a small surplus if you want to gain, or a small deficit if you want to cut.',
        };
      case TrainingPhase.base:
        return {
          'goal': 'Aerobic Base & Technique',
          'focus': 'Steady fuel, high micros, metabolic flexibility.',
          'advice':
              'Train low occasionally to improve fat oxidation efficiency.',
          'simpleAdvice':
              'Keep fueling consistent and prioritize micronutrients (fruit/veg). Build the base first; intensity comes later.',
        };
      case TrainingPhase.build:
        return {
          'goal': 'Intensity Increase',
          'focus': 'Higher carb intake around training sessions.',
          'advice':
              'Fuel for the work required. High intensity requires high carb availability.',
          'simpleAdvice':
              'When training gets harder, carbs matter more—eat to support the key sessions instead of trying to “push through”.',
        };
      case TrainingPhase.peak:
        return {
          'goal': 'Max Output & Specificity',
          'focus': 'Carb loading, nitrate loading, caffeine optimization.',
          'advice': '36h carbohydrate loading protocol: 10g/kg BW.',
          'simpleAdvice':
              'In the final 24–48 hours, prioritize easy carbs and reduce fiber so you start topped up and light.',
        };
      case TrainingPhase.competition:
        return {
          'goal': 'Race/Game Performance',
          'focus': 'Low fiber, high easy-digest carbs, perfect hydration.',
          'advice': 'Nothing new on race day. Stick to pre-tested protocols.',
          'simpleAdvice':
              'Race day is not for experiments—use foods and products you’ve already tested in training.',
        };
      case TrainingPhase.recovery:
        return {
          'goal': 'System Regeneration',
          'focus': 'Anti-inflammatory foods, sleep hygiene, high protein.',
          'advice':
              'Tart cherry juice and 40g casein before bed to speed repair.',
          'simpleAdvice':
              'Sleep is the priority. Pair it with enough protein and recovery-focused foods (e.g., tart cherry) to bounce back faster.',
        };
    }
  }

  static List<Map<String, dynamic>> getTimingTimeline() {
    return [
      {
        'category': 'Preparation',
        'title': 'Pre-training (3–4h)',
        'advice': 'Low GI carbs (1-4g/kg), lean protein, avoid high fat/fiber.',
        'details':
            'Examples: Porridge, Pasta with light sauce, Toast with honey.',
        'why': 'Optimizes glycogen while avoiding GI distress.',
        'simpleAdvice':
            '3–4 hours before: eat a real meal—carbs + a little protein, low fat and low fiber.',
      },
      {
        'category': 'Activation',
        'title': '60–90 min before',
        'advice':
            'Performance boosters: Caffeine (3-6mg/kg), Nitrates (500mg), Citrulline (6-8g).',
        'details':
            'Avoid large solid meals. Liquid or gel-based fuel only if needed.',
        'why': 'Peaks plasma levels during start of intensity.',
        'simpleAdvice':
            '60–90 minutes before: keep it light—small carb snack or a sports drink if needed.',
      },
      {
        'category': 'Fueling',
        'title': 'During training',
        'advice': '30-90g carbs/hour (if >60min), 500-1000ml fluid/hour.',
        'details':
            'Use 2:1 Glucose:Fructose ratio for maximum absorption (>60g/hr).',
        'why': 'Prevents central fatigue and maintains power output.',
        'simpleAdvice':
            'During: for long or hard sessions, sip carbs + fluids so you don’t bonk.',
      },
      {
        'category': 'Anabolic',
        'title': 'Post-training (0–2h)',
        'advice':
            'High GI carbs (1.2g/kg/h), Fast protein (0.4g/kg), Recovery stack.',
        'details':
            'Whey protein + banana or recovery shake. Sodium for rehydration.',
        'why': 'Maximizes the anabolic window and glycogen resynthesis.',
        'simpleAdvice':
            'Right after: carbs + protein (shake + fruit works) to start refueling and repair.',
      },
      {
        'category': 'Regeneration',
        'title': 'Sleep / Overnight',
        'advice':
            'Slow protein (40g Casein), Tart cherry juice, Magnesium Bisglycinate.',
        'details': 'Tryptophan-rich foods help sleep architecture.',
        'why': 'Optimizes hormone response and muscle repair during sleep.',
        'simpleAdvice':
            'Before bed: choose slow protein (casein/Greek yogurt/cottage cheese) to support overnight recovery.',
      },
    ];
  }

  static List<Map<String, dynamic>> getSupplementLibrary() {
    return [
      {
        'name': 'Creatine Monohydrate',
        'category': 'Performance / Recovery',
        'dosage': '3-5g daily (or 0.1g/kg)',
        'mechanism': 'Increased phosphocreatine stores for ATP resynthesis.',
        'timing': 'Consistent daily use, any time with carbs/protein.',
        'evidence': 'High (A)',
        'pro_tip':
            'No need for loading phase unless immediate results are required.',
        'simpleAdvice':
            'Creatine helps you produce a little more power and repeat high-intensity efforts with better quality.',
      },
      {
        'name': 'Caffeine',
        'category': 'Energy / Focus',
        'dosage': '3-6mg/kg body weight',
        'mechanism': 'Adenosine receptor antagonism; reduced RPE.',
        'timing': '30-60 min pre-exercise.',
        'evidence': 'High (A)',
        'pro_tip': 'Genetic variations (CYP1A2) affect speed of metabolism.',
        'simpleAdvice':
            'Caffeine improves focus and makes hard efforts feel easier—avoid taking it too late in the day.',
      },
      {
        'name': 'Beta-Alanine',
        'category': 'Endurance / Buffering',
        'dosage': '3.2-6.4g daily (Split doses)',
        'mechanism': 'Increases muscle carnosine for H+ buffering.',
        'timing': 'Chronic loading required.',
        'evidence': 'High (A)',
        'pro_tip':
            'Splitting doses prevents the tingling sensation (paresthesia).',
        'simpleAdvice':
            'It can help you tolerate that “burn” a bit longer in hard intervals—think of it as buffering for high intensity.',
      },
      {
        'name': 'Sodium Bicarbonate',
        'category': 'High Intensity / pH',
        'dosage': '200-300mg/kg',
        'mechanism': 'Extracellular pH buffering for high-acidosis events.',
        'timing': '60-150 min pre-event.',
        'evidence': 'High (A)',
        'pro_tip': 'High risk of GI distress. Test extensively in training.',
        'simpleAdvice':
            'A buffering strategy for very hard efforts—effective for some athletes, but GI side effects are common.',
      },
      {
        'name': 'Nitrates (Beetroot)',
        'category': 'Efficiency / VO2',
        'dosage': '400-800mg (8-12mmol)',
        'mechanism': 'Improved mitochondrial efficiency and vasodilation.',
        'timing': '2-3 hours pre-event.',
        'evidence': 'High (A)',
        'pro_tip': 'Do not use antibacterial mouthwash.',
        'simpleAdvice':
            'Beetroot can improve efficiency for some athletes—trial it in training first and keep your mouthwash simple.',
      },
      {
        'name': 'Vitamin D3',
        'category': 'Health / Hormonal',
        'dosage': '2000-5000 IU',
        'mechanism': 'Bone health, muscle function, and immune response.',
        'timing': 'Daily with fat-containing meal.',
        'evidence': 'High (A)',
        'pro_tip': 'Goal serum level: >75nmol/L for athletes.',
        'simpleAdvice':
            'Vitamin D supports bone health and immunity—ideally confirm needs with a blood test, especially in winter.',
      },
      {
        'name': 'Omega-3 (EPA/DHA)',
        'category': 'Recovery / Health',
        'dosage': '2-3g combined EPA+DHA',
        'mechanism': 'Anti-inflammatory and muscle cell membrane health.',
        'timing': 'Daily with meals.',
        'evidence': 'Moderate (B)',
        'pro_tip': 'Helps reduce DOMS (delayed onset muscle soreness).',
        'simpleAdvice':
            'Omega-3s support heart health and may reduce soreness—choose quality-tested products.',
      },
    ];
  }

  static List<Map<String, dynamic>> getEliteProtocols() {
    return [
      {
        'title': 'Gut Training',
        'professional':
            'Gradual increase from 30g to 90g+ CH/hr over 6-10 weeks.',
        'simple':
            'Train your gut like your legs: increase carbs during sessions gradually so you can fuel big days without GI issues.',
      },
      {
        'title': 'Sleep Hygiene for Pros',
        'professional':
            'Maintain 8-10h sleep. Use 40g casein and magnesium bisglycinate.',
        'simple':
            'Aim for 8–10 hours. Sleep is the highest ROI recovery tool you have.',
      },
      {
        'title': 'Iron Status Monitoring',
        'professional':
            'Check ferritin levels quarterly. Maintain >50ug/L for elite endurance.',
        'simple':
            'Low iron can crush endurance. If you feel unusually fatigued, consider checking ferritin with your clinician.',
      },
      {
        'title': 'Hydration sweat-rate test',
        'professional':
            'Measure BW change pre/post training to calculate specific fluid loss.',
        'simple':
            'Weigh yourself before and after a session to estimate sweat loss and personalize your hydration plan.',
      },
    ];
  }

  static Map<String, List<Map<String, String>>> getExtendedDecisionSupport() {
    return {
      'IF Fatigue (High Volume)': [
        {
          'prof': 'Check caloric availability (>45kcal/kg FFM)',
          'simple':
              'Eat more—low energy availability is a common root cause of fatigue.',
        },
        {
          'prof': 'Iron status (ferritin) check',
          'simple':
              'Consider bloodwork (especially ferritin) if fatigue persists.',
        },
        {
          'prof': 'Increase sleep to >8-9 hours',
          'simple':
              'Go to bed earlier—sleep debt shows up as poor training and recovery.',
        },
      ],
      'IF Muscle Cramps': [
        {
          'prof': 'Sodium/Fluid ratio assessment',
          'simple':
              'Review fluids + sodium. Under-replacing sweat losses often contributes.',
        },
        {
          'prof': 'Pickle juice for neural reset',
          'simple':
              'Some athletes use a small sip of pickle juice for a “neural reset”—test in training.',
        },
      ],
      'IF Frequent Illness': [
        {
          'prof': 'Check energy availability (RED-S risk)',
          'simple':
              'Too much training + too little food increases illness risk—prioritize fueling.',
        },
        {
          'prof': 'Zinc (75mg/day) and Vitamin C',
          'simple':
              'Focus on whole foods, sleep, and recovery; consider targeted supplementation short-term if advised.',
        },
      ],
    };
  }

  static Map<String, dynamic> getGutTrainingProtocol() {
    return {
      'Phase 1 (Week 1-2)': '30-40g/hr using single source carbs.',
      'Phase 2 (Week 3-4)': '50-60g/hr using 2:1 glucose to fructose.',
      'Phase 3 (Week 5-6)': '70-90g/hr multi-transportable solids + fluids.',
      'Pro Tip':
          'Always test in training before race day. Train the gut just like you train the legs.',
      'simpleAdvice':
          'Increase carbs during sessions step-by-step. Your gut adapts—rushing it is what creates stomach problems.',
    };
  }

  static List<Map<String, String>> getMicronutrientStrategy() {
    return [
      {
        'key': 'Sodium',
        'value':
            '1000mg per liter of sweat loss. Critical for muscle function.',
        'simpleAdvice':
            'Heavy sweater? Replace sodium—cramps and fatigue often show up when salt is too low.',
      },
      {
        'key': 'Iron',
        'value': 'Ferritin >50ug/L for optimal oxygen transport.',
        'simpleAdvice':
            'Iron helps move oxygen around the body. Low ferritin can quietly reduce performance.',
      },
      {
        'key': 'Magnesium',
        'value': '300-400mg daily. Needed for ATP production.',
        'simpleAdvice':
            'Magnesium supports energy production and muscle function—use a well-tolerated form if supplementing.',
      },
      {
        'key': 'Vitamin D',
        'value': 'Goal >75 nmol/L. Essential for testosterone and immunity.',
        'simpleAdvice':
            'Vitamin D supports immunity and musculoskeletal health—check levels if you train indoors or in winter.',
      },
    ];
  }

  static List<Map<String, dynamic>> getBioenergetics() {
    return [
      {
        'title': 'ATP-PCr',
        'duration': '0 - 10s',
        'fuel': 'Phosphocreatine',
        'intensity': 'Maximal',
        'simpleAdvice':
            'Your “turbo” system for max efforts—short sprints, jumps, heavy lifts.',
      },
      {
        'title': 'Anaerobic Glycolytic',
        'duration': '10 - 90s',
        'fuel': 'Carbohydrates',
        'intensity': 'High',
        'simpleAdvice':
            'High-output work relies heavily on carbs—think hard intervals and repeated bursts.',
      },
      {
        'title': 'Aerobic Oxidative',
        'duration': '> 90s',
        'fuel': 'Fats & Carbs',
        'intensity': 'Sub-maximal',
        'simpleAdvice':
            'Your long-duration engine. Good fueling and pacing keep it efficient for hours.',
      },
    ];
  }

  static Map<String, List<Map<String, String>>> getDecisionTree() {
    return getExtendedDecisionSupport();
  }

  static List<Map<String, dynamic>> getEducationModules() {
    return [
      {
        'id': 'energy_availability',
        'title': 'Energy Availability & RED-S',
        'subtitle': 'The #1 “invisible” limiter of performance and health.',
        'keyPoints': [
          'Low energy availability reduces adaptation, increases injury risk, and can disrupt hormones, sleep, and mood.',
          'A consistent pattern matters more than a single low-calorie day.',
          'Watch for warning signs: stalled progress, persistent fatigue, low libido, frequent illness, stress fractures.',
        ],
        'numbers': [
          {'label': 'Target (FFM)', 'value': '>45 kcal/kg fat-free mass/day'},
          {'label': 'Red zone (FFM)', 'value': '<30 kcal/kg fat-free mass/day'},
        ],
        'actions': [
          'Fuel training first: carbs before/during, protein after, then build the rest of the day around recovery.',
          'Increase calories on high-volume weeks; reduce only when training load is low.',
          'If symptoms persist, involve a sports dietitian/physician—especially for iron and hormonal labs.',
        ],
      },
      {
        'id': 'carbs',
        'title': 'Carbohydrates for Performance',
        'subtitle': 'Train with carbs to race with power.',
        'keyPoints': [
          'Carbs are the highest-output fuel for moderate-to-high intensity.',
          'Periodize carbs: higher around hard sessions, lower on easy/rest days (if appropriate).',
          'Practice race fueling in training to reduce GI issues and improve absorption.',
        ],
        'numbers': [
          {'label': 'Daily (heavy endurance)', 'value': '7–12 g/kg/day'},
          {'label': 'During (>60 min)', 'value': '30–90 g/hour'},
          {
            'label': 'Post hard session',
            'value': '1.0–1.2 g/kg/hour (first 2–4h)',
          },
        ],
        'actions': [
          'Start simple: 30–45 g/hour, then increase over weeks (“gut training”).',
          'Use mixed carbs (glucose+fructose) for higher intakes.',
          'Reduce fiber the day before key races/sessions if you’re GI sensitive.',
        ],
      },
      {
        'id': 'protein',
        'title': 'Protein Distribution & MPS',
        'subtitle': 'Build and repair tissue with timing, not just totals.',
        'keyPoints': [
          'Total protein matters, but distribution across the day improves muscle protein synthesis (MPS).',
          'A leucine-rich dose per meal is a reliable trigger (whey, dairy, meat, eggs).',
          'Endurance athletes also need protein—especially during high volume.',
        ],
        'numbers': [
          {'label': 'Daily', 'value': '1.6–2.2 g/kg/day (typical range)'},
          {'label': 'Per meal', 'value': '0.3–0.4 g/kg (3–5 meals/day)'},
          {'label': 'Leucine', 'value': '~2–3 g/meal to trigger MPS'},
        ],
        'actions': [
          'Anchor breakfast with protein (often missed).',
          'After training: ~25–40 g high-quality protein + carbs.',
          'Before bed (optional): ~30–40 g casein/slow protein for overnight recovery.',
        ],
      },
      {
        'id': 'hydration',
        'title': 'Hydration & Electrolytes',
        'subtitle': 'Replace sweat losses without over-drinking.',
        'keyPoints': [
          'Hydration is a performance lever in heat and long sessions, but “more” is not always better.',
          'Sodium replacement matters most for salty sweaters and long events.',
          'Personalize using a simple sweat-rate test and adjust by conditions.',
        ],
        'numbers': [
          {'label': 'Fluids (typical)', 'value': '0.4–0.8 L/hour (individual)'},
          {
            'label': 'Sodium (starting point)',
            'value': '500–1000 mg/hour (long/hot)',
          },
        ],
        'actions': [
          'Weigh pre/post: 1 kg loss ≈ 1 L sweat (plus any fluids consumed).',
          'Match intake to conditions: more heat/wind = more fluids + sodium.',
          'Avoid “water-only” for long hot sessions if you cramp easily.',
        ],
      },
      {
        'id': 'supplements',
        'title': 'Supplements: Evidence & Safety',
        'subtitle':
            'Use the few that work, dose them well, and avoid surprises.',
        'keyPoints': [
          'Most performance gains come from training + sleep + total diet; supplements are the last 5%.',
          'Prioritize: caffeine, creatine, nitrates, beta-alanine (context-dependent).',
          'Test everything in training. Use third-party tested products when possible.',
        ],
        'numbers': [
          {'label': 'Caffeine', 'value': '3–6 mg/kg 30–60 min pre'},
          {'label': 'Creatine', 'value': '3–5 g/day (consistent)'},
          {'label': 'Nitrates', 'value': '400–800 mg 2–3h pre'},
        ],
        'actions': [
          'Start low, assess tolerance, then adjust dose.',
          'Avoid new supplements close to a key race.',
          'If you’re tested, choose certified products and keep a log.',
        ],
      },
      {
        'id': 'race_week',
        'title': 'Race-Week & Race-Day Playbook',
        'subtitle': 'Make performance predictable.',
        'keyPoints': [
          'Taper reduces training stress but your fueling should stay intentional.',
          'Carb-load works best with lower fiber + lower training volume.',
          'A simple, repeatable plan beats a complex one on race day.',
        ],
        'numbers': [
          {
            'label': 'Carb-load (36h)',
            'value': '~8–10 g/kg/day (context-dependent)',
          },
          {
            'label': 'Pre-start',
            'value': '1–4 g/kg 3–4h pre + small top-up 30–60 min',
          },
        ],
        'actions': [
          'Prepare a checklist: breakfast, bottles, gels, sodium, caffeine timing.',
          'Stick to familiar foods; keep fiber/fat low before the start.',
          'Plan a “plan B” if it’s hotter/colder than expected.',
        ],
      },
    ];
  }
}
