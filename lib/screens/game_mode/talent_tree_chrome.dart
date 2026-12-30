import 'package:flutter/material.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';

import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../models/talent_ascension.dart';
import '../../models/talent_build.dart';
import '../../models/talent_resonance.dart';
import '../../services/haptic_service.dart';
import '../../widgets/talent/talent_presets_sheet.dart';
import '../../widgets/talent/talent_tree_theme.dart';
import '../../theme/sovereign_design_system.dart';

/// Dialogs, sheets and toasts of the talent nexus.
///
/// These are presentation with no state of their own, so they live outside the
/// screen: the screen keeps the tree, the camera and the animations.

/// Floating status message in the nexus style.
void showTalentToast(
  BuildContext context,
  String message, {
  required IconData icon,
  required Color color,
}) {
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF080D18),
      elevation: 12,
      duration: const Duration(seconds: 5),
      showCloseIcon: true,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withValues(alpha: 0.4)),
      ),
      content: Row(
        children: <Widget>[
          Icon(icon, color: color, size: 17),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white,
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

/// Explains a resonance tier: what it pays, and what it still needs.
void showResonanceToast(
  BuildContext context, {
  required TalentResonance resonance,
  required bool achieved,
  required TalentPalette palette,
}) {
  showTalentToast(
    context,
    achieved
        ? '{title} · active ({gains})'.trWith({
            'title': resonance.title,
            'gains': _gains(resonance.bonuses),
          })
        : '{title} · needs {pct}% of branch ({gains})'.trWith({
            'title': resonance.title,
            'pct': '${(resonance.threshold * 100).round()}',
            'gains': _gains(resonance.bonuses),
          }),
    icon: achieved ? Icons.hub_rounded : Icons.lock_open_rounded,
    color: achieved ? palette.spark : palette.core,
  );
}

/// Explains a convergence tier, which gates on the weakest branch.
void showAscensionToast(
  BuildContext context, {
  required TalentAscension ascension,
  required bool achieved,
  required TalentPalette palette,
}) {
  showTalentToast(
    context,
    achieved
        ? '{title} · active ({gains})'.trWith({
            'title': ascension.title,
            'gains': _gains(ascension.bonuses),
          })
        : '{title} · each branch must have {pct}% ({gains})'.trWith({
            'title': ascension.title,
            'pct': '${(ascension.minCompletionPerBranch * 100).round()}',
            'gains': _gains(ascension.bonuses),
          }),
    icon: achieved ? Icons.workspaces_rounded : Icons.lock_open_rounded,
    color: achieved ? Colors.white : palette.core,
  );
}

String _gains(Map<String, int> bonuses) => bonuses.entries
    .map(
      (MapEntry<String, int> e) =>
          '+${e.value} ${TalentStatPalette.label(e.key)}',
    )
    .join(', ');

/// Confirmation dialog. Returns true only when [confirmLabel] was tapped;
/// passing a null label makes it a plain acknowledgement.
Future<bool?> showTalentDialog(
  BuildContext context, {
  required TalentPalette palette,
  required String title,
  required String body,
  required String? confirmLabel,
}) {
  return showDialog<bool>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      backgroundColor: const Color(0xFF0A1120),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: palette.core.withValues(alpha: 0.25)),
      ),
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
      ),
      content: Text(
        body,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.7),
          fontSize: 13,
          height: 1.45,
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () {
            HapticService.selection();
            Navigator.of(context).pop(false);
          },
          child: Text(
            confirmLabel == null ? 'OK'.tr() : 'Cancel'.tr(),
            style: const TextStyle(
              color: Colors.white54,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (confirmLabel != null)
          TextButton(
            onPressed: () {
              HapticService.selection();
              Navigator.of(context).pop(true);
            },
            child: Text(
              confirmLabel,
              style: const TextStyle(
                color: Color(0xFFF87171),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
      ],
    ),
  );
}

/// True when the screen may leave: either nothing is unsaved, or the athlete
/// confirmed they are fine losing the points they just spent.
Future<bool> confirmDiscardChanges(
  BuildContext context, {
  required bool dirty,
  required TalentPalette palette,
}) async {
  if (!dirty) return true;
  final bool? discard = await showTalentDialog(
    context,
    palette: palette,
    title: 'Unsaved Changes'.tr(),
    body: 'Invested points will be lost if you leave now.'.tr(),
    confirmLabel: 'LEAVE WITHOUT SAVING'.tr(),
  );
  return discard ?? false;
}

/// Saved-build sheet. The getters are called on every rebuild so the sheet
/// always reflects the live build rather than a snapshot taken when it opened.
Future<void> showTalentPresetsSheet(
  BuildContext context, {
  required TalentPalette palette,
  required List<TalentBuildPreset> Function() presets,
  required int Function() currentRankTotal,
  required BuildSwitchPlan Function(TalentBuildPreset preset) planFor,
  required Future<void> Function(String name) onSaveCurrent,
  required Future<void> Function(TalentBuildPreset preset) onDelete,
  required void Function(TalentBuildPreset preset) onApply,
  required String Function() suggestedName,
}) {
  return showCyraModalBottomSheet<void>(
    context: context,
    semanticLabel: 'Build presets'.tr(context),
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) => StatefulBuilder(
      builder: (BuildContext context, StateSetter setSheetState) =>
          TalentPresetsSheet(
            presets: presets(),
            palette: palette,
            currentRankTotal: currentRankTotal(),
            planFor: planFor,
            onSaveCurrent: () async {
              final String? name = await _askPresetName(
                context,
                palette,
                suggestedName(),
              );
              if (name == null || name.isEmpty) return;
              await onSaveCurrent(name);
              setSheetState(() {});
            },
            onDelete: (TalentBuildPreset preset) async {
              await onDelete(preset);
              setSheetState(() {});
            },
            onApply: (TalentBuildPreset preset) {
              Navigator.of(sheetContext).pop();
              onApply(preset);
            },
          ),
    ),
  );
}

