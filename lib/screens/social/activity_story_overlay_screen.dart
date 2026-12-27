import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../localization/app_strings.dart';
import '../../models/user_profile.dart';
import '../../models/xp_transaction.dart';
import '../../services/effects/celebration_service.dart';
import '../../services/haptic_service.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class ActivityStoryOverlayScreen extends StatefulWidget {
  const ActivityStoryOverlayScreen({super.key});

  @override
  State<ActivityStoryOverlayScreen> createState() =>
      _ActivityStoryOverlayScreenState();
}

class _ActivityStoryOverlayScreenState extends State<ActivityStoryOverlayScreen>
    with SingleTickerProviderStateMixin {
  // Inputs
  int _selectedBackground = 1; // 0 = Dawn, 1 = Neon City, 2 = Mountain
  int _selectedTheme =
      0; // 0 = Cyberpunk, 1 = Clean, 2 = Mitochondrial, 3 = Conquest
  int _selectedSticker =
      1; // 0 = Rozdrť limity, 1 = Mitochondrial beast, 2 = Territory captured, 3 = VDOT

  double _blurIntensity = 15.0; // 0 to 25
  double _cardOpacity = 0.16; // 0.05 to 0.50
  double _cornerRadius = 24.0; // 0 to 30
  final ValueNotifier<int> _styleTick = ValueNotifier<int>(0);
  Color _accentColor = _neonCyan;

  bool _isExporting = false;
  double _exportProgress = 0.0;
  final ValueNotifier<double> _exportProgressNotifier = ValueNotifier<double>(
    0.0,
  );
  Timer? _exportTimer;
  bool _exportCelebration = false;

  bool _showReferralWatermark = true;
  bool _showSuccessDialog = false;

  // Aesthetics (Apple Fitness+ × WHOOP 4.0 functional palette)
  static const Color _neonCyan = Color(0xFF0A84FF);
  static const Color _neonPink = Color(0xFFFF453A);
  static const Color _neonGold = Color(0xFFFF9F0A);
  static const Color _neonPurple = Color(0xFFBF5AF2);
  static const Color _textWhite = Color(0xFFFFFFFF);
  static const Color _textMuted = Color(0xFF8E8E93);

  final List<String> _stickerTexts = [
    'ROZDRŤ SVÉ LIMITY. VČERA TO BYL JEN SEN.',
    'MITOCHONDRIÁLNÍ ŠELMA ZÓNY 2.',
    'ÚZEMÍ DOBYTO. RUNCYRA CLAN LEADER.',
    'VDOT: 54.8. RYCHLOST JE MŮJ NÁVYK.',
  ];

  @override
  void dispose() {
    _exportTimer?.cancel();
    _exportProgressNotifier.dispose();
    _styleTick.dispose();
    super.dispose();
  }

  void _triggerExport() {
    HapticService.selection();
    _exportTimer?.cancel();
    _exportProgress = 0.0;
    _exportProgressNotifier.value = 0.0;
    setState(() {
      _isExporting = true;
      _exportCelebration = false;
    });

    _exportTimer = Timer.periodic(const Duration(milliseconds: 60), (
      timer,
    ) async {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_exportProgress < 1.0) {
        _exportProgress = (_exportProgress + 0.05).clamp(0.0, 1.0);
        _exportProgressNotifier.value = _exportProgress;
      } else {
        timer.cancel();

        // Award gamified rewards: +50 XP
        final profileService = UserProfileService();
        await profileService.addXpTransaction(
          XpTransaction(
            id: '${DateTime.now().millisecondsSinceEpoch}_social_share_story_overlay',
            amount: 50,
            title: 'Propagace RunCyra: Běžecký Story Creator',
            timestamp: DateTime.now(),
            type: XpTransactionType.other,
          ),
        );

        // Trigger cinematic global particle explosion (confetti)
        CelebrationService.instance.trigger(CelebrationType.challengeClaim);
        HapticService.success();

        setState(() {
          _isExporting = false;
          _exportCelebration = true;
          _showSuccessDialog = true;
        });

        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() {
              _exportCelebration = false;
            });
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.social,
      hueShift: 0.33,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: const Text(
          'Běžecký Story Creator',
          style: TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            ExcludeFocus(
              excluding: _showSuccessDialog,
              child: ExcludeSemantics(
                excluding: _showSuccessDialog,
                child: IgnorePointer(
                  ignoring: _showSuccessDialog,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 8.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Description
                        Text(
                          'ACTIVITY PHOTO OVERLAY & BRAND PROMO STUDIO'.tr(),
                          style: TextStyle(
                            color: _neonCyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Generujte dechberoucí 9:16 fotokarty z vašich tréninků určené pro Instagram Stories. Organické promo, kterým se běžci chtějí chlubit sami.',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 1. Interactive 9:16 Instagram Story Preview
                        Center(
                          child: CyraCard(
                            radius: 28,
                            padding: const EdgeInsets.all(10),
                            glow: _accentColor.withValues(alpha: 0.15),
                            child: Column(
                              children: [
                                // Simulated Phone Shell Container
                                Container(
                                  width: 250,
                                  height: 444, // 9:16 ratio (approx)
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: Colors.white10,
                                      width: 2.0,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: _accentColor.withValues(
                                          alpha: 0.15,
                                        ),
                                        blurRadius: 20,
                                        spreadRadius: 2,
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: Stack(
                                      children: [
                                        // Background template image
                                        Positioned.fill(
                                          child: _buildBackgroundImage(),
                                        ),

                                        // Interactive CustomPainter for Story Overlay
                                        Positioned.fill(
                                          child: Semantics(
                                            image: true,
                                            label:
                                                'Activity story overlay preview, sticker ${_stickerTexts[_selectedSticker]}',
                                            child: ExcludeSemantics(
                                              child: RepaintBoundary(
                                                child: ValueListenableBuilder<int>(
                                                  valueListenable: _styleTick,
                                                  builder: (context, _, _) => CustomPaint(
                                                    painter: _ActivityStoryOverlayPainter(
                                                      selectedTheme:
                                                          _selectedTheme,
                                                      selectedStickerText:
                                                          _stickerTexts[_selectedSticker],
                                                      cardOpacity: _cardOpacity,
                                                      cornerRadius:
                                                          _cornerRadius,
                                                      accentColor: _accentColor,
                                                      showReferralWatermark:
                                                          _showReferralWatermark,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),

                                        // Export Progress overlay
                                        if (_isExporting)
                                          Positioned.fill(
                                            child: Container(
                                              color: Colors.black.withValues(
                                                alpha: 0.75,
                                              ),
                                              child: Center(
                                                child: ValueListenableBuilder<double>(
                                                  valueListenable:
                                                      _exportProgressNotifier,
                                                  builder: (context, progress, _) => Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      SizedBox(
                                                        width: 48,
                                                        height: 48,
                                                        child:
                                                            CircularProgressIndicator(
                                                              value: progress,
                                                              semanticsLabel:
                                                                  'Progress'
                                                                      .tr(),
                                                              color:
                                                                  _accentColor,
                                                              strokeWidth: 4.0,
                                                            ),
                                                      ),
                                                      const SizedBox(
                                                        height: 16,
                                                      ),
                                                      Text(
                                                        'RENDERING OVERLAY: {percent}%'
                                                            .trWith({
                                                              'percent':
                                                                  (progress *
                                                                          100)
                                                                      .toStringAsFixed(
                                                                        0,
                                                                      ),
                                                            }),
                                                        style: TextStyle(
                                                          color: _accentColor,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          letterSpacing: 1.0,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),

                                        // Export Success Celebration Banner
                                        if (_exportCelebration)
                                          Positioned(
                                            top: 50,
                                            left: 20,
                                            right: 20,
                                            child: CyraCard(
                                              radius: 12,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 8,
                                                    horizontal: 12,
                                                  ),
                                              child: Row(
                                                children: const [
                                                  Icon(
                                                    Icons.check_circle_rounded,
                                                    color: Colors.green,
                                                    size: 18,
                                                  ),
                                                  SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      'Uloženo a sdíleno!',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'PREVIEW OVERLAY (INSTAGRAM STORY 9:16)'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 2. Background Selector & Theme Selector
                        CyraCard(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'VYBERTE TÉMA ŠABLONY:',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildThemeButton(0, 'CYBER HUD'),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: _buildThemeButton(1, 'CLEAN'),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: _buildThemeButton(2, 'CELLULAR'),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: _buildThemeButton(3, 'CONQUEST'),
                                  ),
                                ],
                              ),
                              const Divider(color: Colors.white10, height: 28),

                              const Text(
                                'BĚŽECKÉ SCENÉRIE (POZADÍ):',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildBackgroundButton(
                                      0,
                                      'Ranní mlha',
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _buildBackgroundButton(
                                      1,
                                      'Neonový běh',
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _buildBackgroundButton(
                                      2,
                                      'Horské trail',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 3. Custom Stickers & Captions
                        CyraCard(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'MOTIVAČNÍ SAMOLEPKY & STRADA STICKERS (CZ):',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ...List.generate(_stickerTexts.length, (index) {
                                final isSelected = _selectedSticker == index;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6.0),
                                  child: CyraFocusableTap(
                                    selected: isSelected,
                                    inMutuallyExclusiveGroup: true,
                                    onTap: () {
                                      HapticService.selection();
                                      setState(() {
                                        _selectedSticker = index;
                                      });
                                    },
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? _accentColor.withValues(
                                                alpha: 0.15,
                                              )
                                            : Colors.white.withValues(
                                                alpha: 0.03,
                                              ),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isSelected
                                              ? _accentColor.withValues(
                                                  alpha: 0.4,
                                                )
                                              : Colors.white.withValues(
                                                  alpha: 0.05,
                                                ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isSelected
                                                ? Icons.check_circle_rounded
                                                : Icons.circle_outlined,
                                            color: isSelected
                                                ? _accentColor
                                                : _textMuted,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              _stickerTexts[index],
                                              style: TextStyle(
                                                color: isSelected
                                                    ? Colors.white
                                                    : _textMuted,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 4. Customization Sliders (Blur, Opacity, Radius)
                        CyraCard(
                          radius: 24,
                          padding: const EdgeInsets.all(18),
                          child: ValueListenableBuilder<int>(
                            valueListenable: _styleTick,
                            builder: (context, _, _) => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'ROZOSTŘENÍ POZADÍ (BLUR)',
                                      style: TextStyle(
                                        color: _textWhite,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${_blurIntensity.toInt()} px',
                                      style: TextStyle(
                                        color: _accentColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                Semantics(
                                  label: 'Background blur',
                                  child: AccessibleAdaptiveSlider(
                                    label: 'Background blur',
                                    semanticFormatterCallback: (double v) =>
                                        '${v.round()} px',
                                    activeColor: _accentColor,
                                    inactiveColor: Colors.white.withValues(
                                      alpha: 0.05,
                                    ),
                                    min: 0.0,
                                    max: 25.0,
                                    divisions: 25,
                                    value: _blurIntensity,
                                    onChanged: (val) {
                                      _blurIntensity = val;
                                      _styleTick.value += 1;
                                    },
                                  ),
                                ),
                                const Divider(color: Colors.white10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'PRŮHLEDNOST SKLENĚNÉ KARTY',
                                      style: TextStyle(
                                        color: _textWhite,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${(_cardOpacity * 100).toStringAsFixed(0)} %',
                                      style: TextStyle(
                                        color: _accentColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                Semantics(
                                  label: 'Glass card opacity',
                                  child: AccessibleAdaptiveSlider(
                                    label: 'Glass card opacity',
                                    semanticFormatterCallback: (double v) =>
                                        v <= 1.0
                                        ? '${(v * 100).round()}%'
                                        : '${v.round()}%',
                                    activeColor: _accentColor,
                                    inactiveColor: Colors.white.withValues(
                                      alpha: 0.05,
                                    ),
                                    min: 0.05,
                                    max: 0.50,
                                    divisions: 9,
                                    value: _cardOpacity,
                                    onChanged: (val) {
                                      _cardOpacity = val;
                                      _styleTick.value += 1;
                                    },
                                  ),
                                ),
                                const Divider(color: Colors.white10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'ZAOBLENÍ ROHŮ KARTY',
                                      style: TextStyle(
                                        color: _textWhite,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${_cornerRadius.toInt()} px',
                                      style: TextStyle(
                                        color: _accentColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                Semantics(
                                  label: 'Card corner radius',
                                  child: AccessibleAdaptiveSlider(
                                    label: 'Card corner radius',
                                    semanticFormatterCallback: (double v) =>
                                        '${v.round()} px',
                                    activeColor: _accentColor,
                                    inactiveColor: Colors.white.withValues(
                                      alpha: 0.05,
                                    ),
                                    min: 0.0,
                                    max: 30.0,
                                    divisions: 15,
                                    value: _cornerRadius,
                                    onChanged: (val) {
                                      _cornerRadius = val;
                                      _styleTick.value += 1;
                                    },
                                  ),
                                ),
                                const Divider(color: Colors.white10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'VIROVÝ VODOZNAK A REFERRAL QR',
                                      style: TextStyle(
                                        color: _textWhite,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Semantics(
                                      label: 'VIROVÝ VODOZNAK A REFERRAL QR',
                                      child: Switch.adaptive(
                                        value: _showReferralWatermark,
                                        activeThumbColor: _accentColor,
                                        activeTrackColor: _accentColor
                                            .withValues(alpha: 0.5),
                                        inactiveThumbColor: _textMuted,
                                        inactiveTrackColor: Colors.white
                                            .withValues(alpha: 0.05),
                                        onChanged: (val) {
                                          setState(() {
                                            _showReferralWatermark = val;
                                          });
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(color: Colors.white10),

                                // Color Accent Picker
                                const Text(
                                  'BLESKOVÁ BARVA BODŮ (ACCENT):',
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _buildColorDot(_neonCyan, 'Cyan'),
                                    _buildColorDot(_neonGold, 'Gold'),
                                    _buildColorDot(_neonPink, 'Pink'),
                                    _buildColorDot(_neonPurple, 'Purple'),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        // 5. Shared Promo Button
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accentColor,
                            foregroundColor: const Color(0xFF04060A),
                            minimumSize: const Size.fromHeight(56),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            elevation: 10,
                            shadowColor: _accentColor.withValues(alpha: 0.4),
                          ),
                          onPressed: _isExporting ? null : _triggerExport,
                          icon: const Icon(Icons.share_rounded, size: 20),
                          label: const Text(
                            'EXPORTOVAT A SDÍLET NA INSTAGRAM',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 36),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Spectacular Glassmorphic Cyber-Neon Reward Success Modal Dialog
            if (_showSuccessDialog)
              Positioned.fill(
                child: BlockSemantics(
                  blocking: true,
                  child: FocusScope(
                    autofocus: true,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.85),
                      child: Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 24),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF070A13,
                            ).withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: _accentColor.withValues(alpha: 0.4),
                              width: 2.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _accentColor.withValues(alpha: 0.25),
                                blurRadius: 30,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Neon Glowing Star/XP badge
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: _accentColor.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _accentColor,
                                    width: 2.0,
                                  ),
                                ),
                                child: Icon(
                                  Icons.auto_awesome_rounded,
                                  color: _accentColor,
                                  size: 36,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                'OVERLAY KARTA VYVEZENA!'.tr(),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Děkujeme za propagaci a sdílení na sociálních sítích. Vaše buňky byly posíleny energetickým impulzem!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 11,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 20),
                              // Rewards items
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                  horizontal: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.03),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.05),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.bolt_rounded,
                                          color: Color(0xFFFFD700),
                                          size: 20,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '+50 XP',
                                          style: TextStyle(
                                            color: _accentColor,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Container(
                                      width: 1,
                                      height: 24,
                                      color: Colors.white10,
                                    ),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.military_tech_rounded,
                                          color: Color(0xFF5AC8FA),
                                          size: 20,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          '+100 GET'.tr(),
                                          style: TextStyle(
                                            color: Color(0xFF5AC8FA),
                                            fontSize: 14,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              // Close button
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _accentColor,
                                  foregroundColor: const Color(0xFF04060A),
                                  minimumSize: const Size.fromHeight(50),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                onPressed: () {
                                  HapticService.selection();
                                  setState(() {
                                    _showSuccessDialog = false;
                                  });
                                },
                                child: const Text(
                                  'ZAVŘÍT MATRIX',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeButton(int index, String label) {
    final isSelected = _selectedTheme == index;
    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        setState(() {
          _selectedTheme = index;
        });
      },
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? _accentColor.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? _accentColor.withValues(alpha: 0.4)
                : Colors.white10,
          ),
        ),
        child: Text(
          label.tr(),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isSelected ? _accentColor : _textMuted,
            fontSize: 8,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildBackgroundButton(int index, String label) {
    final isSelected = _selectedBackground == index;
    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        setState(() {
          _selectedBackground = index;
        });
      },
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? _accentColor.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? _accentColor.withValues(alpha: 0.4)
                : Colors.white10,
          ),
        ),
        child: Text(
          label.tr(),
          style: TextStyle(
            color: isSelected ? Colors.white : _textMuted,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildColorDot(Color color, String label) {
    final isSelected = _accentColor == color;
    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        setState(() {
          _accentColor = color;
        });
      },
      child: Column(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? Colors.white : Colors.transparent,
                width: 2.0,
              ),
              boxShadow: [
                if (isSelected)
                  BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label.tr(),
            style: TextStyle(
              color: isSelected ? Colors.white : _textMuted,
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackgroundImage() {
    // Return custom photo simulation using simple gradients or static vector looks for clean story preview
    if (_selectedBackground == 0) {
      // Dawn Trail
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFF7E5F), // warm orange
              Color(0xFFFEB47B),
              Color(0xFF2C3E50),
            ],
          ),
        ),
      );
    } else if (_selectedBackground == 1) {
      // Night Neon City
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0F2027), // deep cyber blue
              Color(0xFF203A43),
              Color(0xFF2C5364),
            ],
          ),
        ),
      );
    } else {
      // Misty Mountain
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              Color(0xFF8E9EAB), // silver mist
              Color(0xFFEEF2F3),
              Color(0xFF1F1C2C),
            ],
          ),
        ),
      );
    }
  }
}

// ── INSTAGRAM STORY PREVIEW PAINTER ──

class _ActivityStoryOverlayPainter extends CustomPainter {
  final int selectedTheme;
  final String selectedStickerText;
  final double cardOpacity;
  final double cornerRadius;
  final Color accentColor;
  final bool showReferralWatermark;

  _ActivityStoryOverlayPainter({
    required this.selectedTheme,
    required this.selectedStickerText,
    required this.cardOpacity,
    required this.cornerRadius,
    required this.accentColor,
    required this.showReferralWatermark,
  });

  static final Map<int, TextPainter> _textCache = <int, TextPainter>{};

  static TextPainter _cachedText(
    String text,
    TextStyle style, {
    TextAlign textAlign = TextAlign.left,
    double maxWidth = double.infinity,
  }) {
    final key = Object.hash(
      text,
      style.color,
      style.fontSize,
      style.fontWeight?.value,
      style.letterSpacing,
      style.shadows?.length ?? 0,
      style.shadows != null && style.shadows!.isNotEmpty
          ? style.shadows!.first.color
          : null,
      textAlign,
      maxWidth.isFinite ? maxWidth.round() : -1,
    );
    final existing = _textCache.remove(key);
    if (existing != null) {
      _textCache[key] = existing;
      return existing;
    }
    if (_textCache.length >= 128) {
      _textCache.remove(_textCache.keys.first);
    }
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: textAlign,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    _textCache[key] = tp;
    return tp;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // 1. Draw top brand bar (RunCyra Logo)
    final logoTextPainter = _cachedText(
      'RUNCYRA OS',
      TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w900,
        letterSpacing: 3.0,
        shadows: [
          Shadow(color: accentColor.withValues(alpha: 0.5), blurRadius: 4.0),
        ],
      ),
    );
    logoTextPainter.paint(canvas, Offset(width * 0.1, 24));

    final brandSubText = _cachedText(
      'CELLULAR ATHLETICS',
      const TextStyle(
        color: Colors.white60,
        fontSize: 5,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.5,
      ),
    );
    brandSubText.paint(canvas, Offset(width * 0.1, 36));

    // 1.1 Draw elegant top right referral watermark if enabled
    if (showReferralWatermark) {
      final watermarkText = _cachedText(
        'RUNCYRA CELLULAR OS v2.0',
        TextStyle(
          color: accentColor.withValues(alpha: 0.65),
          fontSize: 5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      );
      watermarkText.paint(
        canvas,
        Offset(width * 0.9 - watermarkText.width, 24),
      );

      // Small futuristic HUD indicator icons (tiny battery/signal bars)
      final paintIcon = Paint()
        ..color = accentColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.fill;
      canvas.drawRect(Rect.fromLTWH(width * 0.9 - 14, 33, 4, 2.5), paintIcon);
      canvas.drawRect(Rect.fromLTWH(width * 0.9 - 8, 33, 4, 2.5), paintIcon);
      canvas.drawRect(
        Rect.fromLTWH(width * 0.9 - 2, 31, 4, 4.5),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.6)
          ..style = PaintingStyle.fill,
      );
    }

    // 2. Vykreslení centrální skleněné karty statistik
    final cardRect = Rect.fromLTRB(
      width * 0.08,
      height * 0.28,
      width * 0.92,
      height * 0.76,
    );
    final cardRRect = RRect.fromRectAndRadius(
      cardRect,
      Radius.circular(cornerRadius),
    );

    // Skleněné pozadí
    final cardBgPaint = Paint()
      ..color = (selectedTheme == 1 ? Colors.white : Colors.black).withValues(
        alpha: cardOpacity,
      )
      ..style = PaintingStyle.fill;
    canvas.drawRRect(cardRRect, cardBgPaint);

    // Skleněný rámeček (s lomem světla)
    final cardBorderPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.25),
          accentColor.withValues(alpha: 0.35),
          Colors.white.withValues(alpha: 0.02),
        ],
      ).createShader(cardRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(cardRRect, cardBorderPaint);

    // 3. Vykreslení dat podle vybraného tématu (Layout Themes)
    _drawThemeMetrics(canvas, cardRect, accentColor);

    // 3.1 Draw geolocational invite QR Stamp inside card if enabled
    if (showReferralWatermark) {
      final qrRect = Rect.fromLTWH(
        cardRect.right - 44,
        cardRect.bottom - 44,
        28,
        28,
      );
      final qrPaint = Paint()
        ..color = (selectedTheme == 1 ? Colors.black : accentColor).withValues(
          alpha: 0.15,
        )
        ..style = PaintingStyle.fill;
      canvas.drawRect(qrRect, qrPaint);

      final qrBorder = Paint()
        ..color = accentColor.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawRect(qrRect, qrBorder);

      // Draw standard cyber-neon QR anchor blocks in three corners
      final anchorPaint = Paint()
        ..color = accentColor
        ..style = PaintingStyle.fill;
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 2, qrRect.top + 2, 6, 6),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.right - 8, qrRect.top + 2, 6, 6),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 2, qrRect.bottom - 8, 6, 6),
        anchorPaint,
      );

      // Tiny cyber data dots representing referral link bytes
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 11, qrRect.top + 5, 2, 2),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 5, qrRect.top + 11, 2, 2),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 14, qrRect.top + 14, 4, 2),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.left + 11, qrRect.top + 18, 2, 4),
        anchorPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(qrRect.right - 12, qrRect.bottom - 8, 4, 4),
        anchorPaint,
      );

      // Label under QR
      final qrLabel = _cachedText(
        'SCAN TO JOIN',
        TextStyle(
          color: accentColor.withValues(alpha: 0.6),
          fontSize: 3.5,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.2,
        ),
      );
      qrLabel.paint(
        canvas,
        Offset(cardRect.right - qrLabel.width - 6, cardRect.bottom - 13),
      );
    }

    // 4. Draw Selected Sticker Stamp
    final stickerRect = Rect.fromLTRB(
      width * 0.12,
      height * 0.79,
      width * 0.88,
      height * 0.87,
    );
    final stickerRRect = RRect.fromRectAndRadius(
      stickerRect,
      const Radius.circular(10),
    );

    // Sticker background
    final stickerBgPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(stickerRRect, stickerBgPaint);

    final stickerBorderPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(stickerRRect, stickerBorderPaint);

    // Sticker text
    final stickerTextPainter = _cachedText(
      selectedStickerText,
      const TextStyle(
        color: Colors.white,
        fontSize: 6,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.5,
      ),
      textAlign: TextAlign.center,
      maxWidth: stickerRect.width - 16,
    );

    stickerTextPainter.paint(
      canvas,
      Offset(
        stickerRect.left + (stickerRect.width - stickerTextPainter.width) * 0.5,
        stickerRect.top +
            (stickerRect.height - stickerTextPainter.height) * 0.5,
      ),
    );

    // 5. Draw swipe up instruction at the very bottom
    final swipeText = _cachedText(
      'SWIPE UP TO DETECT BIO-LIMITS',
      TextStyle(
        color: Colors.white.withValues(alpha: 0.5),
        fontSize: 5,
        fontWeight: FontWeight.bold,
        letterSpacing: 2.0,
      ),
    );
    swipeText.paint(
      canvas,
      Offset((width - swipeText.width) * 0.5, height - 24),
    );
  }

  void _drawThemeMetrics(Canvas canvas, Rect rect, Color accent) {
    final double left = rect.left;
    final double top = rect.top;
    final double width = rect.width;
    final double height = rect.height;

    // Common activity details (simulated)
    const String distStr = '21.10 KM';
    const String timeStr = '1:34:52';
    const String paceStr = '4:29 /km';
    const String elevationStr = '+285 m';

    if (selectedTheme == 0) {
      // ── CYBERPUNK HUD LAYOUT ──
      // Neon Title
      _drawText(
        canvas,
        'CYBERNETIC RUN LOG',
        top + 16,
        left + 16,
        accent,
        9,
        fontWeight: FontWeight.w900,
      );

      // Horizontal separation line
      final linePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.08)
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(left + 16, top + 34),
        Offset(left + width - 16, top + 34),
        linePaint,
      );

      // Grid of stats
      _drawStatBox(canvas, 'DISTANCE', distStr, left + 16, top + 46, accent);
      _drawStatBox(
        canvas,
        'DURATION',
        timeStr,
        left + width * 0.55,
        top + 46,
        Colors.white,
      );
      _drawStatBox(
        canvas,
        'AVG PACE',
        paceStr,
        left + 16,
        top + 100,
        Colors.white,
      );
      _drawStatBox(
        canvas,
        'ELEVATION',
        elevationStr,
        left + width * 0.55,
        top + 100,
        accent,
      );

      // Cyber lines on left/right edges of card
      final hudPaint = Paint()
        ..color = accent.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      canvas.drawLine(
        Offset(left + 8, top + 10),
        Offset(left + 8, top + 30),
        hudPaint,
      );
      canvas.drawLine(
        Offset(left + 8, top + 10),
        Offset(left + 24, top + 10),
        hudPaint,
      );

      canvas.drawLine(
        Offset(left + width - 8, top + height - 10),
        Offset(left + width - 8, top + height - 30),
        hudPaint,
      );
      canvas.drawLine(
        Offset(left + width - 8, top + height - 10),
        Offset(left + width - 24, top + height - 10),
        hudPaint,
      );
    } else if (selectedTheme == 1) {
      // ── CLEAN AESTHETIC LAYOUT (Minimal luxury) ──
      // Elegant thin font title
      _drawText(
        canvas,
        'morning half marathon',
        top + 18,
        left + 20,
        Colors.black,
        10,
        fontWeight: FontWeight.w300,
        letterSpacing: 0.8,
      );

      // Giant distance display in center
      final distPainter = _cachedText(
        '21.1',
        const TextStyle(
          color: Colors.black,
          fontSize: 48,
          fontWeight: FontWeight.w900,
          letterSpacing: -1.0,
        ),
      );
      distPainter.paint(canvas, Offset(left + 20, top + 40));

      final unitPainter = _cachedText(
        'kilometers completed',
        const TextStyle(
          color: Colors.black54,
          fontSize: 8,
          fontWeight: FontWeight.bold,
        ),
      );
      unitPainter.paint(canvas, Offset(left + 22, top + 88));

      // Row of secondary stats
      _drawText(
        canvas,
        'PACE\n4:29',
        top + 128,
        left + 22,
        Colors.black87,
        8,
        fontWeight: FontWeight.bold,
      );
      _drawText(
        canvas,
        'TIME\n1:34:52',
        top + 128,
        left + width * 0.40,
        Colors.black87,
        8,
        fontWeight: FontWeight.bold,
      );
      _drawText(
        canvas,
        'ELEV\n+285m',
        top + 128,
        left + width * 0.75,
        Colors.black87,
        8,
        fontWeight: FontWeight.bold,
      );
    } else if (selectedTheme == 2) {
      // ── MITOCHONDRIAL MATRIX (Biochemical Expert) ──
      _drawText(
        canvas,
        'MITOCHONDRIAL MATRIX ANALYSIS',
        top + 16,
        left + 16,
        accent,
        8,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.5,
      );

      _drawStatBox(
        canvas,
        'EST. VO2 MAX',
        '58.2 ml/kg',
        left + 16,
        top + 36,
        accent,
      );
      _drawStatBox(
        canvas,
        'CELL RER RATIO',
        '0.78 lipids',
        left + width * 0.55,
        top + 36,
        Colors.white,
      );

      // Draw small physiological sinus curves representing cellular breathing
      final wavePaint = Paint()
        ..color = accent.withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      final wavePath = Path();
      wavePath.moveTo(left + 16, top + 115);
      for (double x = 0; x <= width - 32; x++) {
        final double y =
            top + 115 + math.sin((x / (width - 32)) * math.pi * 5.0) * 12.0;
        wavePath.lineTo(left + 16 + x, y);
      }
      canvas.drawPath(wavePath, wavePaint);

      // Highlighting points on wave
      final dotPaint = Paint()
        ..color = accent
        ..style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset(
          left + 16 + (width - 32) * 0.35,
          top + 115 + math.sin(0.35 * math.pi * 5.0) * 12.0,
        ),
        3.0,
        dotPaint,
      );
      canvas.drawCircle(
        Offset(
          left + 16 + (width - 32) * 0.70,
          top + 115 + math.sin(0.70 * math.pi * 5.0) * 12.0,
        ),
        3.0,
        dotPaint,
      );

      _drawText(
        canvas,
        'FAT METABOLISM PROFILE: EXCELLENT EFFICIENCY',
        top + 140,
        left + 16,
        Colors.white70,
        6,
        fontWeight: FontWeight.bold,
      );
    } else {
      // ── AR DISTRICT CONQUEST ──
      _drawText(
        canvas,
        'AR TERRITORY CONQUEST OS',
        top + 16,
        left + 16,
        accent,
        8,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.5,
      );
      _drawText(
        canvas,
        'DISTRICT: STARÉ MĚSTO',
        top + 26,
        left + 16,
        Colors.white70,
        7,
        fontWeight: FontWeight.bold,
      );

      _drawStatBox(
        canvas,
        'CONQUEST PCT',
        '+18.4 %',
        left + 16,
        top + 42,
        accent,
      );
      _drawStatBox(
        canvas,
        'CLAN INFLUENCE',
        'CLAN LEADER',
        left + width * 0.55,
        top + 42,
        Colors.white,
      );

      // Draw interactive radar sweep visual
      final radarCenter = Offset(left + width * 0.5, top + 124);
      const double radarRadius = 24.0;

      final radarPaint = Paint()
        ..color = accent.withValues(alpha: 0.15)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(radarCenter, radarRadius, radarPaint);

      final radarBorder = Paint()
        ..color = accent.withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(radarCenter, radarRadius, radarBorder);
      canvas.drawCircle(radarCenter, radarRadius * 0.5, radarBorder);

      // Sweep line
      canvas.drawLine(
        radarCenter,
        Offset(
          radarCenter.dx + radarRadius * 0.7,
          radarCenter.dy - radarRadius * 0.7,
        ),
        radarBorder,
      );

      _drawText(
        canvas,
        'GPS RADAR STATUS: ACTIVE',
        top + 154,
        left + 16,
        Colors.white60,
        5,
        fontWeight: FontWeight.bold,
      );
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    double y,
    double x,
    Color color,
    double size, {
    FontWeight fontWeight = FontWeight.normal,
    double letterSpacing = 0.0,
  }) {
    final tp = _cachedText(
      text,
      TextStyle(
        color: color,
        fontSize: size,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
      ),
    );
    tp.paint(canvas, Offset(x, y));
  }

  void _drawStatBox(
    Canvas canvas,
    String label,
    String value,
    double x,
    double y,
    Color valColor,
  ) {
    final labelTp = _cachedText(
      label,
      const TextStyle(
        color: Color(0xFF94A3B8),
        fontSize: 6,
        fontWeight: FontWeight.bold,
      ),
    );
    labelTp.paint(canvas, Offset(x, y));

    final valTp = _cachedText(
      value,
      TextStyle(color: valColor, fontSize: 13, fontWeight: FontWeight.w900),
    );
    valTp.paint(canvas, Offset(x, y + 8));
  }

  @override
  bool shouldRepaint(covariant _ActivityStoryOverlayPainter oldDelegate) =>
      oldDelegate.selectedTheme != selectedTheme ||
      oldDelegate.selectedStickerText != selectedStickerText ||
      oldDelegate.cardOpacity != cardOpacity ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.showReferralWatermark != showReferralWatermark;
}
