import 'package:shared_preferences/shared_preferences.dart';

import '../../models/game_mode_athlete.dart';
import '../../models/talent_build.dart';
import '../../models/talent_node.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/game_mode_service.dart';

/// What a saved build looks like on disk.
class StoredBuild {
  const StoredBuild({
    required this.ranksByNodeId,
    required this.equippedSkills,
    required this.presets,
    required this.hadStoredSlots,
  });

  final Map<String, int> ranksByNodeId;
  final List<String> equippedSkills;
  final List<TalentBuildPreset> presets;

  /// False for saves that predate the slot system — those get their slots
  /// filled in automatically, a stored (even empty) list is taken literally.
  final bool hadStoredSlots;
}

/// Reads and writes the talent build, and mirrors it into the Unity runtime.
///
/// Keeping the storage keys and their quirks in one place means the screen no
/// longer has to know that ranks are `id:rank`, that a bare id is a legacy full
/// unlock, or which key the game runtime actually reads.
class TalentTreeRepository {
  const TalentTreeRepository();

  static const String unlockedNodesKey = 'unlocked_talent_node_ids';
  static const String activeSkillsKey = 'unlocked_active_skills';
  static const String equippedSkillsKey = 'equipped_active_skills';
  static const String presetsKey = 'talent_build_presets';

  Future<StoredBuild> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    // Entries are `id:rank`. A bare `id` comes from a save that predates ranks,
    // where unlocking already applied the full bonus to the athlete — those
    // load at max rank so the stored stats stay consistent.
    final Map<String, int> ranks = <String, int>{};
    for (final String entry
        in prefs.getStringList(unlockedNodesKey) ?? const <String>[]) {
      final int separator = entry.indexOf(':');
      if (separator == -1) {
        ranks[entry] = -1; // caller clamps to the node's max
      } else {
        final String id = entry.substring(0, separator);
        ranks[id] = int.tryParse(entry.substring(separator + 1)) ?? 1;
      }
    }

    final List<String>? storedSlots = prefs.getStringList(equippedSkillsKey);

    return StoredBuild(
      ranksByNodeId: ranks,
      equippedSkills:
          storedSlots ??
          prefs.getStringList(activeSkillsKey) ??
          const <String>[],
      presets: TalentBuildPreset.decodeAll(prefs.getString(presetsKey)),
      hadStoredSlots: storedSlots != null,
    );
  }

  Future<void> saveBuild({
    required GameModeAthlete athlete,
    required Iterable<TalentNode> nodes,
    required List<String> ownedSkillIds,
    required List<String> equippedSkillIds,
  }) async {
    await GameModeService().saveAthlete(athlete);

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(unlockedNodesKey, <String>[
      for (final TalentNode node in nodes)
        if (node.isUnlocked) '${node.id}:${node.rank}',
    ]);
    // `unlocked_active_skills` stays as the list of owned ultimates for older
    // readers; `equipped_active_skills` is the three that actually fire.
    await prefs.setStringList(activeSkillsKey, ownedSkillIds);
    await prefs.setStringList(equippedSkillsKey, equippedSkillIds);

    await syncGeneticsToUnity(athlete);
  }

  Future<void> savePresets(List<TalentBuildPreset> presets) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(presetsKey, TalentBuildPreset.encodeAll(presets));
  }

  Future<void> clearBuild(GameModeAthlete athlete) async {
    await GameModeService().saveAthlete(athlete);

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(unlockedNodesKey, <String>[]);
    await prefs.setStringList(activeSkillsKey, <String>[]);
    await prefs.setStringList(equippedSkillsKey, <String>[]);

    await UnityBridge.instance.send('reset_talents', <String, dynamic>{});
    await syncGeneticsToUnity(athlete);
  }

  Future<void> syncGeneticsToUnity(GameModeAthlete athlete) {
    return UnityBridge.instance.send('update_genetics', <String, dynamic>{
      'actn3Level': athlete.actn3Level,
      'pparLevel': athlete.pparLevel,
      'mct1Level': athlete.mct1Level,
      'aceLevel': athlete.aceLevel,
      'mstnLevel': athlete.mstnLevel,
      'rnaShards': athlete.rnaShards,
      'glycogenCores': athlete.glycogenCores,
      'talentPoints': athlete.talentPoints,
    });
  }

  Future<void> spendCoins({required int amount, required String reason}) {
    return UnityBridge.instance.send('spend_coins', <String, dynamic>{
      'amount': amount,
      'reason': reason,
    });
  }
}
