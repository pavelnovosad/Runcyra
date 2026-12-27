part of 'gym_anatomy_atlas_screen.dart';

extension _GymAnatomySciencePart on _GymAnatomyAtlasScreenState {
  Widget _buildHistologyAndMicrostructurePanel(Map<String, dynamic> micro) {
    final int type1 = (micro['type1Pct'] as num?)?.toInt() ?? 50;
    final int type2 = (micro['type2Pct'] as num?)?.toInt() ?? 50;
    final String pennation = micro['pennationAngle']?.toString() ?? '15°';
    final String pcsa = micro['pcsa']?.toString() ?? '95 cm²';
    final String force = micro['maxIsometricForce']?.toString() ?? '2500 N';
    final String velocity =
        micro['conductionVelocity']?.toString() ?? '4.5 m/s';
    final String route =
        micro['innervationRoute']?.toString() ?? 'Plexus Lumbosacralis';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'HISTOLOGICKÝ PROFIL & TYPOLOGIE VLÁKEN:',
          style: TextStyle(
            color: _neonCyan,
            fontSize: 8,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 10),

        // Dual Fiber-Type Bar
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF2A85),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'TYPE I (Pomalá / Vytrvalostní): $type1%',
                        style: const TextStyle(
                          color: Color(0xFFFF2A85),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF5AC8FA),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'TYPE IIa/IIx (Rychlá / Výbušná): $type2%',
                        style: const TextStyle(
                          color: Color(0xFF5AC8FA),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 10,
                  child: Row(
                    children: [
                      Expanded(
                        flex: type1,
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFFFF2A85), Color(0xFFFF5252)],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: type2,
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF5AC8FA), Color(0xFF00B0FF)],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                type1 > 60
                    ? '🔴 Vysoký podíl oxidativních červených vláken bohatých na myoglobin a mitochondrie. Sval je mimořádně odolný vůči únavě při vytrvalostním běhu.'
                    : (type2 > 50
                          ? '⚡ Vyšší poměr glykolytických rychlých vláken generujících vysoký okamžitý silový impuls při sprintech a odrazech.'
                          : '⚖️ Vyvážený hybridní poměr motorických jednotek pro všestranné zatížení.'),
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 8.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        const Text(
          'BIOMECHANICKÉ ARCHITEKTONICKÉ PARAMETRY:',
          style: TextStyle(
            color: _neonCyan,
            fontSize: 8,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),

        // Grid of 4 Microstructure Metrics
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.02),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.architecture_rounded,
                          color: _neonGold,
                          size: 12,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Úhel zpeření (θ):',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 7.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pennation,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Pennation angle'.tr(),
                      style: const TextStyle(color: _textMuted, fontSize: 6.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.02),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.straighten_rounded,
                          color: _neonCyan,
                          size: 12,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'PCSA Průřez:',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 7.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pcsa,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Physiological CSA'.tr(),
                      style: const TextStyle(color: _textMuted, fontSize: 6.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.02),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.fitness_center_rounded,
                          color: _neonPink,
                          size: 12,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Max. Izometrická síla:',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 7.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      force,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'F_max (Sarcomere)'.tr(),
                      style: const TextStyle(color: _textMuted, fontSize: 6.5),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.02),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.bolt_rounded, color: _neonGreen, size: 12),
                        SizedBox(width: 4),
                        Text(
                          'Vedení vzruchu (v):',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 7.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      velocity,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Action Potential AP'.tr(),
                      style: const TextStyle(color: _textMuted, fontSize: 6.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Innervation nerve path badge
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _neonPurple.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _neonPurple.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.hub_rounded, color: _neonPurple, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'NEUROMUSKULÁRNÍ MOTORICKÁ JEDNOTKA:',
                      style: TextStyle(
                        color: _neonPurple,
                        fontSize: 7.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      route,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Gordon-Huxley Sarcomere Length-Tension Curve
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'SARKOMÉROVÁ KŘIVKA DÉLKA-NAPĚTÍ (GORDON-HUXLEY):',
                    style: TextStyle(
                      color: _neonGold,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Text(
                    'L₀ = 2.2 µm (100% P₀)',
                    style: TextStyle(
                      color: _neonGold,
                      fontSize: 7.5,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Sarcomere Structural Graphic representation
              Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  children: [
                    Container(width: 3, color: const Color(0xFFFF2A85)),
                    const Expanded(
                      child: Center(
                        child: Text(
                          '◀── AKTINOVÁ VLÁKNA ──[ MYOSINOVÝ MŮSTEK ]── AKTIN ──▶',
                          style: TextStyle(
                            color: _neonCyan,
                            fontSize: 6.5,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ),
                    Container(width: 3, color: const Color(0xFFFF2A85)),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '• L < 1.7 µm: Vzestupné rameno – prostorový překryv aktinových vláken omezuje počet můstků.\n• L = 2.0–2.2 µm: Izometrické optimum – maximální počet aktivních příčných aktin-myosinových můstků.\n• L > 2.6 µm: Sestupné rameno – oddálení filament + nástup pasivního elastického napětí titinu.',
                style: TextStyle(
                  color: _textMuted,
                  fontSize: 7.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCrossSectionAnatomyCard() {
    String sliceTitle = 'STEHENNÍ KOMPARTMENT (FEMORAL TRANSVERSE CT)';
    String boneInfo = 'Os femoris (Kortikální kost & medulární dutina)';
    List<Map<String, String>> compartments = [];
    String neuroBundle = 'A. et V. Femoralis, N. Saphenus, N. Ischiadicus';
    Color levelColor = const Color(0xFF5AC8FA);

    if (_slicePlaneHeight < -0.55) {
      sliceTitle = 'LÝTKOVÝ & BÉRCOVÝ ŘEZ (CRURAL TRANSVERSE CT)';
      boneInfo = 'Tibia (Kost holenní) & Fibula (Kost lýtková)';
      compartments = [
        {
          'name': 'Zadní povrchový',
          'muscles': 'M. Gastrocnemius (med/lat), M. Soleus, M. Plantaris',
        },
        {
          'name': 'Zadní hluboký',
          'muscles': 'M. Tibialis posterior, M. Flexor digitorum longus',
        },
        {
          'name': 'Přední (Extenzorový)',
          'muscles': 'M. Tibialis anterior, M. Extensor hallucis longus',
        },
        {
          'name': 'Laterální (Fibulární)',
          'muscles': 'M. Fibularis longus & brevis',
        },
      ];
      neuroBundle =
          'A. et V. Tibialis anterior/posterior, N. Tibialis, N. Fibularis';
      levelColor = const Color(0xFFFF8C00);
    } else if (_slicePlaneHeight <= 0.05) {
      sliceTitle = 'STEHENNÍ KOMPARTMENT (FEMORAL TRANSVERSE CT)';
      boneInfo = 'Os femoris (Kortikální kost & dřeň)';
      compartments = [
        {
          'name': 'Přední (Extenzory)',
          'muscles':
              'M. Rectus femoris, M. Vastus medialis/lateralis/intermedius, M. Sartorius',
        },
        {
          'name': 'Zadní (Flexory / Ischiocrurální)',
          'muscles': 'M. Biceps femoris, M. Semitendinosus, M. Semimembranosus',
        },
        {
          'name': 'Mediální (Adduktory)',
          'muscles': 'M. Adductor magnus/longus/brevis, M. Gracilis',
        },
      ];
      neuroBundle =
          'A. et V. Femoralis, N. Femoralis, N. Ischiadicus (sedací nerv)';
      levelColor = const Color(0xFFFF9500);
    } else if (_slicePlaneHeight <= 0.55) {
      sliceTitle = 'BŘIŠNÍ & PÁNEVNÍ ŘEZ (ABDOMINAL CT L3-L5)';
      boneInfo = 'Vertebra Lumbalis L3/L4 & Míšní kanál (Cauda Equina)';
      compartments = [
        {
          'name': 'Přední břišní stěna',
          'muscles': 'M. Rectus abdominis, Linea alba',
        },
        {
          'name': 'Boční stěna (Trojvrstvá)',
          'muscles':
              'M. Obliquus externus, M. Obliquus internus, M. Transversus abdominis',
        },
        {
          'name': 'Zadní stěna & Psoas',
          'muscles': 'M. Psoas major, M. Quadratus lumborum, M. Erector spinae',
        },
      ];
      neuroBundle = 'Aorta abdominalis, Vena cava inferior, Plexus lumbalis';
      levelColor = const Color(0xFF5AC8FA);
    } else {
      sliceTitle = 'HRUDNÍ & KRČNÍ ŘEZ (THORACIC / CERVICAL CT)';
      boneInfo = 'Sternum, Costae (Žebra 3-5), Vertebrae Thoracicae T3-T5';
      compartments = [
        {
          'name': 'Přední stěna',
          'muscles': 'M. Pectoralis major & minor, M. Subclavius',
        },
        {
          'name': 'Boční & Lopatková',
          'muscles': 'M. Serratus anterior, M. Subscapularis, M. Deltoideus',
        },
        {
          'name': 'Zadní zádová',
          'muscles': 'M. Trapezius, M. Rhomboideus, M. Latissimus dorsi',
        },
      ];
      neuroBundle = 'Aorta ascendens, Vena cava superior, Plexus brachialis';
      levelColor = const Color(0xFFBD00FF);
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: levelColor.withValues(alpha: 0.4),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.biotech_rounded, color: levelColor, size: 14),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  sliceTitle,
                  style: TextStyle(
                    color: levelColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: levelColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Y: ${(_slicePlaneHeight * 100).toStringAsFixed(0)} cm',
                  style: TextStyle(
                    color: levelColor,
                    fontSize: 7.5,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.radio_button_checked_rounded,
                color: Colors.white70,
                size: 10,
              ),
              const SizedBox(width: 4),
              Text(
                'Kostní struktura: ',
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 8.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Expanded(
                child: Text(
                  boneInfo,
                  style: const TextStyle(color: Colors.white, fontSize: 8.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...compartments.map((comp) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 4.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '• ${comp['name']!}: ',
                    style: TextStyle(
                      color: levelColor,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      comp['muscles']!,
                      style: const TextStyle(color: _textWhite, fontSize: 8),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.hub_rounded,
                  color: Color(0xFFFFEA00),
                  size: 10,
                ),
                const SizedBox(width: 4),
                Text(
                  'Neurovaskulární svazek: ',
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 7.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Expanded(
                  child: Text(
                    neuroBundle,
                    style: const TextStyle(
                      color: Color(0xFFFFEA00),
                      fontSize: 7.5,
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

  Widget _buildCoContractionMatrixCard() {
    String agonist = 'M. Quadriceps Femoris';
    String antagonist = 'M. Biceps Femoris & Semitendinosus (Hamstrings)';
    String synergist = 'M. Gluteus Maximus, M. Soleus';
    String fixator =
        'M. Transversus Abdominis (Core), M. VMO (Patella Stabilizer)';

    if (_selectedMuscleKey == 'hamstrings') {
      agonist = 'Ischiocrurální svaly (Hamstringy)';
      antagonist = 'M. Quadriceps Femoris (Extenzory kolene)';
      synergist = 'M. Gastrocnemius, M. Gluteus Maximus';
      fixator = 'Pánevní dno, M. Erector Spinae';
    } else if (_selectedMuscleKey == 'calves') {
      agonist = 'M. Gastrocnemius & M. Soleus';
      antagonist = 'M. Tibialis Anterior (Dorzální flexory)';
      synergist = 'M. Flexor Hallucis Longus, M. Plantaris';
      fixator = 'Retinaculum flexorum, Plantární aponeuróza';
    } else if (_selectedMuscleKey == 'glutes') {
      agonist = 'M. Gluteus Maximus & Medius';
      antagonist = 'M. Iliopsoas & M. Rectus Femoris (Ohybače kyčle)';
      synergist = 'M. Hamstrings, M. Adductor Magnus';
      fixator = 'M. Transversus Abdominis, Thorakolumbální fascie';
    } else if (_selectedMuscleKey == 'chest') {
      agonist = 'M. Pectoralis Major';
      antagonist = 'M. Latissimus Dorsi & M. Rhomboideus (Zádové svaly)';
      synergist = 'M. Deltoideus (pars clavicularis), M. Triceps Brachii';
      fixator = 'M. Serratus Anterior, Rotátorová manžeta';
    } else if (_selectedMuscleKey == 'back') {
      agonist = 'M. Latissimus Dorsi & Erector Spinae';
      antagonist = 'M. Pectoralis Major & M. Rectus Abdominis';
      synergist = 'M. Biceps Brachii, M. Rhomboideus, M. Trapezius';
      fixator = 'Hluboký stabilizační systém páteře (HSSP)';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _neonPurple.withValues(alpha: 0.35),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.hub_rounded, color: _neonPurple, size: 14),
              SizedBox(width: 6),
              Text(
                'SVALOVÁ KOOPERACE & KINETICKÉ ŘETĚZCE (CO-CONTRACTION):',
                style: TextStyle(
                  color: _neonPurple,
                  fontSize: 8.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildSynergyItem(
            '🥇 AGONISTA (Hlavní hybatel):',
            agonist,
            _neonGold,
          ),
          const SizedBox(height: 6),
          _buildSynergyItem(
            '🛡️ ANTAGONISTA (Ochranná brzda):',
            antagonist,
            _neonPink,
          ),
          const SizedBox(height: 6),
          _buildSynergyItem(
            '🤝 SYNERGISTA (Pomocník tahu):',
            synergist,
            _neonCyan,
          ),
          const SizedBox(height: 6),
          _buildSynergyItem(
            '⚓ FIXÁTOR (Kloubní stabilizátor):',
            fixator,
            _neonPurple,
          ),
        ],
      ),
    );
  }

  Widget _buildSynergyItem(String role, String muscle, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 140,
          child: Text(
            role,
            style: TextStyle(
              color: color,
              fontSize: 8,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Expanded(
          child: Text(
            muscle,
            style: const TextStyle(color: _textWhite, fontSize: 8),
          ),
        ),
      ],
    );
  }

  Widget _buildTriggerPointCard() {
    String muscle = _selectedMuscleKey;
    String trpName = 'TrP1 (Distální spoušťový bod)';
    String location = 'Vastus medialis / Rectus femoris bříško';
    String painPattern =
        'Přední strana kolene, mediální kloubní štěrbina, patelofemorální kloub';
    String compression =
        'Tlak 2.5–3.5 kg po dobu 60–90 s (Ischemická komprese)';
    String releaseAdvice =
        'Masážní válec (Foam rolling) + suchá jehla (Dry Needling)';

    if (muscle == 'calves') {
      trpName = 'TrP1 & TrP2 (Mediální hlava Gastrocnemia)';
      location = 'Střední třetina bříška lýtkového svalu';
      painPattern =
          'Plantární klenba chodidla, pata, zadní strana kolenní jamky';
      compression = 'Tlak 3.0–4.0 kg po dobu 75 s';
      releaseAdvice =
          'Lakrosový míček na lýtko + pasivní protažení špičky k holeni';
    } else if (muscle == 'hamstrings') {
      trpName = 'TrP1 (Biceps femoris hlava)';
      location = 'Zadní strana stehna, distální úsek nad kolenem';
      painPattern = 'Zadní kolenní jamka, sedací hrbol, vystřelování do lýtka';
      compression = 'Tlak 3.5–4.5 kg po dobu 90 s';
      releaseAdvice = 'Sezení na tvrdém míčku + aktivní extenze v koleni';
    } else if (muscle == 'glutes') {
      trpName = 'TrP1 & TrP2 (M. Piriformis & Gluteus medius)';
      location = 'Horní vnější kvadrant hýždě';
      painPattern =
          'Křížová kost, kyčelní kloub, pseudoischias podél zadního stehna';
      compression = 'Tlak 4.0–5.0 kg po dobu 60–90 s';
      releaseAdvice =
          'Holubí pozice (Pigeon pose) + rolování piriformisu na míčku';
    } else if (muscle == 'chest') {
      trpName = 'TrP1 (M. Pectoralis major - pars clavicularis)';
      location = 'Střední úsek prsního svalu pod klíční kostí';
      painPattern = 'Přední rameno, mediální strana paže, prstencový prst';
      compression = 'Tlak 2.0–3.0 kg po dobu 60 s';
      releaseAdvice =
          'Protažení ve futrech dveří + myofasciální uvolnění prsní fascie';
    } else if (muscle == 'back') {
      trpName = 'TrP1 (M. Trapezius - horní sestupná část)';
      location = 'Šíjový val mezi krkem a akromiem';
      painPattern =
          'Spánková oblast hlavy (Tenzní bolest hlavy), úhel dolní čelisti';
      compression = 'Tlak 2.0–3.0 kg po dobu 60 s';
      releaseAdvice = 'Jemná trakce krku + lateroflexe hlavy s fixací ramene';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFF2A85).withValues(alpha: 0.4),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.gps_fixed_rounded,
                color: Color(0xFFFF2A85),
                size: 14,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'MYOFASCIÁLNÍ SPOUŠŤOVÉ BODY & PŘENESENÁ BOLEST (TrP):',
                  style: TextStyle(
                    color: Color(0xFFFF2A85),
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF2A85).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  trpName,
                  style: const TextStyle(
                    color: Color(0xFFFF2A85),
                    fontSize: 7.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '🎯 Anatomická lokalizace: ',
                style: TextStyle(
                  color: _textMuted,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Expanded(
                child: Text(
                  location,
                  style: const TextStyle(color: Colors.white, fontSize: 8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '⚡ Zóna přenesené bolesti: ',
                style: TextStyle(
                  color: Color(0xFFFF9500),
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Expanded(
                child: Text(
                  painPattern,
                  style: const TextStyle(color: _textWhite, fontSize: 8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.compress_rounded,
                      color: Color(0xFF5AC8FA),
                      size: 10,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'ISCHEMICKÁ KOMPRESE:',
                      style: TextStyle(
                        color: Color(0xFF5AC8FA),
                        fontSize: 7.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  compression,
                  style: const TextStyle(color: Colors.white, fontSize: 8),
                ),
                const SizedBox(height: 4),
                const Row(
                  children: [
                    Icon(Icons.healing_rounded, color: _neonGold, size: 10),
                    SizedBox(width: 4),
                    Text(
                      'UVOLŇOVACÍ PROTOKOL:',
                      style: TextStyle(
                        color: _neonGold,
                        fontSize: 7.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  releaseAdvice,
                  style: const TextStyle(color: Colors.white70, fontSize: 7.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGaitAndOrthopedicsPanel() {
    // Dynamic calculations based on muscle fatigue from Gym
    final double quadFatigue = _muscleFatigue['quadriceps'] ?? 0.0;
    final double calfFatigue = _muscleFatigue['calves'] ?? 0.0;
    final double gluteFatigue = _muscleFatigue['glutes'] ?? 0.0;

    // Tendon stresses in BodyWeight multiples
    final double patellarStress = 2.8 + (quadFatigue * 0.054);
    final double achillesStress = 3.5 + (calfFatigue * 0.060);
    final double itBandStress = 1.2 + (gluteFatigue * 0.023);
    final double plantarStress = 1.8 + (calfFatigue * 0.030);

    return ValueListenableBuilder<int>(
      valueListenable: _anatomyParamsNotifier,
      builder: (context, _, _) {
        // Current gait phase details in Czech
        String phaseName = '';
        String phaseDetail = '';
        Color phaseColor = _neonCyan;

        if (_gaitPhase < 0.15) {
          phaseName = 'PRVOTNÍ DOŠLAP (HEEL STRIKE)';
          phaseDetail =
              'Pata naráží na podložku. Kvadricepsy a lýtka excentricky absorbují energii nárazu o síle až 3x tělesné hmotnosti.';
          phaseColor = _neonCyan;
        } else if (_gaitPhase < 0.50) {
          phaseName = 'STOJNÁ FÁZE (MID-STANCE)';
          phaseDetail =
              'Plný přenos váhy a stabilizace trupu. Jádro (core) a hýždě pracují na maximum pro udržení vodorovné pánve.';
          phaseColor = _neonGreen;
        } else if (_gaitPhase < 0.70) {
          phaseName = 'AKTIVNÍ ODRAZ (TOE-OFF)';
          phaseDetail =
              'Trojhlavý sval lýtkový exploduje silou. Achillova šlacha akumuluje a reaktivně vrací elastickou energii.';
          phaseColor = _neonGold;
        } else {
          phaseName = 'ŠVIHOVÁ FÁZE (SWING PHASE)';
          phaseDetail =
              'Noha letí vzduchem vpřed. Ohybače kyčle a tibialis anterior zvedají špičku pro čistý dopad dalšího kroku.';
          phaseColor = _neonPurple;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '3D BIOMECHANICKÁ ANALÝZA BĚŽECKÉHO POHYBU:',
              style: TextStyle(
                color: _neonCyan,
                fontSize: 8,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),

            // Gait Controls Row
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.02),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Semantics(
                        toggled: _gaitAutoPlay,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _gaitAutoPlay
                                ? _neonCyan.withValues(alpha: 0.2)
                                : Colors.transparent,
                            foregroundColor: _gaitAutoPlay
                                ? Colors.white
                                : _textMuted,
                            side: BorderSide(
                              color: _gaitAutoPlay ? _neonCyan : Colors.white24,
                              width: 1,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () {
                            _setAtlasState(() {
                              _gaitAutoPlay = !_gaitAutoPlay;
                              // Turn off exercise preview if gait runs
                              if (_gaitAutoPlay) {
                                _activeExerciseAnimationKey = null;
                              }
                            });
                          },
                          icon: Icon(
                            _gaitAutoPlay
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 14,
                            color: _gaitAutoPlay ? _neonCyan : _textMuted,
                          ),
                          label: Text(
                            _gaitAutoPlay
                                ? 'PAUSE SLOW-MOTION'
                                : 'SPUSTIT AUTO-BĚH',
                            style: const TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        'KROKOVÝ CYKLUS: ${(_gaitPhase * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          color: _textWhite,
                          fontSize: 9,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Scrub slider
                  Row(
                    children: [
                      const Text(
                        '0%',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 7,
                          fontFamily: 'monospace',
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderThemeData(
                            activeTrackColor: _neonCyan,
                            inactiveTrackColor: Colors.white12,
                            thumbColor: _neonCyan,
                            trackHeight: 2.0,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 5,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 10,
                            ),
                          ),
                          child: Semantics(
                            label: 'Gait cycle phase',
                            child: Slider(
                              semanticFormatterCallback: (double v) => v <= 1.0
                                  ? '${(v * 100).round()}%'
                                  : '${v.round()}%',
                              value: _gaitPhase,
                              min: 0.0,
                              max: 1.0,
                              onChanged: (val) {
                                _gaitPhase = val;
                                if (val > 0.0) {
                                  _gaitAutoPlay =
                                      false; // Stop autoplay on scrub
                                  _activeExerciseAnimationKey = null;
                                }
                                _anatomyParamsNotifier.value++;
                              },
                              onChangeEnd: (_) {
                                if (mounted) _setAtlasState(() {});
                              },
                            ),
                          ),
                        ),
                      ),
                      const Text(
                        '100%',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 7,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Phase HUD detail
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: phaseColor.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: phaseColor.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.directions_run_rounded,
                        color: phaseColor,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        phaseName,
                        style: TextStyle(
                          color: phaseColor,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    phaseDetail,
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 10,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'KLINICKÝ SKENER ZÁTĚŽE ŠLACH & VAZŮ:',
              style: TextStyle(
                color: _neonPink,
                fontSize: 8,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),

            // Ligament Stress cards grid (2x2 non-shrinkWrap)
            Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1.6,
                        child: _buildLigamentStressCard(
                          'Achillova šlacha',
                          'Tendo Calcaneus',
                          '${achillesStress.toStringAsFixed(1)}x BW',
                          calfFatigue,
                          _neonGold,
                          'Akumuluje odrazovou energii',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1.6,
                        child: _buildLigamentStressCard(
                          'Patelární vaz',
                          'Ligamentum Patellae',
                          '${patellarStress.toStringAsFixed(1)}x BW',
                          quadFatigue,
                          _neonCyan,
                          'Tlumí otřesy čéšky kolene',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1.6,
                        child: _buildLigamentStressCard(
                          'IT pásmo stehna',
                          'Tractus Iliotibialis',
                          '${itBandStress.toStringAsFixed(1)}x BW',
                          gluteFatigue,
                          _neonPurple,
                          'Zajišťuje boční stabilitu',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1.6,
                        child: _buildLigamentStressCard(
                          'Plantární fascia',
                          'Aponeurosis Plantaris',
                          '${plantarStress.toStringAsFixed(1)}x BW',
                          calfFatigue * 0.8,
                          _neonGreen,
                          'Klenba a elasticita došlapu',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildLigamentStressCard(
    String name,
    String latin,
    String stressValue,
    double localFatigue,
    Color accentColor,
    String desc,
  ) {
    Color stressColor = _neonGreen;
    if (localFatigue > 65.0) {
      stressColor = _neonPink;
    } else if (localFatigue > 30.0) {
      stressColor = _neonGold;
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.01),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: stressColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 1),
              Text(
                latin,
                style: TextStyle(
                  color: accentColor.withValues(alpha: 0.7),
                  fontSize: 7,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'NAPĚTÍ KROKU:',
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 6,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    stressValue,
                    style: TextStyle(
                      color: stressColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: stressColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  localFatigue > 65.0
                      ? 'PŘETÍŽENÍ'
                      : (localFatigue > 30.0 ? 'ZVÝŠENÉ' : 'STABILNÍ'),
                  style: TextStyle(
                    color: stressColor,
                    fontSize: 5.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
