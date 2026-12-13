using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra;
using RunCyra.Career;
using RunCyra.Track;

public partial class StadiumRaceController
{
    private void CreateStartSignalRig(Transform root, float z)
    {
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartSignalCrossbar", new Vector3(0f, 4.08f, z + 0.02f), new Vector3(6.4f, 0.16f, 0.18f), new Color(0.08f, 0.10f, 0.12f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartSignalCrossbarGlow", new Vector3(0f, 4.16f, z + 0.14f), new Vector3(4.6f, 0.05f, 0.06f), new Color(0.18f, 0.82f, 0.98f, 0.88f));
        foreach (var side in new[] { -1f, 1f })
        {
            CreateRuntimePrimitive(root, PrimitiveType.Cylinder, $"StartSignalSupport_{side}", new Vector3(side * 3.1f, 2.14f, z + 0.02f), new Vector3(0.14f, 4.08f, 0.14f), new Color(0.56f, 0.62f, 0.68f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Sphere, $"StartSignalCap_{side}", new Vector3(side * 3.1f, 4.34f, z + 0.02f), new Vector3(0.18f, 0.18f, 0.18f), side < 0f ? new Color(0.18f, 0.82f, 0.98f, 0.92f) : new Color(0.96f, 0.72f, 0.18f, 0.92f));
        }
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartSignalTower", new Vector3(0f, 2.6f, z), new Vector3(0.32f, 3.0f, 0.24f), new Color(0.08f, 0.10f, 0.12f, 1f));
        for (var i = 0; i < 3; i++)
        {
            var y = 3.35f - i * 0.62f;
            var bulb = CreateRuntimePrimitive(root, PrimitiveType.Sphere, $"StartSignalLight_{i}", new Vector3(0f, y, z + 0.16f), new Vector3(0.22f, 0.22f, 0.22f), new Color(0.14f, 0.14f, 0.14f, 1f));
            var renderer = bulb.GetComponent<Renderer>();
            if (renderer != null)
            {
                _startSignalLights.Add(renderer);
            }
        }
        UpdateStartSignalLights(-1);
    }

