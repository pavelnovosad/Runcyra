import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../localization/app_strings.dart';

class GuildFortressScreen extends StatefulWidget {
  const GuildFortressScreen({super.key});

  @override
  State<GuildFortressScreen> createState() => _GuildFortressScreenState();
}

class _GuildFortressScreenState extends State<GuildFortressScreen> {
  // Buildings status
  final Map<String, Map<String, dynamic>> _buildings = {
    'CRYO': {
      'name': 'Cryo-Chamber (Recovery)',
      'level': 3,
      'cost': 120,
      'desc': 'Accelerates muscle HRV recovery by 15% after heavy workouts.',
    },
    'PULSE': {
      'name': 'Cardio Pulse Generator',
      'level': 5,
      'cost': 180,
      'desc': 'Multiplies guild XP earned during aerobic running by 1.25x.',
    },
    'GATE': {
      'name': 'Anti-Cheat Gate',
      'level': 2,
      'cost': 80,
      'desc': 'Encrypts duel telemetry logs with HMAC-SHA256 algorithms.',
    },
    'BANK': {
      'name': 'GET Dividend Vault',
      'level': 4,
      'cost': 250,
      'desc':
          'Pays weekly dividends from conquered AR districts to all members.',
    },
  };

  String _selectedBuilding = 'CRYO';
  bool _fortressFocused = false;
  static const List<String> _buildingOrder = <String>[
    'CRYO',
    'PULSE',
    'GATE',
    'BANK',
  ];
  int _userStaminaPoints = 380;
  final int _clanKilometers = 1420;

  // Aesthetics (Apple Fitness+ × WHOOP 4.0 functional palette)
  static const Color _darkBg = Colors.black;

  static const Color _neonCyan = Color(0xFF0A84FF);
  static const Color _neonPurple = Color(0xFFBF5AF2);
  static const Color _neonGold = Color(0xFFFF9F0A);
  static const Color _neonPink = Color(0xFFFF453A);
  static const Color _textWhite = Color(0xFFFFFFFF);
  static const Color _textMuted = Color(0xFF8E8E93);

