import 'dart:async';

import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';

import '../../models/game_mode_athlete.dart';
import '../../models/gene_locus.dart';
import '../../models/talent_projection.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/game_mode_service.dart';
import '../../theme/app_motion.dart';
import '../../widgets/effects/ambient_loops.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/lab/dna_helix_deck.dart';
import '../../widgets/lab/gene_card.dart';
import '../../widgets/lab/genome_ring.dart';
import '../../widgets/lab/splice_console.dart';
import '../../widgets/lab/talent_gateway_card.dart';
import '../../widgets/talent/talent_projection_card.dart';
import '../../widgets/talent/talent_tree_theme.dart';
import '../../widgets/talent/talent_unlock_burst.dart';
import '../game_mode/talent_tree_screen.dart';
import 'genome_state.dart';
import '../../localization/app_strings.dart';

/// The genetic bio-dome: the athlete's genome laid out as five splice-able loci,
/// plus the gateway into the talent nexus.
class BiochemicalLabScreen extends StatefulWidget {
  const BiochemicalLabScreen({super.key});

  @override
  State<BiochemicalLabScreen> createState() => _BiochemicalLabScreenState();
}

class _BiochemicalLabScreenState extends State<BiochemicalLabScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const Color _cyan = GeneLocusData.cyan;
  static const Color _text = Color(0xFFE8EDF4);
  static const Color _sub = Color(0xFF8A9BB5);
  static const double _wideBreakpoint = 900;

  // ── Genome state ──────────────────────────────────────────────────────────
  late GenomeState _genome;
  bool _isLoading = true;
  String _selectedGeneId = GeneLocusData.all.first.id;

  // ── Splicing ──────────────────────────────────────────────────────────────
  bool _isSplicing = false;
  final ValueNotifier<double> _spliceProgressNotifier = ValueNotifier<double>(
    0,
  );
  final ValueNotifier<String> _splicingStatusNotifier = ValueNotifier<String>(
    '',
  );

  /// Drives the splice sequence. An [AnimationController] rather than a
  /// `Timer.periodic`: it is disposed with the screen, it pauses with the
  /// ticker when the app backgrounds, and it leaves nothing pending behind.
  late final AnimationController _spliceController;
  GeneLocus? _splicingLocus;

  final AmbientLoops _loops = AmbientLoops();
  late final AnimationController _dnaHelixController;
  late final AnimationController _ambient;

  /// Celebration played on the stage after a successful mutation.
  late final AnimationController _burst;
  Offset _burstOrigin = Offset.zero;
  String _burstLabel = '';
  StreamSubscription<Map<String, dynamic>>? _unityBridgeSub;

  GeneLocus get _selectedLocus => _genome.locusById(_selectedGeneId);

  int _levelOf(GeneLocus locus) => _genome.levelOf(locus);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadAthleteData();

    _dnaHelixController = _loops.add(
      AnimationController(vsync: this, duration: const Duration(seconds: 5)),
    );
    _ambient = _loops.add(
      AnimationController(vsync: this, duration: const Duration(seconds: 6)),
    );
    _burst = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _spliceController =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 1500),
          )
          ..addListener(_onSpliceTick)
          ..addStatusListener(_onSpliceStatus);

    _unityBridgeSub = UnityBridge.instance.stream.listen(_onUnityPayload);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loops.applyReducedMotion(AppMotion.reduced(context));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _loops.handleLifecycle(state);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _loops.dispose();
    _burst.dispose();
    _spliceController.dispose();
    _dnaHelixController.dispose();
    _ambient.dispose();
    _spliceProgressNotifier.dispose();
    _splicingStatusNotifier.dispose();
    _unityBridgeSub?.cancel();
    super.dispose();
  }

  // ── Data ──────────────────────────────────────────────────────────────────
  /// Loading falls back to a default athlete rather than spinning forever:
  /// `getAthlete` reaches through secure storage, which can stall on a cold
  /// keychain, and a lab stuck on a spinner is worse than a lab with defaults.
  static const Duration _loadTimeout = Duration(seconds: 4);

  Future<void> _loadAthleteData() async {
    final GameModeAthlete athlete = await GameModeService()
        .getAthlete(profileName: 'Athlete')
        .timeout(
          _loadTimeout,
          onTimeout: () => GameModeAthlete.defaultFor('Athlete'),
        );
    if (!mounted) return;
    setState(() {
      _genome = GenomeState(athlete: athlete);
      _isLoading = false;
    });

    UnityBridge.instance.send('request_genetic_profile', <String, dynamic>{});
  }

  void _onUnityPayload(Map<String, dynamic> payload) {
    if (!mounted || _isLoading) return;
    final String type = payload['type'] as String? ?? '';
    if (type != 'genetic_profile' && type != 'state_update') return;
    if (_genome.applyUnityPayload(payload)) setState(() {});
  }

  Future<void> _saveAndSyncGenetics() async {
    await GameModeService().saveAthlete(_genome.athlete);
    _syncGeneticsToUnity();
  }

  void _syncGeneticsToUnity() {
    final GameModeAthlete a = _genome.athlete;
    UnityBridge.instance.send('update_genetics', <String, dynamic>{
      'actn3Level': a.actn3Level,
      'pparLevel': a.pparLevel,
      'mct1Level': a.mct1Level,
      'aceLevel': a.aceLevel,
      'mstnLevel': a.mstnLevel,
      'rnaShards': a.rnaShards,
      'glycogenCores': a.glycogenCores,
      'talentPoints': a.talentPoints,
    });
  }

  // ── Projection ────────────────────────────────────────────────────────────
  TalentProjection get _projection => _genome.projection;

  TalentProjection? get _projectionPreview =>
      _genome.previewFor(_selectedLocus);

  // ── Splicing ──────────────────────────────────────────────────────────────
  void _spliceGene(GeneLocus locus) {
    if (_isSplicing || !_genome.canSplice(locus)) return;

    setState(() {
      _isSplicing = true;
      _splicingLocus = locus;
      _selectedGeneId = locus.id;
    });
    if (!AppMotion.shouldPauseContinuous(context)) {
      _dnaHelixController.duration = const Duration(seconds: 1);
      _dnaHelixController.repeat();
    }
    _spliceController.duration = _loops.oneShot(
      const Duration(milliseconds: 1500),
    );
    _spliceProgressNotifier.value = 0;
    _splicingStatusNotifier.value = 'SEKVENUJI POLYMERÁZU A RNA ŠABLONU…';
    HapticService.medium();

    _spliceController.forward(from: 0);
  }

  void _onSpliceTick() {
    if (!_isSplicing) return;
    final double progress = _spliceController.value;
    _spliceProgressNotifier.value = progress;

    final GeneLocus? locus = _splicingLocus;
    if (progress >= 0.85) {
      _splicingStatusNotifier.value =
          'PROPOJUJI NUKLEOTIDY VODÍKOVÝMI VAZBAMI…';
    } else if (progress >= 0.4 && locus != null) {
      _splicingStatusNotifier.value =
          'REKOMBINUJI GENOVÝ EXPLET: ${locus.spliceHeadline}…';
    }
  }

  void _onSpliceStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final GeneLocus? locus = _splicingLocus;
    if (locus == null) return;
    _completeSplice(locus);
  }

  void _completeSplice(GeneLocus locus) {
    late final int level;
    setState(() {
      _isSplicing = false;
      _splicingLocus = null;
      level = _genome.splice(locus) ?? _levelOf(locus);
    });
    _dnaHelixController.duration = const Duration(seconds: 5);
    if (!AppMotion.shouldPauseContinuous(context)) _dnaHelixController.repeat();
    HapticService.heavy();
    if (!AppMotion.reduced(context)) {
      _burstLabel = '${locus.symbol} LVL ${_levelOf(locus)}';
      _burst.forward(from: 0);
    }

    _saveAndSyncGenetics();

    _toast(
      '${locus.symbol} na úrovni $level · ${locus.effectLabel} nyní +${locus.effectAt(level)}${locus.effectUnit}',
      locus.color,
    );
  }

  void _toast(String message, Color color) {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF080D18),
        margin: const EdgeInsets.all(16),
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withValues(alpha: 0.45)),
        ),
        content: Row(
          children: <Widget>[
            Icon(Icons.biotech_rounded, color: color, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: _text,
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFF020617),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(
              color: _cyan,
              semanticsLabel: 'Loading'.tr(),
            ),
          ),
        ),
      );
    }

    _loops.applyReducedMotion(AppMotion.reduced(context));
    final bool wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;

    return AppSectionScaffold(
      variant: AppBackgroundVariant.biometric,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: const Text(
          'GENETICKÝ BIO-DOME',
          style: TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 15,
            letterSpacing: 1.4,
          ),
        ),
      ),
      actions: <Widget>[
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Row(
            children: <Widget>[
              _ResourceChip(
                icon: Icons.token_outlined,
                value: _genome.rnaShards,
                label: 'RNA',
                color: GeneLocusData.cyan,
              ),
              const SizedBox(width: 8),
              _ResourceChip(
                icon: Icons.flash_on_rounded,
                value: _genome.glycogenCores,
                label: 'GLY',
                color: GeneLocusData.pink,
              ),
            ],
          ),
        ),
      ],
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            _burstOrigin = Offset(
              constraints.maxWidth / 2,
              constraints.maxHeight * 0.32,
            );
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: wide ? _buildWideLayout() : _buildNarrowLayout(),
                ),
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _burst,
                    builder: (BuildContext context, Widget? child) =>
                        TalentUnlockBurst(
                          origin: _burstOrigin,
                          palette: TalentPalette.fromAccent(
                            _selectedLocus.color,
                          ),
                          progress: _burst.value,
                          label: _burstLabel,
                        ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildWideLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _buildIntro(),
                const SizedBox(height: 12),
                _buildResourceHint(),
                const SizedBox(height: 16),
                _buildTalentGateway(),
                const SizedBox(height: 16),
                ..._buildGeneCards(),
              ],
            ),
          ),
        ),
        SizedBox(
          width: 360,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 16, 16, 24),
            child: Column(
              children: <Widget>[
                _buildGenomeDeck(ringSize: 240),
                const SizedBox(height: 12),
                _buildProjectionCard(),
                const SizedBox(height: 12),
                _buildHelixDeck(200),
                const SizedBox(height: 12),
                _buildConsoleSlot(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNarrowLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildGenomeDeck(ringSize: 210),
          const SizedBox(height: 12),
          _buildProjectionCard(),
          const SizedBox(height: 12),
          _buildConsoleSlot(),
          const SizedBox(height: 16),
          _buildTalentGateway(),
          const SizedBox(height: 16),
          _buildIntro(),
          const SizedBox(height: 12),
          _buildResourceHint(),
          const SizedBox(height: 16),
          ..._buildGeneCards(),
          const SizedBox(height: 16),
          _buildHelixDeck(220),
        ],
      ),
    );
  }

  List<Widget> _buildGeneCards() {
    final List<Widget> cards = <Widget>[];
    for (final GeneLocus locus in GeneLocusData.all) {
      cards.add(
        GeneCard(
          locus: locus,
          level: _levelOf(locus),
          rnaShards: _genome.rnaShards,
          glycogenCores: _genome.glycogenCores,
          ambient: _ambient,
          busy: _isSplicing,
          selected: _selectedGeneId == locus.id,
          onSplice: () => _spliceGene(locus),
          onSelect: () => setState(() => _selectedGeneId = locus.id),
        ),
      );
      if (locus != GeneLocusData.all.last) {
        cards.add(const SizedBox(height: 14));
      }
    }
    return cards;
  }

  Widget _buildIntro() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 5,
              height: 15,
              decoration: BoxDecoration(
                color: _cyan,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'GENOVÉ SPLICING SYSTÉMY',
              style: TextStyle(
                color: _cyan,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Vstřikuj mitochondriální a svalové nukleotidy a uprav biologický potenciál atleta. '
          'Každá mutace trvale mění fyzikální simulaci běhu.',
          style: TextStyle(color: _sub, fontSize: 12, height: 1.5),
        ),
      ],
    );
  }

  /// Race-time impact of the genome, in the same units the talent nexus uses.
  Widget _buildProjectionCard() {
    return TalentProjectionCard(
      current: _projection,
      preview: _projectionPreview,
      palette: TalentPalette.fromAccent(_selectedLocus.color),
    );
  }

  /// Where the two currencies come from — the lab spends them but never said.
  Widget _buildResourceHint() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.info_outline_rounded,
            size: 14,
            color: _sub.withValues(alpha: 0.8),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  color: _sub,
                  fontSize: 10.5,
                  height: 1.45,
                ),
                children: const <InlineSpan>[
                  TextSpan(
                    text: 'RNA fragmenty ',
                    style: TextStyle(
                      color: GeneLocusData.cyan,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  TextSpan(text: 'a '),
                  TextSpan(
                    text: 'glykogenová jádra ',
                    style: TextStyle(
                      color: GeneLocusData.pink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  TextSpan(
                    text:
                        'ti přibývají v herním světě — za odběhnuté závody a '
                        'dokončené tréninkové bloky. Laboratoř je jen utrácí.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelixDeck(double height) => DnaHelixDeck(
    height: height,
    isSplicing: _isSplicing,
    progress: _spliceProgressNotifier,
    spin: _dnaHelixController,
    accent: _selectedLocus.color,
  );

  /// Genome overview: the ring plus the currently focused locus.
  Widget _buildGenomeDeck({required double ringSize}) {
    final GeneLocus locus = _selectedLocus;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color.lerp(
              const Color(0xFF08101F),
              locus.color,
              0.10,
            )!.withValues(alpha: 0.92),
            const Color(0xFF04070E).withValues(alpha: 0.90),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: locus.color.withValues(alpha: 0.22)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.hub_rounded, size: 13, color: locus.color),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'MAPA GENOMU'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.8,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'klepni na výseč',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.3),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: ringSize,
            child: GenomeRing(
              loci: GeneLocusData.all,
              levels: _genome.levels,
              ambient: _ambient,
              selectedId: _selectedGeneId,
              onSelect: (GeneLocus l) {
                HapticService.selection();
                setState(() => _selectedGeneId = l.id);
              },
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${locus.symbol} · ${locus.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: locus.color,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                'LVL ${_levelOf(locus)}/${locus.maxLevel}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Either the live splice read-out or the steady-state calibration console.
  Widget _buildConsoleSlot() {
    return AnimatedSwitcher(
      duration: AppMotion.adapt(context, const Duration(milliseconds: 300)),
      switchInCurve: Curves.easeOutQuint,
      child: _isSplicing
          ? SpliceProgressPanel(
              key: const ValueKey<String>('splicing'),
              progress: _spliceProgressNotifier,
              status: _splicingStatusNotifier,
              accent: _selectedLocus.color,
            )
          : SpliceConsole(
              key: const ValueKey<String>('console'),
              loci: GeneLocusData.all,
              levels: _genome.levels,
              ambient: _ambient,
              highlightId: _selectedGeneId,
            ),
    );
  }

  Widget _buildTalentGateway() => TalentGatewayCard(
    talentPoints: _genome.athlete.talentPoints,
    ambient: _ambient,
    onOpen: () {
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/talent_tree_screen'),
              builder: (BuildContext context) =>
                  TalentTreeScreen(athlete: _genome.athlete),
            ),
          )
          .then((_) => _loadAthleteData());
    },
  );
}

class _ResourceChip extends StatelessWidget {
  const _ResourceChip({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (Widget child, Animation<double> anim) =>
                ClipRect(
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.7),
                      end: Offset.zero,
                    ).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                ),
            child: Text(
              '$value',
              key: ValueKey<int>(value),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 12.5,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.7),
              fontWeight: FontWeight.w900,
              fontSize: 9,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}
