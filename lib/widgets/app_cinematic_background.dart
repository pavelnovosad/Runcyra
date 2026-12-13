import 'dart:ui';

import 'package:flutter/material.dart';
import '../services/haptic_service.dart';

enum AppBackgroundVariant {
  profile,
  training,
  nutrition,
  athletics,
  command,
  game,
  map,
  wellness,
  social,
  recovery,
  race,
  biometric,
  neural,
  cardio,
  energy,
  arena,
  gear,
  onboarding,
  stats,
}

class AppCinematicBackground extends StatefulWidget {
  const AppCinematicBackground({
    super.key,
    required this.variant,
    required this.child,
    this.overlayStrength = 1,
    this.show3DEffects = true,
    this.hueShift = 0.0,
  });

  final AppBackgroundVariant variant;
  final Widget child;
  final double overlayStrength;
  final bool show3DEffects;
  final double hueShift;

  @override
  State<AppCinematicBackground> createState() => _AppCinematicBackgroundState();
}

class _AppCinematicBackgroundState extends State<AppCinematicBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeInController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..forward();
  late final Animation<double> _fadeIn = CurvedAnimation(
    parent: _fadeInController,
    curve: Curves.easeOutCubic,
  );

  @override
  void dispose() {
    _fadeInController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeIn,
      child: ColoredBox(
        color: const Color(0xFFF2F2F7),
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

class AppTopChromeVeil extends StatelessWidget {
  const AppTopChromeVeil({super.key, this.tint = Colors.white});

  final Color tint;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.88),
            border: Border(
              bottom: BorderSide(
                color: Colors.black.withValues(alpha: 0.08),
                width: 0.5,
              ),
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class AppSectionScaffold extends StatelessWidget {
  const AppSectionScaffold({
    super.key,
    required this.variant,
    required this.body,
    this.title,
    this.actions,
    this.floatingActionButton,
    this.extendBodyBehindAppBar = false,
    this.overlayStrength = 1,
    this.appBarBottom,
    this.show3DEffects = true,
    this.hueShift = 0.0,
  });

  final AppBackgroundVariant variant;
  final Widget body;
  final Widget? title;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final bool extendBodyBehindAppBar;
  final double overlayStrength;
  final PreferredSizeWidget? appBarBottom;
  final bool show3DEffects;
  final double hueShift;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      extendBodyBehindAppBar: extendBodyBehindAppBar,
      appBar: title == null && actions == null && appBarBottom == null
          ? null
          : AppBar(
              backgroundColor: Colors.transparent,
              foregroundColor: const Color(0xFF1C1C1E),
              elevation: 0,
              scrolledUnderElevation: 0,
              flexibleSpace: const AppTopChromeVeil(),
              leading: Navigator.canPop(context)
                  ? Center(
                      child: InkWell(
                        onTap: () {
                          HapticService.selection();
                          Navigator.of(context).pop();
                        },
                        borderRadius: BorderRadius.circular(19),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.07),
                              width: 0.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Color(0xFF1C1C1E),
                            size: 16,
                          ),
                        ),
                      ),
                    )
                  : null,
              title: title,
              actions: actions,
              bottom: appBarBottom,
            ),
      body: AppCinematicBackground(
        variant: variant,
        overlayStrength: overlayStrength,
        show3DEffects: show3DEffects,
        hueShift: hueShift,
        child: body,
      ),
      floatingActionButton: floatingActionButton,
    );
  }
}