  Future<void> _upgradeSelected() async {
    final building = _buildings[_selectedBuilding]!;
    final int cost = building['cost'] as int;

    if (_userStaminaPoints >= cost) {
      final int nextLevel = (building['level'] as int) + 1;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Upgrade structure?'.tr(dialogContext)),
          content: Text(
            'Upgrade {name} to Level {level} for {cost} stamina points?'
                .trWith({
                  'name': (building['name'] as String).tr(dialogContext),
                  'level': nextLevel,
                  'cost': cost,
                }, dialogContext),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text('Cancel'.tr(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text('Upgrade'.tr(dialogContext)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      HapticService.success();
      setState(() {
        _userStaminaPoints -= cost;
        building['level'] = (building['level'] as int) + 1;
        building['cost'] = ((building['cost'] as int) * 1.5).toInt();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _neonCyan,
          content: Text(
            '🏰 Structure {name} upgraded to Level {level}!'.trWith({
              'name': (building['name'] as String).tr(),
              'level': building['level'].toString(),
            }),
            style: const TextStyle(color: _darkBg, fontWeight: FontWeight.bold),
          ),
        ),
      );
    } else {
      HapticService.heavy();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _neonPink,
          content: Text(
            '⚠️ Insufficient Stamina points to upgrade this structure!'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeData = _buildings[_selectedBuilding]!;

    return AppSectionScaffold(
      variant: AppBackgroundVariant.arena,
      hueShift: 0.7,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          '3D Guild Fortress'.tr(),
          style: const TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header title
              Text(
                'CYBERNETIC HAVEN & GUILD COOPERATION'.tr(),
                style: const TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your guild fortress is powered by total team kilometers. Donate your Stamina points to upgrade defensive and financial structures.'
                    .tr(),
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),

              // 1. Isometric Guild Fortress Map Card
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'GUILD BASE TACTICAL GRID'.tr(),
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _neonPurple.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _neonPurple.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            'CAMPUS LEVEL: V'.tr(),
                            style: const TextStyle(
                              color: _neonPurple,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Quick Building Selector Bar
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _buildings.entries.map((entry) {
                          final isSelected = _selectedBuilding == entry.key;
                          final col = _getBuildingColor(entry.key);
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: Semantics(
                              button: false,
                              selected: isSelected,
                              checked: isSelected,
                              inMutuallyExclusiveGroup: true,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  HapticService.selection();
                                  setState(() => _selectedBuilding = entry.key);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? col.withValues(alpha: 0.2)
                                        : Colors.white.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected ? col : Colors.white12,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: col,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        entry.key,
                                        style: TextStyle(
                                          color: isSelected
                                              ? Colors.white
                                              : _textMuted,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'v${entry.value['level']}',
                                        style: TextStyle(
                                          color: col,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 10,
                                          fontFeatures: const [
                                            ui.FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Isometric CustomPainter container
                    FocusableActionDetector(
                      onShowFocusHighlight: (focused) {
                        if (_fortressFocused != focused && mounted) {
                          setState(() => _fortressFocused = focused);
                        }
                      },
                      shortcuts: const <ShortcutActivator, Intent>{
                        SingleActivator(LogicalKeyboardKey.enter):
                            ActivateIntent(),
                        SingleActivator(LogicalKeyboardKey.space):
                            ActivateIntent(),
                        SingleActivator(LogicalKeyboardKey.arrowLeft):
                            DirectionalFocusIntent(TraversalDirection.left),
                        SingleActivator(LogicalKeyboardKey.arrowRight):
                            DirectionalFocusIntent(TraversalDirection.right),
                      },
                      actions: <Type, Action<Intent>>{
                        ActivateIntent: CallbackAction<ActivateIntent>(
                          onInvoke: (_) {
                            HapticService.selection();
                            final idx = _buildingOrder.indexOf(
                              _selectedBuilding,
                            );
                            setState(() {
                              _selectedBuilding =
                                  _buildingOrder[(idx + 1) %
                                      _buildingOrder.length];
                            });
                            return null;
                          },
                        ),
                        DirectionalFocusIntent:
                            CallbackAction<DirectionalFocusIntent>(
                              onInvoke: (intent) {
                                HapticService.selection();
                                final idx = _buildingOrder.indexOf(
                                  _selectedBuilding,
                                );
                                final step =
                                    intent.direction == TraversalDirection.right
                                    ? 1
                                    : -1;
                                setState(() {
                                  _selectedBuilding =
                                      _buildingOrder[(idx +
                                              step +
                                              _buildingOrder.length) %
                                          _buildingOrder.length];
                                });
                                return null;
                              },
                            ),
                      },
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: _fortressFocused
                              ? Border.all(
                                  color: const Color(0xFF0055CC),
                                  width: 2.5,
                                )
                              : null,
                        ),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (details) {
                            HapticService.selection();
                            // Click coordinates mapping to select buildings on map
                            final dx = details.localPosition.dx;
                            final dy = details.localPosition.dy;
                            setState(() {
                              // Very simple spatial grid mapping
                              if (dx < 150 && dy < 120) {
                                _selectedBuilding = 'CRYO';
                              } else if (dx >= 150 && dy < 120) {
                                _selectedBuilding = 'PULSE';
                              } else if (dx < 150 && dy >= 120) {
                                _selectedBuilding = 'GATE';
                              } else {
                                _selectedBuilding = 'BANK';
                              }
                            });
                          },
                          child: SizedBox(
                            height: 200,
                            width: double.infinity,
                            child: Semantics(
                              image: true,
                              label:
                                  'Guild fortress map, selected $_selectedBuilding, Cryo level ${_buildings['CRYO']!['level']}, Pulse level ${_buildings['PULSE']!['level']}, Gate level ${_buildings['GATE']!['level']}, Bank level ${_buildings['BANK']!['level']}',
                              child: ExcludeSemantics(
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: _IsometricFortressPainter(
                                      selectedBuilding: _selectedBuilding,
                                      cryoLevel:
                                          _buildings['CRYO']!['level'] as int,
                                      pulseLevel:
                                          _buildings['PULSE']!['level'] as int,
                                      gateLevel:
                                          _buildings['GATE']!['level'] as int,
                                      bankLevel:
                                          _buildings['BANK']!['level'] as int,
                                      colorCyan: _neonCyan,
                                      colorPurple: _neonPurple,
                                      colorGold: _neonGold,
                                      colorPink: _neonPink,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap any structure on the grid to inspect and upgrade'
                          .tr(),
                      style: const TextStyle(color: _textMuted, fontSize: 8),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Statistics and Stamina Ledger
              Row(
                children: [
                  Expanded(
                    child: _buildGlassmorphicCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MY STAMINA POINTS'.tr(),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$_userStaminaPoints EXP',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildGlassmorphicCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'GUILD KILOMETERS'.tr(),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$_clanKilometers KM',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 3. Detailed Upgrade Deck Card
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'COMMAND TERMINAL: {name}'.trWith({
                        'name': (activeData['name'] as String)
                            .tr()
                            .toUpperCase(),
                      }),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white10),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'LEVEL'.tr(),
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                ),
                              ),
                              Text(
                                '${activeData['level']}',
                                style: TextStyle(
                                  color: _getBuildingColor(_selectedBuilding),
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            (activeData['desc'] as String).tr(),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 11,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white10, height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Structure upgrade cost'.tr(),
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                              ),
                            ),
                            Text(
                              '{cost} Stamina points'.trWith({
                                'cost': activeData['cost'].toString(),
                              }),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _getBuildingColor(
                              _selectedBuilding,
                            ),
                            foregroundColor: _darkBg,
                            minimumSize: const Size(120, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                          onPressed: _upgradeSelected,
                          icon: const Icon(Icons.upgrade_rounded, size: 16),
                          label: Text(
                            'UPGRADE'.tr(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      radius: 24,
      glow: _neonPurple.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Color _getBuildingColor(String code) {
    switch (code) {
      case 'CRYO':
        return _neonCyan;
      case 'PULSE':
        return _neonGold;
      case 'GATE':
        return _neonPink;
      case 'BANK':
      default:
        return _neonPurple;
    }
  }
}

class _IsometricFortressPainter extends CustomPainter {
  static const int _maxLabelCacheEntries = 32;
  static final Map<String, TextPainter> _labelCache = <String, TextPainter>{};

  static TextPainter _getCachedLabel(String text) {
    final cached = _labelCache[text];
    if (cached != null) return cached;
    if (_labelCache.length >= _maxLabelCacheEntries) {
      _labelCache.remove(_labelCache.keys.first);
    }
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 8,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _labelCache[text] = tp;
    return tp;
  }

  final String selectedBuilding;
  final int cryoLevel;
  final int pulseLevel;
  final int gateLevel;
  final int bankLevel;
  final Color colorCyan;
  final Color colorPurple;
  final Color colorGold;
  final Color colorPink;

  _IsometricFortressPainter({
    required this.selectedBuilding,
    required this.cryoLevel,
    required this.pulseLevel,
    required this.gateLevel,
    required this.bankLevel,
    required this.colorCyan,
    required this.colorPurple,
    required this.colorGold,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw grid floor lines representing klan ground
    final floorPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (int i = 0; i <= 6; i++) {
      final double x = width * (i / 6);
      canvas.drawLine(Offset(x, 0), Offset(width - x, height), floorPaint);
      canvas.drawLine(
        Offset(0, height * (i / 6)),
        Offset(width, height - height * (i / 6)),
        floorPaint,
      );
    }

    // Positions for 4 buildings (isometric-like offsets)
    final Offset cryoPos = Offset(width * 0.25, height * 0.35);
    final Offset pulsePos = Offset(width * 0.75, height * 0.35);
    final Offset gatePos = Offset(width * 0.25, height * 0.7);
    final Offset bankPos = Offset(width * 0.75, height * 0.7);

    // Draw buildings as futuristic holographic cubes
    _drawHoloBuilding(
      canvas,
      cryoPos,
      'KRYO',
      cryoLevel,
      selectedBuilding == 'CRYO',
      colorCyan,
    );
    _drawHoloBuilding(
      canvas,
      pulsePos,
      'PULS',
      pulseLevel,
      selectedBuilding == 'PULSE',
      colorGold,
    );
    _drawHoloBuilding(
      canvas,
      gatePos,
      'GATE',
      gateLevel,
      selectedBuilding == 'GATE',
      colorPink,
    );
    _drawHoloBuilding(
      canvas,
      bankPos,
      'BANK',
      bankLevel,
      selectedBuilding == 'BANK',
      colorPurple,
    );
  }

  void _drawHoloBuilding(
    Canvas canvas,
    Offset pos,
    String label,
    int level,
    bool selected,
    Color accent,
  ) {
    final double side = 32.0 + (level * 2.0);

    final fillPaint = Paint()
      ..color = accent.withValues(alpha: selected ? 0.25 : 0.08)
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = accent.withValues(alpha: selected ? 0.95 : 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = selected ? 2.5 : 1.5;

    final glowPaint = Paint()
      ..color = accent.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0;

    // Draw isometric cube footprint
    final path = Path();
    path.moveTo(pos.dx, pos.dy - side * 0.6); // top corner
    path.lineTo(pos.dx + side * 0.8, pos.dy - side * 0.2); // right
    path.lineTo(pos.dx, pos.dy + side * 0.2); // bottom
    path.lineTo(pos.dx - side * 0.8, pos.dy - side * 0.2); // left
    path.close();

    // Height projection of isometric block
    final Path cubePath = Path();
    cubePath.moveTo(pos.dx - side * 0.8, pos.dy - side * 0.2);
    cubePath.lineTo(pos.dx - side * 0.8, pos.dy - side * 0.9); // up left
    cubePath.lineTo(pos.dx, pos.dy - side * 1.3); // up top
    cubePath.lineTo(pos.dx + side * 0.8, pos.dy - side * 0.9); // up right
    cubePath.lineTo(pos.dx + side * 0.8, pos.dy - side * 0.2);
    cubePath.lineTo(pos.dx, pos.dy + side * 0.2);
    cubePath.close();

    canvas.drawPath(cubePath, fillPaint);
    canvas.drawPath(cubePath, glowPaint);
    canvas.drawPath(cubePath, borderPaint);

    // Center vertical ridge
    canvas.drawLine(pos, Offset(pos.dx, pos.dy - side * 1.1), borderPaint);

    // Label printing inside building
    final textPainter = _getCachedLabel('$label (L$level)');
    textPainter.paint(
      canvas,
      Offset(pos.dx - textPainter.width / 2, pos.dy - side * 0.5),
    );
  }

  @override
  bool shouldRepaint(covariant _IsometricFortressPainter oldDelegate) {
    return oldDelegate.selectedBuilding != selectedBuilding ||
        oldDelegate.cryoLevel != cryoLevel ||
        oldDelegate.pulseLevel != pulseLevel ||
        oldDelegate.gateLevel != gateLevel ||
        oldDelegate.bankLevel != bankLevel ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorPurple != colorPurple ||
        oldDelegate.colorGold != colorGold ||
        oldDelegate.colorPink != colorPink;
  }
}