    private void CreateStartPresentationStage(Transform root, float z)
    {
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartHeroDeck", new Vector3(0f, 0.045f, z + 0.95f), new Vector3(7.2f, 0.05f, 1.6f), new Color(0.10f, 0.12f, 0.16f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartHeroTrim", new Vector3(0f, 0.085f, z + 0.18f), new Vector3(6.8f, 0.03f, 0.18f), new Color(0.08f, 0.82f, 0.98f, 0.92f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartBackdrop", new Vector3(0f, 2.4f, z - 0.22f), new Vector3(6.9f, 2.7f, 0.08f), new Color(0.03f, 0.05f, 0.08f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartBackdropGlow", new Vector3(0f, 2.4f, z - 0.17f), new Vector3(4.4f, 1.7f, 0.03f), new Color(0.18f, 0.62f, 0.93f, 0.68f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartRunway", new Vector3(0f, 0.03f, z + 2.85f), new Vector3(4.2f, 0.02f, 3.8f), new Color(0.06f, 0.09f, 0.12f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartRunwayGlow", new Vector3(0f, 0.05f, z + 2.85f), new Vector3(1.2f, 0.01f, 3.2f), new Color(0.96f, 0.72f, 0.18f, 0.94f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartHeaderBeam", new Vector3(0f, 4.25f, z - 0.24f), new Vector3(7.6f, 0.18f, 0.12f), new Color(0.92f, 0.94f, 0.98f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "StartHeaderGlow", new Vector3(0f, 4.16f, z - 0.18f), new Vector3(5.2f, 0.05f, 0.06f), new Color(0.96f, 0.72f, 0.18f, 0.92f));

        foreach (var side in new[] { -1f, 1f })
        {
            var x = side * 4.7f;
            CreateRuntimePrimitive(root, PrimitiveType.Cube, $"StartWingWall_{side}", new Vector3(x, 1.82f, z + 0.16f), new Vector3(1.3f, 3.4f, 1.2f), new Color(0.05f, 0.07f, 0.10f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Cube, $"StartWingGlow_{side}", new Vector3(x, 2.28f, z + 0.78f), new Vector3(0.18f, 2.1f, 0.08f), side < 0f ? new Color(0.18f, 0.82f, 0.98f, 0.94f) : new Color(0.96f, 0.72f, 0.18f, 0.94f));
            CreateRuntimePrimitive(root, PrimitiveType.Cube, $"StartWingScreen_{side}", new Vector3(x, 2.08f, z - 0.38f), new Vector3(0.16f, 1.8f, 1.4f), side < 0f ? new Color(0.14f, 0.52f, 0.78f, 0.92f) : new Color(0.78f, 0.42f, 0.14f, 0.92f));
            CreateRuntimePrimitive(root, PrimitiveType.Cylinder, $"StartWingCap_{side}", new Vector3(x, 3.72f, z + 0.16f), new Vector3(0.26f, 0.20f, 0.26f), new Color(0.92f, 0.94f, 0.98f, 1f));
        }

        for (var lane = 0; lane < 8; lane++)
        {
            var laneX = -3.08f + lane * 0.88f;
            var accent = lane == Mathf.Clamp((_state?.laneAssignment ?? 4) - 1, 0, 7)
                ? new Color(0.96f, 0.72f, 0.18f, 0.96f)
                : lane % 2 == 0
                    ? new Color(0.18f, 0.82f, 0.98f, 0.82f)
                    : new Color(0.78f, 0.36f, 0.16f, 0.78f);
            CreateRuntimePrimitive(root, PrimitiveType.Cylinder, $"LanePylon_{lane}", new Vector3(laneX, 0.62f, z + 1.34f), new Vector3(0.06f, 0.62f, 0.06f), new Color(0.08f, 0.10f, 0.12f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Sphere, $"LanePylonGlow_{lane}", new Vector3(laneX, 1.34f, z + 1.34f), new Vector3(0.13f, 0.13f, 0.13f), accent);

            // 3D Starting Blocks for every lane
            string blockModel = "MOD_Track_Starting_Block_Pro";
            if (lane == Mathf.Clamp((_state?.laneAssignment ?? 4) - 1, 0, 7))
            {
                if (_state != null && _state.inventory != null)
                {
                    foreach (var entry in _state.inventory)
                    {
                        if (entry.quantity > 0)
                        {
                            if (entry.itemId == "item_equipped_blocks_quantum") blockModel = "MOD_StartingBlock_Quantum";
                            else if (entry.itemId == "item_equipped_blocks_telemetry" || entry.itemId == "item_equipped_blocks_force_telemetry") blockModel = "MOD_StartingBlock_Telemetry";
                            else if (entry.itemId == "item_equipped_blocks_anti_grav") blockModel = "MOD_StartingBlock_AntiGrav";
                        }
                    }
                }
            }

            var blockPrefab = Resources.Load<GameObject>("Models/Environment/" + blockModel) ?? Resources.Load<GameObject>("Models/Equipment/" + blockModel);
            if (blockPrefab != null)
            {
                var blk = UnityEngine.Object.Instantiate(blockPrefab, root, false);
                blk.name = $"StartingBlock_Lane_{lane}";
                blk.transform.localPosition = new Vector3(laneX, 0.04f, z + 2.5f);
                blk.transform.localRotation = Quaternion.identity;
                blk.transform.localScale = Vector3.one;
            }
        }

        for (var i = 0; i < 3; i++)
        {
            var x = i == 0 ? -2.4f : i == 1 ? 0f : 2.4f;
            var color = i == 1 ? new Color(0.96f, 0.72f, 0.18f, 0.94f) : new Color(0.18f, 0.82f, 0.98f, 0.88f);
            CreateRuntimePrimitive(root, PrimitiveType.Cube, $"StartLaneTotem_{i}", new Vector3(x, 1.05f, z + 0.22f), new Vector3(0.16f, 1.8f, 0.16f), new Color(0.08f, 0.10f, 0.12f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Cube, $"StartLaneGlow_{i}", new Vector3(x, 2.04f, z + 0.22f), new Vector3(0.20f, 0.30f, 0.20f), color);
        }

        CreateLaneIdentityPanel(root, new Vector3(-2.4f, 1.44f, z + 0.34f), BuildStartPanelLabel(0, false), new Color(0.94f, 0.24f, 0.18f, 0.92f));
        CreateLaneIdentityPanel(root, new Vector3(0f, 1.54f, z + 0.34f), BuildStartPanelLabel(1, true), new Color(0.18f, 0.82f, 0.98f, 0.95f));
        CreateLaneIdentityPanel(root, new Vector3(2.4f, 1.44f, z + 0.34f), BuildStartPanelLabel(2, false), new Color(0.96f, 0.72f, 0.18f, 0.92f));
    }

    private void CreateLaneIdentityPanel(Transform root, Vector3 localPosition, string label, Color accent)
    {
        var panelRoot = new GameObject($"LaneIdentity_{label.Replace(" ", string.Empty)}").transform;
        panelRoot.SetParent(root, false);
        panelRoot.localPosition = localPosition;

        CreateRuntimePrimitive(panelRoot, PrimitiveType.Cube, "PanelBack", Vector3.zero, new Vector3(1.42f, 0.52f, 0.06f), new Color(0.04f, 0.06f, 0.08f, 1f));
        CreateRuntimePrimitive(panelRoot, PrimitiveType.Cube, "PanelAccent", new Vector3(0f, 0.18f, -0.02f), new Vector3(1.18f, 0.08f, 0.02f), accent);

        var bars = Mathf.Clamp(label.Length / 6, 2, 5);
        for (var i = 0; i < bars; i++)
        {
            var width = i == 0 ? 0.82f : 0.48f - i * 0.04f;
            var y = 0.03f - i * 0.11f;
            CreateRuntimePrimitive(panelRoot, PrimitiveType.Cube, $"TextBar_{i}", new Vector3(0f, y, -0.025f), new Vector3(width, 0.045f, 0.015f), i == 0 ? new Color(0.96f, 0.97f, 0.99f, 1f) : new Color(0.58f, 0.66f, 0.74f, 1f));
        }
    }

    private string BuildStartPanelLabel(int slotIndex, bool playerSlot)
    {
        if (playerSlot)
        {
            var lane = _state != null ? _state.laneAssignment : 4;
            return $"L{lane} {_state?.athleteName ?? "Athlete"}";
        }

        var profiles = GameDataProvider.Catalog?.opponents;
        var profileIndex = slotIndex == 0 ? 0 : 1;
        var name = profiles != null && profiles.Length > profileIndex && profiles[profileIndex] != null
            ? profiles[profileIndex].displayName
            : profileIndex == 0 ? "Rival A" : "Rival B";
        var laneNumber = profileIndex == 0 ? Mathf.Max(1, (_state?.laneAssignment ?? 4) - 1) : Mathf.Min(8, (_state?.laneAssignment ?? 4) + 1);
        return $"L{laneNumber} {name}";
    }

    /// <summary>
    /// Builds the ordered athlete name list for FieldEventScoreboardService.BeginEvent.
    /// Player is always first (index 0); up to 7 opponent display names follow.
    /// Pads to exactly 8 entries so the scoreboard always shows a full field.
    /// </summary>
    private static List<string> BuildFieldAthleteNames(WorldGameState state)
    {
        var names = new List<string>();
        names.Add(state?.athleteName ?? "Player");
        var profiles = GameDataProvider.Catalog?.opponents;
        if (profiles != null)
        {
            for (int i = 0; i < profiles.Length && names.Count < 8; i++)
            {
                if (profiles[i] != null && !string.IsNullOrEmpty(profiles[i].displayName))
                    names.Add(profiles[i].displayName);
            }
        }
        // Ensure exactly 8 athletes (standard field final)
        while (names.Count < 8)
            names.Add($"Athlete {names.Count}");
        return names;
    }

    private void CreateFinishPresentationStage(Transform root, float z)
    {
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "FinishHeroPortalTop", new Vector3(0f, 3.05f, z), new Vector3(7.6f, 0.22f, 0.22f), new Color(0.05f, 0.07f, 0.09f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "FinishHeroPortalLeft", new Vector3(-3.82f, 1.56f, z), new Vector3(0.24f, 2.92f, 0.22f), new Color(0.05f, 0.07f, 0.09f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "FinishHeroPortalRight", new Vector3(3.82f, 1.56f, z), new Vector3(0.24f, 2.92f, 0.22f), new Color(0.05f, 0.07f, 0.09f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "FinishHeroPortalGlow", new Vector3(0f, 3.02f, z - 0.02f), new Vector3(6.8f, 0.06f, 0.06f), new Color(0.96f, 0.72f, 0.18f, 0.94f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "FinishHeroFooter", new Vector3(0f, 0.18f, z), new Vector3(7.8f, 0.10f, 0.34f), new Color(0.10f, 0.12f, 0.16f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "FinishCelebrationDeck", new Vector3(0f, 0.04f, z + 1.82f), new Vector3(10.8f, 0.04f, 2.8f), new Color(0.06f, 0.08f, 0.12f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "FinishCelebrationGlow", new Vector3(0f, 0.06f, z + 1.82f), new Vector3(6.8f, 0.02f, 2.0f), new Color(0.18f, 0.82f, 0.98f, 0.84f));
        CreateRuntimePrimitive(root, PrimitiveType.Cylinder, "FinishCrownDisc", new Vector3(0f, 4.08f, z), new Vector3(1.1f, 0.08f, 1.1f), new Color(0.95f, 0.74f, 0.18f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "FinishHeaderBlade", new Vector3(0f, 4.32f, z), new Vector3(5.2f, 0.10f, 0.10f), new Color(0.92f, 0.94f, 0.98f, 1f));

        foreach (var side in new[] { -1f, 1f })
        {
            var x = side * 5.35f;
            CreateRuntimePrimitive(root, PrimitiveType.Cube, $"FinishSideScreen_{side}", new Vector3(x, 2.28f, z + 0.26f), new Vector3(1.5f, 2.6f, 0.16f), side < 0f ? new Color(0.16f, 0.58f, 0.88f, 0.94f) : new Color(0.94f, 0.62f, 0.18f, 0.94f));
            CreateRuntimePrimitive(root, PrimitiveType.Cube, $"FinishSideFrame_{side}", new Vector3(x, 2.28f, z + 0.12f), new Vector3(1.76f, 2.94f, 0.10f), new Color(0.05f, 0.07f, 0.09f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Cylinder, $"FinishVictoryPylon_{side}", new Vector3(side * 6.45f, 1.55f, z + 0.44f), new Vector3(0.16f, 1.5f, 0.16f), new Color(0.05f, 0.07f, 0.09f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Sphere, $"FinishVictoryGlow_{side}", new Vector3(side * 6.45f, 3.22f, z + 0.44f), new Vector3(0.28f, 0.28f, 0.28f), side < 0f ? new Color(0.18f, 0.82f, 0.98f, 0.94f) : new Color(0.96f, 0.72f, 0.18f, 0.94f));
        }

        for (var i = 0; i < 2; i++)
        {
            var side = i == 0 ? -1f : 1f;
            CreateRuntimePrimitive(root, PrimitiveType.Cylinder, $"FinishBeacon_{i}", new Vector3(side * 4.55f, 0.96f, z + 0.18f), new Vector3(0.12f, 0.96f, 0.12f), new Color(0.08f, 0.10f, 0.12f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Sphere, $"FinishBeaconGlow_{i}", new Vector3(side * 4.55f, 2.02f, z + 0.18f), new Vector3(0.24f, 0.24f, 0.24f), i == 0 ? new Color(0.18f, 0.82f, 0.98f, 0.92f) : new Color(0.96f, 0.72f, 0.18f, 0.92f));
        }

        CreateRuntimePrimitive(root, PrimitiveType.Cube, "FinishUpperRibbon", new Vector3(0f, 5.12f, z + 0.12f), new Vector3(9.8f, 0.16f, 0.12f), new Color(0.06f, 0.08f, 0.10f, 1f));
        CreateRuntimePrimitive(root, PrimitiveType.Cube, "FinishUpperRibbonGlow", new Vector3(0f, 5.02f, z + 0.18f), new Vector3(7.2f, 0.05f, 0.06f), new Color(0.96f, 0.72f, 0.18f, 0.90f));
        foreach (var side in new[] { -1f, 1f })
        {
            CreateRuntimePrimitive(root, PrimitiveType.Cube, $"FinishFanBlade_{side}", new Vector3(side * 7.7f, 3.12f, z + 0.18f), new Vector3(0.28f, 4.8f, 2.2f), new Color(0.05f, 0.07f, 0.09f, 1f));
            CreateRuntimePrimitive(root, PrimitiveType.Cube, $"FinishFanBladeGlow_{side}", new Vector3(side * 7.56f, 3.34f, z + 0.96f), new Vector3(0.08f, 3.2f, 0.92f), side < 0f ? new Color(0.18f, 0.82f, 0.98f, 0.88f) : new Color(0.96f, 0.72f, 0.18f, 0.88f));
        }
    }

    private void UpdateStartSignalLights(int activeIndex)
    {
        for (var i = 0; i < _startSignalLights.Count; i++)
        {
            var renderer = _startSignalLights[i];
            if (renderer == null || renderer.sharedMaterial == null)
            {
                continue;
            }

            var color = i == activeIndex
                ? (activeIndex == 2 ? new Color(0.18f, 0.92f, 0.38f, 1f) : new Color(0.95f, 0.18f, 0.16f, 1f))
                : new Color(0.14f, 0.14f, 0.14f, 1f);
            renderer.sharedMaterial.color = color;
        }
    }


}
