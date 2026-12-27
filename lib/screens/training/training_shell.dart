import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/live/live_training_bar.dart';
import '../../widgets/shell_tab_transition.dart';
import '../main_shell.dart';
import 'training_log_screen.dart';
import 'training_calendar_screen.dart';
import 'training_plan_screen.dart';
import '../map/map_screen.dart';
import '../wellness/gym_anatomy_atlas_screen.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

class TrainingShell extends StatefulWidget {
  final int refreshRevision;

  const TrainingShell({super.key, this.refreshRevision = 0});

  @override
  State<TrainingShell> createState() => _TrainingShellState();
}

class _TrainingShellState extends State<TrainingShell> {
  static const List<String> _tabs = <String>[
    'Journal',
    'Calendar',
    'Plan',
    'Strength',
    'Routes',
  ];

  int _currentIndex = 0;
  late final FocusNode _trainingContentFocusNode;
  late final List<bool> _loadedScreens;
  late final List<Widget?> _screenCache;
  late final List<int> _screenRevisions;

  @override
  void initState() {
    super.initState();
    _trainingContentFocusNode = FocusNode(debugLabel: 'TrainingContent');
    _loadedScreens = List<bool>.filled(_tabs.length, false);
    _screenCache = List<Widget?>.filled(_tabs.length, null);
    _screenRevisions = List<int>.filled(_tabs.length, -1);
    _loadedScreens[_currentIndex] = true;
    if (kDebugMode) {
      debugPreviewNavNotifier.addListener(_handleDebugPreviewNav);
      final initial = debugPreviewNavNotifier.value;
      if (initial != null && initial.tab == 1 && initial.sub != null) {
        final sub = initial.sub!.clamp(0, _tabs.length - 1);
        _loadedScreens[sub] = true;
        _currentIndex = sub;
      }
    }
  }

  void _handleDebugPreviewNav() {
    if (!kDebugMode || !mounted) return;
    final req = debugPreviewNavNotifier.value;
    if (req == null || req.tab != 1 || req.sub == null) return;
    final sub = req.sub!.clamp(0, _tabs.length - 1);
    setState(() {
      _loadedScreens[sub] = true;
      _currentIndex = sub;
    });
  }

  @override
  void dispose() {
    _trainingContentFocusNode.dispose();
    if (kDebugMode) {
      debugPreviewNavNotifier.removeListener(_handleDebugPreviewNav);
    }
    super.dispose();
  }

  Widget _resolveScreen(int index) {
    if (!_loadedScreens[index]) {
      return const SizedBox.shrink();
    }
    if (_screenCache[index] == null ||
        (index == _currentIndex &&
            _screenRevisions[index] != widget.refreshRevision)) {
      _screenCache[index] = _buildScreen(index);
      _screenRevisions[index] = widget.refreshRevision;
    }
    return TickerMode(
      enabled: index == _currentIndex,
      child: _screenCache[index]!,
    );
  }