Future<String?> _askPresetName(
  BuildContext context,
  TalentPalette palette,
  String suggested,
) {
  final TextEditingController controller = TextEditingController(
    text: suggested,
  );
  String? errorText;
  return showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) => StatefulBuilder(
      builder: (BuildContext dialogContext, StateSetter setDialogState) =>
          AlertDialog(
            backgroundColor: const Color(0xFF0A1120),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: palette.core.withValues(alpha: 0.25)),
            ),
            title: Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                'Name Build'.tr(dialogContext),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
            ),
            content: TextField(
              controller: controller,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Build name'.tr(dialogContext),
                labelStyle: const TextStyle(color: Colors.white70),
                hintText: 'Sprinter, Distance runner…'.tr(dialogContext),
                hintStyle: TextStyle(color: SovereignColors.textMuted),
                errorText: errorText,
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(
                    color: palette.core.withValues(alpha: 0.3),
                  ),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: palette.core),
                ),
              ),
              onChanged: (_) {
                if (errorText != null) {
                  setDialogState(() => errorText = null);
                }
              },
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () {
                  HapticService.selection();
                  Navigator.of(dialogContext).pop();
                },
                child: Text(
                  'Cancel'.tr(dialogContext),
                  style: const TextStyle(color: Colors.white54),
                ),
              ),
              TextButton(
                onPressed: () {
                  final trimmed = controller.text.trim();
                  if (trimmed.isEmpty) {
                    final msg = 'Please enter a build name.'.tr(dialogContext);
                    setDialogState(() => errorText = msg);
                    AccessibilityAnnouncer.announce(dialogContext, msg);
                    return;
                  }
                  HapticService.success();
                  Navigator.of(dialogContext).pop(trimmed);
                },
                child: Text(
                  'SAVE'.tr(dialogContext),
                  style: TextStyle(
                    color: palette.core,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
    ),
  );
}
