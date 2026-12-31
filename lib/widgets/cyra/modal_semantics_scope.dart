import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../theme/app_theme.dart';

/// Establishes a named, scoped dialog route boundary for modal sheets,
/// dialogs, and context menus (WCAG 2.2 SC 4.1.2, 2.4.3, 1.3.1).
class ModalSemanticsScope extends StatelessWidget {
  const ModalSemanticsScope({
    super.key,
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      role: SemanticsRole.dialog,
      label: label,
      child: child,
    );
  }
}

/// Accessible drop-in replacement for [showModalBottomSheet] that guarantees:
/// - a localized [barrierLabel] defaulting to `modalBarrierDismissLabel`, and
/// - a [ModalSemanticsScope] establishing `SemanticsRole.dialog`,
///   `scopesRoute: true`, and `namesRoute: true`.
Future<T?> showCyraModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required String semanticLabel,
  Color? backgroundColor,
  String? barrierLabel,
  double? elevation,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  Color? barrierColor,
  bool isScrollControlled = true,
  double scrollControlDisabledMaxHeightRatio = 9.0 / 16.0,
  bool enableVerticalScroll = false,
  double maxHeightFactor = 0.85,
  bool includeKeyboardInsets = false,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  RouteSettings? routeSettings,
  AnimationController? transitionAnimationController,
  Offset? anchorPoint,
  AnimationStyle? sheetAnimationStyle,
  bool? requestFocus,
  bool? useDarkCommandTheme,
}) {
  final trimmedLabel = semanticLabel.trim();
  assert(
    trimmedLabel.isNotEmpty,
    'showCyraModalBottomSheet requires a non-empty descriptive semanticLabel.',
  );
  final localizations = MaterialLocalizations.of(context);
  final effectiveBarrierLabel =
      barrierLabel ?? localizations.modalBarrierDismissLabel;
  final effectiveSemanticLabel = trimmedLabel.isNotEmpty
      ? trimmedLabel
      : localizations.dialogLabel;

  final effectiveDarkCommandTheme =
      useDarkCommandTheme ??
      (backgroundColor != null &&
          backgroundColor.a >= 0.5 &&
          backgroundColor.computeLuminance() < 0.2);

  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: backgroundColor,
    barrierLabel: effectiveBarrierLabel,
    elevation: elevation,
    shape: shape,
    clipBehavior: clipBehavior,
    constraints: constraints,
    barrierColor: barrierColor,
    isScrollControlled: isScrollControlled,
    scrollControlDisabledMaxHeightRatio: scrollControlDisabledMaxHeightRatio,
    useRootNavigator: useRootNavigator,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    showDragHandle: showDragHandle,
    useSafeArea: useSafeArea,
    routeSettings: routeSettings,
    transitionAnimationController: transitionAnimationController,
    anchorPoint: anchorPoint,
    sheetAnimationStyle: sheetAnimationStyle,
    requestFocus: requestFocus,
    builder: (sheetContext) {
      Widget content = Builder(builder: builder);
      if (enableVerticalScroll) {
        final maxSheetHeight =
            MediaQuery.sizeOf(sheetContext).height * maxHeightFactor;
        content = ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: SingleChildScrollView(child: content),
        );
        if (includeKeyboardInsets) {
          content = Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: content,
          );
        }
        content = SafeArea(top: false, child: content);
      }
      return ModalSemanticsScope(
        label: effectiveSemanticLabel,
        child: effectiveDarkCommandTheme
            ? Theme(
                data: AppTheme.darkCommandTheme(sheetContext),
                child: content,
              )
            : content,
      );
    },
  );
}

/// Accessible blocking loading dialog exposing [ModalSemanticsScope]
/// (`SemanticsRole.dialog`, `scopesRoute`, `namesRoute`) and a single
/// [Semantics] `liveRegion: true` announcement.
Future<T?> showCyraLoadingDialog<T>({
  required BuildContext context,
  required String semanticLabel,
  bool barrierDismissible = false,
  bool useRootNavigator = true,
  Color? progressColor,
}) {
  final trimmed = semanticLabel.trim();
  final effectiveLabel = trimmed.isNotEmpty
      ? trimmed
      : MaterialLocalizations.of(context).dialogLabel;
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    useRootNavigator: useRootNavigator,
    builder: (dialogContext) => ModalSemanticsScope(
      label: effectiveLabel,
      child: Center(
        child: Semantics(
          liveRegion: true,
          label: effectiveLabel,
          child: CircularProgressIndicator(color: progressColor),
        ),
      ),
    ),
  );
}