  Widget _buildScreen(int index) {
    switch (index) {
      case 0:
        return TrainingLogScreen(refreshRevision: widget.refreshRevision);
      case 1:
        return TrainingCalendarScreen(refreshRevision: widget.refreshRevision);
      case 2:
        return TrainingPlanScreen(refreshRevision: widget.refreshRevision);
      case 3:
        return GymAnatomyAtlasScreen(
          isEmbedded: true,
          onBack: () {
            setState(() {
              _currentIndex = 0;
            });
          },
        );
      case 4:
        return const MapScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
          });
        }
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.keyT, alt: true): () =>
              _trainingContentFocusNode.requestFocus(),
        },
        child: Scaffold(
          backgroundColor: AppTheme.shellBackground,
          body: SafeArea(
            bottom: false,
            child: FocusTraversalGroup(
              policy: OrderedTraversalPolicy(),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Semantics(
                      sortKey: const OrdinalSortKey(-1.0),
                      child: FocusTraversalOrder(
                        order: const NumericFocusOrder(-1.0),
                        child: _SkipToTrainingContentButton(
                          onActivate: () =>
                              _trainingContentFocusNode.requestFocus(),
                        ),
                      ),
                    ),
                  ),
                  // Live Training Bar (Presence of friends currently training)
                  const LiveTrainingBar(),
                  Semantics(
                    header: true,
                    headingLevel: 1,
                    label: 'Training'.tr(context),
                    child: const SizedBox.shrink(),
                  ),
                  // Native Apple iOS Light Segmented Control
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                    child: Semantics(
                      role: SemanticsRole.tabBar,
                      container: true,
                      label: 'Training sections',
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 38),
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: AppTheme.shellSurfaceAlt,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final thumbWidth =
                                constraints.maxWidth / _tabs.length;
                            return Stack(
                              children: [
                                AnimatedPositioned(
                                  duration: AppMotion.adapt(
                                    context,
                                    const Duration(milliseconds: 220),
                                  ),
                                  curve: AppMotion.emphasizedDecelerate,
                                  left: _currentIndex * thumbWidth,
                                  top: 0,
                                  bottom: 0,
                                  width: thumbWidth,
                                  child: IgnorePointer(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: AppTheme.shellSurface,
                                        borderRadius: BorderRadius.circular(9),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.08,
                                            ),
                                            blurRadius: 6,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Row(
                                  children: List.generate(_tabs.length, (i) {
                                    final selected = _currentIndex == i;
                                    void selectTab() {
                                      HapticFeedback.selectionClick();
                                      setState(() {
                                        _loadedScreens[i] = true;
                                        _currentIndex = i;
                                      });
                                    }

                                    return Expanded(
                                      child: Semantics(
                                        role: SemanticsRole.tab,
                                        selected: selected,
                                        inMutuallyExclusiveGroup: true,
                                        container: true,
                                        label: _tabs[i].tr(context),
                                        onTap: selectTab,
                                        child: ExcludeSemantics(
                                          child: CyraFocusableTap(
                                            onTap: selectTab,
                                            behavior: HitTestBehavior.opaque,
                                            child: ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                minHeight: 32,
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 4,
                                                      vertical: 6,
                                                    ),
                                                child: Center(
                                                  child: AnimatedDefaultTextStyle(
                                                    duration: AppMotion.adapt(
                                                      context,
                                                      const Duration(
                                                        milliseconds: 160,
                                                      ),
                                                    ),
                                                    style: TextStyle(
                                                      color: selected
                                                          ? AppTheme.shellText
                                                          : AppTheme.shellMuted,
                                                      fontSize: 12.5,
                                                      fontWeight: selected
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                      letterSpacing: -0.1,
                                                    ),
                                                    child: Text(
                                                      _tabs[i].tr(context),
                                                      textAlign:
                                                          TextAlign.center,
                                                      maxLines:
                                                          MediaQuery.textScalerOf(
                                                                context,
                                                              ).scale(1) >
                                                              1.3
                                                          ? 2
                                                          : 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Semantics(
                      role: SemanticsRole.tabPanel,
                      container: true,
                      label: 'Training content',
                      child: Focus(
                        focusNode: _trainingContentFocusNode,
                        canRequestFocus: true,
                        skipTraversal: true,
                        child: ListenableBuilder(
                          listenable: _trainingContentFocusNode,
                          builder: (context, child) {
                            return DecoratedBox(
                              position: DecorationPosition.foreground,
                              decoration:
                                  _trainingContentFocusNode.hasPrimaryFocus
                                  ? BoxDecoration(
                                      border: Border.all(
                                        color: const Color(0xFF0055CC),
                                        width: 2.5,
                                      ),
                                    )
                                  : const BoxDecoration(),
                              child: child,
                            );
                          },
                          child: ShellTabTransition(
                            index: _currentIndex,
                            travel: 14.0,
                            child: IndexedStack(
                              index: _currentIndex,
                              children: List<Widget>.generate(
                                _tabs.length,
                                (index) => _resolveScreen(index),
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
          ),
        ),
      ),
    );
  }
}

class _SkipToTrainingContentButton extends StatefulWidget {
  const _SkipToTrainingContentButton({required this.onActivate});

  final VoidCallback onActivate;

  @override
  State<_SkipToTrainingContentButton> createState() =>
      _SkipToTrainingContentButtonState();
}

class _SkipToTrainingContentButtonState
    extends State<_SkipToTrainingContentButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final showButton = _focused || MediaQuery.accessibleNavigationOf(context);
    return FocusableActionDetector(
      onShowFocusHighlight: (focused) {
        if (_focused != focused && mounted) {
          setState(() => _focused = focused);
        }
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onActivate();
            return null;
          },
        ),
      },
      child: Semantics(
        button: true,
        label: 'Skip to training content',
        onTap: widget.onActivate,
        child: ExcludeSemantics(
          child: Opacity(
            opacity: showButton ? 1.0 : 0.0,
            child: IgnorePointer(
              ignoring: !showButton,
              child: GestureDetector(
                onTap: widget.onActivate,
                child: Container(
                  constraints: showButton
                      ? const BoxConstraints(minHeight: 44, minWidth: 44)
                      : const BoxConstraints.tightFor(width: 1, height: 1),
                  margin: showButton
                      ? const EdgeInsets.fromLTRB(16, 4, 16, 2)
                      : EdgeInsets.zero,
                  padding: showButton
                      ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
                      : EdgeInsets.zero,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0055CC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: showButton
                        ? const <BoxShadow>[
                            BoxShadow(
                              color: Color(0xFF000000),
                              blurRadius: 0,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                  child: showButton
                      ? const Text(
                          'Skip to training content',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
