using System;
using System.Collections.Generic;
using Object = UnityEngine.Object;
using Random = UnityEngine.Random;
using UnityEngine;
using UnityEngine.EventSystems;
using RunCyra.Track;

public sealed class WorldAppearanceScaleMarker : MonoBehaviour
{
    public Vector3 baseScale = Vector3.one;
}

public static partial class WorldRuntimeEnhancer
{
    private static Material _track;
    private static Material _grass;
    private static Material _grassLight;
    private static Material _seatDark;
    private static Material _seatGrey;
    private static Material _concrete;
    /// <summary>
    /// Concrete for the very large ring meshes. The procedural StadiumConcrete
    /// shader derives its pattern from UV and was written for small quads; fed the
    /// UV range of a 400 m ring it turns black in places and blows out to white in
    /// others. A tiling texture wraps and mipmaps correctly at any UV range.
    /// </summary>
    private static Material _concreteTiled;
    private static Material _dark;
    private static Material _metal;
    private static Material _white;
    private static Material _gold;
    private static Material _blue;
    private static Material _red;
    private static Material _sand;
    private static Material _skin;
    private static Material _rubber;
    private static Material _cyan;
    private static Material _glass;
    private static Material _solarPrimary;
    private static Material _solarAccent;
    private static Material _frostPrimary;
    private static Material _frostAccent;
    private static Material _voidPrimary;
    private static Material _voidAccent;
    private static Material _emeraldPrimary;
    private static Material _emeraldAccent;


    public static void EnhanceCampus(Transform worldRoot)
    {
        if (worldRoot == null || worldRoot.Find("RuntimeWorldDetails") != null)
        {
            return;
        }

        EnsureMaterials();
        var root = new GameObject("RuntimeWorldDetails").transform;
        root.SetParent(worldRoot, false);

        bool hasArchCampus = worldRoot.Find("Buildings/Building_OlympicStadium") != null;
        CreateTrainingWarmupArea(root, hasArchCampus);
        CreateMovingAthletes(root, hasArchCampus);
        if (!hasArchCampus)
        {
            CreateSpectatorClusters(root);
        }
        CreateFlags(root, new Vector3(-28f, 0f, -24f), 7, 4.2f);
        CreateFlags(root, new Vector3(4f, 0f, -24f), 7, 4.2f);
        CreateServiceVehicles(root);
        CreateCampusLightRig(root);
        CreateWeatherDetails(root, false);
        CreateAtmosphere(root);
        AddCameraIfMissing(worldRoot);
    }

    public static void EnhanceStadium(Transform stadiumRoot, string focusEvent, bool isFemale = false)
    {
        if (stadiumRoot == null || stadiumRoot.Find("RuntimeStadiumDetails") != null)
        {
            return;
        }

        EnsureMaterials();
        var root = new GameObject("RuntimeStadiumDetails").transform;
        root.SetParent(stadiumRoot, false);

        // The stadium scene had accumulated three overlapping venues: the authored
        // Stadium_3D_Architecture at the world origin, a 550 m campus park model
        // loaded from Resources as "CustomStadium", and the track itself. None of
        // them shared a centre, so the playable track ran out through the stands
        // of two other stadiums.
        //
        // The certified track and the bowl built around it are now the venue. The
        // imported meshes stay in the project — a hand-authored stadium is welcome
        // back the moment it is modelled around the real oval — but they are no
        // longer dropped on top of the game.
        const bool hasCustomStadium = false;
        RetireConflictingVenueShells(stadiumRoot);

        RelocateAuthoredMastsOutsideBowl(stadiumRoot);
        HarmonizeAuthoredSurfaces(stadiumRoot);
        // The certified 400 m oval: tartan, kerb, eight lanes, every start line at
        // its real distance from the finish, and the infield inside the kerb.
        // This replaces the old straight-only strip of lane markings, which had no
        // bends at all and put the infield turf on top of the running lanes.
        RunCyra.Track.StadiumTrackBuilder.Build(root, BuildTrackMaterialSet());
        // The seating bowl follows the same oval, so every seat is the same
        // distance from the lanes down the straights and round the bends.
        var bowlState = WorldGameStateStore.Load();
        var bowlSpec = RunCyra.Track.StadiumBowlSpec.ForTier(bowlState != null ? bowlState.stadiumTier : 3);
        RunCyra.Track.StadiumBowlBuilder.Build(root, bowlSpec, BuildTrackMaterialSet());
        // The jump runways, throwing circles and vault box that make an infield an
        // athletics infield rather than a lawn.
        RunCyra.Track.StadiumFieldEventBuilder.Build(root, BuildTrackMaterialSet());
        CreateTrackSurfaceDetails(root);
        CreateInfieldDetail(root);
        CreateRealisticProps(root);
        CreateTracksideBranding(root);
        // 800m and 1500m use a standing waterfall start — no starting blocks.
        // Hurdle events and sprints use blocks; field events (LJ/TJ) don't race the straight.
        string focEvNBlocks = (focusEvent ?? "100m").ToUpperInvariant();
        bool skipBlocks = focEvNBlocks == "800M" || focEvNBlocks == "1500M";
        if (!skipBlocks) CreateStartingBlocks(root);
        CreateFinishLine(root);
        if (!hasCustomStadium)
        {
            CreateJudgesAndCameras(root);
            CreateStadiumIlluminationWorld(root);
        }
        CreateStadiumLightRig(root);
        SpawnArchitecturalStadiumProps(root);
        CreateScoreboards(root, focusEvent);
        CreateWeatherDetails(root, true);
        CreateBaselineAthletePair(root);
        // Flag line along the home-straight approach, outside the perimeter — an
        // infield with flagpoles planted across it is not a competition venue.
        CreateFlags(root, new Vector3(TrackGeometry.OuterEdgeRadius + TrackGeometry.WorldOriginX + 8f, 0f, -22f), 6, 4.8f);
        CreateDisciplineProps(root, focusEvent, isFemale);
        CreateAtmosphere(root);

        // Must run LAST: clears the infield of every decorative group the
        // builders above parked inside the real-scale bowl.
        RelocateLegacyArenaShell(stadiumRoot, root);
        ClearInfieldOfDecoration(root);
    }

    /// <summary>
    /// Names of whole-venue objects the stadium scene carries from earlier passes.
    /// They are venue-scale models centred on the old toy origin, so with a real
    /// 400 m track present they can only intersect it. Deactivated rather than
    /// destroyed: the scene asset is untouched and a single line brings them back.
    /// </summary>
    private static readonly string[] _retiredVenueShells =
    {
        "Stadium_3D_Architecture",     // the authored stadium mesh at the world origin
        "Solarpunk_Roof_Canopy",       // its roof, scaled to that stadium
        "Olympic_Start_Blocks_Lane4",  // one set of blocks in the middle of the infield
        "Olympic_Victory_Podium",      // a podium standing on the running lanes
        "Track_Oval_Mondo_Red",        // the fallback ground plane from the old builder
    };

    private static void RetireConflictingVenueShells(Transform stadiumRoot)
    {
        foreach (var name in _retiredVenueShells)
        {
            foreach (var found in FindAllByName(name))
            {
                found.gameObject.SetActive(false);
            }
        }

        // The scene's own hologram jumbotron hangs at the old origin; move it over
        // the middle of the real bowl so it reads as a stadium screen again.
        // A big screen hangs over the stand behind one end of the track, facing
        // down the length of it — not in mid-air above the infield, which is where
        // the old coordinates put it.
        float screenZ = TrackGeometry.WorldOriginZ - TrackGeometry.StraightLength * 0.5f
                      - TrackGeometry.OuterEdgeRadius - 24f;
        foreach (var holo in FindAllByName("Volumetric_AR_Hologram_Jumbotron"))
        {
            holo.position = new Vector3(TrackGeometry.WorldOriginX, 30f, screenZ);
            holo.rotation = Quaternion.Euler(0f, 0f, 0f);
        }

        // Floodlight masts belong at the four corners of the bowl, not at fixed
        // coordinates around a stadium that is no longer there.
        float cornerX = TrackGeometry.OuterEdgeRadius + 40f;
        float cornerZ = TrackGeometry.StraightLength * 0.5f + TrackGeometry.OuterEdgeRadius + 30f;
        var masts = FindAllByName("Floodlight_Tower_NW", "Floodlight_Tower_NE",
                                  "Floodlight_Tower_SW", "Floodlight_Tower_SE");
        for (int i = 0; i < masts.Count; i++)
        {
            float sx = i % 2 == 0 ? -1f : 1f;
            float sz = i < 2 ? 1f : -1f;
            var target = new Vector3(TrackGeometry.WorldOriginX + sx * cornerX,
                                     42f,
                                     TrackGeometry.WorldOriginZ + sz * cornerZ);
            masts[i].position = target;
            masts[i].LookAt(new Vector3(TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ));
        }
    }

    private static List<Transform> FindAllByName(params string[] names)
    {
        var found = new List<Transform>();
        foreach (var t in Object.FindObjectsByType<Transform>(FindObjectsInactive.Include))
        {
            foreach (var name in names)
            {
                if (t.name == name) { found.Add(t); break; }
            }
        }
        return found;
    }

    public static void EnsureEventSystem()
    {
        if (Object.FindAnyObjectByType<EventSystem>() != null)
        {
            return;
        }

        var eventSystem = new GameObject("EventSystem");
        eventSystem.AddComponent<EventSystem>();
        eventSystem.AddComponent<StandaloneInputModule>();
    }

    public static void SetCampusZoneFocus(Transform worldRoot, string zoneId)
    {
        if (worldRoot == null)
        {
            return;
        }

        var runtimeRoot = worldRoot.Find("RuntimeWorldDetails");
        if (runtimeRoot == null)
        {
            return;
        }

        foreach (Transform child in runtimeRoot)
        {
            if (!child.name.StartsWith("ZoneAnchorGroup_", StringComparison.Ordinal))
            {
                continue;
            }

            var isFocused = string.Equals(child.name, $"ZoneAnchorGroup_{zoneId}", StringComparison.OrdinalIgnoreCase);
            child.localScale = isFocused ? Vector3.one * 1.06f : Vector3.one;

            var halo = child.Find("FocusHalo");
            if (halo != null)
            {
                halo.gameObject.SetActive(isFocused);
            }

            var beam = child.Find("FocusBeam");
            if (beam != null)
            {
                beam.gameObject.SetActive(isFocused);
            }

            var light = child.Find("FocusLight")?.GetComponent<Light>();
            if (light != null)
            {
                light.intensity = isFocused ? 2.1f : 0.55f;
                light.range = isFocused ? 8.6f : 5.2f;
            }

            var highlight = child.Find("FocusAccent")?.GetComponent<Renderer>();
            if (highlight != null)
            {
                highlight.material.color = isFocused ? new Color(1f, 0.84f, 0.28f, 1f) : new Color(0.22f, 0.36f, 0.54f, 1f);
            }
        }
    }

    public static Transform EnsureRunner(Transform stadiumRoot, Transform existingRunner)
    {
        EnsureMaterials();
        var runner = existingRunner;
        if (runner == null)
        {
            runner = new GameObject("Runner").transform;
            runner.SetParent(stadiumRoot, false);
            runner.localPosition = new Vector3(0f, 0.2f, -7.6f);
        }

        if (runner.Find("RuntimeRigMarker") != null || runner.Find(RunCyra.Athlete.AthleteRigBuilder.RigRootName) != null)
        {
            // An existing rig is not rebuilt, so it still has whatever components
            // it was saved with. Bring it up to date rather than handing back an
            // athlete missing half the systems that are supposed to drive them.
            RunCyra.Athlete.AthleteRigBuilder.EnsureRigComponents(runner);
            return runner;
        }

        var marker = new GameObject("RuntimeRigMarker");
        marker.transform.SetParent(runner, false);

        EnsurePart(runner, PrimitiveType.Capsule, "Torso", new Vector3(0f, 1.32f, 0f), new Vector3(0.46f, 0.82f, 0.32f), _blue);
        EnsurePart(runner, PrimitiveType.Cube, "ChestPanel", new Vector3(0f, 1.45f, 0.18f), new Vector3(0.36f, 0.44f, 0.035f), _cyan);
        EnsurePart(runner, PrimitiveType.Cube, "LeftKitStripe", new Vector3(-0.205f, 1.39f, 0.19f), new Vector3(0.035f, 0.58f, 0.03f), _white);
        EnsurePart(runner, PrimitiveType.Cube, "RightKitStripe", new Vector3(0.205f, 1.39f, 0.19f), new Vector3(0.035f, 0.58f, 0.03f), _white);
        EnsurePart(runner, PrimitiveType.Cube, "RaceBib", new Vector3(0f, 1.42f, 0.205f), new Vector3(0.28f, 0.19f, 0.026f), _white);
        EnsurePart(runner, PrimitiveType.Cube, "BibNumberBarA", new Vector3(-0.06f, 1.43f, 0.224f), new Vector3(0.026f, 0.13f, 0.012f), _dark);
        EnsurePart(runner, PrimitiveType.Cube, "BibNumberBarB", new Vector3(0.05f, 1.43f, 0.224f), new Vector3(0.026f, 0.13f, 0.012f), _dark);
        EnsurePart(runner, PrimitiveType.Cylinder, "Neck", new Vector3(0f, 1.78f, 0f), new Vector3(0.13f, 0.18f, 0.13f), _skin);
        EnsurePart(runner, PrimitiveType.Sphere, "Head", new Vector3(0f, 2.05f, 0.02f), new Vector3(0.34f, 0.38f, 0.34f), _skin);
        EnsurePart(runner, PrimitiveType.Sphere, "Hair", new Vector3(0f, 2.24f, -0.03f), new Vector3(0.35f, 0.18f, 0.34f), _dark);
        EnsurePart(runner, PrimitiveType.Cube, "HairBack", new Vector3(0f, 2.05f, -0.15f), new Vector3(0.22f, 0.24f, 0.14f), _dark);
        EnsurePart(runner, PrimitiveType.Cylinder, "Ponytail", new Vector3(0f, 1.86f, -0.24f), new Vector3(0.05f, 0.24f, 0.05f), _dark);
        EnsurePart(runner, PrimitiveType.Cube, "HairBand", new Vector3(0f, 2.16f, 0.05f), new Vector3(0.26f, 0.03f, 0.20f), _white);
        EnsurePart(runner, PrimitiveType.Sphere, "LeftEye", new Vector3(-0.08f, 2.08f, 0.30f), new Vector3(0.035f, 0.035f, 0.025f), _dark);
        EnsurePart(runner, PrimitiveType.Sphere, "RightEye", new Vector3(0.08f, 2.08f, 0.30f), new Vector3(0.035f, 0.035f, 0.025f), _dark);
        EnsurePart(runner, PrimitiveType.Cube, "Mouth", new Vector3(0f, 1.96f, 0.315f), new Vector3(0.13f, 0.018f, 0.012f), _dark);
        EnsurePart(runner, PrimitiveType.Cylinder, "Hips", new Vector3(0f, 0.82f, 0f), new Vector3(0.42f, 0.16f, 0.30f), _rubber);
        EnsurePart(runner, PrimitiveType.Cube, "WaistBand", new Vector3(0f, 0.98f, 0.02f), new Vector3(0.50f, 0.12f, 0.33f), _white);
        EnsurePart(runner, PrimitiveType.Cube, "LeftShortLeg", new Vector3(-0.16f, 0.66f, 0.04f), new Vector3(0.18f, 0.34f, 0.20f), _rubber);
        EnsurePart(runner, PrimitiveType.Cube, "RightShortLeg", new Vector3(0.16f, 0.66f, -0.04f), new Vector3(0.18f, 0.34f, 0.20f), _rubber);

        EnsurePart(runner, PrimitiveType.Sphere, "LeftShoulder", new Vector3(-0.30f, 1.63f, 0.03f), new Vector3(0.13f, 0.13f, 0.13f), _blue);
        EnsurePart(runner, PrimitiveType.Sphere, "RightShoulder", new Vector3(0.30f, 1.63f, -0.03f), new Vector3(0.13f, 0.13f, 0.13f), _blue);
        EnsurePart(runner, PrimitiveType.Cylinder, "LeftArm", new Vector3(-0.34f, 1.38f, 0.02f), new Vector3(0.08f, 0.52f, 0.08f), _skin);
        EnsurePart(runner, PrimitiveType.Cylinder, "RightArm", new Vector3(0.34f, 1.38f, -0.02f), new Vector3(0.08f, 0.52f, 0.08f), _skin);
        EnsurePart(runner, PrimitiveType.Cylinder, "LeftElbow", new Vector3(-0.40f, 1.16f, -0.02f), new Vector3(0.085f, 0.065f, 0.085f), _skin);
        EnsurePart(runner, PrimitiveType.Cylinder, "RightElbow", new Vector3(0.40f, 1.16f, 0.02f), new Vector3(0.085f, 0.065f, 0.085f), _skin);
        EnsurePart(runner, PrimitiveType.Cube, "LeftArmDefinition", new Vector3(-0.36f, 1.38f, 0.11f), new Vector3(0.035f, 0.34f, 0.018f), _gold);
        EnsurePart(runner, PrimitiveType.Cube, "RightArmDefinition", new Vector3(0.36f, 1.38f, 0.09f), new Vector3(0.035f, 0.34f, 0.018f), _gold);
        EnsurePart(runner, PrimitiveType.Cylinder, "LeftForearm", new Vector3(-0.42f, 1.05f, -0.08f), new Vector3(0.07f, 0.44f, 0.07f), _skin);
        EnsurePart(runner, PrimitiveType.Cylinder, "RightForearm", new Vector3(0.42f, 1.05f, 0.08f), new Vector3(0.07f, 0.44f, 0.07f), _skin);
        EnsurePart(runner, PrimitiveType.Cube, "LeftWristband", new Vector3(-0.43f, 0.86f, -0.09f), new Vector3(0.12f, 0.045f, 0.10f), _white);
        EnsurePart(runner, PrimitiveType.Cube, "RightWristband", new Vector3(0.43f, 0.86f, 0.09f), new Vector3(0.12f, 0.045f, 0.10f), _white);
        EnsurePart(runner, PrimitiveType.Sphere, "LeftHand", new Vector3(-0.44f, 0.75f, -0.12f), new Vector3(0.11f, 0.11f, 0.11f), _skin);
        EnsurePart(runner, PrimitiveType.Sphere, "RightHand", new Vector3(0.44f, 0.75f, 0.12f), new Vector3(0.11f, 0.11f, 0.11f), _skin);

        EnsurePart(runner, PrimitiveType.Sphere, "LeftKnee", new Vector3(-0.16f, 0.13f, -0.02f), new Vector3(0.11f, 0.10f, 0.11f), _skin);
        EnsurePart(runner, PrimitiveType.Sphere, "RightKnee", new Vector3(0.16f, 0.13f, 0.02f), new Vector3(0.11f, 0.10f, 0.11f), _skin);
        EnsurePart(runner, PrimitiveType.Cylinder, "LeftLeg", new Vector3(-0.14f, 0.40f, 0.06f), new Vector3(0.11f, 0.58f, 0.11f), _rubber);
        EnsurePart(runner, PrimitiveType.Cylinder, "RightLeg", new Vector3(0.14f, 0.40f, -0.06f), new Vector3(0.11f, 0.58f, 0.11f), _rubber);
        EnsurePart(runner, PrimitiveType.Cylinder, "LeftShin", new Vector3(-0.16f, -0.07f, -0.08f), new Vector3(0.09f, 0.50f, 0.09f), _skin);
        EnsurePart(runner, PrimitiveType.Cylinder, "RightShin", new Vector3(0.16f, -0.07f, 0.08f), new Vector3(0.09f, 0.50f, 0.09f), _skin);
        EnsurePart(runner, PrimitiveType.Cube, "LeftQuadHighlight", new Vector3(-0.16f, 0.42f, 0.19f), new Vector3(0.055f, 0.34f, 0.018f), _gold);
        EnsurePart(runner, PrimitiveType.Cube, "RightQuadHighlight", new Vector3(0.16f, 0.42f, 0.17f), new Vector3(0.055f, 0.34f, 0.018f), _gold);
        EnsurePart(runner, PrimitiveType.Cube, "LeftCalfHighlight", new Vector3(-0.16f, -0.08f, 0.02f), new Vector3(0.045f, 0.28f, 0.018f), _gold);
        EnsurePart(runner, PrimitiveType.Cube, "RightCalfHighlight", new Vector3(0.16f, -0.08f, 0.04f), new Vector3(0.045f, 0.28f, 0.018f), _gold);
        EnsurePart(runner, PrimitiveType.Cube, "LeftShoe", new Vector3(-0.16f, -0.36f, 0.18f), new Vector3(0.18f, 0.10f, 0.42f), _white);
        EnsurePart(runner, PrimitiveType.Cube, "RightShoe", new Vector3(0.16f, -0.36f, 0.18f), new Vector3(0.18f, 0.10f, 0.42f), _white);
        EnsurePart(runner, PrimitiveType.Cube, "LeftSpikePlate", new Vector3(-0.16f, -0.42f, 0.34f), new Vector3(0.14f, 0.025f, 0.16f), _metal);
        EnsurePart(runner, PrimitiveType.Cube, "RightSpikePlate", new Vector3(0.16f, -0.42f, 0.34f), new Vector3(0.14f, 0.025f, 0.16f), _metal);
        EnsurePart(runner, PrimitiveType.Cube, "LeftShoeLace", new Vector3(-0.16f, -0.30f, 0.28f), new Vector3(0.16f, 0.018f, 0.035f), _dark);
        EnsurePart(runner, PrimitiveType.Cube, "RightShoeLace", new Vector3(0.16f, -0.30f, 0.28f), new Vector3(0.16f, 0.018f, 0.035f), _dark);
        EnsurePart(runner, PrimitiveType.Cube, "LeftToeSpike", new Vector3(-0.16f, -0.445f, 0.45f), new Vector3(0.11f, 0.018f, 0.045f), _gold);
        EnsurePart(runner, PrimitiveType.Cube, "RightToeSpike", new Vector3(0.16f, -0.445f, 0.45f), new Vector3(0.11f, 0.018f, 0.045f), _gold);
        EnsurePart(runner, PrimitiveType.Sphere, "LeftAnkle", new Vector3(-0.16f, -0.30f, 0.06f), new Vector3(0.075f, 0.065f, 0.075f), _skin);
        EnsurePart(runner, PrimitiveType.Sphere, "RightAnkle", new Vector3(0.16f, -0.30f, 0.06f), new Vector3(0.075f, 0.065f, 0.075f), _skin);

        SetLocalRotation(runner, "LeftArm", Quaternion.Euler(18f, 0f, 18f));
        SetLocalRotation(runner, "RightArm", Quaternion.Euler(18f, 0f, -18f));
        SetLocalRotation(runner, "LeftForearm", Quaternion.Euler(-12f, 0f, 8f));
        SetLocalRotation(runner, "RightForearm", Quaternion.Euler(28f, 0f, -8f));
        SetLocalRotation(runner, "LeftLeg", Quaternion.Euler(-12f, 0f, 8f));
        SetLocalRotation(runner, "RightLeg", Quaternion.Euler(14f, 0f, -8f));
        SetLocalRotation(runner, "LeftShin", Quaternion.Euler(12f, 0f, 4f));
        SetLocalRotation(runner, "RightShin", Quaternion.Euler(-18f, 0f, -4f));

        RunCyra.Athlete.AthleteRigBuilder.Build(runner);
        // Stand the athlete on the tartan rather than at whatever height the scene
        // happened to spawn them: the shipped rig's soles sit ~0.27 m below its
        // root, so the authored y of 0.2 buried the shoes 14 cm into the track.
        RunCyra.Athlete.AthleteRigBuilder.SeatOnGround(runner, TrackSurfaceY);

        return runner;
    }

    public static void ApplyAthleteAppearance(Transform athlete, WorldGameState state, Material runtimeKitMaterial = null)
    {
        if (athlete == null || state == null)
        {
            return;
        }

        EnsureMaterials();

        var kitColor = IntToColor(state.runnerKitColorValue, new Color(0.18f, 0.82f, 0.95f, 1f));
        var hairColor = IntToColor(state.runnerHairColorValue, new Color(0.16f, 0.12f, 0.10f, 1f));
        var spikeColor = IntToColor(state.runnerSpikeColorValue, new Color(0.95f, 0.96f, 0.98f, 1f));
        var skinColor = ResolveSkinTone(state.runnerSkinToneIndex);
        var isFemale = string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        var bodyType = string.IsNullOrEmpty(state.runnerBodyType) ? "sprinter" : state.runnerBodyType.ToLowerInvariant();
        var hairStyle = string.IsNullOrEmpty(state.runnerHairStyle) ? (isFemale ? "ponytail" : "short") : state.runnerHairStyle.ToLowerInvariant();

        ApplyBodyShape(athlete, state.runnerHeightScale, isFemale, bodyType);
        ApplyPartColors(athlete, runtimeKitMaterial, kitColor, skinColor, hairColor, spikeColor);
        ApplyHairStyle(athlete, hairStyle, isFemale, kitColor);
        ApplyBibStyle(athlete, state.runnerBibNumber);
        ApplyCustomAthleteModularParts(athlete, state);
        ApplyAthleteDynamicKitAndAccessories(athlete, state);

        var trailCtrl = athlete.GetComponent<RunCyra.Athlete.AthleteVisualTrailController>();
        if (trailCtrl == null)
        {
            trailCtrl = athlete.gameObject.AddComponent<RunCyra.Athlete.AthleteVisualTrailController>();
        }

        string equippedAvatar = "";
        string equippedSpikes = "";
        if (state.inventory != null)
        {
            foreach (var entry in state.inventory)
            {
                if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                {
                    string id = entry.itemId.Substring("item_equipped_".Length);
                    var item = RunCyra.Career.EquipmentStatService.FindById(id);
                    if (item != null)
                    {
                        if (item.category == "Avatar") equippedAvatar = id;
                        else if (item.category == "Spikes") equippedSpikes = id;
                    }
                }
            }
        }
        if (trailCtrl != null)
        {
            trailCtrl.SetState(equippedAvatar, equippedSpikes);
        }

        // Dark Angel is a procedural skin rather than a model swap: armour, wings and
        // halo are authored over whatever rig the athlete already has.
        bool wearsDarkAngel = equippedAvatar == RunCyra.Athlete.DarkAngelSkinProfile.ItemId;
        if (wearsDarkAngel)
        {
            RunCyra.Athlete.DarkAngelSkinController.Apply(athlete, state != null ? state.qualityPreset : 2);
        }
        else
        {
            RunCyra.Athlete.DarkAngelSkinController.Remove(athlete);
        }

        // Master spec: When photoreal continuous SkinnedMeshRenderer is active,
        // disable all legacy primitive boxes and accessory proxies so the character is 100% clean.
        if (athlete.GetComponentInChildren<SkinnedMeshRenderer>(true) != null)
        {
            foreach (var r in athlete.GetComponentsInChildren<Renderer>(true))
            {
                if (r is SkinnedMeshRenderer || r is ParticleSystemRenderer) continue;
                // Procedural cosmetics are the character here — culling them would
                // erase the skin the player just paid for.
                if (wearsDarkAngel && r.name.StartsWith(RunCyra.Athlete.DarkAngelSkinController.PartPrefix)) continue;
                r.enabled = false;
            }
        }
    }

    private static void ApplyCustomAthleteModularParts(Transform athlete, WorldGameState state)
    {
        var skinnedBody = athlete.Find("AthleteRig/SkinnedBody");
        if (skinnedBody == null)
        {
            return;
        }

        // Check if we have Body_Skin to verify this is our modular custom athlete
        var bodySkin = FindDeepChild(skinnedBody, "Body_Skin");
        if (bodySkin == null)
        {
            return;
        }

        // Read equipped inventory items
        var equipped = new System.Collections.Generic.HashSet<string>(System.StringComparer.OrdinalIgnoreCase);
        if (state.inventory != null)
        {
            foreach (var entry in state.inventory)
            {
                if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                {
                    equipped.Add(entry.itemId.Substring("item_equipped_".Length));
                }
            }
        }

        // 1. Toggle Hair Style
        var hairStyle = string.IsNullOrEmpty(state.runnerHairStyle) ? "short" : state.runnerHairStyle.ToLowerInvariant();
        ToggleChildMesh(skinnedBody, "Hair_Short", hairStyle == "short" || hairStyle == "buzz" || hairStyle == "curl");
        ToggleChildMesh(skinnedBody, "Hair_Ponytail", hairStyle == "ponytail");
        ToggleChildMesh(skinnedBody, "Hair_Spiky", hairStyle == "spiky" || hairStyle == "spike");
        ToggleChildMesh(skinnedBody, "Hair_Mohawk", hairStyle == "mohawk");
        ToggleChildMesh(skinnedBody, "Hair_Dreads", hairStyle == "dreads" || hairStyle == "dreadlocks");
        ToggleChildMesh(skinnedBody, "Hair_Afro", hairStyle == "afro");
        ToggleChildMesh(skinnedBody, "Hair_Topknot", hairStyle == "topknot");

        // 2. Toggle Clothing Kit (Classic vs Aero vs Gladiator vs Neon)
        bool useAeroKit = equipped.Contains("kit_02") || equipped.Contains("kit_03");
        bool useGladiatorKit = equipped.Contains("kit_gladiator");
        bool useNeonKit = equipped.Contains("kit_neon");

        ToggleChildMesh(skinnedBody, "Kit_Gladiator", useGladiatorKit);
        ToggleChildMesh(skinnedBody, "Kit_Neon", useNeonKit);
        ToggleChildMesh(skinnedBody, "Kit_Aero", useAeroKit && !useGladiatorKit && !useNeonKit);
        ToggleChildMesh(skinnedBody, "Kit_Classic", !useAeroKit && !useGladiatorKit && !useNeonKit);

        // 3. Toggle Shoes (Sprint vs Flat)
        bool useFlatShoes = equipped.Contains("mid_01") || equipped.Contains("mid_02");
        ToggleChildMesh(skinnedBody, "Shoes_Flat", useFlatShoes);
        ToggleChildMesh(skinnedBody, "Shoes_Sprint", !useFlatShoes);

        // 4. Toggle Accessories (Visors, Glasses, Capes, Wings)
        ToggleChildMesh(skinnedBody, "Visor_Neon", equipped.Contains("acc_visor_neon"));
        ToggleChildMesh(skinnedBody, "Glasses_Aviators", equipped.Contains("acc_aviators"));
        ToggleChildMesh(skinnedBody, "Cape_Hero", equipped.Contains("acc_cape_hero"));
        ToggleChildMesh(skinnedBody, "Wings_Cyber", equipped.Contains("acc_wings_cyber"));

        // 5. Toggle Hermes Wings
        bool hasHermesSpikes = equipped.Contains("spikes_hermes");
        ToggleDeepChild(athlete, "Shoes_Wings_L", hasHermesSpikes);
        ToggleDeepChild(athlete, "Shoes_Wings_R", hasHermesSpikes);

        // 6. Toggle Dragon Spikes
        bool hasDragonSpikes = equipped.Contains("spikes_dragon");
        ToggleDeepChild(athlete, "Shoes_Dragon_L", hasDragonSpikes);
        ToggleDeepChild(athlete, "Shoes_Dragon_R", hasDragonSpikes);

        // 7. Toggle Valkyrie Spikes
        bool hasValkyrieSpikes = equipped.Contains("spikes_valkyrie");
        ToggleDeepChild(athlete, "Shoes_Valkyrie_L", hasValkyrieSpikes);
        ToggleDeepChild(athlete, "Shoes_Valkyrie_R", hasValkyrieSpikes);

        // 8. Toggle Solar Spikes
        bool hasSolarSpikes = equipped.Contains("spikes_solar");
        ToggleDeepChild(athlete, "Shoes_Solar_L", hasSolarSpikes);
        ToggleDeepChild(athlete, "Shoes_Solar_R", hasSolarSpikes);

        // 9. Toggle Frost Spikes
        bool hasFrostSpikes = equipped.Contains("spikes_frost");
        ToggleDeepChild(athlete, "Shoes_Frost_L", hasFrostSpikes);
        ToggleDeepChild(athlete, "Shoes_Frost_R", hasFrostSpikes);

        // 10. Toggle Void Spikes
        bool hasVoidSpikes = equipped.Contains("spikes_void");
        ToggleDeepChild(athlete, "Shoes_Void_L", hasVoidSpikes);
        ToggleDeepChild(athlete, "Shoes_Void_R", hasVoidSpikes);

        // 11. Toggle Emerald Spikes
        bool hasEmeraldSpikes = equipped.Contains("spikes_emerald");
        ToggleDeepChild(athlete, "Shoes_Emerald_L", hasEmeraldSpikes);
        ToggleDeepChild(athlete, "Shoes_Emerald_R", hasEmeraldSpikes);

        // Always keep base skin active
        ToggleChildMesh(skinnedBody, "Body_Skin", true);
    }

    private static void ToggleChildMesh(Transform parent, string childName, bool active)
    {
        var child = FindDeepChild(parent, childName);
        if (child != null)
        {
            child.gameObject.SetActive(active);
        }
    }

    private static void ApplyAthleteDynamicKitAndAccessories(Transform athlete, WorldGameState state)
    {
        if (athlete == null || state == null) return;

        // 1. Dynamic Kit Texture Swapping for Photoreal Skinned Bodies
        string equippedKit = "";
        string equippedWearable = "";
        if (state.inventory != null)
        {
            foreach (var entry in state.inventory)
            {
                if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                {
                    string id = entry.itemId.Substring("item_equipped_".Length);
                    var item = RunCyra.Career.EquipmentStatService.FindById(id);
                    if (item != null)
                    {
                        if (item.category == "Kit") equippedKit = id;
                        else if (item.category == "Wearable" || item.category == "Compression") equippedWearable = id;
                    }
                }
            }
        }
        if (string.IsNullOrEmpty(equippedKit)) equippedKit = state.runnerKitKey;

        string texName = ResolveKitTextureName(equippedKit);
        if (!string.IsNullOrEmpty(texName))
        {
            var kitTex = Resources.Load<Texture2D>("Textures/" + texName);
            var singletTex = Resources.Load<Texture2D>("Textures/Athlete_Singlet_Tex") ?? kitTex;
            var shortsTex = Resources.Load<Texture2D>("Textures/Athlete_Shorts_Tex");
            var shoesTex = Resources.Load<Texture2D>("Textures/Athlete_Shoes_Tex");
            var skinTex = Resources.Load<Texture2D>("Textures/Original_Image_0") ?? Resources.Load<Texture2D>("Textures/Athlete_Skin_Tex");
            var skinNormal = Resources.Load<Texture2D>("Textures/Original_Image_2") ?? Resources.Load<Texture2D>("Textures/Athlete_Meshy_Tex_2");
            var fabricNorm = Resources.Load<Texture2D>("Textures/Athlete_Fabric_Normal");

            foreach (var smr in athlete.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                if (smr.sharedMaterial == null) continue;

                // Authored textures always win: this atlas swap exists for the legacy
                // Meshy one-mesh avatars. The Blender base body and its wardrobe
                // pieces ship their own baked textures — overwriting them scrambles
                // the athlete into patchwork.
                var authoredTex = smr.sharedMaterial.HasProperty("_BaseMap")
                    ? smr.sharedMaterial.GetTexture("_BaseMap") : null;
                if (authoredTex != null
                    && authoredTex.name.IndexOf("Meshy", System.StringComparison.OrdinalIgnoreCase) < 0
                    && authoredTex.name.IndexOf("Original_Image", System.StringComparison.OrdinalIgnoreCase) < 0)
                {
                    continue;
                }
                // Base-body pieces without a texture (sclera, hair cap, eye shells)
                // are flat authored colors — the atlas swap never applies to them.
                if (smr.name.StartsWith("Athlete_") || smr.name.StartsWith("Simple"))
                {
                    continue;
                }

                // Create distinct material instance per submesh so textures don't conflict
                var mat = new Material(smr.sharedMaterial);
                smr.sharedMaterial = mat;

                string smrName = smr.gameObject.name;
                if (smrName.Contains("Singlet") || smrName.Contains("Jersey"))
                {
                    mat.SetTexture("_BaseMap", singletTex ?? kitTex);
                    mat.SetTexture("_MainTex", singletTex ?? kitTex);
                    mat.SetFloat("_Smoothness", 0.15f);
                    if (fabricNorm != null)
                    {
                        mat.SetTexture("_BumpMap", fabricNorm);
                        mat.EnableKeyword("_NORMALMAP");
                    }
                }
                else if (smrName.Contains("Shorts"))
                {
                    mat.SetTexture("_BaseMap", shortsTex ?? kitTex);
                    mat.SetTexture("_MainTex", shortsTex ?? kitTex);
                    mat.SetFloat("_Smoothness", 0.12f);
                    if (fabricNorm != null)
                    {
                        mat.SetTexture("_BumpMap", fabricNorm);
                        mat.EnableKeyword("_NORMALMAP");
                    }
                }
                else if (smrName.Contains("Shoes") || smrName.Contains("Spikes"))
                {
                    mat.SetTexture("_BaseMap", shoesTex ?? kitTex);
                    mat.SetTexture("_MainTex", shoesTex ?? kitTex);
                    mat.SetFloat("_Smoothness", 0.40f);
                }
                else
                {
                    // Photorealistic human body skin, face, eyes, hair & musculature
                    mat.SetTexture("_BaseMap", skinTex);
                    mat.SetTexture("_MainTex", skinTex);
                    mat.SetFloat("_Smoothness", 0.32f);
                    if (skinNormal != null)
                    {
                        mat.SetTexture("_BumpMap", skinNormal);
                        mat.EnableKeyword("_NORMALMAP");
                    }
                }
            }
        }

        // 1b. Legendary Item Visual Particle Aura VFX (Inferno Fire, Cosmic Void, Lightning, Gold Glow)
        var auraComp = athlete.GetComponent<RunCyra.Modular.LegendaryAuraEffect>() ?? athlete.gameObject.AddComponent<RunCyra.Modular.LegendaryAuraEffect>();
        string kitLow = (equippedKit ?? "").ToLowerInvariant();
        if (kitLow.Contains("inferno") || kitLow.Contains("flame") || kitLow.Contains("phoenix"))
        {
            auraComp.ApplyEffect(RunCyra.Modular.LegendaryEffectType.InfernoFlame);
        }
        else if (kitLow.Contains("cosmic") || kitLow.Contains("void") || kitLow.Contains("galaxy"))
        {
            auraComp.ApplyEffect(RunCyra.Modular.LegendaryEffectType.CosmicVoid);
        }
        else if (kitLow.Contains("thunder") || kitLow.Contains("lightning"))
        {
            auraComp.ApplyEffect(RunCyra.Modular.LegendaryEffectType.ThunderLightning);
        }
        else if (kitLow.Contains("golden_emperor") || kitLow.Contains("gold_emperor") || kitLow.Contains("valkyrie"))
        {
            auraComp.ApplyEffect(RunCyra.Modular.LegendaryEffectType.GoldenEmperor);
        }
        else
        {
            auraComp.ClearEffect();
        }

        // 2. Dynamic 3D Accessories (GPS Watch, Aero Sunglasses, Sweatband, Arm Sleeves)
        Transform headBone = FindDeepChild(athlete, "Rig_Head");
        Transform leftWristBone = FindDeepChild(athlete, "Rig_HandL");
        Transform leftForearmBone = FindDeepChild(athlete, "Rig_ForeArmL");
        Transform rightForearmBone = FindDeepChild(athlete, "Rig_ForeArmR");

        // GPS Watch
        bool hasWatch = equippedWearable.Contains("watch") || equippedWearable.Contains("garmin") || state.sponsorLevel >= 2;
        var existingWatch = athlete.Find("Accessory_GPSWatch");
        if (hasWatch && existingWatch == null && leftWristBone != null)
        {
            var watch = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            watch.name = "Accessory_GPSWatch";
            var col = watch.GetComponent<Collider>();
            if (col != null) UnityEngine.Object.DestroyImmediate(col);
            watch.transform.SetParent(leftWristBone, false);
            watch.transform.localPosition = new Vector3(0f, 0.04f, 0f);
            watch.transform.localScale = new Vector3(0.08f, 0.025f, 0.08f);
            var rend = watch.GetComponent<Renderer>();
            if (rend != null) rend.sharedMaterial = _dark;
        }

        // Aero Sunglasses
        bool hasShades = equippedWearable.Contains("sunglasses") || equippedWearable.Contains("visor") || equippedWearable.Contains("shades");
        var existingShades = athlete.Find("Accessory_AeroShades");
        if (hasShades && existingShades == null && headBone != null)
        {
            var shades = GameObject.CreatePrimitive(PrimitiveType.Cube);
            shades.name = "Accessory_AeroShades";
            var col = shades.GetComponent<Collider>();
            if (col != null) UnityEngine.Object.DestroyImmediate(col);
            shades.transform.SetParent(headBone, false);
            shades.transform.localPosition = new Vector3(0f, 0.08f, -0.15f);
            shades.transform.localScale = new Vector3(0.24f, 0.055f, 0.08f);
            var rend = shades.GetComponent<Renderer>();
            if (rend != null) rend.sharedMaterial = _cyan;
        }

        // Athletic Headband
        bool hasHeadband = equippedWearable.Contains("headband") || equippedWearable.Contains("sweatband");
        var existingHeadband = athlete.Find("Accessory_Headband");
        if (hasHeadband && existingHeadband == null && headBone != null)
        {
            var headband = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            headband.name = "Accessory_Headband";
            var col = headband.GetComponent<Collider>();
            if (col != null) UnityEngine.Object.DestroyImmediate(col);
            headband.transform.SetParent(headBone, false);
            headband.transform.localPosition = new Vector3(0f, 0.14f, -0.02f);
            headband.transform.localScale = new Vector3(0.26f, 0.045f, 0.28f);
            var rend = headband.GetComponent<Renderer>();
            if (rend != null) rend.sharedMaterial = _white;
        }

        // Arm Sleeves
        bool hasSleeves = equippedWearable.Contains("sleeves") || equippedWearable.Contains("compression");
        var existingSleeveL = athlete.Find("Accessory_SleeveL");
        if (hasSleeves && existingSleeveL == null && leftForearmBone != null && rightForearmBone != null)
        {
            var sleeveL = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            sleeveL.name = "Accessory_SleeveL";
            var colL = sleeveL.GetComponent<Collider>();
            if (colL != null) UnityEngine.Object.DestroyImmediate(colL);
            sleeveL.transform.SetParent(leftForearmBone, false);
            sleeveL.transform.localPosition = new Vector3(0f, -0.14f, 0f);
            sleeveL.transform.localScale = new Vector3(0.11f, 0.16f, 0.11f);
            var rendL = sleeveL.GetComponent<Renderer>();
            if (rendL != null) rendL.sharedMaterial = _dark;

            var sleeveR = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            sleeveR.name = "Accessory_SleeveR";
            var colR = sleeveR.GetComponent<Collider>();
            if (colR != null) UnityEngine.Object.DestroyImmediate(colR);
            sleeveR.transform.SetParent(rightForearmBone, false);
            sleeveR.transform.localPosition = new Vector3(0f, -0.14f, 0f);
            sleeveR.transform.localScale = new Vector3(0.11f, 0.16f, 0.11f);
            var rendR = sleeveR.GetComponent<Renderer>();
            if (rendR != null) rendR.sharedMaterial = _dark;
        }
    }

    public static string ResolveKitTextureName(string kitId)
    {
        if (string.IsNullOrEmpty(kitId)) return "Athlete_Meshy_Tex_0";
        string k = kitId.ToLowerInvariant();
        if (k.Contains("inferno") || k.Contains("flame") || k.Contains("phoenix")) return "Athlete_Inferno_Tex";
        if (k.Contains("cosmic") || k.Contains("void") || k.Contains("galaxy")) return "Athlete_Cosmic_Tex";
        if (k.Contains("thunder") || k.Contains("lightning")) return "Athlete_Thunder_Tex";
        if (k.Contains("golden_emperor") || k.Contains("gold_emperor") || k.Contains("emperor")) return "Athlete_Gold_Tex";

        if (k.Contains("cze") || k.Contains("czech")) return "Athlete_CZE_Tex";
        if (k.Contains("usa") || k.Contains("america")) return "Athlete_USA_Tex";
        if (k.Contains("jam") || k.Contains("jamaica")) return "Athlete_JAM_Tex";
        if (k.Contains("gbr") || k.Contains("britain") || k.Contains("uk")) return "Athlete_GBR_Tex";
        if (k.Contains("ger") || k.Contains("germany")) return "Athlete_GER_Tex";
        if (k.Contains("ken") || k.Contains("kenya")) return "Athlete_KEN_Tex";
        if (k.Contains("jpn") || k.Contains("japan")) return "Athlete_JPN_Tex";
        if (k.Contains("can") || k.Contains("canada")) return "Athlete_CAN_Tex";
        if (k.Contains("ita") || k.Contains("italy") || k.Contains("azzurr")) return "Athlete_ITA_Tex";
        if (k.Contains("bra") || k.Contains("brazil")) return "Athlete_BRA_Tex";

        if (k.Contains("on_orange") || k.Contains("solar")) return "Athlete_On_Orange_Tex";
        if (k.Contains("nike_black") || k.Contains("stealth")) return "Athlete_Nike_Black_Tex";
        if (k.Contains("puma_blue") || k.Contains("cyber") || k.Contains("puma")) return "Athlete_Puma_Blue_Tex";
        if (k.Contains("hoka_rainbow") || k.Contains("veteran") || k.Contains("spectrum")) return "Athlete_Hoka_Mustache_Tex";
        if (k.Contains("on_mint") || k.Contains("emerald")) return "Athlete_On_Mint_Tex";
        if (k.Contains("adidas_purple") || k.Contains("dragon") || k.Contains("camo")) return "Athlete_Adidas_Purple_Tex";
        if (k.Contains("nb_volt") || k.Contains("quantum") || k.Contains("new_balance")) return "Athlete_NB_Volt_Tex";
        if (k.Contains("hoka_teal") || k.Contains("frost") || k.Contains("ocean")) return "Athlete_Hoka_Teal_Tex";
        if (k.Contains("adidas_volt") || k.Contains("gold") || k.Contains("neon")) return "Athlete_Adidas_Volt_Tex";
        if (k.Contains("nike_pro") || k.Contains("nike")) return "Athlete_Nike_Pro_Tex";
        return "Athlete_Meshy_Tex_0";
    }

    private static void ToggleDeepChild(Transform parent, string childName, bool active)
    {
        var child = FindDeepChild(parent, childName);
        if (child != null)
        {
            child.gameObject.SetActive(active);
        }
    }

    private static Transform FindDeepChild(Transform parent, string name)
    {
        if (parent.name == name) return parent;
        for (int i = 0; i < parent.childCount; i++)
        {
            var result = FindDeepChild(parent.GetChild(i), name);
            if (result != null) return result;
        }
        return null;
    }


    private static void SetLocalRotation(Transform parent, string childName, Quaternion rotation)
    {
        var child = parent.Find(childName);
        if (child != null)
        {
            child.localRotation = rotation;
        }
    }

    private static void CreateTrainingWarmupArea(Transform root, bool hasArchCampus = false)
    {
        float cx = hasArchCampus ? 12f : 0f;
        float cz = hasArchCampus ? -22.5f : -29f;
        float trackLen = hasArchCampus ? 16f : 22f;

        if (!hasArchCampus)
        {
            // Ground apron under the whole legacy decoration zone: the newer designed
            // campus scenes lay their terrain elsewhere (stadium podium at z≈35, museum
            // and mall far out on X), which left this training zone — and its athletes,
            // flags and vehicles — floating over the reflecting-water void.
            CreatePrimitive(root, PrimitiveType.Cube, "TrainingZoneApron", new Vector3(0f, -0.045f, -15f), new Vector3(68f, 0.08f, 42f), _grass);
            CreatePrimitive(root, PrimitiveType.Cube, "TrainingZonePath", new Vector3(0f, -0.004f, -22f), new Vector3(3.4f, 0.012f, 26f), _concrete);
        }

        CreatePrimitive(root, PrimitiveType.Cube, "WarmupTrack", new Vector3(cx, 0.035f, cz), new Vector3(trackLen, 0.05f, 4.8f), _track);
        for (var i = -3; i <= 3; i++)
        {
            CreatePrimitive(root, PrimitiveType.Cube, "WarmupLane", new Vector3(cx + i * 2.2f, 0.07f, cz), new Vector3(0.05f, 0.04f, 4.6f), _white);
        }

        // Pro hurdles along warmup track
        var hurdlePrefab = Resources.Load<GameObject>("Models/Environment/MOD_Athletic_Hurdle_Pro");
        if (hurdlePrefab != null)
        {
            for (var h = -2; h <= 2; h++)
            {
                var hInst = Object.Instantiate(hurdlePrefab, root, false);
                hInst.name = $"WarmupHurdle_{h}";
                hInst.transform.localPosition = new Vector3(cx + h * 3.0f, 0.06f, cz + 1.5f);
                hInst.transform.localRotation = Quaternion.Euler(0f, 0f, 0f);
            }
        }

        // Gym & Conditioning equipment adjacent to warmup track
        var rackPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Squat_Rack_Olympic");
        if (rackPrefab != null)
        {
            var rackInst = Object.Instantiate(rackPrefab, root, false);
            rackInst.name = "WarmupSquatRack";
            rackInst.transform.localPosition = new Vector3(cx - trackLen * 0.5f - 2.0f, 0.05f, cz);
            rackInst.transform.localRotation = Quaternion.Euler(0f, 90f, 0f);
        }

        var treadmillPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Treadmill_Woodway_Curved");
        if (treadmillPrefab != null)
        {
            var tmInst = Object.Instantiate(treadmillPrefab, root, false);
            tmInst.name = "WarmupCurvedTreadmill";
            tmInst.transform.localPosition = new Vector3(cx + trackLen * 0.5f + 2.0f, 0.05f, cz);
            tmInst.transform.localRotation = Quaternion.Euler(0f, -90f, 0f);
        }

        // Start Timing Gate (crossing detection)
        var startGate = new GameObject("TimingGateStart");
        startGate.transform.SetParent(root, false);
        startGate.transform.localPosition = new Vector3(cx - trackLen * 0.45f, 0.07f, cz);
        startGate.transform.localRotation = Quaternion.Euler(0f, 90f, 0f);
        startGate.AddComponent<ElectronicGateLaser>();

        // End Timing Gate (crossing detection)
        var endGate = new GameObject("TimingGateEnd");
        endGate.transform.SetParent(root, false);
        endGate.transform.localPosition = new Vector3(cx + trackLen * 0.45f, 0.07f, cz);
        endGate.transform.localRotation = Quaternion.Euler(0f, 90f, 0f);
        endGate.AddComponent<ElectronicGateLaser>();
    }

    private static void CreateMovingAthletes(Transform root, bool hasArchCampus = false)
    {
        float cx = hasArchCampus ? 12f : 0f;
        float cz = hasArchCampus ? -22.5f : -29f;

        for (var i = 0; i < 5; i++)
        {
            var runner = new GameObject($"WarmupAthlete_{i}").transform;
            runner.SetParent(root, false);
            runner.localPosition = new Vector3(cx - 5.2f + i * 2.6f, 0.35f, cz + Mathf.Sin(i) * 1.1f);
            // Real rig + gait instead of a sliding prefab: the mover ping-pongs the
            // transform, the biomechanical animator supplies the leg/arm cycle at the
            // mover's mean speed (sinusoidal ping-pong mean = 2·A·ω/π).
            var jogState = CampusAthleteState(i);
            RunCyra.Athlete.AthleteRigBuilder.ApplyStateAppearance(jogState); // dresses the rig (wardrobe garments)
            var jogAnim = RunCyra.Athlete.AthleteRigBuilder.Build(runner);
            var mover = runner.gameObject.AddComponent<WorldRuntimeMotion>();
            mover.axis = Vector3.right;
            mover.amplitude = 2.0f + i * 0.2f;
            mover.speed = 0.45f + i * 0.08f;
            mover.rotateToMotion = true;
            if (jogAnim != null)
            {
                float meanSpeed = 2f * mover.amplitude * mover.speed / Mathf.PI;
                jogAnim.SetSpeed(Mathf.Clamp(meanSpeed, 1.2f, 4.5f));
            }
            ApplyAthleteAppearance(runner, jogState);
            RunCyra.Athlete.AthleteRigBuilder.SeatOnGround(runner, 0.062f);
        }

        // Stationary rigged athletes running seeded warm-up routines (stretches + drills)
        // along the front edge of the warm-up area — the living-training-group layer.
        for (var i = 0; i < 4; i++)
        {
            var athlete = new GameObject($"DrillAthlete_{i}").transform;
            athlete.SetParent(root, false);
            athlete.localPosition = new Vector3(cx - 4.5f + i * 3.0f, 0.35f, cz + 2.8f + Mathf.Sin(i * 2.3f) * 0.4f);
            athlete.localRotation = Quaternion.Euler(0f, 180f, 0f); // face the warm-up track
            var drillState = CampusAthleteState(i + 5);
            RunCyra.Athlete.AthleteRigBuilder.ApplyStateAppearance(drillState);
            var apa = RunCyra.Athlete.AthleteRigBuilder.Build(athlete);
            if (apa != null)
            {
                apa.SetSpeed(0f); // idle breathing base layer under the routine actions
            }
            var actions = athlete.gameObject.AddComponent<RunCyra.Athlete.AthleteActionAnimator>();
            if (apa != null)
            {
                actions.BindFrom(apa);
            }
            var routine = athlete.gameObject.AddComponent<RunCyra.Athlete.AthleteWarmupRoutineController>();
            routine.animator = actions;
            routine.seed = 173 + i * 31;
            ApplyAthleteAppearance(athlete, drillState);
            RunCyra.Athlete.AthleteRigBuilder.SeatOnGround(athlete, 0.02f);
        }

        // Static appearance hints must not leak into later builds (e.g. the stadium
        // runner, which sets its own state right before its Build).
        RunCyra.Athlete.AthleteRigBuilder.PreferredBodyResource = "";
        RunCyra.Athlete.AthleteRigBuilder.PreferredWardrobe = null;
    }

    /// <summary>Varied kits/hair/skin for the ambient campus training group.</summary>
    private static WorldGameState CampusAthleteState(int index)
    {
        int[] kits =
        {
            unchecked((int)0xFF0EB8D8), unchecked((int)0xFFB81E1E), unchecked((int)0xFFF2B10E),
            unchecked((int)0xFF2ECC5E), unchecked((int)0xFF7A4FD0), unchecked((int)0xFFE8681A),
            unchecked((int)0xFF2461D8), unchecked((int)0xFFD8246E), unchecked((int)0xFF10A8A0),
        };
        string[] hair = { "short", "buzz", "curl", "ponytail", "afro" };
        bool female = index % 3 == 1;
        return new WorldGameState
        {
            runnerGender = female ? "female" : "male",
            runnerBodyType = index % 2 == 0 ? "sprinter" : "middle_distance",
            runnerHairStyle = female ? "ponytail" : hair[index % hair.Length],
            runnerSkinToneIndex = index % 4,
            runnerKitColorValue = kits[index % kits.Length],
            runnerBibNumber = 0,
            runnerHeightScale = 0.96f + (index % 5) * 0.02f,
        };
    }

    private static void CreateSpectatorClusters(Transform root)
    {
        CreateSpectatorLine(root, new Vector3(-21f, 0f, 6f), 12, 0.9f);
        CreateSpectatorLine(root, new Vector3(15f, 0f, 6f), 12, 0.9f);
        CreateSpectatorLine(root, new Vector3(-14f, 0f, -16f), 10, 0.85f);
        CreateSpectatorLine(root, new Vector3(13f, 0f, -16f), 10, 0.85f);
    }

    private static void CreateSpectatorLine(Transform root, Vector3 start, int count, float spacing)
    {
        for (var i = 0; i < count; i++)
        {
            var person = new GameObject("Spectator").transform;
            person.SetParent(root, false);
            person.localPosition = start + new Vector3(i * spacing, 0f, Mathf.Sin(i * 1.7f) * 0.35f);
            BuildMiniAthlete(person, i % 3 == 0 ? _gold : _white);
        }
    }

    private static void CreateServiceVehicles(Transform root)
    {
        var ambPrefab = Resources.Load<GameObject>("Models/Vehicles/MOD_Vehicle_Ambulance");
        if (ambPrefab != null)
        {
            var amb = Object.Instantiate(ambPrefab, root, false);
            amb.name = "MedicalAmbulance";
            amb.transform.localPosition = new Vector3(8f, 0.05f, -25.4f);
            amb.transform.localRotation = Quaternion.Euler(0f, -45f, 0f);
            amb.transform.localScale = Vector3.one * 1.15f;
        }
        else
        {
            CreatePrimitive(root, PrimitiveType.Cube, "MedicalCartBody", new Vector3(8f, 0.45f, -25.4f), new Vector3(1.7f, 0.62f, 1.0f), _white);
            CreatePrimitive(root, PrimitiveType.Cube, "MedicalCartCab", new Vector3(8.55f, 0.95f, -25.4f), new Vector3(0.72f, 0.58f, 0.9f), _blue);
            CreateWheelSet(root, new Vector3(8f, 0.22f, -25.4f));
        }

        var vanPrefab = Resources.Load<GameObject>("Models/Vehicles/MOD_Vehicle_Delivery_Van");
        if (vanPrefab != null)
        {
            var van = Object.Instantiate(vanPrefab, root, false);
            van.name = "EquipmentDeliveryVan";
            van.transform.localPosition = new Vector3(-8.5f, 0.05f, -25.4f);
            van.transform.localRotation = Quaternion.Euler(0f, 45f, 0f);
            van.transform.localScale = Vector3.one * 1.15f;
        }
    }

    private static void CreateCampusTrainingStations(Transform root)
    {
        CreatePrimitive(root, PrimitiveType.Cube, "SprintStartZone", new Vector3(-14.4f, 0.07f, -28.8f), new Vector3(5.6f, 0.05f, 4.4f), _dark);
        
        var blocksPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Starting_Blocks_Electronic");
        for (var i = 0; i < 4; i++)
        {
            var x = -16.2f + i * 1.2f;
            if (blocksPrefab != null)
            {
                var bInst = Object.Instantiate(blocksPrefab, root, false);
                bInst.name = $"CampusStartBlock_{i}";
                bInst.transform.localPosition = new Vector3(x, 0.08f, -29.6f);
            }
            else
            {
                CreatePrimitive(root, PrimitiveType.Cube, "CampusStartBlockRail", new Vector3(x, 0.16f, -29.6f), new Vector3(0.38f, 0.08f, 0.55f), _metal);
                CreatePrimitive(root, PrimitiveType.Cube, "CampusStartBlockPadA", new Vector3(x - 0.16f, 0.22f, -29.24f), new Vector3(0.16f, 0.08f, 0.28f), _cyan);
                CreatePrimitive(root, PrimitiveType.Cube, "CampusStartBlockPadB", new Vector3(x + 0.16f, 0.22f, -29.24f), new Vector3(0.16f, 0.08f, 0.28f), _cyan);
            }
        }

        var cryoPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Cryo_Chamber_Capsule");
        if (cryoPrefab != null)
        {
            var cryoInst = Object.Instantiate(cryoPrefab, root, false);
            cryoInst.name = "CampusCryoPod";
            cryoInst.transform.localPosition = new Vector3(21.5f, 0.08f, -15.5f);
            cryoInst.transform.localScale = Vector3.one * 1.1f;
        }
        else
        {
            CreatePrimitive(root, PrimitiveType.Cube, "RecoveryMat", new Vector3(21.5f, 0.08f, -15.5f), new Vector3(4.8f, 0.08f, 2.6f), _blue);
            CreatePrimitive(root, PrimitiveType.Cylinder, "HydrationTank", new Vector3(24.1f, 0.72f, -15.5f), new Vector3(0.44f, 1.42f, 0.44f), _glass);
        }
        
        CreatePrimitive(root, PrimitiveType.Cube, "CoachTablet", new Vector3(-22.8f, 1.16f, -18.4f), new Vector3(0.72f, 0.46f, 0.08f), _cyan, Quaternion.Euler(18f, 28f, 0f));
    }

    private static void CreateCampusIdentity(Transform root)
    {
        CreatePrimitive(root, PrimitiveType.Cube, "RunCyraCampusSign", new Vector3(-2.2f, 2.2f, -23.8f), new Vector3(7.8f, 1.05f, 0.18f), _dark);
        CreatePrimitive(root, PrimitiveType.Cube, "RunCyraCampusSignGlow", new Vector3(-2.2f, 2.23f, -23.69f), new Vector3(7.2f, 0.62f, 0.05f), _cyan);
        CreatePrimitive(root, PrimitiveType.Cube, "VictoryWalk", new Vector3(0f, 0.055f, -11.8f), new Vector3(2.6f, 0.045f, 22f), _concrete);
        for (var i = 0; i < 9; i++)
        {
            var z = -21f + i * 2.4f;
            CreatePrimitive(root, PrimitiveType.Cube, "WalkwayAccent", new Vector3(-1.52f, 0.095f, z), new Vector3(0.12f, 0.035f, 0.9f), _gold);
            CreatePrimitive(root, PrimitiveType.Cube, "WalkwayAccent", new Vector3(1.52f, 0.095f, z), new Vector3(0.12f, 0.035f, 0.9f), _gold);
        }
    }

    private static void CreateCampusProgressDecor(Transform root)
    {
        var state = WorldGameStateStore.Load();
        var tier = Mathf.Max(1, state.stadiumTier);
        for (var i = 0; i < tier; i++)
        {
            CreatePrimitive(root, PrimitiveType.Cylinder, "TierTrophyBase", new Vector3(13.5f + i * 1.15f, 0.28f, -20.8f), new Vector3(0.38f, 0.56f, 0.38f), _dark);
            CreatePrimitive(root, PrimitiveType.Sphere, "TierTrophyCup", new Vector3(13.5f + i * 1.15f, 0.82f, -20.8f), new Vector3(0.34f, 0.34f, 0.34f), _gold);
        }

        for (var i = 0; i < state.sponsorLevel; i++)
        {
            CreatePrimitive(root, PrimitiveType.Cube, "SponsorCampusBanner", new Vector3(-18.5f + i * 3.3f, 2.15f, -22.4f), new Vector3(2.7f, 0.72f, 0.12f), i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateCampusRouteNetwork(Transform root)
    {
        var routes = new[]
        {
            new Vector3(-18f, 0.13f, -8.5f),
            new Vector3(-9f, 0.13f, -10.2f),
            new Vector3(0f, 0.13f, -11.8f),
            new Vector3(9f, 0.13f, -10.2f),
            new Vector3(18f, 0.13f, -8.5f),
        };

        for (var i = 0; i < routes.Length; i++)
        {
            var pad = CreatePrimitive(root, PrimitiveType.Cube, "CampusRoutePulse", routes[i], new Vector3(1.45f, 0.035f, 0.18f), i % 2 == 0 ? _cyan : _gold, Quaternion.Euler(0f, i * 11f, 0f));
            var motion = pad.AddComponent<WorldRuntimeMotion>();
            motion.axis = Vector3.up;
            motion.amplitude = 0.045f;
            motion.speed = 1.25f + i * 0.12f;
        }

        for (var i = 0; i < 10; i++)
        {
            var z = -22.5f + i * 2.55f;
            CreatePrimitive(root, PrimitiveType.Cube, "CampusGuidanceArrow", new Vector3(0f, 0.145f, z), new Vector3(0.44f, 0.04f, 0.92f), _cyan, Quaternion.Euler(0f, 45f, 0f));
        }
    }

    private static void CreateCampusArrivalDistrict(Transform root)
    {
        CreatePrimitive(root, PrimitiveType.Cube, "ArrivalForecourt", new Vector3(0f, 0.04f, -8.4f), new Vector3(18.8f, 0.05f, 6.4f), _concrete);
        CreatePrimitive(root, PrimitiveType.Cube, "ArrivalMedian", new Vector3(0f, 0.10f, -8.4f), new Vector3(2.1f, 0.10f, 5.6f), _dark);

        for (var i = 0; i < 8; i++)
        {
            var x = -14f + i * 4f;
            CreatePrimitive(root, PrimitiveType.Cube, "ArrivalStripe", new Vector3(x, 0.09f, -11.2f), new Vector3(1.8f, 0.02f, 0.20f), _white);
        }

        for (var i = 0; i < 4; i++)
        {
            var side = i < 2 ? -1f : 1f;
            var offset = i % 2 == 0 ? -1.9f : 1.9f;
            var boothRoot = new GameObject($"TicketPavilion_{i}").transform;
            boothRoot.SetParent(root, false);
            boothRoot.localPosition = new Vector3(side * 10.8f, 0f, -8.2f + offset);
            CreatePrimitive(boothRoot, PrimitiveType.Cube, "BoothBase", new Vector3(0f, 0.65f, 0f), new Vector3(1.8f, 1.3f, 1.4f), _dark);
            CreatePrimitive(boothRoot, PrimitiveType.Cube, "BoothGlass", new Vector3(0f, 1.10f, 0.62f), new Vector3(1.35f, 0.70f, 0.08f), _glass);
            CreatePrimitive(boothRoot, PrimitiveType.Cube, "BoothCanopy", new Vector3(0f, 1.52f, 0f), new Vector3(2.15f, 0.14f, 1.75f), _metal);
            CreatePrimitive(boothRoot, PrimitiveType.Cube, "BoothScreen", new Vector3(0f, 1.12f, 0.68f), new Vector3(0.72f, 0.22f, 0.03f), i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateCampusVenueHighlights(Transform root)
    {
        var state = WorldGameStateStore.Load();
        for (var i = 0; i < 3; i++)
        {
            var x = -5.6f + i * 5.6f;
            CreatePrimitive(root, PrimitiveType.Cube, "StadiumSponsorBlade", new Vector3(x, 2.45f, -3.8f), new Vector3(0.32f, 3.9f, 0.16f), i == 1 ? _gold : _cyan);
            CreatePrimitive(root, PrimitiveType.Cube, "StadiumSponsorBladeInset", new Vector3(x, 2.45f, -3.69f), new Vector3(0.18f, 3.2f, 0.05f), _dark);
        }

        CreatePrimitive(root, PrimitiveType.Cube, "ShopShowcaseDeck", new Vector3(24f, 0.09f, -6.8f), new Vector3(7.8f, 0.10f, 3.8f), _concrete);
        CreatePrimitive(root, PrimitiveType.Cube, "ShopShowcaseBackdrop", new Vector3(24f, 2.0f, -8.55f), new Vector3(8.0f, 4.2f, 0.12f), _dark);
        CreatePrimitive(root, PrimitiveType.Cube, "ShopShowcaseGlow", new Vector3(24f, 2.0f, -8.46f), new Vector3(6.7f, 2.8f, 0.05f), _glass);
        CreatePointLight(root, "ShopShowcaseLightLeft", new Vector3(22.0f, 3.4f, -6.1f), new Color(1f, 0.88f, 0.74f), 1.1f, 7.5f);
        CreatePointLight(root, "ShopShowcaseLightRight", new Vector3(26.0f, 3.4f, -6.1f), new Color(0.22f, 0.84f, 1f), 1.1f, 7.5f);

        CreateShowcaseAthlete(root, "ShopDisplayAthleteCurrent", new Vector3(22.0f, 0.10f, -6.45f), state, -18f);
        var alternateState = BuildAlternateAppearanceState(state);
        CreateShowcaseAthlete(root, "ShopDisplayAthleteAlternate", new Vector3(26.1f, 0.10f, -6.55f), alternateState, 18f);

        CreatePrimitive(root, PrimitiveType.Cube, "MuseumWalkAxis", new Vector3(-18.8f, 0.06f, 17.4f), new Vector3(11.4f, 0.05f, 1.6f), _concrete);
        CreatePrimitive(root, PrimitiveType.Cube, "MuseumAxisStripe", new Vector3(-18.8f, 0.10f, 17.4f), new Vector3(10.2f, 0.02f, 0.14f), _gold);

        CreatePrimitive(root, PrimitiveType.Cylinder, "CentralReflectionPool", new Vector3(0f, 0.02f, 8.2f), new Vector3(2.6f, 0.03f, 1.35f), _glass);
        CreatePrimitive(root, PrimitiveType.Cylinder, "ReflectionPoolTrim", new Vector3(0f, 0.05f, 8.2f), new Vector3(2.9f, 0.05f, 1.55f), _white);
        CreatePrimitive(root, PrimitiveType.Cube, "CampusHeroTotem", new Vector3(0f, 2.6f, 8.2f), new Vector3(0.42f, 4.1f, 0.42f), _metal);
        CreatePrimitive(root, PrimitiveType.Sphere, "CampusHeroGlow", new Vector3(0f, 5.0f, 8.2f), new Vector3(0.62f, 0.62f, 0.62f), _cyan);
        CreatePointLight(root, "CampusHeroLight", new Vector3(0f, 4.9f, 8.2f), new Color(0.20f, 0.84f, 1f), 1.4f, 9.5f);
    }

    private static void CreateCampusZoneDistricts(Transform root)
    {
        CreateZoneAnchorDistrict(root, "stadium", new Vector3(0f, 0f, -2.2f), new Vector3(8.8f, 0.14f, 5.2f), _red, CreateStadiumZoneLandmark);
        CreateZoneAnchorDistrict(root, "lab", new Vector3(-17.2f, 0f, -12.8f), new Vector3(6.2f, 0.12f, 3.8f), _cyan, CreateLabZoneLandmark);
        CreateZoneAnchorDistrict(root, "shop", new Vector3(24.0f, 0f, -6.9f), new Vector3(8.4f, 0.12f, 4.4f), _gold, CreateShopZoneLandmark);
        CreateZoneAnchorDistrict(root, "museum", new Vector3(-18.6f, 0f, 16.8f), new Vector3(8.6f, 0.12f, 4.0f), _white, CreateMuseumZoneLandmark);
        CreateZoneAnchorDistrict(root, "gym", new Vector3(-20.2f, 0f, -24.0f), new Vector3(6.0f, 0.12f, 4.2f), _red, CreateGymZoneLandmark);
        CreateZoneAnchorDistrict(root, "recovery", new Vector3(22.8f, 0f, -21.8f), new Vector3(6.0f, 0.12f, 4.0f), _glass, CreateRecoveryZoneLandmark);
        CreateZoneAnchorDistrict(root, "coach", new Vector3(-22.8f, 0f, -11.2f), new Vector3(5.8f, 0.12f, 3.4f), _blue, CreateCoachZoneLandmark);
        CreateZoneAnchorDistrict(root, "nutrition", new Vector3(18.0f, 0f, -10.4f), new Vector3(5.8f, 0.12f, 3.4f), _grass, CreateNutritionZoneLandmark);
        CreateZoneAnchorDistrict(root, "travel", new Vector3(0f, 0f, 2.8f), new Vector3(7.4f, 0.12f, 4.2f), _metal, CreateTravelZoneLandmark);
        CreateZoneAnchorDistrict(root, "media", new Vector3(-11.8f, 0f, 4.0f), new Vector3(5.8f, 0.12f, 3.4f), _blue, CreateMediaZoneLandmark);
    }

    private static void CreateZoneAnchorDistrict(Transform root, string zoneId, Vector3 localPosition, Vector3 deckScale, Material accentMaterial, Action<Transform, Material> buildLandmark)
    {
        var zoneRoot = new GameObject($"ZoneAnchorGroup_{zoneId}").transform;
        zoneRoot.SetParent(root, false);
        zoneRoot.localPosition = localPosition;

        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "DistrictDeck", new Vector3(0f, 0.05f, 0f), deckScale, _concrete);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "DistrictRing", new Vector3(0f, 0.08f, 0f), new Vector3(deckScale.x * 0.34f, 0.025f, deckScale.z * 0.34f), _dark);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "FocusHalo", new Vector3(0f, 0.11f, 0f), new Vector3(deckScale.x * 0.36f, 0.02f, deckScale.z * 0.36f), accentMaterial).SetActive(false);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "FocusBeam", new Vector3(0f, 3.4f, 0f), new Vector3(0.28f, 6.8f, 0.28f), accentMaterial).SetActive(false);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "FocusAccent", new Vector3(0f, 0.14f, deckScale.z * 0.34f), new Vector3(2.25f, 0.04f, 0.22f), _dark);
        CreatePointLight(zoneRoot, "FocusLight", new Vector3(0f, 4.8f, 0f), ResolveAccentColor(accentMaterial), 0.55f, 5.2f);

        for (var i = 0; i < 2; i++)
        {
            var side = i == 0 ? -1f : 1f;
            CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "DistrictPylon", new Vector3(side * (deckScale.x * 0.32f), 2.1f, deckScale.z * 0.18f), new Vector3(0.18f, 4.2f, 0.18f), _metal);
            CreatePrimitive(zoneRoot, PrimitiveType.Cube, "DistrictPylonCap", new Vector3(side * (deckScale.x * 0.32f), 4.3f, deckScale.z * 0.18f), new Vector3(0.84f, 0.22f, 0.72f), accentMaterial);
        }

        buildLandmark?.Invoke(zoneRoot, accentMaterial);
    }

    private static void CreateStadiumZoneLandmark(Transform zoneRoot, Material accent)
    {
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "GatewayFrame", new Vector3(0f, 4.0f, 1.0f), new Vector3(4.8f, 6.2f, 0.20f), _dark);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "GatewayScreen", new Vector3(0f, 4.0f, 1.16f), new Vector3(3.8f, 3.2f, 0.08f), accent);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "GatewayCrown", new Vector3(0f, 7.25f, 1.0f), new Vector3(1.2f, 0.16f, 1.2f), _gold);
    }

    private static void CreateLabZoneLandmark(Transform zoneRoot, Material accent)
    {
        var core = CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "AnalyticsCore", new Vector3(0f, 2.6f, 0f), new Vector3(0.92f, 5.2f, 0.92f), _glass);
        var bandA = CreatePrimitive(zoneRoot, PrimitiveType.Cube, "AnalyticsBandA", new Vector3(0f, 3.5f, 0f), new Vector3(3.4f, 0.10f, 0.10f), accent);
        var bandB = CreatePrimitive(zoneRoot, PrimitiveType.Cube, "AnalyticsBandB", new Vector3(0f, 2.0f, 0f), new Vector3(0.10f, 0.10f, 3.1f), _white);
        var cap = CreatePrimitive(zoneRoot, PrimitiveType.Sphere, "AnalyticsCap", new Vector3(0f, 5.6f, 0f), new Vector3(0.82f, 0.82f, 0.82f), accent);
        
        bandA.transform.SetParent(core.transform, true);
        bandB.transform.SetParent(core.transform, true);
        cap.transform.SetParent(core.transform, true);
        core.AddComponent<ReactorCoreEffect>();

        // Specimen dome
        var dome = CreatePrimitive(zoneRoot, PrimitiveType.Sphere, "SpecimenDome", new Vector3(-2.2f, 0.1f, 1.2f), new Vector3(2.4f, 2.4f, 2.4f), _glass);
        for (int i = 0; i < 3; i++)
        {
            float mAngle = i * 120f * Mathf.Deg2Rad;
            Vector3 mPos = new Vector3(-2.2f + Mathf.Cos(mAngle) * 0.4f, 0.15f, 1.2f + Mathf.Sin(mAngle) * 0.4f);
            var shroomStalk = CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "ShroomStalk", mPos, new Vector3(0.06f, 0.22f, 0.06f), _white);
            var shroomCap = CreatePrimitive(zoneRoot, PrimitiveType.Sphere, "ShroomCap", mPos + Vector3.up * 0.14f, new Vector3(0.18f, 0.12f, 0.18f), accent);
        }

        // Drone landing pad & patrolling drone
        var pad = CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "DronePad", new Vector3(2.2f, 0.08f, -1.2f), new Vector3(1.4f, 0.04f, 1.4f), _dark);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "DronePadRing", new Vector3(2.2f, 0.10f, -1.2f), new Vector3(1.2f, 0.02f, 1.2f), _cyan);

        var drone = new GameObject("SecurityDrone");
        drone.transform.SetParent(zoneRoot, false);
        drone.transform.localPosition = new Vector3(2.2f, 1.0f, -1.2f);
        
        var dBody = CreatePrimitive(drone.transform, PrimitiveType.Cylinder, "DroneBody", Vector3.zero, new Vector3(0.48f, 0.06f, 0.48f), _metal);
        var dVisor = CreatePrimitive(drone.transform, PrimitiveType.Sphere, "DroneVisor", new Vector3(0f, 0f, 0.22f), new Vector3(0.18f, 0.08f, 0.08f), _cyan);
        
        for (int r = 0; r < 4; r++)
        {
            float rAngle = (45f + r * 90f) * Mathf.Deg2Rad;
            Vector3 rPos = new Vector3(Mathf.Cos(rAngle) * 0.34f, 0.04f, Mathf.Sin(rAngle) * 0.34f);
            var arm = CreatePrimitive(drone.transform, PrimitiveType.Cube, "DroneArm_" + r, rPos * 0.5f, new Vector3(0.06f, 0.03f, 0.3f), _metal);
            arm.transform.localRotation = Quaternion.LookRotation(rPos, Vector3.up);
            
            var rotor = CreatePrimitive(drone.transform, PrimitiveType.Cube, "Rotor_" + r, rPos, new Vector3(0.24f, 0.01f, 0.03f), _dark);
        }
        
        drone.AddComponent<DronePatrol>();
    }

    private static void CreateShopZoneLandmark(Transform zoneRoot, Material accent)
    {
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "RetailBackdrop", new Vector3(0f, 3.2f, -1.4f), new Vector3(5.6f, 5.2f, 0.14f), _dark);
        var plinth = CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "RetailPlinth", new Vector3(0f, 0.42f, 0.4f), new Vector3(1.6f, 0.32f, 1.6f), accent);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "RetailShelfLeft", new Vector3(-2.2f, 2.0f, -0.4f), new Vector3(0.26f, 3.6f, 1.8f), _white);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "RetailShelfRight", new Vector3(2.2f, 2.0f, -0.4f), new Vector3(0.26f, 3.6f, 1.8f), _white);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "RetailHeader", new Vector3(0f, 5.9f, -1.18f), new Vector3(3.8f, 0.18f, 0.08f), accent);

        // Holographic shoe display
        var showroom = plinth.AddComponent<HoloShoeShowroom>();
        showroom.holoMaterial = _cyan;

        // Café tables & chairs outside
        var tableL = CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "CafeTableLeft", new Vector3(-3.2f, 0.6f, 1.4f), new Vector3(0.72f, 0.04f, 0.72f), _dark);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "CafeTableLegLeft", new Vector3(-3.2f, 0.3f, 1.4f), new Vector3(0.08f, 0.6f, 0.08f), _metal);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "ParasolPoleLeft", new Vector3(-3.2f, 1.2f, 1.4f), new Vector3(0.04f, 2.2f, 0.04f), _metal);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "ParasolCanopyLeft", new Vector3(-3.2f, 2.2f, 1.4f), new Vector3(1.6f, 0.08f, 1.6f), _white);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "CafeChairLeftA", new Vector3(-3.6f, 0.38f, 1.4f), new Vector3(0.38f, 0.38f, 0.38f), _concrete);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "CafeChairLeftB", new Vector3(-2.8f, 0.38f, 1.4f), new Vector3(0.38f, 0.38f, 0.38f), _concrete);

        var tableR = CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "CafeTableRight", new Vector3(3.2f, 0.6f, 1.4f), new Vector3(0.72f, 0.04f, 0.72f), _dark);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "CafeTableLegRight", new Vector3(3.2f, 0.3f, 1.4f), new Vector3(0.08f, 0.6f, 0.08f), _metal);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "ParasolPoleRight", new Vector3(3.2f, 1.2f, 1.4f), new Vector3(0.04f, 2.2f, 0.04f), _metal);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "ParasolCanopyRight", new Vector3(3.2f, 2.2f, 1.4f), new Vector3(1.6f, 0.08f, 1.6f), _white);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "CafeChairRightA", new Vector3(2.8f, 0.38f, 1.4f), new Vector3(0.38f, 0.38f, 0.38f), _concrete);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "CafeChairRightB", new Vector3(3.6f, 0.38f, 1.4f), new Vector3(0.38f, 0.38f, 0.38f), _concrete);
    }

    private static void CreateMuseumZoneLandmark(Transform zoneRoot, Material accent)
    {
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "LegacyWall", new Vector3(0f, 3.0f, -1.0f), new Vector3(5.4f, 5.0f, 0.18f), _dark);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "LegacyDisc", new Vector3(0f, 3.2f, -0.78f), new Vector3(1.7f, 0.10f, 1.7f), accent);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "LegacyPodium", new Vector3(0f, 0.72f, 0.62f), new Vector3(1.9f, 1.24f, 1.5f), _white);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "LegacyCrown", new Vector3(0f, 6.0f, -0.92f), new Vector3(0.86f, 0.14f, 0.86f), _gold);
    }

    private static void CreateGymZoneLandmark(Transform zoneRoot, Material accent)
    {
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "StrengthRackLeft", new Vector3(-1.45f, 2.4f, 0f), new Vector3(0.22f, 4.8f, 0.22f), _metal);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "StrengthRackRight", new Vector3(1.45f, 2.4f, 0f), new Vector3(0.22f, 4.8f, 0.22f), _metal);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "StrengthBar", new Vector3(0f, 4.45f, 0f), new Vector3(3.8f, 0.14f, 0.14f), accent);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "PowerDiscLeft", new Vector3(-1.14f, 2.4f, 0f), new Vector3(0.56f, 0.08f, 0.56f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "PowerDiscRight", new Vector3(1.14f, 2.4f, 0f), new Vector3(0.56f, 0.08f, 0.56f), _dark, Quaternion.Euler(90f, 0f, 0f));
    }

    private static void CreateRecoveryZoneLandmark(Transform zoneRoot, Material accent)
    {
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "RecoveryCanopy", new Vector3(0f, 3.4f, 0f), new Vector3(4.2f, 0.14f, 3.0f), _white);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "RecoveryTank", new Vector3(0f, 1.8f, 0f), new Vector3(0.96f, 3.5f, 0.96f), accent);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "RecoveryBench", new Vector3(0f, 0.52f, 1.0f), new Vector3(2.8f, 0.18f, 0.84f), _blue);
        CreatePrimitive(zoneRoot, PrimitiveType.Sphere, "RecoveryCap", new Vector3(0f, 4.7f, 0f), new Vector3(0.72f, 0.72f, 0.72f), _cyan);
    }

    private static void CreateCoachZoneLandmark(Transform zoneRoot, Material accent)
    {
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "CoachDesk", new Vector3(0f, 0.92f, 0.3f), new Vector3(2.8f, 0.30f, 1.2f), _dark);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "CoachScreen", new Vector3(0f, 3.1f, -0.9f), new Vector3(4.2f, 3.0f, 0.14f), accent);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "CoachLectern", new Vector3(0f, 1.55f, -0.15f), new Vector3(0.42f, 1.30f, 0.42f), _metal);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "CoachHeader", new Vector3(0f, 5.0f, -0.82f), new Vector3(2.2f, 0.18f, 0.08f), _gold);
    }

    private static void CreateNutritionZoneLandmark(Transform zoneRoot, Material accent)
    {
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "NutritionCounter", new Vector3(0f, 0.98f, 0.2f), new Vector3(3.2f, 0.34f, 1.10f), _white);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "NutritionBottleA", new Vector3(-0.9f, 2.0f, 0.28f), new Vector3(0.28f, 1.20f, 0.28f), accent);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "NutritionBottleB", new Vector3(0.1f, 2.15f, 0.18f), new Vector3(0.24f, 1.45f, 0.24f), _cyan);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "NutritionBottleC", new Vector3(1.0f, 1.92f, 0.24f), new Vector3(0.26f, 1.0f, 0.26f), _gold);
    }

    private static void CreateTravelZoneLandmark(Transform zoneRoot, Material accent)
    {
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "TravelGatewayLeft", new Vector3(-1.8f, 2.6f, 0f), new Vector3(0.22f, 5.2f, 0.22f), _metal);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "TravelGatewayRight", new Vector3(1.8f, 2.6f, 0f), new Vector3(0.22f, 5.2f, 0.22f), _metal);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "TravelHeader", new Vector3(0f, 5.2f, 0f), new Vector3(4.2f, 0.22f, 0.22f), accent);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "TravelRunway", new Vector3(0f, 0.10f, 0.8f), new Vector3(0.56f, 0.04f, 3.4f), _white);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "TravelBeacon", new Vector3(0f, 6.7f, 0f), new Vector3(0.52f, 0.14f, 0.52f), _gold);
    }

    private static void CreateMediaZoneLandmark(Transform zoneRoot, Material accent)
    {
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "MediaBackdrop", new Vector3(0f, 3.0f, -0.92f), new Vector3(4.4f, 4.6f, 0.14f), _dark);
        CreatePrimitive(zoneRoot, PrimitiveType.Cylinder, "MediaTripod", new Vector3(0f, 1.5f, 0.52f), new Vector3(0.08f, 2.5f, 0.08f), _metal);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "MediaCamera", new Vector3(0f, 2.9f, 0.52f), new Vector3(1.2f, 0.32f, 0.62f), accent);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "MediaDesk", new Vector3(0f, 0.88f, -0.10f), new Vector3(2.8f, 0.22f, 0.84f), _white);
        CreatePrimitive(zoneRoot, PrimitiveType.Cube, "MediaTally", new Vector3(0f, 5.4f, -0.82f), new Vector3(1.6f, 0.18f, 0.08f), _red);
    }

    private static void CreateCampusMegaStructures(Transform root)
    {
        CreateCampusStadiumSuperstructure(root);
        CreateDistrictSuperstructure(root, "LabMegaShell", new Vector3(-24f, 0f, -12f), new Vector3(12.8f, 8.8f, 8.2f), _cyan, _glass);
        CreateDistrictSuperstructure(root, "ShopMegaShell", new Vector3(24f, 0f, -12f), new Vector3(12.2f, 7.8f, 7.8f), _gold, _dark);
        CreateDistrictSuperstructure(root, "MuseumMegaShell", new Vector3(-24f, 0f, 22f), new Vector3(14.4f, 9.2f, 9.2f), _white, _gold);
    }

    private static void CreateCampusStadiumSuperstructure(Transform root)
    {
        var shell = new GameObject("CampusStadiumMegaShell").transform;
        shell.SetParent(root, false);
        shell.localPosition = new Vector3(0f, 0f, 0f);

        CreatePrimitive(shell, PrimitiveType.Cube, "MegaBase", new Vector3(0f, 2.1f, 0f), new Vector3(34f, 4.2f, 24f), _dark);
        CreatePrimitive(shell, PrimitiveType.Cube, "MegaTerrace", new Vector3(0f, 4.6f, 0f), new Vector3(30f, 1.2f, 20.5f), _concrete);
        CreatePrimitive(shell, PrimitiveType.Cylinder, "MegaRoofRingOuter", new Vector3(0f, 10.2f, 0f), new Vector3(18.4f, 0.30f, 13.7f), _metal);
        CreatePrimitive(shell, PrimitiveType.Cylinder, "MegaRoofRingInner", new Vector3(0f, 10.05f, 0f), new Vector3(16.2f, 0.18f, 12.0f), _dark);
        CreatePrimitive(shell, PrimitiveType.Cylinder, "MegaHalo", new Vector3(0f, 10.35f, 0f), new Vector3(19.6f, 0.08f, 14.8f), _cyan);
        CreatePrimitive(shell, PrimitiveType.Cube, "MegaNorthPortal", new Vector3(0f, 4.8f, 12.6f), new Vector3(10.8f, 6.0f, 0.35f), _glass);
        CreatePrimitive(shell, PrimitiveType.Cube, "MegaSouthPortal", new Vector3(0f, 4.8f, -12.6f), new Vector3(8.6f, 5.2f, 0.35f), _dark);

        for (var i = 0; i < 12; i++)
        {
            var angle = i / 12f * Mathf.PI * 2f;
            var x = Mathf.Cos(angle) * 16.8f;
            var z = Mathf.Sin(angle) * 12.2f;
            CreatePrimitive(shell, PrimitiveType.Cube, "MegaFin", new Vector3(x, 6.0f, z), new Vector3(1.2f, 9.6f, 0.26f), i % 2 == 0 ? _white : _concrete, Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f));
        }

        for (var side = -1; side <= 1; side += 2)
        {
            for (var i = 0; i < 2; i++)
            {
                var z = i == 0 ? -9f : 9f;
                CreatePrimitive(shell, PrimitiveType.Cylinder, "MegaPylon", new Vector3(side * 18.6f, 6.8f, z), new Vector3(0.22f, 13.0f, 0.22f), _metal);
                CreatePrimitive(shell, PrimitiveType.Cube, "MegaPylonHead", new Vector3(side * 18.6f, 13.2f, z), new Vector3(1.2f, 0.26f, 1.8f), _gold);
                CreatePointLight(shell, "MegaPylonGlow", new Vector3(side * 18.1f, 13.0f, z), new Color(1f, 0.82f, 0.36f), 1.35f, 12f);
            }
        }
    }

    private static void CreateDistrictSuperstructure(Transform root, string name, Vector3 center, Vector3 massScale, Material accent, Material crown)
    {
        var district = new GameObject(name).transform;
        district.SetParent(root, false);
        district.localPosition = center;

        CreatePrimitive(district, PrimitiveType.Cube, "MassA", new Vector3(0f, massScale.y * 0.42f, 0f), new Vector3(massScale.x, massScale.y * 0.84f, massScale.z), crown);
        CreatePrimitive(district, PrimitiveType.Cube, "MassB", new Vector3(0f, massScale.y * 0.86f, 0f), new Vector3(massScale.x * 0.78f, massScale.y * 0.26f, massScale.z * 0.72f), accent);
        CreatePrimitive(district, PrimitiveType.Cube, "HeaderBar", new Vector3(0f, massScale.y * 1.02f, massScale.z * 0.52f), new Vector3(massScale.x * 0.46f, 0.20f, 0.12f), _gold);

        for (var side = -1; side <= 1; side += 2)
        {
            CreatePrimitive(district, PrimitiveType.Cube, "SideBlade", new Vector3(side * (massScale.x * 0.54f), massScale.y * 0.68f, 0f), new Vector3(0.36f, massScale.y * 0.96f, massScale.z * 0.92f), accent);
        }

        CreatePrimitive(district, PrimitiveType.Cylinder, "CrownDisc", new Vector3(0f, massScale.y * 1.10f, 0f), new Vector3(massScale.x * 0.14f, 0.08f, massScale.x * 0.14f), _cyan);
        CreatePointLight(district, "CrownLight", new Vector3(0f, massScale.y * 1.14f, 0f), ResolveAccentColor(accent), 1.2f, 10f);
    }

    private static void CreateCampusSkylineMarkers(Transform root)
    {
        CreateSkylineMarker(root, "StadiumSkylineMarker", new Vector3(0f, 0f, -1.5f), 16f, 24f, _red, _gold);
        CreateSkylineMarker(root, "LabSkylineMarker", new Vector3(-24f, 0f, -12f), 8f, 14f, _cyan, _white);
        CreateSkylineMarker(root, "ShopSkylineMarker", new Vector3(24f, 0f, -12f), 8f, 13f, _gold, _red);
        CreateSkylineMarker(root, "MuseumSkylineMarker", new Vector3(-24f, 0f, 22f), 10f, 15f, _white, _gold);
    }

    private static void CreateSkylineMarker(Transform root, string name, Vector3 center, float halfWidth, float height, Material frame, Material cap)
    {
        var marker = new GameObject(name).transform;
        marker.SetParent(root, false);
        marker.localPosition = center;

        CreatePrimitive(marker, PrimitiveType.Cube, "LeftTower", new Vector3(-halfWidth, height * 0.5f, 0f), new Vector3(0.55f, height, 0.55f), frame);
        CreatePrimitive(marker, PrimitiveType.Cube, "RightTower", new Vector3(halfWidth, height * 0.5f, 0f), new Vector3(0.55f, height, 0.55f), frame);
        CreatePrimitive(marker, PrimitiveType.Cube, "Header", new Vector3(0f, height + 0.35f, 0f), new Vector3(halfWidth * 1.7f, 0.6f, 0.42f), cap);
        CreatePrimitive(marker, PrimitiveType.Cylinder, "Beacon", new Vector3(0f, height + 1.2f, 0f), new Vector3(0.8f, 0.18f, 0.8f), _cyan);
        CreatePointLight(marker, "BeaconLight", new Vector3(0f, height + 1.0f, 0f), ResolveAccentColor(frame), 1.4f, 14f);
    }

    private static void CreateShowcaseAthlete(Transform root, string name, Vector3 localPosition, WorldGameState state, float facingY)
    {
        var displayRoot = new GameObject(name).transform;
        displayRoot.SetParent(root, false);
        displayRoot.localPosition = localPosition;
        displayRoot.localRotation = Quaternion.Euler(0f, facingY, 0f);
        displayRoot.localScale = Vector3.one * 0.88f;

        CreatePrimitive(displayRoot, PrimitiveType.Cylinder, "ShowcasePlinth", new Vector3(0f, 0.18f, 0f), new Vector3(0.95f, 0.18f, 0.95f), _dark);
        CreatePrimitive(displayRoot, PrimitiveType.Cylinder, "ShowcaseRing", new Vector3(0f, 0.22f, 0f), new Vector3(0.72f, 0.02f, 0.72f), _cyan);

        var athlete = new GameObject("Athlete").transform;
        athlete.SetParent(displayRoot, false);
        athlete.localPosition = new Vector3(0f, 0.22f, 0f);
        EnsureRunner(displayRoot, athlete);
        ApplyAthleteAppearance(athlete, state);
    }

    private static WorldGameState BuildAlternateAppearanceState(WorldGameState state)
    {
        state ??= new WorldGameState();
        var alternate = new WorldGameState
        {
            runnerGender = string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase) ? "male" : "female",
            runnerKitKey = state.runnerKitKey == "world_elite" ? "sunrise_stride" : "world_elite",
            runnerKitColorValue = state.runnerKitKey == "world_elite" ? unchecked((int)0xFFF26C3D) : unchecked((int)0xFF0EB8D8),
            runnerBodyType = state.runnerBodyType == "middle_distance" ? "sprinter" : "middle_distance",
            runnerSkinToneIndex = (state.runnerSkinToneIndex + 2) % 5,
            runnerHairStyle = string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase) ? "buzz" : "braid",
            runnerHairColorValue = unchecked((int)0xFF241A16),
            runnerSpikeColorValue = state.runnerKitKey == "world_elite" ? unchecked((int)0xFFF7F7F9) : unchecked((int)0xFFFFD65C),
            runnerBibNumber = (state.runnerBibNumber + 47) % 900 + 100,
            runnerHeightScale = string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase) ? 1.02f : 0.97f,
        };
        return alternate;
    }

    private static void CreateLiveEventPlaza(Transform root)
    {
        CreatePrimitive(root, PrimitiveType.Cylinder, "LiveEventPlazaRing", new Vector3(-12.5f, 0.08f, -4.5f), new Vector3(5.2f, 0.08f, 5.2f), _dark);
        CreatePrimitive(root, PrimitiveType.Cylinder, "LiveEventPlazaGlow", new Vector3(-12.5f, 0.12f, -4.5f), new Vector3(4.35f, 0.035f, 4.35f), _cyan);
        CreatePrimitive(root, PrimitiveType.Cube, "DailyChallengeBoard", new Vector3(-12.5f, 2.25f, -1.65f), new Vector3(4.2f, 1.18f, 0.18f), _dark);
        CreatePrimitive(root, PrimitiveType.Cube, "DailyChallengeScreen", new Vector3(-12.5f, 2.25f, -1.52f), new Vector3(3.65f, 0.76f, 0.06f), _gold);
        CreatePointLight(root, "DailyChallengeGlow", new Vector3(-12.5f, 2.4f, -1.25f), new Color(1f, 0.72f, 0.24f), 1.25f, 7.5f);

        for (var i = 0; i < 6; i++)
        {
            var angle = i / 6f * Mathf.PI * 2f;
            var attendee = new GameObject("PlazaAttendee").transform;
            attendee.SetParent(root, false);
            attendee.localPosition = new Vector3(-12.5f + Mathf.Cos(angle) * 3.2f, 0f, -4.5f + Mathf.Sin(angle) * 2.2f);
            BuildMiniAthlete(attendee, i % 2 == 0 ? _blue : _red);
        }
    }

    private static void CreateCampusLightRig(Transform root)
    {
        for (var i = 0; i < 8; i++)
        {
            var x = i % 2 == 0 ? -6.8f : 6.8f;
            var z = -21f + i * 5.2f;
            CreatePrimitive(root, PrimitiveType.Cylinder, "CampusLightPole", new Vector3(x, 1.7f, z), new Vector3(0.07f, 3.4f, 0.07f), _metal);
            CreatePrimitive(root, PrimitiveType.Sphere, "CampusLightOrb", new Vector3(x, 3.45f, z), new Vector3(0.26f, 0.26f, 0.26f), _gold);
            CreatePointLight(root, "CampusWarmLight", new Vector3(x, 3.35f, z), new Color(1f, 0.78f, 0.42f), 1.05f, 8.5f);
        }
    }

    /// <summary>World Athletics lane pitch: 1.22 m per lane, 8 lanes.</summary>
    public const float LanePitch = 1.22f;
    /// <summary>The main straight: 112 m of tartan so a 100 m race (start z −7.6,
    /// finish z 92.6) never leaves the surface, with run-out behind the line.</summary>
    public const float StraightLength = 112f;
    public const float StraightCenterZ = 42f;
    public const float FinishLineZ = 92.6f;

    /// <summary>Top face of the tartan: the plane athletes' shoes rest on.</summary>
    public const float TrackSurfaceY = 0.072f;

    /// <summary>
    /// The authored scene still parks light towers and poles around the old
    /// toy-scale arena origin — inside the enlarged bowl they'd stand on the
    /// grass mid-field, which no real stadium has. Push them out to the rim.
    /// </summary>
    /// <summary>
    /// The decorative builders and the authored shell were designed around the
    /// old 26 m toy arena at the origin. At real-world scale they all squat on
    /// the infield — and a real infield is empty grass. Push every
    /// non-competition group out to the service zone beyond the stands,
    /// keeping its z so the complex still wraps the venue.
    /// </summary>
    private static readonly string[] _shellPrefixes =
    {
        "InnerBowl_", "OuterBowl_", "FacadeFin", "FacadeGlassStrip", "FacadeShadowGap",
        "Tunnel", "MainEntrance", "MainScoreboard", "MixedZone", "Flag", "Vomitory",
        "Spectator", "Ceremony", "AthleteTunnel", "Stadium", "Pole", "LightTower",
        "Lamp", "LightBar", "TrackRing",
    };

    private static readonly string[] _shellKeepExact =
    {
        "StadiumGround",   // the 180 m grass plane must stay put
    };

    private static void RelocateLegacyArenaShell(Transform stadiumRoot, Transform detailsRoot)
    {
        RelocateShellChildren(stadiumRoot);
        RelocateShellChildren(detailsRoot);

        // Floodlight masts belong at the four corners of a real venue.
        var corner = 0;
        foreach (Transform child in detailsRoot)
        {
            if (child.name != "FloodlightMast")
            {
                continue;
            }
            var cx = corner % 2 == 0 ? -33f : 33f;
            var cz = corner < 2 ? -18f : 102f;
            child.localPosition = new Vector3(cx, child.localPosition.y, cz);
            corner++;
        }

        // Warm-up display athletes stand on the infield grass beside the home
        // straight, well clear of the start line — they used to be parked in the
        // middle of it, overlapping whoever was in the blocks.
        var warmupAt = TrackGeometry.PushOutFromSpine(
            new Vector3(TrackGeometry.WorldOriginX + 20f, 0f, TrackGeometry.WorldOriginZ - 20f),
            TrackGeometry.KerbRadius - 9f);
        int displayIndex = 0;
        foreach (var displayName in new[] { "BaselineMaleAthlete", "BaselineFemaleAthlete" })
        {
            var display = detailsRoot.Find(displayName);
            if (display != null)
            {
                display.localPosition = new Vector3(
                    warmupAt.x + displayIndex * 1.6f, display.localPosition.y, warmupAt.z);
                display.localRotation = Quaternion.Euler(0f, 250f + displayIndex * 14f, 0f);
            }
            displayIndex++;
        }
    }

    /// <summary>
    /// Objects allowed to stand inside the kerb. A competition infield holds the
    /// turf, the field-event equipment and nothing else — no sponsor billboards,
    /// no ribbons, no scoreboards planted in the middle of the grass.
    /// </summary>
    private static readonly string[] _infieldAllowed =
    {
        "TrackSurface", "SeatingBowl", "InfieldTurf", "InfieldMowingStripes",
        "InfieldDrainageChannel", "InfieldGrass", "OlympicHighJumpMat",
        "OlympicVictoryPodium", "LongJump", "PoleVault", "HighJump", "Throwing",
        "Javelin", "Discus", "Shot", "Hammer", "SandPit", "Runner", "Athlete",
        "FieldEvents", "WaterJump",
        "DynamicRaceActors", "DynamicDisciplineProps", "RunnerVisualEffects",
    };

    /// <summary>
    /// Sweeps whatever the decorative builders left on the infield out to the
    /// perimeter, keeping where round the stadium it was.
    ///
    /// The builders it cleans up after were written for a 26 m toy arena at the
    /// origin, so their coordinates — ±10 to ±15 m — used to be trackside and are
    /// now the middle of the grass. Rather than chase each one, this catches them
    /// all, including any added later, and the accompanying test keeps it honest.
    /// </summary>
    private static void ClearInfieldOfDecoration(Transform detailsRoot)
    {
        foreach (Transform child in detailsRoot) SweepInfield(child, 0);
    }

    /// <summary>Largest a group can be and still be treated as one prop. Anything
    /// bigger is a ring or a run of props spread round the venue: its bounds
    /// centre sits on the infield even though none of its parts do, and moving it
    /// as a unit would fling the whole ring sideways.</summary>
    private const float CompactPropSize = 25f;

    private static void SweepInfield(Transform node, int depth)
    {
        foreach (var name in _infieldAllowed)
        {
            if (node.name.IndexOf(name, StringComparison.OrdinalIgnoreCase) >= 0) return;
        }

        var renderers = node.GetComponentsInChildren<Renderer>(false);
        if (renderers.Length == 0) return;

        var bounds = renderers[0].bounds;
        foreach (var r in renderers) bounds.Encapsulate(r.bounds);

        bool compact = Mathf.Max(bounds.size.x, bounds.size.z) <= CompactPropSize;
        if (compact)
        {
            if (!TrackGeometry.IsOnInfield(bounds.center)) return;
            var target = TrackGeometry.PushOutFromSpine(
                bounds.center, TrackGeometry.OuterEdgeRadius + 6f);
            node.position += target - bounds.center;
            return;
        }

        // Spread out: look at the parts instead. Depth is capped so a deep prefab
        // hierarchy cannot turn this into a whole-scene walk every time the
        // stadium is built.
        if (depth >= 3) return;
        foreach (Transform child in node) SweepInfield(child, depth + 1);
    }

    private static void RelocateShellChildren(Transform parent)
    {
        foreach (Transform child in parent)
        {
            var n = child.name;
            var matches = false;
            foreach (var prefix in _shellPrefixes)
            {
                if (n.StartsWith(prefix, StringComparison.Ordinal))
                {
                    matches = true;
                    break;
                }
            }
            if (!matches)
            {
                continue;
            }
            var keep = false;
            foreach (var exact in _shellKeepExact)
            {
                if (n == exact)
                {
                    keep = true;
                    break;
                }
            }
            if (keep)
            {
                continue;
            }

            var renderers = child.GetComponentsInChildren<Renderer>(false);
            if (renderers.Length == 0)
            {
                continue;
            }
            var groupBounds = renderers[0].bounds;
            foreach (var groupRenderer in renderers)
            {
                groupBounds.Encapsulate(groupRenderer.bounds);
            }
            var c = groupBounds.center;
            var insideBowl = Mathf.Abs(c.x) < 14f && c.z > -18f && c.z < 102f;
            if (!insideBowl)
            {
                continue;
            }

            // Push sideways into the service zone beyond the seating bowl.
            var side = c.x >= 0f ? 1f : -1f;
            var pos = child.localPosition;
            child.localPosition = new Vector3(pos.x + side * 42f, pos.y, pos.z);
        }
    }

    /// <summary>
    /// The authored scene pieces carry flat-colour materials that clash with the
    /// textured runtime surfaces (visible as dark seams at the start area).
    /// Re-point them at the shared textured materials so the whole venue reads
    /// as one continuous surface.
    /// </summary>
    private static void HarmonizeAuthoredSurfaces(Transform stadiumRoot)
    {
        foreach (var authoredRenderer in stadiumRoot.GetComponentsInChildren<Renderer>(true))
        {
            var material = authoredRenderer.sharedMaterial;
            if (material == null)
            {
                continue;
            }
            var n = material.name;
            if (n.Contains("Track") && !n.Contains("Runtime"))
            {
                authoredRenderer.sharedMaterial = _track;
            }
            else if ((n.Contains("Grass") || n.Contains("Field")) && !n.Contains("Runtime"))
            {
                authoredRenderer.sharedMaterial = _grass;
            }
            else if (n.Contains("Concrete") && !n.Contains("Runtime"))
            {
                authoredRenderer.sharedMaterial = _concrete;
            }
        }
    }

    private static void RelocateAuthoredMastsOutsideBowl(Transform stadiumRoot)
    {
        foreach (Transform child in stadiumRoot)
        {
            var n = child.name;
            if (n != "Pole" && n != "LightTower" && n != "Lamp" && n != "NorthNeedle")
            {
                continue;
            }
            var pos = child.localPosition;
            var inBowl = Mathf.Abs(pos.x) < 13f && pos.z > -18f && pos.z < 102f;
            if (!inBowl)
            {
                continue;
            }
            var sideX = pos.x >= 0f ? 31f : -31f;
            var cornerZ = pos.z < StraightCenterZ ? -16f : 100f;
            child.localPosition = new Vector3(sideX, pos.y, cornerZ);
        }
    }

    /// <summary>
    /// Optional drop-in: instantiate a real stadium mesh from
    /// Resources/Models/CustomStadium and auto-fit it around the track bowl
    /// (centre z = StraightCenterZ). Returns true when one was loaded so the
    /// procedural cube stands are skipped. No-op (false) when absent.
    /// </summary>
    private static bool TryLoadCustomStadium(Transform root)
    {
        var prefab = Resources.Load<GameObject>("Models/TokyoOlympicStadium") ?? Resources.Load<GameObject>("Models/athletics_stadium") ?? Resources.Load<GameObject>("Models/CustomStadium");
        if (prefab == null) return false;

        var instance = Object.Instantiate(prefab, root);
        instance.name = "CustomStadium";
        instance.transform.localRotation = Quaternion.identity;

        // Keep the model's own authored materials (the Blender stadium carries the
        // mottled seat colours, wood roof lattice, white structure). Only guarantee
        // they render under URP: any unsupported/built-in-shader material is replaced
        // by a URP/Lit copy that preserves its colour, so nothing turns magenta.
        var urpLit = Shader.Find("Universal Render Pipeline/Lit");
        var converted = new Dictionary<Material, Material>();
        foreach (var r in instance.GetComponentsInChildren<Renderer>(true))
        {
            var src = r.sharedMaterials;
            var mats = new Material[src.Length];
            for (int i = 0; i < src.Length; i++)
            {
                var m = src[i];
                if (m != null && m.shader != null && m.shader.isSupported) { mats[i] = m; continue; }
                if (m == null) { mats[i] = _seatGrey; continue; }
                if (!converted.TryGetValue(m, out var fixedMat))
                {
                    fixedMat = new Material(urpLit) { name = m.name + "_URP" };
                    Color c = m.HasProperty("_Color") ? m.GetColor("_Color")
                            : m.HasProperty("_BaseColor") ? m.GetColor("_BaseColor") : m.color;
                    fixedMat.SetColor("_BaseColor", c);
                    fixedMat.SetFloat("_Smoothness", 0.3f);
                    converted[m] = fixedMat;
                }
                mats[i] = fixedMat;
            }
            r.sharedMaterials = mats;
        }

        // Auto-fit: scale so the footprint roughly matches the bowl (~150 m across),
        // then sit it on the ground centred on the track.
        var renderers = instance.GetComponentsInChildren<Renderer>(true);
        var bowlRenderers = new System.Collections.Generic.List<Renderer>();
        foreach (var r in renderers)
        {
            if (r == null) continue;
            string n = r.name.ToLowerInvariant();
            if (n.Contains("park") || n.Contains("warmup") || n.Contains("performance") || 
                n.Contains("runcyra") || n.Contains("laboratory") || n.Contains("shop") || 
                n.Contains("store") || n.Contains("ramp") || n.Contains("gym") || n.Contains("recovery") ||
                n.Contains("scenic") || n.Contains("overlook") || n.Contains("monorail") ||
                n.Contains("fanzone") || n.Contains("helipad") || n.Contains("ev_hub") || n.Contains("ev") ||
                n.Contains("tower") || n.Contains("bridge") || n.Contains("river") || n.Contains("pond") || n.Contains("water") ||
                n.Contains("plaza") || n.Contains("gate") || n.Contains("stairs") || n.Contains("pool") || n.Contains("ticket") ||
                n.Contains("lighting") || n.Contains("lamp") || n.Contains("cafe") || n.Contains("details") ||
                n.Contains("hologram") || n.Contains("utility") || n.Contains("drone") || n.Contains("mowing") ||
                n.Contains("stripe") || n.Contains("sprinkler") || n.Contains("hud") || n.Contains("broadcast") ||
                n.Contains("hub") || n.Contains("sakura") || n.Contains("avenue") || n.Contains("juice") ||
                n.Contains("bar") || n.Contains("climbing") || n.Contains("obstacle") || n.Contains("equipment") ||
                n.Contains("podium") || n.Contains("vault") || n.Contains("jump") || n.Contains("props") ||
                n.Contains("sign") || n.Contains("bench") || n.Contains("kiosk") || n.Contains("weir") ||
                n.Contains("amenities") || n.Contains("statue") || n.Contains("track") || n.Contains("infield") ||
                n.Contains("flag") || n.Contains("prop"))
            {
                continue;
            }
            bowlRenderers.Add(r);
        }

        var refRenderers = bowlRenderers.Count > 0 ? bowlRenderers : new System.Collections.Generic.List<Renderer>(renderers);
        if (refRenderers.Count > 0)
        {
            var b = refRenderers[0].bounds;
            foreach (var r in refRenderers) b.Encapsulate(r.bounds);
            float footprint = Mathf.Max(b.size.x, b.size.z);
            // A stadium wrapping a 400 m track is as long as the straight plus a
            // full bowl at each end. Fitting the mesh to a flat 150 m left it far
            // too small for the real oval, so the track ran out through the stands.
            float targetFootprint = TrackGeometry.StraightLength
                                  + 2f * (TrackGeometry.OuterEdgeRadius + 32f);
            if (footprint > 1e-3f)
            {
                // MULTIPLY the existing import scale (FBX roots often carry a 100×
                // file-scale) — overwriting it would shrink the mesh ~100×.
                instance.transform.localScale *= targetFootprint / footprint;
            }
            // Recompute after scaling and place using the track's LOCAL frame: the
            // track/markings live in stadium-local space (centre z = StraightCenterZ),
            // so centre the bowl on the local origin x and StraightCenterZ in z, on the
            // ground — using localPosition, not world position.
            b = refRenderers[0].bounds;
            foreach (var r in refRenderers) b.Encapsulate(r.bounds);
            var parent = instance.transform.parent;
            Vector3 localCenter = parent != null ? parent.InverseTransformPoint(b.center) : b.center;
            Vector3 localMin = parent != null ? parent.InverseTransformPoint(new Vector3(b.center.x, b.min.y, b.center.z)) : b.min;
            // Centre on the track's centre — the middle of the oval, not the
            // middle of the home straight.
            instance.transform.localPosition += new Vector3(
                TrackGeometry.WorldOriginX - localCenter.x,
                -localMin.y,
                TrackGeometry.WorldOriginZ - localCenter.z);
        }

        // The IAAF_OlympicTrack mesh used to be dropped in here as the playable
        // surface. It is a differently-proportioned oval at a different centre, so
        // with a certified track built to real dimensions it can only fight with
        // it — two sets of lanes, two finish lines, and z-fighting where they
        // cross. The built track is the one the game measures races against, so
        // the imported one is no longer loaded.

        CreateParkNPCs(instance.transform);
        EnhanceLoadedStadium(instance.transform);
        Debug.Log("[WorldRuntimeEnhancer] CustomStadium mesh and IAAF Olympic track loaded.");
        return true;
    }

    private static void CreateParkNPCs(Transform stadium)
    {
        int numPoints = 16;
        Vector3[] loop1 = new Vector3[numPoints];
        Vector3[] loop2 = new Vector3[numPoints];
        
        float r1_x = 88f;
        float r1_z = 108f;
        float r2_x = 118f;
        float r2_z = 138f;
        
        for (int i = 0; i < numPoints; i++)
        {
            float angle = i * 2f * Mathf.PI / numPoints;
            loop1[i] = new Vector3(r1_x * Mathf.Cos(angle), 0f, r1_z * Mathf.Sin(angle));
            
            float angle2 = -i * 2f * Mathf.PI / numPoints;
            Vector3 basePt = new Vector3(r2_x * Mathf.Cos(angle2), 0f, r2_z * Mathf.Sin(angle2));
            
            // Bend loop2 waypoints towards bridge center (radius 115f) in the Southeast quadrant
            float angle2Wrapped = Mathf.Atan2(Mathf.Sin(angle2), Mathf.Cos(angle2));
            float diff = Mathf.Abs(Mathf.DeltaAngle(angle2Wrapped * Mathf.Rad2Deg, -45f));
            if (diff < 60f)
            {
                float t = 1f - (diff / 60f);
                float smoothT = Mathf.SmoothStep(0f, 1f, t);
                float brCos = Mathf.Cos(-Mathf.PI / 4f);
                float brSin = Mathf.Sin(-Mathf.PI / 4f);
                Vector3 bridgePt = new Vector3(115f * brCos, 0f, 115f * brSin);
                loop2[i] = Vector3.Lerp(basePt, bridgePt, smoothT);
            }
            else
            {
                loop2[i] = basePt;
            }
        }

        Material[] npcKits = new Material[] { _red, _blue, _gold, _white, _dark, _seatGrey };

        for (int i = 0; i < 8; i++)
        {
            GameObject npcGO = new GameObject("ParkNPC_" + i);
            npcGO.transform.SetParent(stadium, false);
            
            Vector3[] path = (i % 2 == 0) ? loop1 : loop2;
            int startIdx = (i * 3) % numPoints;
            npcGO.transform.localPosition = path[startIdx];

            Material kit = npcKits[i % npcKits.Length];
            BuildMiniAthlete(npcGO.transform, kit);

            var walker = npcGO.AddComponent<NPCParkWalker>();
            walker.waypoints = path;
            walker.speed = 1.0f + (i % 5) * 0.15f;
            
            float sizeScale = 0.95f + (i % 4) * 0.05f;
            npcGO.transform.localScale = Vector3.one * sizeScale;

            if (i < 3)
            {
                var dogPrefab = Resources.Load<GameObject>("Models/CustomDog");
                if (dogPrefab != null)
                {
                    var dogInstance = Object.Instantiate(dogPrefab, stadium);
                    dogInstance.name = "NPC_Dog_" + i;
                    dogInstance.transform.localPosition = npcGO.transform.localPosition + npcGO.transform.forward * 1.5f;
                    
                    var dogRenderer = dogInstance.GetComponentInChildren<Renderer>();
                    if (dogRenderer != null)
                    {
                        var dogMats = new Material[dogRenderer.sharedMaterials.Length];
                        for (int m = 0; m < dogMats.Length; m++)
                        {
                            dogMats[m] = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                            Color c = Color.white;
                            if (m == 0)
                            {
                                if (i == 0) c = new Color(0.3f, 0.2f, 0.15f);
                                else if (i == 1) c = new Color(0.1f, 0.1f, 0.1f);
                                else c = new Color(0.85f, 0.65f, 0.45f);
                            }
                            else if (m == 1) c = Color.white;
                            else if (m == 2) c = Color.black;
                            else if (m == 3)
                            {
                                if (i == 0) c = Color.red;
                                else if (i == 1) c = Color.cyan;
                                else c = Color.green;
                            }
                            dogMats[m].SetColor("_BaseColor", c);
                        }
                        dogRenderer.sharedMaterials = dogMats;
                    }

                    float dogScale = 0.85f + (i % 3) * 0.1f;
                    dogInstance.transform.localScale = Vector3.one * dogScale;

                    var leashGO = new GameObject("DogLeash");
                    leashGO.transform.SetParent(npcGO.transform, false);
                    var line = leashGO.AddComponent<LineRenderer>();
                    line.positionCount = 10;
                    line.startWidth = 0.04f;
                    line.endWidth = 0.04f;
                    line.useWorldSpace = true;
                    
                    Material leashMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                    leashMat.SetColor("_BaseColor", new Color(0.15f, 0.1f, 0.05f));
                    line.sharedMaterial = leashMat;

                    walker.dogTransform = dogInstance.transform;
                    walker.leashRenderer = line;
                }
            }
        }
    }

    /// <summary>
    /// Places downloaded CC0 prop models (Poly Haven → FBX) around the start/track
    /// area for realistic stadium dressing: trackside benches, officials' chairs,
    /// concrete perimeter barriers and broadcast cameras.
    /// </summary>
    /// <summary>
    /// Trackside furniture: the perimeter barrier and fence, officials' seating
    /// and the corner broadcast cameras. Everything follows the oval and sits
    /// OUTSIDE lane 8 — the old version lined the props up at x ±6.3 and ±12.5,
    /// which was correct for the toy-scale straight but drops fences across the
    /// bends once the track is real.
    /// </summary>
    private static void CreateRealisticProps(Transform root)
    {
        var props = new GameObject("RealisticProps").transform;
        props.SetParent(root, false);

        float lapLength = RunCyra.Track.TrackGeometry.LapLength(RunCyra.Track.TrackGeometry.LaneCount);

        // Concrete barrier ring just beyond the apron, then a chainlink perimeter
        // a few metres further out.
        for (float s0 = 0f; s0 < lapLength; s0 += 6f)
        {
            PlaceOnApron(props, "concrete_road_barrier", s0, 2.6f, 90f);
        }
        for (float s0 = 0f; s0 < lapLength; s0 += 8f)
        {
            PlaceOnApron(props, "modular_chainlink_fence", s0, 7.5f, 90f);
        }

        // Officials' benches along the home straight, facing the track.
        for (float toFinish = 10f; toFinish <= 80f; toFinish += 12f)
        {
            PlaceOnApron(props, "painted_wooden_bench", lapLength - toFinish, 4.2f, 180f);
        }

        // Officials' chairs clustered at the finish.
        for (int i = 0; i < 5; i++)
        {
            PlaceOnApron(props, "plastic_monobloc_chair_01", lapLength - 4f + i * 1.0f, 3.4f, 180f);
        }

        // Broadcast cameras: one at the finish, one at the 200 m start, and one on
        // each bend apex — the four positions a televised meeting always covers.
        foreach (float toFinish in new[] { 0f, 100f, 200f, 300f })
        {
            PlaceOnApron(props, "security_camera_01", lapLength - toFinish, 5.0f, 180f, 1.6f, 1.7f);
        }
    }

    /// <summary>
    /// Places a prop on the apron outside lane 8, <paramref name="outset"/> metres
    /// beyond the outer edge, at path position <paramref name="pathS"/> and turned
    /// to face the track.
    /// </summary>
    private static void PlaceOnApron(Transform parent, string model, float pathS,
                                     float outset, float yawOffset,
                                     float scale = 1f, float height = 0f)
    {
        int outerLane = RunCyra.Track.TrackGeometry.LaneCount;
        RunCyra.Track.TrackGeometry.SampleOval(outerLane, pathS, out var p, out var f);
        var outward = Vector3.Cross(Vector3.up, f);
        var pos = p + outward * (RunCyra.Track.TrackGeometry.LaneWidth * 0.5f + outset)
                    + Vector3.up * height;
        float yaw = Quaternion.LookRotation(f, Vector3.up).eulerAngles.y + yawOffset;
        PlaceProp(parent, model, pos, yaw, scale);
    }

    private static void PlaceProp(Transform parent, string model, Vector3 pos, float yaw, float scale)
    {
        var prefab = Resources.Load<GameObject>("Models/Props/" + model);
        if (prefab == null) return;
        var go = Object.Instantiate(prefab, parent);
        go.name = model;
        go.transform.localPosition = pos;
        go.transform.localRotation = Quaternion.Euler(0f, yaw, 0f);
        go.transform.localScale = Vector3.one * scale;
        // Guard against magenta: re-point any unsupported (built-in) shader material
        // to the runtime concrete/metal so the prop always renders under URP, keeping
        // a supported textured material when the import already produced one.
        foreach (var r in go.GetComponentsInChildren<Renderer>(true))
        {
            var m = r.sharedMaterial;
            if (m == null || m.shader == null || !m.shader.isSupported)
            {
                r.sharedMaterial = model.Contains("concrete") ? _concrete
                    : model.Contains("camera") ? _metal : _seatGrey;
            }
        }
    }

    /// <summary>
    /// Hands the track builder the scene's shared PBR materials so the certified
    /// oval reads as one surface with the rest of the venue.
    /// </summary>
    private static RunCyra.Track.TrackMaterialSet BuildTrackMaterialSet()
    {
        EnsureMaterials();
        var turfBase = LoadResMaterial("PBR_Grass004") ?? _grass;
        var mownTurf = _grassLight;
        if (turfBase != null)
        {
            if (!_resMatCache.TryGetValue("PBR_Grass004_Mown", out mownTurf) || mownTurf == null)
            {
                mownTurf = new Material(turfBase) { name = "PBR_Grass004_Mown" };
                var c = mownTurf.HasProperty("_BaseColor") ? mownTurf.GetColor("_BaseColor") : mownTurf.color;
                var lighter = new Color(Mathf.Clamp01(c.r * 1.10f + 0.015f), Mathf.Clamp01(c.g * 1.12f + 0.02f), Mathf.Clamp01(c.b * 1.06f + 0.01f), c.a);
                if (mownTurf.HasProperty("_BaseColor")) mownTurf.SetColor("_BaseColor", lighter);
                mownTurf.color = lighter;
                _resMatCache["PBR_Grass004_Mown"] = mownTurf;
            }
        }
        return new RunCyra.Track.TrackMaterialSet
        {
            Tartan   = _track,
            // The surround outside lane 8 is a paved apron, not asphalt: a
            // near-black ring round a red track reads as a moat of tar.
            Apron    = _concreteTiled,
            White    = _white,
            Blue     = _blue,
            Yellow   = _gold,
            Green    = _emeraldPrimary,
            Grass      = turfBase,
            MownGrass  = mownTurf,
            Sand       = _sand,
            SeatAccent = _white,
            Concrete = _concreteTiled,
            Metal    = _metal,
        };
    }

    private static void CreateTrackSurfaceDetails(Transform root)
    {
        // High-speed rail tracking camera. It belongs on the apron OUTSIDE lane 8,
        // where broadcast dollies actually run — inside the track it would be an
        // obstacle in lane 1.
        var dollyPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Camera_Dolly_Track");
        if (dollyPrefab == null) return;

        const float dollyOutset = 1.1f;
        for (var segment = 0; segment < 12; segment++)
        {
            float toFinish = 6f + segment * 8f;
            RunCyra.Track.TrackGeometry.SampleOval(
                RunCyra.Track.TrackGeometry.LaneCount, -toFinish, out var p, out var f);
            var outward = Vector3.Cross(Vector3.up, f);
            var dollyInst = Object.Instantiate(dollyPrefab, root, false);
            dollyInst.name = $"CameraDollyTrackSegment_{segment}";
            dollyInst.transform.localPosition = p + outward * (RunCyra.Track.TrackGeometry.LaneWidth * 0.5f + dollyOutset)
                                              + Vector3.up * 0.05f;
            dollyInst.transform.localRotation = Quaternion.LookRotation(f, Vector3.up);
        }
    }

    /// <summary>
    /// Dressing for the infield inside the kerb: the grass blade layer, the field
    /// apparatus that lives on the D areas, and the drainage channel round the
    /// track. The turf slab itself is part of the certified oval now.
    ///
    /// This used to build a 10.4 × 20.2 m patch of turf at the origin — which,
    /// once the lanes were placed at their real coordinates, sat on top of lanes
    /// 1 to 8 and grew six thousand grass blades through the first twenty metres
    /// of every sprint.
    /// </summary>
    private static void CreateInfieldDetail(Transform root)
    {
        var centre = new Vector3(RunCyra.Track.TrackGeometry.WorldOriginX, 0f,
                                 RunCyra.Track.TrackGeometry.WorldOriginZ);

        // Grass blades over the football-pitch area in the middle of the infield,
        // well clear of the kerb.
        CreateGrassBladesLayer(root, centre + new Vector3(0f, 0.068f, 0f), 62f, 96f);

        // The high jump is built to certified dimensions by the field-event
        // builder now, so only the podium comes from a prefab here.
        var podiumPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Victory_Podium_123");
        if (podiumPrefab != null)
        {
            var podiumInst = Object.Instantiate(podiumPrefab, root, false);
            podiumInst.name = "OlympicVictoryPodium";
            podiumInst.transform.localPosition = centre + new Vector3(26f, 0.06f, 12f);
            podiumInst.transform.localRotation = Quaternion.Euler(0f, -90f, 0f);
        }

        // Drainage channel: a slot between the kerb and lane 1, the way a real
        // track sheds water off the inside of the bend.
        var channel = RunCyra.Track.OvalMeshFactory.BuildRing(
            RunCyra.Track.TrackGeometry.KerbRadius - 0.30f,
            RunCyra.Track.TrackGeometry.KerbRadius - 0.05f, 0.055f);
        var channelGo = new GameObject("InfieldDrainageChannel");
        channelGo.transform.SetParent(root, false);
        channelGo.transform.localPosition = centre;
        channelGo.AddComponent<MeshFilter>().sharedMesh = channel;
        channelGo.AddComponent<MeshRenderer>().sharedMaterial = _metal;
    }

    private static void CreateGrassBladesLayer(Transform parent, Vector3 localPos, float width, float depth)
    {
        var go = new GameObject("InfieldGrass");
        go.transform.SetParent(parent, false);
        go.transform.localPosition = localPos;

        // MeshFilter + MeshRenderer required by GrassFieldMeshBuilder
        go.AddComponent<MeshFilter>();
        var mr = go.AddComponent<MeshRenderer>();

        // Assign GrassField material — prefer RealisticMaterialLibrary if shader exists,
        // otherwise fall back to a URP/Lit green material so the object isn't pink.
        var grassShader = Shader.Find("RunCyra/GrassField");
        if (grassShader != null)
        {
            var mat = new Material(grassShader);
            mat.name = "InfieldGrass_Mat";
            mr.sharedMaterial = mat;
        }
        else
        {
            // Fallback: plain lit green (shader not compiled yet in Editor / first run)
            mr.sharedMaterial = _grass;
        }
        mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
        mr.receiveShadows    = true;

        // Wire the builder — generates 7-vertex blades from UV-encoded data
        var builder = go.AddComponent<GrassFieldMeshBuilder>();
        builder.areaWidth     = width;
        builder.areaDepth     = depth;
        builder.bladeCount    = 6000;   // ~6 k blades: good density, 30fps-safe on mobile
        builder.bladeHeight   = 0.10f;
        builder.bladeWidth    = 0.007f;
        builder.edgeFadeWidth = 1.2f;
        builder.buildOnAwake  = true;   // Build() called during Awake
    }

    /// <summary>
    /// The LED perimeter boards. They belong in an unbroken ring facing the track
    /// from just outside lane 8 — that is the surface a broadcast camera always
    /// has behind the athletes. They used to be laid on a 10.9 × 18.6 m ellipse
    /// around the old toy arena, which at real scale stands them in the middle of
    /// the infield facing nowhere.
    /// </summary>
    private static void CreateTracksideBranding(Transform root)
    {
        const float boardLength = 6f;
        const float outset = 0.9f;
        int outerLane = TrackGeometry.LaneCount;
        float loop = TrackGeometry.OffsetLoopLength(TrackGeometry.LaneRadius(outerLane));
        int boards = Mathf.RoundToInt(loop / boardLength);

        for (var i = 0; i < boards; i++)
        {
            TrackGeometry.SampleOval(outerLane, loop * i / boards, out var p, out var f);
            var outward = Vector3.Cross(Vector3.up, f);
            var pos = p + outward * (TrackGeometry.LaneWidth * 0.5f + outset);
            // The board faces the track: its printed side has to be the one a
            // camera on the infield sees, or every sponsor name reads backwards.
            var rot = Quaternion.LookRotation(-outward, Vector3.up);

            CreatePrimitive(root, PrimitiveType.Cube, "TracksideLedFrame",
                pos + Vector3.up * 0.42f, new Vector3(boardLength, 0.80f, 0.14f), _dark, rot);
            var ledColor = i % 3 == 0 ? _cyan : i % 3 == 1 ? _blue : _gold;
            var screen = CreatePrimitive(root, PrimitiveType.Cube, "TracksideLedScreen",
                pos + Vector3.up * 0.44f - outward * 0.08f,
                new Vector3(boardLength - 0.15f, 0.58f, 0.05f), ledColor, rot);

            var brandMat = LoadBrandMaterial(i);
            if (brandMat != null)
            {
                var sr = screen.GetComponent<Renderer>();
                if (sr != null) sr.sharedMaterial = brandMat;
            }
        }
    }

    private static void CreateStartingBlocks(Transform root)
    {
        var state = WorldGameStateStore.Load();
        string blocksModel = "";
        if (state != null && state.inventory != null)
        {
            foreach (var entry in state.inventory)
            {
                if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                {
                    string equippedId = entry.itemId.Substring("item_equipped_".Length);
                    if (equippedId == "blocks_02") blocksModel = "Blocks_Neon";
                    else if (equippedId == "blocks_steam") blocksModel = "Blocks_Steam";
                    else if (equippedId == "blocks_03") blocksModel = "Blocks_Gold";
                    else if (equippedId == "blocks_dragon") blocksModel = "Blocks_Dragon";
                    else if (equippedId == "blocks_valkyrie") blocksModel = "Blocks_Valkyrie";
                    else if (equippedId == "blocks_solar") blocksModel = "Blocks_Solar";
                    else if (equippedId == "blocks_void") blocksModel = "Blocks_Void";
                    else if (equippedId == "blocks_emerald") blocksModel = "Blocks_Emerald";
                }
            }
        }

        GameObject customPrefab = null;
        if (!string.IsNullOrEmpty(blocksModel))
        {
            customPrefab = Resources.Load<GameObject>("Models/" + blocksModel);
        }
        customPrefab ??= Resources.Load<GameObject>("Models/Environment/MOD_Starting_Blocks_Electronic");

        // One set of blocks per lane, on the sprint start line and set back behind
        // it the way a real block sits: the rail runs from the line backwards, so
        // the athlete's feet are behind the paint and their hands are on it.
        //
        // These used to be spaced 0.95 m apart across five lanes, which matched no
        // lane on the track — the pitch is 1.22 m and there are eight of them.
        const float sprintStartDistance = 100f;
        const float blockSetback = 0.55f;
        for (var lane = 1; lane <= RunCyra.Track.TrackGeometry.LaneCount; lane++)
        {
            RunCyra.Track.TrackGeometry.SampleRunningLine(
                lane, -sprintStartDistance - blockSetback, true, out var p, out var f);
            var rot = Quaternion.LookRotation(f, Vector3.up);
            var side = Vector3.Cross(Vector3.up, f);

            if (customPrefab != null)
            {
                var blockInst = Object.Instantiate(customPrefab, root, false);
                blockInst.name = "CustomStartBlock_Lane" + lane;
                blockInst.transform.localPosition = p + Vector3.up * 0.08f;
                blockInst.transform.localRotation = rot;
                blockInst.transform.localScale = Vector3.one;
            }
            else
            {
                CreatePrimitive(root, PrimitiveType.Cube, "StartBlockRail", p + Vector3.up * 0.08f, new Vector3(0.35f, 0.08f, 0.5f), _metal, rot);
                CreatePrimitive(root, PrimitiveType.Cube, "StartBlockLeft", p + Vector3.up * 0.18f - side * 0.16f + f * 0.35f, new Vector3(0.16f, 0.08f, 0.28f), _blue, rot);
                CreatePrimitive(root, PrimitiveType.Cube, "StartBlockRight", p + Vector3.up * 0.18f + side * 0.16f + f * 0.35f, new Vector3(0.16f, 0.08f, 0.28f), _blue, rot);
            }
        }
    }

    private static void CreateFinishLine(Transform root)
    {
        // The 50 mm painted line is part of the certified oval now; this is the
        // hardware that stands over it. The posts sit just outside the kerb and
        // the outer edge of lane 8, spanning the full width of the running lanes.
        const float y = 0.072f;
        float innerX = TrackGeometry.KerbRadius + TrackGeometry.WorldOriginX - 0.35f;
        float outerX = TrackGeometry.OuterEdgeRadius + TrackGeometry.WorldOriginX + 0.35f;
        float midX = (innerX + outerX) * 0.5f;
        float span = outerX - innerX;

        CreatePrimitive(root, PrimitiveType.Cube, "FinishGantry", new Vector3(midX, y + 3.1f, FinishLineZ + 0.3f), new Vector3(span, 0.25f, 0.25f), _metal);
        CreatePrimitive(root, PrimitiveType.Cube, "FinishPostLeft", new Vector3(innerX, y + 1.55f, FinishLineZ + 0.3f), new Vector3(0.18f, 3.1f, 0.18f), _metal);
        CreatePrimitive(root, PrimitiveType.Cube, "FinishPostRight", new Vector3(outerX, y + 1.55f, FinishLineZ + 0.3f), new Vector3(0.18f, 3.1f, 0.18f), _metal);

        // The photo-finish camera sits ON the extended finish line, level with the
        // track and square to it — that is the whole point of a photo finish, and
        // the old placement put it 84 m up the straight near the start.
        CreatePrimitive(root, PrimitiveType.Cylinder, "PhotoFinishTripod", new Vector3(innerX - 1.6f, y + 0.62f, FinishLineZ), new Vector3(0.08f, 0.62f, 0.08f), _metal);
        CreatePrimitive(root, PrimitiveType.Cube, "PhotoFinishCameraBody", new Vector3(innerX - 1.6f, y + 1.30f, FinishLineZ), new Vector3(0.30f, 0.22f, 0.42f), _dark);
        CreatePrimitive(root, PrimitiveType.Cylinder, "PhotoFinishLens", new Vector3(innerX - 1.42f, y + 1.30f, FinishLineZ), new Vector3(0.10f, 0.12f, 0.10f), _glass, Quaternion.Euler(0f, 0f, 90f));

        // Ultrasonic wind gauge: World Athletics places it 50 m from the finish,
        // 2 m outside lane 1, about 1.22 m above the track.
        TrackGeometry.SampleSprintStraight(1, -50f, out var gaugeAt, out var gaugeFwd);
        var gaugeOut = -Vector3.Cross(Vector3.up, gaugeFwd);
        var gaugePos = gaugeAt + gaugeOut * 2f;
        CreatePrimitive(root, PrimitiveType.Cylinder, "WindGaugeMast", new Vector3(gaugePos.x, y + 0.61f, gaugePos.z), new Vector3(0.06f, 0.61f, 0.06f), _metal);
        CreatePrimitive(root, PrimitiveType.Cube, "WindGaugeHead", new Vector3(gaugePos.x, y + 1.22f, gaugePos.z), new Vector3(0.22f, 0.18f, 0.30f), _dark);
    }

    private static void CreateJudgesAndCameras(Transform root)
    {
        CreateSpectatorLine(root, new Vector3(-6.2f, 0f, 11.2f), 4, 1.05f);

        var jibPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Broadcast_Camera_Jib");
        if (jibPrefab != null)
        {
            var jib = Object.Instantiate(jibPrefab, root, false);
            jib.name = "BroadcastCameraJib";
            jib.transform.localPosition = new Vector3(6.2f, 0.05f, 12.5f);
            jib.transform.localRotation = Quaternion.Euler(0f, -60f, 0f);
        }

        var timingPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Timing_Laser_Anemometer");
        if (timingPrefab != null)
        {
            var timingInst = Object.Instantiate(timingPrefab, root, false);
            timingInst.name = "TimingLaserAnemometer";
            timingInst.transform.localPosition = new Vector3(-5.2f, 0.05f, 11.0f);
            timingInst.transform.localRotation = Quaternion.Euler(0f, 90f, 0f);
        }
        else
        {
            CreatePrimitive(root, PrimitiveType.Cylinder, "TrackCameraTripod", new Vector3(5.6f, 0.72f, 10.8f), new Vector3(0.07f, 1.25f, 0.07f), _metal);
            CreatePrimitive(root, PrimitiveType.Cube, "TrackCamera", new Vector3(5.6f, 1.50f, 10.8f), new Vector3(0.42f, 0.24f, 0.30f), _dark);
            CreatePrimitive(root, PrimitiveType.Cube, "PhotoFinishCameraBody", new Vector3(-5.1f, 1.70f, 8.95f), new Vector3(0.32f, 0.24f, 0.44f), _dark, Quaternion.Euler(0f, 18f, 0f));
            CreatePrimitive(root, PrimitiveType.Cylinder, "PhotoFinishLens", new Vector3(-4.92f, 1.70f, 9.04f), new Vector3(0.11f, 0.14f, 0.11f), _glass, Quaternion.Euler(90f, 0f, 0f));
        }
    }

    private static void CreateStadiumOfficialsAndStewards(Transform root)
    {
        Vector3[] tablePositions = new Vector3[]
        {
            new Vector3(4.0f, 0.08f, 28.0f),
            new Vector3(5.0f, 0.08f, -28.0f),
            new Vector3(-14.0f, 0.08f, 12.0f)
        };

        for (int t = 0; t < tablePositions.Length; t++)
        {
            Vector3 center = tablePositions[t];
            for (int j = 0; j < 2; j++)
            {
                float sign = j == 0 ? -1f : 1f;
                var judge = new GameObject($"StadiumJudge_{t}_{j}").transform;
                judge.SetParent(root, false);
                judge.localPosition = center + new Vector3(0.45f * sign, 0.05f, 0.2f);
                judge.localRotation = Quaternion.Euler(0f, sign * 90f, 0f);
                BuildMiniAthlete(judge, t % 2 == 0 ? _white : _dark);
            }
        }

        const int stewardCount = 24;
        const float radiusX = 26.5f;
        const float radiusZ = 43.5f;
        
        for (int i = 0; i < stewardCount; i++)
        {
            float angle = i * 2f * Mathf.PI / stewardCount + 0.12f;
            float x = radiusX * Mathf.Cos(angle);
            float z = StraightCenterZ + radiusZ * Mathf.Sin(angle);
            
            var steward = new GameObject($"StadiumSteward_{i}").transform;
            steward.SetParent(root, false);
            steward.localPosition = new Vector3(x, 0.08f, z);
            
            float yaw = -Mathf.Atan2(z - StraightCenterZ, x) * Mathf.Rad2Deg - 90f;
            steward.localRotation = Quaternion.Euler(0f, yaw, 0f);
            
            BuildMiniAthlete(steward, i % 2 == 0 ? _gold : _red);
        }
    }

    private static void CreateCrowdDepth(Transform root)
    {
        // Spectator heads scattered through the new full-scale bowl in muted,
        // varied clothing colours — a real crowd is mostly desaturated.
        // Near detailed 3D rows only — the bulk of the packed bowl is now the
        // GPU-instanced CrowdSimulator (tens of thousands of billboard cards,
        // wired in StadiumRaceController). These primitive torso+head pairs are the
        // low LOD near rows; keeping them light protects the mobile draw budget.
        const int crowdRows = 7;
        const int crowdPerRow = 170;
        for (var row = 0; row < crowdRows; row++)
        {
            for (var i = 0; i < crowdPerRow; i++)
            {
                var angle = (i + row * 0.5f) / crowdPerRow * Mathf.PI * 2f;
                var tier = 1 + row;          // fill more rows of the bowl
                var x = Mathf.Cos(angle) * (14f + tier * 0.95f);
                var z = StraightCenterZ + Mathf.Sin(angle) * (60f + tier * 0.95f);
                // A spectator is a clothed torso with a skin-toned head — a bare
                // floating sphere reads as a ball, not a person.
                var clothing = (i + row) % 11 == 0 ? _red : (i + row) % 7 == 0 ? _blue : (i + row) % 3 == 0 ? _seatGrey : _white;
                var skin = (i + row) % 4 == 0 ? _dark : _skin;
                var baseY = 2.18f + tier * 0.62f;
                CreatePrimitive(root, PrimitiveType.Cube, "CrowdTorso", new Vector3(x, baseY, z), new Vector3(0.34f, 0.40f, 0.22f), clothing,
                    Quaternion.Euler(0f, -Mathf.Atan2(z - StraightCenterZ, x) * Mathf.Rad2Deg - 90f, 0f));
                var head = CreatePrimitive(root, PrimitiveType.Sphere, "CrowdHead", new Vector3(x, baseY + 0.32f, z), new Vector3(0.19f, 0.21f, 0.19f), skin);
                if ((i + row) % 9 == 0)
                {
                    var motion = head.AddComponent<WorldRuntimeMotion>();
                    motion.axis = Vector3.up;
                    motion.amplitude = 0.07f;
                    motion.speed = 0.75f + row * 0.08f;
                }
            }
        }
    }

    private static void CreateStadiumArchitecture(Transform root)
    {
        // Continuous seating bowl at real stadium proportions, enclosing the full
        // 112 m straight: uniform charcoal/grey seat rows (like Berlin's
        // Olympiastadion) with aisle gaps, rising at ~33°. Replaces the old
        // toy-scale ellipse of multicoloured blocks at the start line.
        const int segments = 150;
        for (var tier = 0; tier < 14; tier++)
        {
            var radiusX = 14f + tier * 0.95f;
            var radiusZ = 60f + tier * 0.95f;
            var y = 1.8f + tier * 0.62f;
            for (var i = 0; i < segments; i++)
            {
                var angle = i / (float)segments * Mathf.PI * 2f;
                var x = Mathf.Cos(angle) * radiusX;
                var z = StraightCenterZ + Mathf.Sin(angle) * radiusZ;
                var rot = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f);

                // Continuous concrete terrace step (riser + tread): segments
                // overlap so no daylight shows between tiers — a real stand is
                // a solid stepped bowl, not floating rows.
                CreatePrimitive(root, PrimitiveType.Cube, "TerraceStep", new Vector3(x, y - 0.30f, z), new Vector3(2.85f, 0.64f, 1.30f), _concrete, rot);

                if (i % 15 == 0)
                {
                    continue;   // aisle: bare concrete, no seats
                }
                var color = (tier * 31 + i) % 29 == 0 ? _blue : (i % 2 == 0 ? _seatDark : _seatGrey);
                CreatePrimitive(root, PrimitiveType.Cube, "SeatRow", new Vector3(x, y, z), new Vector3(2.1f, 0.50f, 0.92f), color, rot);
            }
        }

        // Hero tribune: real moulded-plastic seats (Blender-built FBX) in the
        // tiers closest to the straight, where the camera can see individual
        // seats. The rest of the bowl keeps the cheap rows for mobile budgets.
        var seatPrefab = Resources.Load<GameObject>("Models/StadiumSeat");
        if (seatPrefab != null)
        {
            for (var tier = 0; tier < 6; tier++)
            {
                var radiusX = 14f + tier * 0.95f;
                var radiusZ = 60f + tier * 0.95f;
                var y = 2.05f + tier * 0.62f;
                // West-side arc facing the home straight.
                for (var k = 0; k < 40; k++)
                {
                    var angle = Mathf.PI * (0.78f + 0.44f * k / 39f);   // ~140°–220°
                    var x = Mathf.Cos(angle) * radiusX;
                    var z = StraightCenterZ + Mathf.Sin(angle) * radiusZ;
                    var seat = Object.Instantiate(seatPrefab, root);
                    seat.name = "HeroSeat";
                    seat.transform.localPosition = new Vector3(x, y, z);
                    seat.transform.localRotation = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg - 90f, 0f);
                    foreach (var seatRenderer in seat.GetComponentsInChildren<Renderer>(true))
                    {
                        seatRenderer.sharedMaterial = (tier * 31 + k) % 17 == 0 ? _blue : _seatGrey;
                    }
                }
            }
        }

        // Roof columns and curved Blender canopies along the outer rim
        // (straight box ribs as the fallback).
        var canopyPrefab = Resources.Load<GameObject>("Models/RoofCanopy");
        for (var i = 0; i < 36; i++)
        {
            var angle = i / 36f * Mathf.PI * 2f;
            var x = Mathf.Cos(angle) * 28.6f;
            var z = StraightCenterZ + Mathf.Sin(angle) * 74.6f;
            CreatePrimitive(root, PrimitiveType.Cylinder, "RoofColumn", new Vector3(x, 6.4f, z), new Vector3(0.22f, 6.4f, 0.22f), _metal);

            if (canopyPrefab != null && i % 2 == 0)
            {
                var canopy = Object.Instantiate(canopyPrefab, root);
                canopy.name = "RoofCanopy";
                canopy.transform.localPosition = new Vector3(x * 0.94f, 12.0f, StraightCenterZ + (z - StraightCenterZ) * 0.94f);
                canopy.transform.localRotation = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg + 90f, 0f);
                foreach (var canopyRenderer in canopy.GetComponentsInChildren<Renderer>(true))
                {
                    canopyRenderer.sharedMaterial = _white;
                }
            }
            else
            {
                var roofRot = Quaternion.Euler(12f, -angle * Mathf.Rad2Deg, 0f);
                CreatePrimitive(root, PrimitiveType.Cube, "RoofRib", new Vector3(x * 0.93f, 12.4f, StraightCenterZ + (z - StraightCenterZ) * 0.93f), new Vector3(0.18f, 0.18f, 6.4f), _metal, roofRot);
            }
        }
    }

    private static void CreateStadiumConcourseDetails(Transform root)
    {
        for (var i = 0; i < 12; i++)
        {
            var angle = i / 12f * Mathf.PI * 2f;
            var rot = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f);
            var x = Mathf.Cos(angle) * 15.0f;
            var z = Mathf.Sin(angle) * 10.9f;
            CreatePrimitive(root, PrimitiveType.Cube, "VomitoryPortal", new Vector3(x, 3.05f, z), new Vector3(1.15f, 1.45f, 0.42f), _dark, rot);
            CreatePrimitive(root, PrimitiveType.Cube, "VomitoryGlow", new Vector3(x * 0.992f, 3.02f, z * 0.992f), new Vector3(0.72f, 0.86f, 0.12f), _glass, rot);
        }

        for (var i = 0; i < 14; i++)
        {
            var angle = i / 14f * Mathf.PI * 2f + Mathf.PI / 14f;
            var rot = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f);
            var x = Mathf.Cos(angle) * 16.2f;
            var z = Mathf.Sin(angle) * 11.8f;
            CreatePrimitive(root, PrimitiveType.Cube, "ConcourseRibbonFrame", new Vector3(x, 4.65f, z), new Vector3(1.55f, 0.42f, 0.12f), _dark, rot);
            CreatePrimitive(root, PrimitiveType.Cube, "ConcourseRibbonLed", new Vector3(x * 0.995f, 4.65f, z * 0.995f), new Vector3(1.32f, 0.24f, 0.05f), i % 2 == 0 ? _cyan : _gold, rot);
        }
    }

    private static void CreateStadiumFacade(Transform root)
    {
        for (var i = 0; i < 28; i++)
        {
            var angle = i / 28f * Mathf.PI * 2f;
            var rot = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f);
            var shellX = Mathf.Cos(angle) * 19.1f;
            var shellZ = Mathf.Sin(angle) * 14.3f;
            var width = i % 2 == 0 ? 1.55f : 1.15f;
            CreatePrimitive(root, PrimitiveType.Cube, "FacadeFin", new Vector3(shellX, 2.65f, shellZ), new Vector3(width, 5.0f, 0.10f), _white, rot);
            CreatePrimitive(root, PrimitiveType.Cube, "FacadeShadowGap", new Vector3(shellX * 0.985f, 2.60f, shellZ * 0.985f), new Vector3(width * 0.78f, 4.35f, 0.04f), _dark, rot);
        }

        for (var i = 0; i < 20; i++)
        {
            var angle = i / 20f * Mathf.PI * 2f + Mathf.PI / 20f;
            var rot = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f);
            var x = Mathf.Cos(angle) * 18.3f;
            var z = Mathf.Sin(angle) * 13.6f;
            CreatePrimitive(root, PrimitiveType.Cube, "FacadeGlassStrip", new Vector3(x, 2.4f, z), new Vector3(1.1f, 2.0f, 0.08f), _glass, rot);
        }

        for (var i = 0; i < 4; i++)
        {
            var angle = i / 4f * Mathf.PI * 2f;
            var rot = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f);
            var x = Mathf.Cos(angle) * 18.9f;
            var z = Mathf.Sin(angle) * 14.1f;
            CreatePrimitive(root, PrimitiveType.Cube, "MainEntrancePortal", new Vector3(x, 1.45f, z), new Vector3(2.5f, 2.7f, 0.18f), _dark, rot);
            CreatePrimitive(root, PrimitiveType.Cube, "MainEntranceGlass", new Vector3(x * 0.992f, 1.45f, z * 0.992f), new Vector3(1.95f, 2.2f, 0.08f), _glass, rot);
        }

        CreatePrimitive(root, PrimitiveType.Cylinder, "RoofRingOuter", new Vector3(0f, 7.55f, 0f), new Vector3(18.8f, 0.10f, 14.2f), _metal);
        CreatePrimitive(root, PrimitiveType.Cylinder, "RoofRingInner", new Vector3(0f, 7.50f, 0f), new Vector3(17.2f, 0.06f, 12.9f), _dark);
    }

    private static void CreateRoofUndersideDetails(Transform root)
    {
        for (var i = 0; i < 20; i++)
        {
            var angle = i / 20f * Mathf.PI * 2f;
            var rot = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f);
            var x = Mathf.Cos(angle) * 16.9f;
            var z = Mathf.Sin(angle) * 12.4f;
            CreatePrimitive(root, PrimitiveType.Cube, "RoofSoffitPanel", new Vector3(x, 7.15f, z), new Vector3(1.55f, 0.08f, 0.75f), _dark, rot);
        }

        for (var i = 0; i < 10; i++)
        {
            var angle = i / 10f * Mathf.PI * 2f + Mathf.PI / 10f;
            var rot = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f);
            var outerX = Mathf.Cos(angle) * 17.4f;
            var outerZ = Mathf.Sin(angle) * 12.8f;
            CreatePrimitive(root, PrimitiveType.Cube, "RoofBrace", new Vector3(outerX * 0.94f, 6.55f, outerZ * 0.94f), new Vector3(0.10f, 0.10f, 2.6f), _metal, rot);
        }
    }

    private static void CreateAthleteTunnelEntrance(Transform root)
    {
        CreatePrimitive(root, PrimitiveType.Cube, "AthleteTunnelPortal", new Vector3(0f, 1.65f, -12.9f), new Vector3(4.6f, 2.9f, 1.8f), _dark);
        CreatePrimitive(root, PrimitiveType.Cube, "AthleteTunnelInner", new Vector3(0f, 1.55f, -12.45f), new Vector3(3.8f, 2.4f, 1.2f), _glass);
        CreatePrimitive(root, PrimitiveType.Cube, "AthleteTunnelLintel", new Vector3(0f, 3.0f, -12.15f), new Vector3(3.5f, 0.16f, 0.24f), _cyan);

        for (var i = 0; i < 2; i++)
        {
            var side = i == 0 ? -1f : 1f;
            CreatePrimitive(root, PrimitiveType.Cube, "TunnelEntryWing", new Vector3(side * 2.75f, 1.42f, -12.55f), new Vector3(0.35f, 2.3f, 1.15f), _concrete);
            CreatePrimitive(root, PrimitiveType.Cube, "TunnelEntryGlow", new Vector3(side * 2.45f, 2.25f, -11.95f), new Vector3(0.18f, 0.55f, 0.16f), i == 0 ? _gold : _cyan);
        }

        for (var i = 0; i < 5; i++)
        {
            var z = -11.7f + i * 0.82f;
            CreatePrimitive(root, PrimitiveType.Cube, "TunnelRunwayStrip", new Vector3(0f, 0.05f, z), new Vector3(2.4f, 0.015f, 0.14f), i % 2 == 0 ? _cyan : _white);
        }
    }

    private static void CreateBroadcastMixedZone(Transform root)
    {
        CreatePrimitive(root, PrimitiveType.Cube, "MixedZoneDeck", new Vector3(7.85f, 0.14f, 10.7f), new Vector3(3.8f, 0.18f, 2.8f), _concrete);
        CreatePrimitive(root, PrimitiveType.Cube, "MixedZoneBackdrop", new Vector3(7.85f, 1.82f, 12.0f), new Vector3(3.6f, 2.4f, 0.10f), _dark);
        CreatePrimitive(root, PrimitiveType.Cube, "MixedZoneRibbon", new Vector3(7.85f, 2.52f, 11.94f), new Vector3(3.2f, 0.14f, 0.04f), _gold);
        CreatePrimitive(root, PrimitiveType.Cube, "MixedZoneDesk", new Vector3(7.85f, 0.84f, 10.45f), new Vector3(2.4f, 0.28f, 0.68f), _dark);

        for (var i = 0; i < 4; i++)
        {
            var x = 6.65f + i * 0.78f;
            CreatePrimitive(root, PrimitiveType.Cylinder, "MixedZoneMicStem", new Vector3(x, 1.18f, 10.18f), new Vector3(0.03f, 0.38f, 0.03f), _metal);
            CreatePrimitive(root, PrimitiveType.Cube, "MixedZoneMicHead", new Vector3(x, 1.42f, 10.18f), new Vector3(0.09f, 0.08f, 0.09f), i % 2 == 0 ? _cyan : _red);
        }

        for (var i = 0; i < 3; i++)
        {
            var z = 9.5f + i * 0.72f;
            CreatePrimitive(root, PrimitiveType.Cube, "MixedZoneBarrier", new Vector3(5.95f, 0.56f, z), new Vector3(0.12f, 1.0f, 0.38f), _metal);
            CreatePrimitive(root, PrimitiveType.Cube, "MixedZoneBarrier", new Vector3(9.75f, 0.56f, z), new Vector3(0.12f, 1.0f, 0.38f), _metal);
        }
    }

    private static void CreateMedalCeremonyAxis(Transform root)
    {
        CreatePrimitive(root, PrimitiveType.Cube, "CeremonyAxisDeck", new Vector3(-7.2f, 0.12f, 10.6f), new Vector3(4.8f, 0.14f, 3.8f), _concrete);
        CreatePrimitive(root, PrimitiveType.Cube, "CeremonyAxisInset", new Vector3(-7.2f, 0.18f, 10.6f), new Vector3(3.8f, 0.03f, 2.9f), _dark);
        CreatePrimitive(root, PrimitiveType.Cube, "CeremonyBackdrop", new Vector3(-7.2f, 2.2f, 12.15f), new Vector3(4.2f, 2.9f, 0.12f), _dark);
        CreatePrimitive(root, PrimitiveType.Cube, "CeremonyBackdropGlow", new Vector3(-7.2f, 2.4f, 12.08f), new Vector3(2.8f, 0.22f, 0.04f), _gold);

        CreatePrimitive(root, PrimitiveType.Cube, "PodiumCenter", new Vector3(-7.2f, 0.56f, 10.25f), new Vector3(0.92f, 0.88f, 0.92f), _white);
        CreatePrimitive(root, PrimitiveType.Cube, "PodiumLeft", new Vector3(-8.45f, 0.40f, 10.45f), new Vector3(0.86f, 0.56f, 0.86f), _concrete);
        CreatePrimitive(root, PrimitiveType.Cube, "PodiumRight", new Vector3(-5.95f, 0.28f, 10.45f), new Vector3(0.86f, 0.32f, 0.86f), _concrete);

        for (var i = 0; i < 3; i++)
        {
            var x = -8.6f + i * 1.4f;
            var pole = CreatePrimitive(root, PrimitiveType.Cylinder, "CeremonyFlagPole", new Vector3(x, 2.36f, 9.2f), new Vector3(0.05f, 2.3f, 0.05f), _metal);
            var clothColor = i == 1 ? _gold : i == 0 ? _cyan : _red;
            CreatePrimitive(root, PrimitiveType.Cube, "CeremonyFlag", new Vector3(x + 0.36f, 3.2f, 9.2f), new Vector3(0.72f, 0.44f, 0.03f), clothColor);
            var motion = pole.AddComponent<WorldRuntimeMotion>();
            motion.axis = Vector3.right;
            motion.amplitude = 0.04f;
            motion.speed = 0.42f + i * 0.04f;
        }
    }

    private static void CreateStadiumLightRig(Transform root)
    {
        for (var i = 0; i < 8; i++)
        {
            var angle = i / 8f * Mathf.PI * 2f + Mathf.PI / 8f;
            var x = Mathf.Cos(angle) * 17.2f;
            var z = Mathf.Sin(angle) * 12.8f;
            CreatePrimitive(root, PrimitiveType.Cylinder, "FloodlightMast", new Vector3(x, 5.0f, z), new Vector3(0.12f, 9.8f, 0.12f), _metal);
            var yRot = -angle * Mathf.Rad2Deg;
            for (var lamp = 0; lamp < 3; lamp++)
            {
                var offset = new Vector3((lamp - 1) * 0.42f, 9.8f, 0f);
                CreatePrimitive(root, PrimitiveType.Cube, "FloodlightHead", new Vector3(x, 0f, z) + offset, new Vector3(0.34f, 0.22f, 0.16f), _white, Quaternion.Euler(18f, yRot, 0f));
            }
            CreatePointLight(root, "FloodlightGlow", new Vector3(x * 0.94f, 9.2f, z * 0.94f), new Color(0.78f, 0.90f, 1f), 1.55f, 17f);
        }
    }

    /// <summary>
    /// The results boards. A stadium's main board stands above the stand behind
    /// one end of the track, with a smaller repeater at the other end — not, as
    /// the old coordinates had it, 13 m from the centre spot on the infield.
    /// </summary>
    private static void CreateScoreboards(Transform root, string focusEvent)
    {
        float endZ = TrackGeometry.StraightLength * 0.5f + TrackGeometry.OuterEdgeRadius + 12f;
        float mainZ = TrackGeometry.WorldOriginZ - endZ;
        float backZ = TrackGeometry.WorldOriginZ + endZ;
        float x = TrackGeometry.WorldOriginX;

        CreatePrimitive(root, PrimitiveType.Cube, "MainScoreboardFrame", new Vector3(x, 20.5f, mainZ), new Vector3(26f, 9.5f, 0.9f), _dark);
        CreatePrimitive(root, PrimitiveType.Cube, "MainScoreboardScreen", new Vector3(x, 20.5f, mainZ + 0.5f), new Vector3(24.2f, 8.1f, 0.12f), _seatDark);
        CreatePrimitive(root, PrimitiveType.Cube, "ScoreboardEventStripe", new Vector3(x, 15.6f, mainZ + 0.6f), new Vector3(Mathf.Min(16f, EventStripeWidth(focusEvent) * 5f), 0.5f, 0.08f), _gold);

        CreatePrimitive(root, PrimitiveType.Cube, "BackScoreboardFrame", new Vector3(x, 18f, backZ), new Vector3(16.5f, 6.2f, 0.8f), _dark);
        CreatePrimitive(root, PrimitiveType.Cube, "BackScoreboardScreen", new Vector3(x, 18f, backZ - 0.45f), new Vector3(14.8f, 4.9f, 0.12f), _seatDark);
        CreatePrimitive(root, PrimitiveType.Cube, "BackScoreboardHeaderBar", new Vector3(x, 20.2f, backZ - 0.52f), new Vector3(14.6f, 0.45f, 0.08f), _cyan);
    }

    private static void SpawnArchitecturalStadiumProps(Transform root)
    {
        var towerPrefab = Resources.Load<GameObject>("Models/StadiumArch/MOD_Stadium_Floodlight_Tower");
        if (towerPrefab != null)
        {
            float cx = TrackGeometry.WorldOriginX;
            float cz = TrackGeometry.WorldOriginZ;
            Vector3[] towerPositions = {
                new Vector3(cx - 88f, 0f, cz - 130f),
                new Vector3(cx + 88f, 0f, cz - 130f),
                new Vector3(cx - 88f, 0f, cz + 130f),
                new Vector3(cx + 88f, 0f, cz + 130f),
            };
            for (int i = 0; i < towerPositions.Length; i++)
            {
                var inst = Object.Instantiate(towerPrefab, root);
                inst.name = $"ArchFloodlightTower_{i}";
                inst.transform.position = towerPositions[i];
                inst.transform.LookAt(new Vector3(cx, 0f, cz));
                inst.transform.localScale = Vector3.one * 2.0f;
                foreach (var r in inst.GetComponentsInChildren<Renderer>(true))
                {
                    var mats = r.sharedMaterials;
                    for (int m = 0; m < mats.Length; m++)
                    {
                        string mn = mats[m] != null ? mats[m].name : "";
                        if (mn.Contains("Emissive")) mats[m] = _white;
                        else if (mn.Contains("Concrete") || mn.Contains("Base")) mats[m] = _concrete;
                        else mats[m] = _metal;
                    }
                    r.sharedMaterials = mats;
                }
            }
        }
    }

    private static void CreateProgressiveStadiumDecor(Transform root)
    {
        var state = WorldGameStateStore.Load();
        if (state.stadiumTier >= 2)
        {
            for (var i = 0; i < 10; i++)
            {
                var angle = i / 10f * Mathf.PI * 2f;
                CreatePrimitive(root, PrimitiveType.Cube, "NationalTierRibbon", new Vector3(Mathf.Cos(angle) * 14.8f, 6.65f, Mathf.Sin(angle) * 10.8f), new Vector3(2.0f, 0.18f, 0.12f), _gold, Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f));
            }
        }
        if (state.stadiumTier >= 3)
        {
            for (var i = 0; i < 12; i++)
            {
                var angle = i / 12f * Mathf.PI * 2f;
                CreatePointLight(root, "WorldTierLightHalo", new Vector3(Mathf.Cos(angle) * 12.6f, 7.7f, Mathf.Sin(angle) * 9.2f), new Color(0.20f, 0.85f, 1f), 1.2f, 8.0f);
            }
        }
        for (var i = 0; i < state.sponsorLevel; i++)
        {
            CreatePrimitive(root, PrimitiveType.Cube, "SponsorFinishBanner", new Vector3(-3.2f + i * 3.2f, 2.45f, 9.25f), new Vector3(2.55f, 0.62f, 0.10f), i % 2 == 0 ? _cyan : _blue);
        }

        if (state.sponsorLevel >= 1)
        {
            for (var i = 0; i < 6; i++)
            {
                var z = -10.2f + i * 3.4f;
                CreatePrimitive(root, PrimitiveType.Cube, "SponsorRibbonLeft", new Vector3(-10.7f, 1.45f, z), new Vector3(0.12f, 1.45f, 1.08f), i % 2 == 0 ? _cyan : _gold);
                CreatePrimitive(root, PrimitiveType.Cube, "SponsorRibbonRight", new Vector3(10.7f, 1.45f, z), new Vector3(0.12f, 1.45f, 1.08f), i % 2 == 0 ? _blue : _red);
            }
        }
    }

    private static void CreateSplitBeaconRail(Transform root)
    {
        for (var i = 1; i <= 4; i++)
        {
            var z = -8.5f + i * 4.25f;
            // Realistic split-timing posts: a slim metal post with a small white
            // photocell/marker box on top — not a bobbing neon orb.
            CreatePrimitive(root, PrimitiveType.Cylinder, "SplitBeaconPost", new Vector3(-4.6f, 0.78f, z), new Vector3(0.06f, 1.56f, 0.06f), _metal);
            CreatePrimitive(root, PrimitiveType.Cube, "SplitMarkerBox", new Vector3(-4.6f, 1.62f, z), new Vector3(0.16f, 0.14f, 0.12f), _white);
            CreatePrimitive(root, PrimitiveType.Cube, "SplitBeaconStripe", new Vector3(-4.30f, 1.62f, z), new Vector3(0.40f, 0.06f, 0.08f), _white);
        }
    }

    private static void CreateWeatherDetails(Transform root, bool stadium)
    {
        var state = WorldGameStateStore.Load();
        switch (state.currentWeather)
        {
            case "rain":
                for (var i = 0; i < (stadium ? 36 : 20); i++)
                {
                    var x = -14f + i % 12 * 2.6f;
                    var z = (stadium ? -8f : -25f) + i / 12 * 5.0f;
                    CreatePrimitive(root, PrimitiveType.Cube, "RainStreak", new Vector3(x, 5.2f + Mathf.Sin(i) * 0.8f, z), new Vector3(0.025f, 0.85f, 0.025f), _glass, Quaternion.Euler(16f, 0f, -8f));
                }
                break;
            case "cold":
                for (var i = 0; i < (stadium ? 10 : 7); i++)
                {
                    var puff = CreatePrimitive(root, PrimitiveType.Sphere, "ColdBreathPuff", new Vector3(-3f + i * 0.7f, 1.8f + Mathf.Sin(i) * 0.2f, stadium ? -6.3f : -28.0f), new Vector3(0.18f, 0.10f, 0.18f), _glass);
                    var motion = puff.AddComponent<WorldRuntimeMotion>();
                    motion.axis = Vector3.up;
                    motion.amplitude = 0.25f;
                    motion.speed = 0.35f + i * 0.03f;
                }
                break;
            case "hot":
                for (var i = 0; i < (stadium ? 8 : 5); i++)
                {
                    var shimmer = CreatePrimitive(root, PrimitiveType.Cube, "HeatShimmerPanel", new Vector3(-6f + i * 1.7f, 0.72f, stadium ? -1.0f + Mathf.Sin(i) * 3f : -17f + i * 1.2f), new Vector3(0.08f, 1.1f, 1.4f), _glass);
                    var motion = shimmer.AddComponent<WorldRuntimeMotion>();
                    motion.axis = Vector3.right;
                    motion.amplitude = 0.08f;
                    motion.speed = 0.6f + i * 0.04f;
                }
                CreateHeatHazeParticles(root, stadium);
                break;
        }
    }

    private static float EventStripeWidth(string focusEvent)
    {
        if (string.IsNullOrEmpty(focusEvent))
        {
            return 2.8f;
        }

        return Mathf.Clamp(1.6f + focusEvent.Length * 0.16f, 2.2f, 5.5f);
    }

    private static void CreateBaselineAthletePair(Transform root)
    {
        var state = WorldGameStateStore.Load();
        var male = new GameObject("BaselineMaleAthlete").transform;
        male.SetParent(root, false);
        male.localPosition = new Vector3(-1.15f, 0.22f, -7.45f);
        male.localScale = new Vector3(1.05f, 1.05f, 1.05f);
        var primaryState = new WorldGameState
        {
            runnerGender = string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase) ? "male" : state.runnerGender,
            runnerKitKey = state.runnerKitKey,
            runnerKitColorValue = state.runnerKitColorValue,
            runnerBodyType = state.runnerBodyType,
            runnerSkinToneIndex = state.runnerSkinToneIndex,
            runnerHairStyle = string.Equals(state.runnerGender, "female", StringComparison.OrdinalIgnoreCase) ? "short" : state.runnerHairStyle,
            runnerHairColorValue = state.runnerHairColorValue,
            runnerSpikeColorValue = state.runnerSpikeColorValue,
            runnerBibNumber = state.runnerBibNumber,
            runnerHeightScale = Mathf.Max(0.94f, state.runnerHeightScale),
        };
        // The wardrobe has to be chosen BEFORE the rig is built — the garment
        // meshes are attached during Build, and ApplyAthleteAppearance afterwards
        // only recolours what is already there. Without this the two display
        // athletes stand on the infield with no kit on.
        RunCyra.Athlete.AthleteRigBuilder.ApplyStateAppearance(primaryState);
        EnsureRunner(root, male);
        ApplyAthleteAppearance(male, primaryState);

        var female = new GameObject("BaselineFemaleAthlete").transform;
        female.SetParent(root, false);
        female.localPosition = new Vector3(1.15f, 0.20f, -7.55f);
        female.localScale = new Vector3(0.96f, 1.0f, 0.96f);
        var alternateState = BuildAlternateAppearanceState(primaryState);
        RunCyra.Athlete.AthleteRigBuilder.ApplyStateAppearance(alternateState);
        EnsureRunner(root, female);
        ApplyAthleteAppearance(female, alternateState);
    }

    private static void TintAthlete(Transform athlete, Material kit, bool longHair)
    {
        foreach (var renderer in athlete.GetComponentsInChildren<Renderer>())
        {
            if (renderer.name.Contains("Torso") || renderer.name.Contains("Arm"))
            {
                renderer.sharedMaterial = kit;
            }
        }

        var hair = RunCyra.Athlete.AthleteRigBuilder.FindDeep(athlete, "Hair");
        if (hair != null && longHair)
        {
             hair.localScale = new Vector3(0.42f, 0.30f, 0.40f);
             hair.localPosition = new Vector3(0f, 0.36f, 0.10f);
        }
    }

    private static void ApplyBodyShape(Transform athlete, float heightScale, bool isFemale, string bodyType)
    {
        athlete.localScale = new Vector3(heightScale, heightScale, heightScale);

        var shoulderWidth = isFemale ? 0.92f : 1.04f;
        var hipWidth = isFemale ? 1.06f : 0.96f;
        var torsoHeight = bodyType switch
        {
            "sprinter"        => 1.06f,
            "hurdler"         => 0.98f,
            "middle_distance" => 1.02f,
            _ => 1.0f,
        };
        var legMass = bodyType switch
        {
            "sprinter"        => 1.08f,
            "hurdler"         => 0.95f,
            "middle_distance" => 0.98f,
            _ => 1.02f,
        };
        var calfMass = bodyType == "sprinter" ? 1.06f : bodyType == "hurdler" ? 0.94f : 1.0f;

        ScaleLocal(athlete, "Torso", shoulderWidth, torsoHeight, 1f);
        ScaleLocal(athlete, "TorsoUpper", shoulderWidth, torsoHeight, 1f);
        ScaleLocal(athlete, "TorsoCore", Mathf.Lerp(1f, hipWidth, 0.5f), 1f, 1f);
        ScaleLocal(athlete, "ChestPanel", shoulderWidth, torsoHeight, 1f);
        ScaleLocal(athlete, "RaceBib", shoulderWidth * 0.94f, torsoHeight * 0.92f, 1f);
        ScaleLocal(athlete, "LeftShoulder", shoulderWidth, shoulderWidth, shoulderWidth);
        ScaleLocal(athlete, "RightShoulder", shoulderWidth, shoulderWidth, shoulderWidth);
        ScaleLocal(athlete, "Hips", hipWidth, 1f, hipWidth);
        ScaleLocal(athlete, "HipsVolume", hipWidth, 1f, hipWidth);
        ScaleLocal(athlete, "WaistBand", hipWidth, 1f, hipWidth);
        ScaleLocal(athlete, "LeftShortLeg", legMass, 1f, legMass);
        ScaleLocal(athlete, "RightShortLeg", legMass, 1f, legMass);
        ScaleLocal(athlete, "LeftLeg", legMass, 1f, legMass);
        ScaleLocal(athlete, "RightLeg", legMass, 1f, legMass);
        ScaleLocal(athlete, "LeftQuad", legMass, 1f, legMass);
        ScaleLocal(athlete, "RightQuad", legMass, 1f, legMass);
        ScaleLocal(athlete, "LeftShin", calfMass, 1f, calfMass);
        ScaleLocal(athlete, "RightShin", calfMass, 1f, calfMass);
        ScaleLocal(athlete, "LeftCalf", calfMass, 1f, calfMass);
        ScaleLocal(athlete, "RightCalf", calfMass, 1f, calfMass);
        ScaleLocal(athlete, "Head", isFemale ? 0.97f : 1f, isFemale ? 0.97f : 1f, isFemale ? 0.97f : 1f);
    }

    private static void ApplyPartColors(Transform athlete, Material runtimeKitMaterial, Color kitColor, Color skinColor, Color hairColor, Color spikeColor)
    {
        foreach (var renderer in athlete.GetComponentsInChildren<Renderer>(true))
        {
            if (renderer == null)
            {
                continue;
            }

            if (renderer is SkinnedMeshRenderer smr)
            {
                // Authored base-body pieces (skin, hair cards, eye stack) carry their
                // own materials — never recolor them by name heuristics (that painted
                // skin-toned irises and flat hair caps).
                if (smr.name.StartsWith("Athlete_") || smr.name.StartsWith("Simple"))
                {
                    continue;
                }
                if (smr.sharedMaterial != null && (smr.sharedMaterial.name.Contains("Meshy")
                    || (smr.sharedMaterial.HasProperty("_BaseMap") && smr.sharedMaterial.GetTexture("_BaseMap") != null)
                    || (smr.sharedMaterial.HasProperty("_MainTex") && smr.sharedMaterial.GetTexture("_MainTex") != null)))
                {
                    continue;
                }

                if (smr.sharedMaterials != null && smr.sharedMaterials.Length > 1)
                {
                    var mats = smr.sharedMaterials;
                    var newMats = new Material[mats.Length];
                    for (int m = 0; m < mats.Length; m++)
                    {
                        var cur = mats[m];
                        string mName = cur != null ? cur.name.ToLowerInvariant() : "";
                        if (mName.Contains("kit") || mName.Contains("jersey"))
                        {
                            newMats[m] = runtimeKitMaterial ?? GetPartMaterial(kitColor, false);
                        }
                        else if (mName.Contains("short"))
                        {
                            newMats[m] = GetPartMaterial(new Color(0.08f, 0.09f, 0.12f, 1f), false);
                        }
                        else if (mName.Contains("shoe") || mName.Contains("spike"))
                        {
                            newMats[m] = GetPartMaterial(spikeColor, true);
                        }
                        else
                        {
                            newMats[m] = GetSkinMaterial(skinColor);
                        }
                    }
                    smr.sharedMaterials = newMats;
                    continue;
                }
            }

            var color = ResolvePartColor(renderer.name, kitColor, skinColor, hairColor, spikeColor);
            if (runtimeKitMaterial != null && IsKitPart(renderer.name))
            {
                renderer.sharedMaterial = runtimeKitMaterial;
                continue;
            }

            if (IsSkinPart(renderer.name))
            {
                renderer.sharedMaterial = GetSkinMaterial(skinColor);
            }
            else
            {
                var isSpike = renderer.name.Contains("SpikePlate") || renderer.name.Contains("ToeSpike");
                renderer.sharedMaterial = GetPartMaterial(color, isSpike);
            }
        }
    }

    private static readonly Dictionary<Color, Material> _skinColorMaterials = new Dictionary<Color, Material>();

    private static bool IsSkinPart(string partName)
    {
        if (IsKitPart(partName)) return false;
        if (partName.Contains("Hair")) return false;
        if (partName.Contains("Shoe") || partName.Contains("Spike")) return false;
        if (partName.Contains("RaceBib") || partName.Contains("WaistBand") || partName.Contains("Wristband")) return false;
        if (partName.Contains("BibNumberBar") || partName.Contains("Mouth") || partName.Contains("Eye")) return false;
        if (partName.Contains("Metal")) return false;
        return true;
    }

    private static Material GetSkinMaterial(Color skinColor)
    {
        if (!_skinColorMaterials.TryGetValue(skinColor, out var material) || material == null)
        {
            Color shadowColor = new Color(skinColor.r * 0.88f, skinColor.g * 0.6f, skinColor.b * 0.62f, 1f);

            var bases = new Color[]
            {
                new Color(0.96f, 0.82f, 0.72f),
                new Color(0.90f, 0.74f, 0.60f),
                new Color(0.82f, 0.63f, 0.48f),
                new Color(0.72f, 0.52f, 0.36f),
                new Color(0.55f, 0.37f, 0.24f),
                new Color(0.35f, 0.22f, 0.14f),
                new Color(0.22f, 0.13f, 0.08f),
                new Color(0.78f, 0.55f, 0.40f),
                new Color(0.95f, 0.82f, 0.70f),
                new Color(0.80f, 0.62f, 0.48f),
                new Color(0.62f, 0.45f, 0.32f),
                new Color(0.45f, 0.31f, 0.22f),
                new Color(0.28f, 0.20f, 0.14f),
            };
            var shadows = new Color[]
            {
                new Color(0.82f, 0.60f, 0.52f),
                new Color(0.76f, 0.50f, 0.40f),
                new Color(0.72f, 0.38f, 0.30f),
                new Color(0.58f, 0.30f, 0.22f),
                new Color(0.42f, 0.22f, 0.16f),
                new Color(0.28f, 0.14f, 0.10f),
                new Color(0.18f, 0.09f, 0.06f),
                new Color(0.62f, 0.36f, 0.28f),
                new Color(0.82f, 0.60f, 0.52f),
                new Color(0.72f, 0.38f, 0.30f),
                new Color(0.58f, 0.30f, 0.22f),
                new Color(0.42f, 0.22f, 0.16f),
                new Color(0.28f, 0.14f, 0.10f),
            };

            for (int i = 0; i < bases.Length; i++)
            {
                if (Vector4.Distance(skinColor, bases[i]) < 0.05f)
                {
                    shadowColor = shadows[i];
                    break;
                }
            }

            material = RealisticMaterialLibrary.AthleteSkin(skinColor, shadowColor);
            _skinColorMaterials[skinColor] = material;
        }
        return material;
    }

    // One shared material per distinct part colour — athletes are ~55 renderers
    // each, so per-renderer material instantiation would create hundreds of
    // unique materials and break SRP batching on mobile.
    private static readonly Dictionary<(Color color, bool spike), Material> _partColorMaterials = new Dictionary<(Color, bool), Material>();

    private static Material GetPartMaterial(Color color, bool metallicSpike)
    {
        if (!_partColorMaterials.TryGetValue((color, metallicSpike), out var material) || material == null)
        {
            material = MakeMaterial(
                $"AthletePart_{ColorUtility.ToHtmlStringRGBA(color)}{(metallicSpike ? "_spike" : string.Empty)}",
                color,
                metallicSpike ? 0.38f : 0f,
                metallicSpike ? 0.56f : 0.40f);
            _partColorMaterials[(color, metallicSpike)] = material;
        }
        return material;
    }

    private static void ApplyHairStyle(Transform athlete, string hairStyle, bool isFemale, Color accentColor)
    {
        // Hair pieces live under the head bone of the skeletal rig, so all
        // positions below are in head-local space (front = −Z, back = +Z).
        var hair = FindDeep(athlete, "Hair");
        var hairBack = FindDeep(athlete, "HairBack");
        var ponytail = FindDeep(athlete, "Ponytail");
        var hairBand = FindDeep(athlete, "HairBand");
        if (hair == null || hairBack == null || ponytail == null || hairBand == null)
        {
            return;
        }

        hairBack.gameObject.SetActive(true);
        ponytail.gameObject.SetActive(false);
        hairBand.gameObject.SetActive(false);

        switch (hairStyle)
        {
            case "buzz":
                hair.localScale = new Vector3(0.30f, 0.08f, 0.28f);
                hair.localPosition = new Vector3(0f, 0.37f, 0.01f);
                hairBack.gameObject.SetActive(false);
                break;
            case "curl":
                hair.localScale = new Vector3(0.38f, 0.26f, 0.36f);
                hair.localPosition = new Vector3(0f, 0.38f, 0.03f);
                hairBack.localScale = new Vector3(0.26f, 0.30f, 0.18f);
                break;
            case "ponytail":
                hair.localScale = new Vector3(0.34f, 0.18f, 0.32f);
                hair.localPosition = new Vector3(0f, 0.38f, 0.04f);
                hairBack.localScale = new Vector3(0.20f, 0.16f, 0.10f);
                hairBack.localPosition = new Vector3(0f, 0.22f, 0.13f);
                ponytail.gameObject.SetActive(true);
                ponytail.localScale = new Vector3(0.05f, isFemale ? 0.34f : 0.24f, 0.05f);
                ponytail.localPosition = new Vector3(0f, 0f, 0.19f);
                hairBand.gameObject.SetActive(true);
                var hbRend = hairBand.GetComponent<Renderer>();
                if (hbRend != null) hbRend.sharedMaterial = GetPartMaterial(accentColor, false);
                break;
            case "braid":
                hair.localScale = new Vector3(0.34f, 0.18f, 0.32f);
                hair.localPosition = new Vector3(0f, 0.38f, 0.04f);
                hairBack.localScale = new Vector3(0.20f, 0.16f, 0.10f);
                hairBack.localPosition = new Vector3(0f, 0.22f, 0.13f);
                ponytail.gameObject.SetActive(true);
                ponytail.localScale = new Vector3(0.04f, 0.42f, 0.04f);
                ponytail.localPosition = new Vector3(0f, -0.05f, 0.18f);
                hairBand.gameObject.SetActive(true);
                var hbRend2 = hairBand.GetComponent<Renderer>();
                if (hbRend2 != null) hbRend2.sharedMaterial = GetPartMaterial(accentColor, false);
                break;
            default:
                hair.localScale = new Vector3(isFemale ? 0.36f : 0.34f, isFemale ? 0.20f : 0.16f, 0.33f);
                hair.localPosition = new Vector3(0f, 0.40f, 0.03f);
                hairBack.localScale = new Vector3(0.20f, 0.20f, 0.12f);
                break;
        }
    }

    private static void ApplyBibStyle(Transform athlete, int bibNumber)
    {
        // Bib bars hang off the torso bone of the skeletal rig (front = −Z).
        var a = FindDeep(athlete, "BibNumberBarA");
        var b = FindDeep(athlete, "BibNumberBarB");
        if (a == null || b == null)
        {
            return;
        }

        var hundreds = (bibNumber / 100) % 10;
        var tens = (bibNumber / 10) % 10;
        var ones = bibNumber % 10;
        a.localScale = new Vector3(0.018f + hundreds * 0.003f, 0.09f + tens * 0.005f, 0.012f);
        b.localScale = new Vector3(0.018f + ones * 0.003f, 0.09f + hundreds * 0.004f, 0.012f);
        a.localPosition = new Vector3(0.06f, 0.49f, -0.20f);
        b.localPosition = new Vector3(-0.05f, 0.49f, -0.20f);
    }

    private static bool IsKitPart(string partName)
    {
        return partName.Contains("Torso") ||
               partName.Contains("ChestPanel") ||
               partName.Contains("Shoulder") ||
               partName.Contains("ShortLeg") ||
               partName.Contains("Hips") ||
               partName.Contains("KitStripe");
    }

    private static Color ResolvePartColor(string partName, Color kitColor, Color skinColor, Color hairColor, Color spikeColor)
    {
        if (IsKitPart(partName))
        {
            return kitColor;
        }
        if (partName.Contains("Hair"))
        {
            return hairColor;
        }
        if (partName.Contains("Shoe") || partName.Contains("Spike"))
        {
            return spikeColor;
        }
        if (partName.Contains("RaceBib") || partName.Contains("WaistBand") || partName.Contains("Wristband"))
        {
            return new Color(0.96f, 0.97f, 0.99f, 1f);
        }
        if (partName.Contains("BibNumberBar") || partName.Contains("Mouth") || partName.Contains("Eye"))
        {
            return new Color(0.08f, 0.08f, 0.09f, 1f);
        }
        if (partName.Contains("Metal"))
        {
            return new Color(0.72f, 0.74f, 0.78f, 1f);
        }

        return skinColor;
    }

    private static Transform FindDeep(Transform parent, string childName)
    {
        return RunCyra.Athlete.AthleteRigBuilder.FindDeep(parent, childName);
    }

    private static void ScaleLocal(Transform parent, string childName, float x, float y, float z)
    {
        var child = FindDeep(parent, childName);
        if (child != null)
        {
            var marker = child.GetComponent<WorldAppearanceScaleMarker>();
            if (marker == null)
            {
                marker = child.gameObject.AddComponent<WorldAppearanceScaleMarker>();
                marker.baseScale = child.localScale;
            }

            child.localScale = new Vector3(marker.baseScale.x * x, marker.baseScale.y * y, marker.baseScale.z * z);
        }
    }

    private static Color ResolveSkinTone(int index)
    {
        return index switch
        {
            0 => new Color(0.95f, 0.82f, 0.70f, 1f),
            1 => new Color(0.80f, 0.62f, 0.48f, 1f),
            2 => new Color(0.62f, 0.45f, 0.32f, 1f),
            3 => new Color(0.45f, 0.31f, 0.22f, 1f),
            _ => new Color(0.28f, 0.20f, 0.14f, 1f),
        };
    }

    private static Color IntToColor(int argb, Color fallback)
    {
        if (argb == 0)
        {
            return fallback;
        }

        var a = ((argb >> 24) & 0xFF) / 255f;
        var r = ((argb >> 16) & 0xFF) / 255f;
        var g = ((argb >> 8) & 0xFF) / 255f;
        var b = (argb & 0xFF) / 255f;
        return new Color(r, g, b, a <= 0f ? 1f : a);
    }

    private static Color ResolveAccentColor(Material material)
    {
        if (material == null)
        {
            return new Color(0.20f, 0.84f, 1f, 1f);
        }

        if (material.HasProperty("_Color"))
        {
            return material.color;
        }
        if (material.HasProperty("_BaseColor"))
        {
            return material.GetColor("_BaseColor");
        }
        if (material.HasProperty("_SteelColor"))
        {
            return material.GetColor("_SteelColor");
        }
        if (material.HasProperty("_ConcreteColor"))
        {
            return material.GetColor("_ConcreteColor");
        }
        if (material.HasProperty("_PaintColor"))
        {
            return material.GetColor("_PaintColor");
        }

        return new Color(0.20f, 0.84f, 1f, 1f);
    }

    private static bool IsHurdleEvent(string eventName)
    {
        if (string.IsNullOrEmpty(eventName)) return false;
        var lower = eventName.ToLowerInvariant();
        // Canonical full names ("110m Hurdles", "400m Hurdles", etc.) and legacy abbreviated keys
        return lower.Contains("hurdle") || lower == "110h" || lower == "100h"
               || lower == "400h" || lower == "300h";
    }

    private static bool IsJumpEvent(string eventName)
    {
        if (string.IsNullOrEmpty(eventName)) return false;
        var lower = eventName.ToLowerInvariant();
        return lower.Contains("jump") || lower == "lj" || lower == "tj";
    }

    private static void CreateDisciplineProps(Transform root, string focusEvent, bool isFemale = false)
    {
        var eventName = string.IsNullOrEmpty(focusEvent) ? "100m" : focusEvent;
        var state = WorldGameStateStore.Load();

        if (IsHurdleEvent(eventName))
        {
            // WA-regulation hurdle heights (top of crossbar):
            //   110m Hurdles (men)  : 1.067 m   (42 in)
            //   100m Hurdles (women): 0.838 m   (33 in)
            //   400m Hurdles (men)  : 0.914 m   (36 in)
            //   400m Hurdles (women): 0.762 m   (30 in)
            var evLower = eventName.ToLowerInvariant();
            // 400mH and 300mH share the same hurdle heights per WA rules.
            // 110mH / 100mH use taller hurdles.
            bool is400hOr300h = evLower.Contains("400") || evLower.Contains("300");
            float hurdleTopHeight;
            if (is400hOr300h)
                // 400m / 300m hurdles: men 0.914 m (36 in), women 0.762 m (30 in)
                hurdleTopHeight = isFemale ? 0.762f : 0.914f;
            else
                // 110m hurdles (men) / 100m hurdles (women)
                hurdleTopHeight = isFemale ? 0.838f : 1.067f;

            // bar centre = top - half-thickness (bar is 0.08 m thick)
            float barCenterY  = hurdleTopHeight - 0.04f;
            float legHeight   = barCenterY;             // legs span 0 → bar centre
            float legCenterY  = legHeight * 0.5f;

            string hurdlesModel = "";
            if (state != null && state.inventory != null)
            {
                foreach (var entry in state.inventory)
                {
                    if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                    {
                        string equippedId = entry.itemId.Substring("item_equipped_".Length);
                        if (equippedId == "hurdles_02" || equippedId == "hurdles_neon") hurdlesModel = "Hurdle_Neon";
                        else if (equippedId == "hurdles_steam") hurdlesModel = "Hurdle_Steam";
                        else if (equippedId == "hurdles_03" || equippedId == "hurdles_gold") hurdlesModel = "Hurdle_Gold";
                        else if (equippedId == "hurdles_dragon") hurdlesModel = "Hurdle_Dragon";
                        else if (equippedId == "hurdles_valkyrie") hurdlesModel = "Hurdle_Valkyrie";
                        else if (equippedId == "hurdles_solar") hurdlesModel = "Hurdle_Solar";
                        else if (equippedId == "hurdles_void") hurdlesModel = "Hurdle_Void";
                        else if (equippedId == "hurdles_emerald") hurdlesModel = "Hurdle_Emerald";
                    }
                }
            }

            GameObject customHurdlePrefab = null;
            if (!string.IsNullOrEmpty(hurdlesModel))
            {
                customHurdlePrefab = Resources.Load<GameObject>("Models/" + hurdlesModel);
            }

            for (var i = 0; i < 7; i++)
            {
                var z = -5.5f + i * 2.1f;
                for (var lane = -2; lane <= 2; lane++)
                {
                    var x = lane * 0.95f;
                    GameObject hurdleInst;
                    if (customHurdlePrefab != null)
                    {
                        hurdleInst = UnityEngine.Object.Instantiate(customHurdlePrefab, root, false);
                        hurdleInst.name = $"CustomHurdle_i{i}_Lane{lane}";
                        hurdleInst.transform.localPosition = new Vector3(x, 0f, z);
                        hurdleInst.transform.localRotation = Quaternion.identity;
                        hurdleInst.transform.localScale = Vector3.one;
                        if (hurdleInst.transform.childCount > 0 && hurdleInst.transform.GetChild(0).name != "CustomHurdleModel")
                        {
                            hurdleInst.transform.GetChild(0).name = "CustomHurdleModel";
                        }
                    }
                    else
                    {
                        hurdleInst = new GameObject($"ProceduralHurdle_i{i}_Lane{lane}");
                        hurdleInst.transform.SetParent(root, false);
                        hurdleInst.transform.localPosition = new Vector3(x, 0f, z);
                        hurdleInst.transform.localRotation = Quaternion.identity;

                        var barColor = i % 2 == 0 ? _white : _cyan;
                        CreatePrimitive(hurdleInst.transform, PrimitiveType.Cube, "HurdleBar",   new Vector3(0f, barCenterY, 0f), new Vector3(0.90f, 0.08f, 0.08f), barColor);
                        CreatePrimitive(hurdleInst.transform, PrimitiveType.Cube, "HurdleLeft",  new Vector3(-0.42f, legCenterY, 0f), new Vector3(0.06f, legHeight, 0.06f), _metal);
                        CreatePrimitive(hurdleInst.transform, PrimitiveType.Cube, "HurdleRight", new Vector3(0.42f, legCenterY, 0f), new Vector3(0.06f, legHeight, 0.06f), _metal);
                    }
                    hurdleInst.AddComponent<RunCyra.Track.HurdleCollisionSolver>();
                }
            }
            return;
        }

        if (IsJumpEvent(eventName))
        {
            string evNJ = eventName.ToUpperInvariant();
            bool isTJ   = evNJ == "TJ" || evNJ.Contains("TRIPLE");

            if (isTJ)
            {
                // Triple Jump: longer runway, 3 takeoff board markers (hop / step / jump), larger pit
                CreatePrimitive(root, PrimitiveType.Cube, "TJRunway",       new Vector3(-5.8f, 0.075f, 0.0f),  new Vector3(2.1f, 0.05f, 22f),  _track);
                CreatePrimitive(root, PrimitiveType.Cube, "TJSandPit",      new Vector3(-5.8f, 0.10f,  10.2f), new Vector3(3.8f, 0.12f, 4.5f), _sand);
                // Board at hop takeoff (~7m from end of runway)
                CreatePrimitive(root, PrimitiveType.Cube, "TJBoardHop",     new Vector3(-5.8f, 0.16f,  4.8f),  new Vector3(2.0f, 0.05f, 0.18f), _white);
                // Plasticine (foul indicator) strip behind board
                CreatePrimitive(root, PrimitiveType.Cube, "TJFoulStrip",    new Vector3(-5.8f, 0.16f,  4.62f), new Vector3(2.0f, 0.02f, 0.08f), _red);
                // Distance markers every 2m from pit edge
                for (int dm = 0; dm < 5; dm++)
                {
                    float mz = 10.2f - 4.5f * 0.5f - dm * 1.0f;
                    CreatePrimitive(root, PrimitiveType.Cube, $"TJDistMark_{dm}",
                        new Vector3(-7.8f, 0.10f, mz), new Vector3(0.04f, 0.04f, 1.8f), _gold);
                }
            }
            else
            {
                // Long Jump: standard setup
                CreatePrimitive(root, PrimitiveType.Cube, "JumpRunway",    new Vector3(-5.8f, 0.075f, 1.4f), new Vector3(2.1f, 0.05f, 17f),  _track);
                CreatePrimitive(root, PrimitiveType.Cube, "SandPit",       new Vector3(-5.8f, 0.10f,  8.6f), new Vector3(3.8f, 0.12f, 4.0f), _sand);
                CreatePrimitive(root, PrimitiveType.Cube, "TakeoffBoard",  new Vector3(-5.8f, 0.16f,  5.9f), new Vector3(2.0f, 0.05f, 0.18f), _white);
                // Plasticine foul strip
                CreatePrimitive(root, PrimitiveType.Cube, "FoulStrip",     new Vector3(-5.8f, 0.16f,  5.72f), new Vector3(2.0f, 0.02f, 0.08f), _red);
            }
            return;
        }

        if (eventName.Contains("Vault"))
        {
            CreatePrimitive(root, PrimitiveType.Cube, "VaultRunway", new Vector3(-5.8f, 0.075f, 1.2f), new Vector3(2.0f, 0.05f, 18f), _track);
            CreatePrimitive(root, PrimitiveType.Cube, "VaultMat", new Vector3(-5.8f, 0.34f, 8.7f), new Vector3(4.2f, 0.55f, 3.2f), _blue);
            CreatePrimitive(root, PrimitiveType.Cylinder, "VaultPole", new Vector3(-5.1f, 2.3f, 4.2f), new Vector3(0.04f, 5.5f, 0.04f), _white, Quaternion.Euler(24f, 0f, 12f));
            return;
        }

        if (eventName.Contains("Shot") || eventName.Contains("Discus") || eventName.Contains("Hammer") || eventName.Contains("Javelin"))
        {
            CreatePrimitive(root, PrimitiveType.Cylinder, "ThrowCircle", new Vector3(5.7f, 0.09f, 1.8f), new Vector3(1.8f, 0.08f, 1.8f), _concrete);
            CreatePrimitive(root, PrimitiveType.Cube, "ThrowSectorLeft", new Vector3(3.9f, 0.1f, 6.2f), new Vector3(0.05f, 0.05f, 8.0f), _white, Quaternion.Euler(0f, -22f, 0f));
            CreatePrimitive(root, PrimitiveType.Cube, "ThrowSectorRight", new Vector3(7.5f, 0.1f, 6.2f), new Vector3(0.05f, 0.05f, 8.0f), _white, Quaternion.Euler(0f, 22f, 0f));
            
            string implementModel = "";
            bool isJavelin = eventName.Contains("Javelin");
            bool isDiscus = eventName.Contains("Discus");
            bool isShot = eventName.Contains("Shot");

            if (state != null && state.inventory != null)
            {
                foreach (var entry in state.inventory)
                {
                    if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                    {
                        string equippedId = entry.itemId.Substring("item_equipped_".Length);
                        if (isJavelin)
                        {
                            if (equippedId == "javelin_neon") implementModel = "Javelin_Neon";
                            else if (equippedId == "javelin_steam") implementModel = "Javelin_Steam";
                            else if (equippedId == "javelin_gold") implementModel = "Javelin_Gold";
                        }
                        else if (isDiscus)
                        {
                            if (equippedId == "discus_neon") implementModel = "Discus_Neon";
                            else if (equippedId == "discus_steam") implementModel = "Discus_Steam";
                            else if (equippedId == "discus_gold") implementModel = "Discus_Gold";
                        }
                        else if (isShot)
                        {
                            if (equippedId == "shot_neon") implementModel = "ShotPut_Neon";
                            else if (equippedId == "shot_steam") implementModel = "ShotPut_Steam";
                            else if (equippedId == "shot_gold") implementModel = "ShotPut_Gold";
                        }
                    }
                }
            }

            GameObject customImplementPrefab = null;
            if (!string.IsNullOrEmpty(implementModel))
            {
                customImplementPrefab = Resources.Load<GameObject>("Models/" + implementModel);
            }

            Vector3 implementPos = new Vector3(5.7f, 0.32f, 1.8f);
            if (customImplementPrefab != null)
            {
                var implementInst = UnityEngine.Object.Instantiate(customImplementPrefab, root, false);
                implementInst.name = "Implement";
                implementInst.transform.localPosition = implementPos;
                implementInst.transform.localRotation = Quaternion.identity;
                implementInst.transform.localScale = Vector3.one;
            }
            else
            {
                if (isJavelin)
                {
                    var jav = CreatePrimitive(root, PrimitiveType.Cylinder, "Implement", implementPos, new Vector3(0.04f, 1.8f, 0.04f), _metal);
                    jav.transform.localRotation = Quaternion.Euler(85f, 25f, 0f);
                }
                else if (isDiscus)
                {
                    var disc = CreatePrimitive(root, PrimitiveType.Cylinder, "Implement", implementPos, new Vector3(0.22f, 0.04f, 0.22f), _gold);
                    disc.transform.localRotation = Quaternion.Euler(0f, 0f, 12f);
                }
                else
                {
                    CreatePrimitive(root, PrimitiveType.Sphere, "Implement", implementPos, new Vector3(0.22f, 0.22f, 0.22f), _metal);
                }
            }
        }
    }

    private static void CreateFlags(Transform root, Vector3 start, int count, float spacing)
    {
        for (var i = 0; i < count; i++)
        {
            var flag = new GameObject("Flag").transform;
            flag.SetParent(root, false);
            flag.localPosition = start + new Vector3(i * spacing, 0f, Mathf.Sin(i) * 0.7f);
            CreatePrimitive(flag, PrimitiveType.Cylinder, "Pole", new Vector3(0f, 2.2f, 0f), new Vector3(0.06f, 4.4f, 0.06f), _metal);
            CreatePrimitive(flag, PrimitiveType.Cube, "Cloth", new Vector3(0.55f, 3.5f, 0f), new Vector3(1.05f, 0.62f, 0.045f), i % 3 == 0 ? _red : i % 3 == 1 ? _blue : _gold);
            
            var animator = flag.gameObject.AddComponent<WeatherFlagAnimator>();
            animator.baseSpeed = 1.8f + i * 0.07f;
            animator.baseAmplitude = 0.08f;
        }
    }

    private static float GetApproximateTerrainHeight(float x, float z)
    {
        float d_center = Mathf.Sqrt(x * x + z * z);
        if (d_center < 105f) return 0f;
        
        float h1 = 38f * Mathf.Exp(-((x - 135f) * (x - 135f) + (z - 135f) * (z - 135f)) / (70f * 70f));
        float h2 = 32f * Mathf.Exp(-((x + 140f) * (x + 140f) + (z + 140f) * (z + 140f)) / (80f * 80f));
        float h3 = 28f * Mathf.Exp(-((x + 130f) * (x + 130f) + (z - 130f) * (z - 130f)) / (65f * 65f));
        float h4 = 25f * Mathf.Exp(-((x - 135f) * (x - 135f) + (z + 135f) * (z + 135f)) / (60f * 60f));
        
        float noise = 2.5f * Mathf.Sin(x * 0.04f) * Mathf.Cos(z * 0.04f);
        float z_val = h1 + h2 + h3 + h4 + noise;
        
        if (z_val > 5f)
        {
            z_val = 5f + (z_val - 5f) * 0.35f;
        }
        
        if (d_center < 125f)
        {
            float t = (d_center - 105f) / 20f;
            z_val *= t;
        }
        
        if (d_center > 270f)
        {
            float t = (300f - d_center) / 30f;
            z_val *= Mathf.Max(0f, t);
        }
        
        float dx = Mathf.Max(0f, Mathf.Max(-130f - x, x - (-245f)));
        float dz = Mathf.Max(0f, Mathf.Max(-75f - z, z - 75f));
        float d_warmup = Mathf.Sqrt(dx * dx + dz * dz);
        if (d_warmup < 20f)
        {
            float t = d_warmup / 20f;
            z_val *= (t * t * (3f - 2f * t));
        }
        else if (dx == 0f && dz == 0f)
        {
            z_val = 0f;
        }
        
        return z_val;
    }

    private static Vector3 GetRiverBezierPoint(float t)
    {
        Vector3 p0 = new Vector3(-120f, 1.0f, 300f);
        Vector3 p1 = new Vector3(60f, -0.5f, 150f);
        Vector3 p2 = new Vector3(-40f, -1.5f, 0f);
        Vector3 p3 = new Vector3(80f, -2.8f, -160f);
        Vector3 p4 = new Vector3(-90f, -4.0f, -300f);
        
        float u = 1f - t;
        float tt = t * t;
        float uu = u * u;
        float uuu = uu * u;
        float ttt = tt * t;
        
        float b0 = uu * uu;
        float b1 = 4f * uuu * t;
        float b2 = 6f * uu * tt;
        float b3 = 4f * u * ttt;
        float b4 = tt * tt;
        
        return p0 * b0 + p1 * b1 + p2 * b2 + p3 * b3 + p4 * b4;
    }

    private static void AssignParticleMaterial(GameObject go, Color color, Color? emission = null)
    {
        var psr = go.GetComponent<ParticleSystemRenderer>();
        if (psr == null) return;
        
        psr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
        psr.receiveShadows = false;
        
        var sh = Shader.Find("Universal Render Pipeline/Lit")
              ?? Shader.Find("Standard");
        var m = new Material(sh) { name = go.name + "_Material" };
        
        m.SetFloat("_Surface", 1);          // transparent
        m.SetFloat("_Blend",   0);          // alpha blending
        m.SetFloat("_AlphaClip", 0);
        m.SetColor("_BaseColor", color);
        m.color = color;
        m.SetFloat("_Metallic", 0f);
        m.SetFloat("_Smoothness", 0.5f);
        m.renderQueue = 3000;
        m.SetShaderPassEnabled("ShadowCaster", false);
        
        if (emission.HasValue)
        {
            m.EnableKeyword("_EMISSION");
            m.SetColor("_EmissionColor", emission.Value);
        }
        
        psr.material = m;
    }

    private static void CreateAtmosphere(Transform root)
    {
        for (var i = 0; i < 10; i++)
        {
            var dust = CreatePrimitive(root, PrimitiveType.Sphere, "AtmosphereMote", new Vector3(-22f + i * 5.2f, 3.0f + Mathf.Sin(i) * 0.7f, -18f + Mathf.Cos(i * 1.3f) * 8f), new Vector3(0.08f, 0.08f, 0.08f), _gold);
            var renderer = dust.GetComponent<Renderer>();
            if (renderer != null)
            {
                renderer.enabled = false;
            }
            var motion = dust.AddComponent<WorldRuntimeMotion>();
            motion.axis = Vector3.up;
            motion.amplitude = 0.9f;
            motion.speed = 0.16f + i * 0.02f;
            motion.enabled = false;
        }

        for (int i = 0; i <= 25; i++)
        {
            float t = i / 25f;
            Vector3 pos = GetRiverBezierPoint(t);
            if (new Vector2(pos.x, pos.z).magnitude < 105f) continue;
            
            var mistGo = new GameObject("RiverMist_Emitter");
            mistGo.transform.SetParent(root, false);
            mistGo.transform.position = pos + Vector3.up * 0.1f;
            
            var ps = mistGo.AddComponent<ParticleSystem>();
            var main = ps.main;
            main.loop = true;
            main.startLifetime = new ParticleSystem.MinMaxCurve(5f, 8f);
            main.startSpeed = new ParticleSystem.MinMaxCurve(0.1f, 0.3f);
            main.startSize = new ParticleSystem.MinMaxCurve(4f, 6f);
            main.startColor = new Color(0.9f, 0.95f, 1f, 0.04f);
            main.maxParticles = 30;
            main.simulationSpace = ParticleSystemSimulationSpace.World;
            
            var emission = ps.emission;
            emission.rateOverTime = 3f;
            
            var shape = ps.shape;
            shape.enabled = true;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale = new Vector3(8f, 1f, 8f);
            
            var velocity = ps.velocityOverLifetime;
            velocity.enabled = true;
            velocity.x = new ParticleSystem.MinMaxCurve(-0.2f, 0.2f);
            velocity.z = new ParticleSystem.MinMaxCurve(-0.2f, 0.2f);

            AssignParticleMaterial(mistGo, new Color(0.9f, 0.95f, 1f, 0.04f));
        }

        Vector3[] overlookSpots = new Vector3[]
        {
            new Vector3(-130f, 2f, -130f),
            new Vector3(-150f, 3f, -145f),
            new Vector3(-125f, 1.5f, -155f),
            new Vector3(-145f, 2.5f, -120f),
            new Vector3(-160f, 3.5f, -135f)
        };
        foreach (var spot in overlookSpots)
        {
            var fireflyGo = new GameObject("Firefly_Emitter");
            fireflyGo.transform.SetParent(root, false);
            float terrainH = GetApproximateTerrainHeight(spot.x, spot.z);
            fireflyGo.transform.position = new Vector3(spot.x, terrainH + spot.y, spot.z);
            
            var ps = fireflyGo.AddComponent<ParticleSystem>();
            var main = ps.main;
            main.loop = true;
            main.startLifetime = new ParticleSystem.MinMaxCurve(3f, 6f);
            main.startSpeed = new ParticleSystem.MinMaxCurve(0.05f, 0.2f);
            main.startSize = new ParticleSystem.MinMaxCurve(0.08f, 0.15f);
            main.startColor = new Color(0.7f, 1f, 0.2f, 0.8f);
            main.maxParticles = 20;
            main.simulationSpace = ParticleSystemSimulationSpace.World;
            
            var emission = ps.emission;
            emission.rateOverTime = 2f;
            
            var shape = ps.shape;
            shape.enabled = true;
            shape.shapeType = ParticleSystemShapeType.Sphere;
            shape.radius = 5f;
            
            var velocity = ps.velocityOverLifetime;
            velocity.enabled = true;
            velocity.x = new ParticleSystem.MinMaxCurve(-0.3f, 0.3f);
            velocity.y = new ParticleSystem.MinMaxCurve(-0.1f, 0.3f);
            velocity.z = new ParticleSystem.MinMaxCurve(-0.3f, 0.3f);

            AssignParticleMaterial(fireflyGo, new Color(0.7f, 1f, 0.2f, 0.8f), new Color(0.7f, 1f, 0.2f) * 1.5f);
        }
    }

    private static void AddCameraIfMissing(Transform worldRoot)
    {
        var camera = Camera.main;
        if (camera == null)
        {
            return;
        }

        var light = camera.GetComponent<Light>();
        if (light == null)
        {
            light = camera.gameObject.AddComponent<Light>();
            light.type = LightType.Point;
            light.range = 22f;
            light.intensity = 0.35f;
        }
    }

    private static readonly string[] AvatarNames = new string[]
    {
        "AthleteBody", "Avatar_Rookie", "Avatar_Veteran", 
        "Avatar_Gladiator", "Avatar_Super", "Avatar_Ninja", "Avatar_Steam", 
        "Avatar_Cosmo", "Avatar_Quantum", "Avatar_Dragon"
    };

    private static void BuildMiniAthlete(Transform parent, Material kit)
    {
        int seed = parent.name.GetHashCode();
        if (seed < 0) seed = -seed;
        string modelName = AvatarNames[seed % AvatarNames.Length];
        
        var prefab = Resources.Load<GameObject>("Models/" + modelName);
        if (prefab == null)
        {
            prefab = Resources.Load<GameObject>("Models/AthleteBody");
        }
        
        if (prefab != null)
        {
            var go = Object.Instantiate(prefab, parent);
            go.name = "SkinnedBody";
            go.transform.localPosition = Vector3.zero;
            go.transform.localRotation = Quaternion.identity;
            
            float heightScale = 0.9f + (seed % 15) * 0.01f;
            go.transform.localScale = Vector3.one * heightScale;
            
            foreach (var r in go.GetComponentsInChildren<Renderer>(true))
            {
                var src = r.sharedMaterials;
                var mats = new Material[src.Length];
                for (int j = 0; j < src.Length; j++)
                {
                    var m = src[j];
                    if (m != null && (m.name.Contains("Kit") || m.name.Contains("Jersey") || m.name.Contains("Clothes") || m.name.Contains("Athletic")))
                    {
                        mats[j] = kit;
                    }
                    else
                    {
                        mats[j] = m;
                    }
                }
                r.sharedMaterials = mats;
            }
        }
        else
        {
            CreatePrimitive(parent, PrimitiveType.Capsule, "Body", new Vector3(0f, 0.7f, 0f), new Vector3(0.22f, 0.44f, 0.18f), kit);
            CreatePrimitive(parent, PrimitiveType.Sphere, "Head", new Vector3(0f, 1.2f, 0f), new Vector3(0.16f, 0.16f, 0.16f), _skin);
            CreatePrimitive(parent, PrimitiveType.Cylinder, "LegA", new Vector3(-0.07f, 0.25f, 0f), new Vector3(0.045f, 0.40f, 0.045f), _dark, Quaternion.Euler(10f, 0f, 12f));
            CreatePrimitive(parent, PrimitiveType.Cylinder, "LegB", new Vector3(0.07f, 0.25f, 0f), new Vector3(0.045f, 0.40f, 0.045f), _dark, Quaternion.Euler(-10f, 0f, -12f));
        }
    }

    private static void CreateWheelSet(Transform root, Vector3 center)
    {
        CreatePrimitive(root, PrimitiveType.Cylinder, "WheelA", center + new Vector3(-0.55f, 0f, -0.56f), new Vector3(0.22f, 0.08f, 0.22f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(root, PrimitiveType.Cylinder, "WheelB", center + new Vector3(0.55f, 0f, -0.56f), new Vector3(0.22f, 0.08f, 0.22f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(root, PrimitiveType.Cylinder, "WheelC", center + new Vector3(-0.55f, 0f, 0.56f), new Vector3(0.22f, 0.08f, 0.22f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(root, PrimitiveType.Cylinder, "WheelD", center + new Vector3(0.55f, 0f, 0.56f), new Vector3(0.22f, 0.08f, 0.22f), _dark, Quaternion.Euler(90f, 0f, 0f));
    }

    private static GameObject EnsurePart(Transform parent, PrimitiveType type, string name, Vector3 localPosition, Vector3 localScale, Material material)
    {
        var existing = parent.Find(name);
        if (existing != null)
        {
            var renderer = existing.GetComponent<Renderer>();
            if (renderer != null)
            {
                renderer.sharedMaterial = material;
            }
            return existing.gameObject;
        }

        return CreatePrimitive(parent, type, name, localPosition, localScale, material);
    }

    private static GameObject CreatePrimitive(Transform parent, PrimitiveType type, string name, Vector3 localPosition, Vector3 localScale, Material material, Quaternion? localRotation = null)
    {
        var go = GameObject.CreatePrimitive(type);
        go.name = name;
        go.transform.SetParent(parent, false);
        go.transform.localPosition = localPosition;
        go.transform.localScale = localScale;
        if (localRotation.HasValue)
        {
            go.transform.localRotation = localRotation.Value;
        }

        var renderer = go.GetComponent<Renderer>();
        if (renderer != null)
        {
            renderer.sharedMaterial = material;
        }

        var collider = go.GetComponent<Collider>();
        if (collider != null)
        {
            if (Application.isPlaying)
            {
                Object.Destroy(collider);
            }
            else
            {
                Object.DestroyImmediate(collider);
            }
        }

        return go;
    }

    private static Light CreatePointLight(Transform parent, string name, Vector3 localPosition, Color color, float intensity, float range)
    {
        var go = new GameObject(name);
        go.transform.SetParent(parent, false);
        go.transform.localPosition = localPosition;
        var light = go.AddComponent<Light>();
        light.type = LightType.Point;
        light.color = color;
        light.intensity = intensity;
        light.range = range;
        light.shadows = LightShadows.None;
        return light;
    }

    private static readonly string[] _brandNames = { "NOVA", "APEX", "STRIDE", "VOLT", "PULSE", "KINETIK" };
    private static readonly Dictionary<string, Material> _resMatCache = new Dictionary<string, Material>();

    /// <summary>Loads a Resources/Materials/&lt;name&gt; material (built by StoreVisualSetupTool), cached.</summary>
    private static Material LoadResMaterial(string name)
    {
        if (_resMatCache.TryGetValue(name, out var m) && m != null) return m;
        m = Resources.Load<Material>("Materials/" + name);
        if (m != null) _resMatCache[name] = m;
        return m;
    }

    private static Material LoadBrandMaterial(int index)
    {
        return LoadResMaterial("Brand_" + _brandNames[index % _brandNames.Length]);
    }

    private static void EnsureMaterials()
    {
        if (_track == null) _track = RealisticMaterialLibrary.TartanTrack();
        if (_grass == null) _grass = MakeMaterial("RuntimeGrass", new Color(0.24f, 0.38f, 0.20f), 0.0f, 0.24f, null,
            RunCyra.Art.ProceduralTextureLibrary.GrassSurface, new Vector2(26f, 26f));
        // The mown band is the same turf caught at a different blade angle: a few
        // per cent lighter, not a different colour. Overdoing the contrast is what
        // makes stadium grass read as painted stripes.
        if (_grassLight == null) _grassLight = MakeMaterial("RuntimeGrassLight", new Color(0.27f, 0.42f, 0.22f), 0.0f, 0.24f, null,
            RunCyra.Art.ProceduralTextureLibrary.GrassSurface, new Vector2(26f, 26f));
        if (_seatDark == null) _seatDark = MakeMaterial("RuntimeSeatDark", new Color(0.16f, 0.17f, 0.19f), 0.0f, 0.30f);
        if (_seatGrey == null) _seatGrey = MakeMaterial("RuntimeSeatGrey", new Color(0.33f, 0.35f, 0.38f), 0.0f, 0.30f);
        if (_concrete == null) _concrete = RealisticMaterialLibrary.StadiumConcrete();
        if (_concreteTiled == null) _concreteTiled = MakeMaterial("RuntimeConcreteTiled",
            new Color(0.66f, 0.65f, 0.63f), 0.0f, 0.16f, null,
            RunCyra.Art.ProceduralTextureLibrary.ConcreteSurface, new Vector2(4f, 4f));
        if (_dark == null) _dark = MakeMaterial("RuntimeDark", new Color(0.08f, 0.10f, 0.12f), 0.0f, 0.25f);
        if (_metal == null) _metal = RealisticMaterialLibrary.HotRolledSteel();
        if (_white == null) _white = MakeMaterial("RuntimeWhite", new Color(0.95f, 0.96f, 0.96f), 0.0f, 0.35f);
        if (_gold == null) _gold = MakeMaterial("RuntimeGold", new Color(0.94f, 0.68f, 0.20f), 0.0f, 0.42f);
        if (_blue == null) _blue = MakeMaterial("RuntimeBlue", new Color(0.04f, 0.32f, 0.78f), 0.0f, 0.48f);
        if (_red == null) _red = MakeMaterial("RuntimeRed", new Color(0.72f, 0.06f, 0.05f), 0.0f, 0.46f);
        if (_sand == null) _sand = MakeMaterial("RuntimeSand", new Color(0.78f, 0.66f, 0.43f), 0.0f, 0.18f);
        if (_skin == null) _skin = RealisticMaterialLibrary.AthleteSkin();
        if (_rubber == null) _rubber = RealisticMaterialLibrary.Rubber();
        if (_cyan == null) _cyan = MakeMaterial("RuntimeCyanGlow", new Color(0.08f, 0.82f, 0.98f), 0.0f, 0.72f, new Color(0.02f, 0.34f, 0.46f));
        if (_glass == null) _glass = RealisticMaterialLibrary.ETFEGlass();
        if (_solarPrimary == null) _solarPrimary = MakeMaterial("RuntimeSolarPrimary", new Color(0.96f, 0.35f, 0.05f), 0.2f, 0.45f);
        if (_solarAccent == null) _solarAccent = MakeMaterial("RuntimeSolarAccent", new Color(0.98f, 0.82f, 0.08f), 0.1f, 0.60f, new Color(0.48f, 0.36f, 0.04f));
        if (_frostPrimary == null) _frostPrimary = MakeMaterial("RuntimeFrostPrimary", new Color(0.46f, 0.76f, 0.88f), 0.1f, 0.50f);
        if (_frostAccent == null) _frostAccent = MakeMaterial("RuntimeFrostAccent", new Color(0.18f, 0.82f, 0.98f), 0.3f, 0.70f, new Color(0.04f, 0.34f, 0.48f));
        if (_voidPrimary == null) _voidPrimary = MakeMaterial("RuntimeVoidPrimary", new Color(0.12f, 0.08f, 0.22f), 0.6f, 0.80f);
        if (_voidAccent == null) _voidAccent = MakeMaterial("RuntimeVoidAccent", new Color(0.55f, 0.05f, 0.96f), 0.2f, 0.65f, new Color(0.24f, 0.02f, 0.48f));
        if (_emeraldPrimary == null) _emeraldPrimary = MakeMaterial("RuntimeEmeraldPrimary", new Color(0.08f, 0.34f, 0.16f), 0.0f, 0.25f);
        if (_emeraldAccent == null) _emeraldAccent = MakeMaterial("RuntimeEmeraldAccent", new Color(0.05f, 0.96f, 0.38f), 0.1f, 0.55f, new Color(0.02f, 0.48f, 0.16f));
    }

    private static Material MakeMaterial(string name, Color color, float metallic, float smoothness, Color? emission = null,
        Texture2D albedo = null, Vector2? tiling = null, Texture2D normalMap = null)
    {
        // Use URP Lit shader (project uses Universal Render Pipeline 17).
        // Fall back to the legacy Standard shader only if URP is not available,
        // so editor-time and standalone builds without the URP package still work.
        var shader = Shader.Find("Universal Render Pipeline/Lit")
                  ?? Shader.Find("Standard");
        var material = new Material(shader) { name = name };

        // URP Lit uses _BaseColor; Standard uses _Color — set both for safety
        material.SetColor("_BaseColor", color);
        material.color = color;

        // URP Lit uses _Metallic and _Smoothness (same names as Standard on PBR path)
        material.SetFloat("_Metallic",    metallic);
        material.SetFloat("_Smoothness",  smoothness);
        material.SetFloat("_Glossiness",  smoothness);  // Standard compat

        if (emission.HasValue)
        {
            material.EnableKeyword("_EMISSION");
            material.SetColor("_EmissionColor", emission.Value);
            // URP Lit emission keyword
            material.EnableKeyword("_EMISSION");
            material.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
        }

        // Procedural surface detail — flat colours are the #1 tell of a fake world.
        if (albedo != null)
        {
            material.SetTexture("_BaseMap", albedo);
            material.mainTexture = albedo;
            if (tiling.HasValue)
            {
                material.SetTextureScale("_BaseMap", tiling.Value);
                material.mainTextureScale = tiling.Value;
            }
        }
        if (normalMap != null)
        {
            material.SetTexture("_BumpMap", normalMap);
            material.EnableKeyword("_NORMALMAP");
        }
        return material;
    }

    public static void RefreshAthleteRig(Transform athlete, WorldGameState state)
    {
        if (athlete == null || state == null) return;

        // Tělo i oblečení podle herního stavu (šatník + případný starý avatar).
        RunCyra.Athlete.AthleteRigBuilder.ApplyStateAppearance(state);

        // 1. Find and destroy the old rig and marker
        var oldRig = athlete.Find(RunCyra.Athlete.AthleteRigBuilder.RigRootName);
        if (oldRig != null)
        {
            if (Application.isPlaying) Object.Destroy(oldRig.gameObject);
            else Object.DestroyImmediate(oldRig.gameObject);
        }

        var oldMarker = athlete.Find("RuntimeRigMarker");
        if (oldMarker != null)
        {
            if (Application.isPlaying) Object.Destroy(oldMarker.gameObject);
            else Object.DestroyImmediate(oldMarker.gameObject);
        }

        // 2. Re-build the athlete using EnsureRunner & ApplyAthleteAppearance
        EnsureRunner(athlete.parent, athlete);
        ApplyAthleteAppearance(athlete, state);

        // 3. Re-get the new AthleteProceduralAnimation component
        var newAnim = athlete.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
        if (newAnim != null)
        {
            var go = newAnim.gameObject;
            // Add biomechanical solvers if not present (since they might have been on the old rig)
            if (go.GetComponent<RunCyra.Stadium.ClothFlutterSolver>() == null)
            {
                go.AddComponent<RunCyra.Stadium.ClothFlutterSolver>();
            }
            if (go.GetComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>() == null)
            {
                go.AddComponent<RunCyra.Stadium.BiomechanicalMuscleSolver>();
            }
            if (go.GetComponent<RunCyra.Athlete.BiometricHapticService>() == null)
            {
                go.AddComponent<RunCyra.Athlete.BiometricHapticService>();
            }
        }

        // 4. Update StadiumRaceController's active procedural animation if this is the player's runner
        if (StadiumRaceController.Instance != null && StadiumRaceController.Instance.runnerRoot == athlete)
        {
            StadiumRaceController.Instance.UpdateProceduralAnimationReference(newAnim);
        }
    }

    public static void RefreshAllActiveAthletes(WorldGameState state)
    {
        if (state == null) return;

        // Tělo i oblečení podle herního stavu (šatník + případný starý avatar).
        RunCyra.Athlete.AthleteRigBuilder.ApplyStateAppearance(state);

        // Find the player's main runner in the stadium
        if (StadiumRaceController.Instance != null && StadiumRaceController.Instance.runnerRoot != null)
        {
            RefreshAthleteRig(StadiumRaceController.Instance.runnerRoot, state);
        }

        // Find the shop preview athlete in the world overlay/shop overlay
        var previewAthlete = GameObject.Find("ShopPreviewAthlete");
        if (previewAthlete != null)
        {
            RefreshAthleteRig(previewAthlete.transform, state);
        }

        // Find the display athlete in the shop scene (village display plinth)
        var shopDisplay = GameObject.Find("ShopDisplayAthleteCurrent");
        if (shopDisplay != null)
        {
            var displayAthlete = shopDisplay.transform.Find("Athlete");
            if (displayAthlete != null)
            {
                RefreshAthleteRig(displayAthlete, state);
            }
        }
    }

    private static void EnhanceLoadedStadium(Transform instance)
    {
        foreach (var r in instance.GetComponentsInChildren<Transform>(true))
        {
            if (r == null) continue;
            string n = r.name.ToLowerInvariant();
            if (n.Contains("weir") || n.Contains("waterfall"))
            {
                if (r.gameObject.GetComponent<WeirSplashController>() == null)
                {
                    r.gameObject.AddComponent<WeirSplashController>();
                }
            }
            else if (n.Contains("monorail") && (n.Contains("train") || n.Contains("car") || n.Contains("carriage") || n.Contains("pod") || n.Contains("engine")))
            {
                if (r.gameObject.GetComponent<NPCMonorailTrain>() == null)
                {
                    r.gameObject.AddComponent<NPCMonorailTrain>();
                }
            }
            else if (n.Contains("kiosk") || (n.Contains("sign") && !n.Contains("design")))
            {
                AttachDigitalDisplay(r);
            }
        }

        SpawnKoiFish(instance);
        CreateSpiderCam(instance);
        SpawnMonorailSignals(instance);
        SpawnScatteredGear(instance);
        CreateTrackLEDStuds(instance);
        CreateEgressLighting(instance);
    }

    private static void AttachDigitalDisplay(Transform kiosk)
    {
        if (kiosk.Find("Kiosk_Canvas") != null) return;

        var canvasGO = new GameObject("Kiosk_Canvas");
        canvasGO.transform.SetParent(kiosk, false);
        canvasGO.transform.localPosition = new Vector3(0f, 1.2f, 0.1f);
        canvasGO.transform.localRotation = Quaternion.identity;

        var canvas = canvasGO.AddComponent<Canvas>();
        canvas.renderMode = RenderMode.WorldSpace;
        
        var rect = canvasGO.GetComponent<RectTransform>();
        rect.sizeDelta = new Vector2(300f, 200f);
        rect.localScale = new Vector3(0.003f, 0.003f, 0.003f);

        canvasGO.AddComponent<UnityEngine.UI.CanvasScaler>();

        var panelGO = new GameObject("Panel");
        panelGO.transform.SetParent(canvasGO.transform, false);
        var panelImg = panelGO.AddComponent<UnityEngine.UI.Image>();
        panelImg.color = new Color(0.08f, 0.10f, 0.15f, 0.85f);
        var panelRect = panelGO.GetComponent<RectTransform>();
        panelRect.anchorMin = Vector2.zero;
        panelRect.anchorMax = Vector2.one;
        panelRect.sizeDelta = Vector2.zero;

        var textGO = new GameObject("Text");
        textGO.transform.SetParent(panelGO.transform, false);
        var txt = textGO.AddComponent<UnityEngine.UI.Text>();
        txt.font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
        txt.text = "TOKYO STADIUM\nSTATUS: ACTIVE\nWIND: +1.2 M/S\nTEMP: 24C";
        txt.color = new Color(0.08f, 0.82f, 0.98f);
        txt.fontSize = 24;
        txt.alignment = TextAnchor.MiddleCenter;

        var textRect = textGO.GetComponent<RectTransform>();
        textRect.anchorMin = Vector2.zero;
        textRect.anchorMax = Vector2.one;
        textRect.sizeDelta = Vector2.zero;
    }

    private static void SpawnKoiFish(Transform root)
    {
        var koiContainer = new GameObject("Koi_Fish_Container");
        koiContainer.transform.SetParent(root, false);
        
        Vector3 school1Center = new Vector3(-130f, -3.3f, -135f);
        Vector3 school2Center = new Vector3(-50f, -2.2f, 80f);
        
        Color[] koiColors = new Color[]
        {
            new Color(1f, 0.38f, 0f),
            new Color(0.95f, 0.95f, 0.95f),
            new Color(0.12f, 0.12f, 0.12f)
        };

        for (int i = 0; i < 3; i++)
        {
            var fish = new GameObject("Koi_S1_" + i);
            fish.transform.SetParent(koiContainer.transform, false);
            var koi = fish.AddComponent<NPCRiverKoi>();
            koi.swimRadius = 2.5f + i * 0.8f;
            koi.swimSpeed = 0.4f + i * 0.1f;
            koi.Initialize(school1Center, i * 2.0f, koiColors[i % koiColors.Length]);
        }

        for (int i = 0; i < 3; i++)
        {
            var fish = new GameObject("Koi_S2_" + i);
            fish.transform.SetParent(koiContainer.transform, false);
            var koi = fish.AddComponent<NPCRiverKoi>();
            koi.swimRadius = 3.0f + i * 1.0f;
            koi.swimSpeed = 0.3f + i * 0.12f;
            koi.Initialize(school2Center, i * 1.8f, koiColors[(i + 1) % koiColors.Length]);
        }
    }

    private static void CreateSpiderCam(Transform root)
    {
        if (GameObject.Find("SpiderCam_Rig") != null) return;
        var camRig = new GameObject("SpiderCam_Rig");
        camRig.transform.SetParent(root, false);
        camRig.AddComponent<SpiderCamController>();
    }

    private static void SpawnMonorailSignals(Transform root)
    {
        var container = new GameObject("Monorail_Signals");
        container.transform.SetParent(root, false);

        Vector3[] signalPositions = new Vector3[]
        {
            new Vector3(143f, 8.5f, 40f),
            new Vector3(-143f, 8.5f, -40f)
        };

        var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
        var boardMat = new Material(shader) { name = "Signal_Board_Mat" };
        boardMat.SetColor("_BaseColor", new Color(0.1f, 0.1f, 0.1f));
        boardMat.color = new Color(0.1f, 0.1f, 0.1f);

        var darkLens = new Material(shader) { name = "Dark_Lens_Mat" };
        darkLens.SetColor("_BaseColor", new Color(0.05f, 0.05f, 0.05f));
        darkLens.color = new Color(0.05f, 0.05f, 0.05f);

        var redLit = new Material(shader) { name = "Red_Lens_Lit" };
        redLit.EnableKeyword("_EMISSION");
        redLit.SetColor("_BaseColor", Color.red);
        redLit.color = Color.red;
        redLit.SetColor("_EmissionColor", Color.red * 2f);

        var yellowLit = new Material(shader) { name = "Yellow_Lens_Lit" };
        yellowLit.EnableKeyword("_EMISSION");
        yellowLit.SetColor("_BaseColor", Color.yellow);
        yellowLit.color = Color.yellow;
        yellowLit.SetColor("_EmissionColor", Color.yellow * 2f);

        var greenLit = new Material(shader) { name = "Green_Lens_Lit" };
        greenLit.EnableKeyword("_EMISSION");
        greenLit.SetColor("_BaseColor", Color.green);
        greenLit.color = Color.green;
        greenLit.SetColor("_EmissionColor", Color.green * 2f);

        for (int i = 0; i < signalPositions.Length; i++)
        {
            var pos = signalPositions[i];
            var signalRig = new GameObject("SignalRig_" + i);
            signalRig.transform.SetParent(container.transform, false);
            signalRig.transform.position = pos;

            var post = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            post.name = "Post";
            post.transform.SetParent(signalRig.transform, false);
            post.transform.localScale = new Vector3(0.12f, 1.2f, 0.12f);
            post.transform.localPosition = new Vector3(0f, 0.6f, 0f);
            var col1 = post.GetComponent<Collider>();
            if (col1 != null) SafeDestroy(col1);
            post.GetComponent<Renderer>().sharedMaterial = boardMat;

            var board = GameObject.CreatePrimitive(PrimitiveType.Cube);
            board.name = "Board";
            board.transform.SetParent(signalRig.transform, false);
            board.transform.localScale = new Vector3(0.32f, 0.82f, 0.12f);
            board.transform.localPosition = new Vector3(0f, 1.4f, 0f);
            var col2 = board.GetComponent<Collider>();
            if (col2 != null) SafeDestroy(col2);
            board.GetComponent<Renderer>().sharedMaterial = boardMat;

            var redLens = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            redLens.name = "RedLens";
            redLens.transform.SetParent(signalRig.transform, false);
            redLens.transform.localScale = new Vector3(0.16f, 0.16f, 0.16f);
            redLens.transform.localPosition = new Vector3(0f, 1.65f, 0.08f);
            var colR = redLens.GetComponent<Collider>();
            if (colR != null) SafeDestroy(colR);

            var yellowLens = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            yellowLens.name = "YellowLens";
            yellowLens.transform.SetParent(signalRig.transform, false);
            yellowLens.transform.localScale = new Vector3(0.16f, 0.16f, 0.16f);
            yellowLens.transform.localPosition = new Vector3(0f, 1.4f, 0.08f);
            var colY = yellowLens.GetComponent<Collider>();
            if (colY != null) SafeDestroy(colY);

            var greenLens = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            greenLens.name = "GreenLens";
            greenLens.transform.SetParent(signalRig.transform, false);
            greenLens.transform.localScale = new Vector3(0.16f, 0.16f, 0.16f);
            greenLens.transform.localPosition = new Vector3(0f, 1.15f, 0.08f);
            var colG = greenLens.GetComponent<Collider>();
            if (colG != null) SafeDestroy(colG);

            var signal = signalRig.AddComponent<MonorailSignal>();
            signal.Initialize(
                redLens.GetComponent<Renderer>(),
                yellowLens.GetComponent<Renderer>(),
                greenLens.GetComponent<Renderer>(),
                redLit, yellowLit, greenLit, darkLens
            );
        }
    }

    private static void SpawnScatteredGear(Transform root)
    {
        int gearCount = 0;
        foreach (var t in root.GetComponentsInChildren<Transform>(true))
        {
            if (t.name.ToLowerInvariant().Contains("bench") && gearCount < 8)
            {
                gearCount++;
                var bag = GameObject.CreatePrimitive(PrimitiveType.Cube);
                bag.name = "Scattered_Bag_" + gearCount;
                bag.transform.SetParent(t, false);
                bag.transform.localPosition = new Vector3(0.1f + gearCount * 0.05f, 0.42f, 0f);
                bag.transform.localScale = new Vector3(0.35f, 0.22f, 0.22f);
                var col1 = bag.GetComponent<Collider>();
                if (col1 != null) SafeDestroy(col1);

                var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
                var mat = new Material(shader) { name = "Bag_Material" };
                mat.SetColor("_BaseColor", gearCount % 2 == 0 ? new Color(0.12f, 0.42f, 0.88f) : new Color(0.85f, 0.12f, 0.22f));
                mat.color = gearCount % 2 == 0 ? new Color(0.12f, 0.42f, 0.88f) : new Color(0.85f, 0.12f, 0.22f);
                bag.GetComponent<Renderer>().sharedMaterial = mat;

                var bottle = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                bottle.name = "Scattered_Bottle_" + gearCount;
                bottle.transform.SetParent(t, false);
                bottle.transform.localPosition = new Vector3(-0.3f, 0.45f, 0.1f);
                bottle.transform.localScale = new Vector3(0.08f, 0.15f, 0.08f);
                var col2 = bottle.GetComponent<Collider>();
                if (col2 != null) SafeDestroy(col2);

                var bottleMat = new Material(shader) { name = "Bottle_Material" };
                bottleMat.SetColor("_BaseColor", new Color(0.95f, 0.95f, 0.95f, 0.9f));
                bottleMat.color = new Color(0.95f, 0.95f, 0.95f, 0.9f);
                bottle.GetComponent<Renderer>().sharedMaterial = bottleMat;
            }
        }
    }

    private static void CreateTrackLEDStuds(Transform root)
    {
        var container = new GameObject("Track_LED_Container");
        container.transform.SetParent(root, false);
        
        float straightLen = 42f;
        float radius = 36.5f;
        float centerY = 0.12f;
        float centerZ = StraightCenterZ;
        
        for (int i = 0; i < 24; i++)
        {
            float angle = i * 2f * Mathf.PI / 24f;
            float cos = Mathf.Cos(angle);
            float sin = Mathf.Sin(angle);
            
            float zOffset = sin * straightLen;
            float xPos = cos * radius;
            float zPos = centerZ;
            
            if (sin > 0)
                zPos = centerZ + straightLen * 0.5f + sin * radius;
            else
                zPos = centerZ - straightLen * 0.5f + sin * radius;

            var stud = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            stud.name = "LED_Stud_" + i;
            stud.transform.SetParent(container.transform, false);
            stud.transform.position = new Vector3(xPos, centerY, zPos);
            stud.transform.localScale = new Vector3(0.12f, 0.12f, 0.12f);
            var col = stud.GetComponent<Collider>();
            if (col != null) SafeDestroy(col);

            var pulsing = stud.AddComponent<PulsingLight>();
            pulsing.pulseColor = new Color(0.08f, 0.82f, 0.98f);
            pulsing.pulseSpeed = 2f + (i % 3) * 0.3f;
        }
    }

    private static void CreateEgressLighting(Transform root)
    {
        int count = 0;
        foreach (var t in root.GetComponentsInChildren<Transform>(true))
        {
            if (t.name.ToLowerInvariant().Contains("stairs") && count < 6)
            {
                count++;
                var strip = GameObject.CreatePrimitive(PrimitiveType.Cube);
                strip.name = "Egress_Strip_" + count;
                strip.transform.SetParent(t, false);
                strip.transform.localPosition = new Vector3(0f, 0.05f, 0f);
                strip.transform.localScale = new Vector3(1.5f, 0.04f, 0.08f);
                var col = strip.GetComponent<Collider>();
                if (col != null) SafeDestroy(col);

                var pulsing = strip.AddComponent<PulsingLight>();
                pulsing.pulseColor = new Color(0.12f, 0.85f, 0.35f);
                pulsing.pulseSpeed = 1.5f;
            }
        }
    }

    private static void SafeDestroy(Object obj)
    {
        if (obj == null) return;
        if (Application.isPlaying)
        {
            Object.Destroy(obj);
        }
        else
        {
            Object.DestroyImmediate(obj);
        }
    }
}

public class WorldRuntimeMotion : MonoBehaviour
{
    public Vector3 axis = Vector3.up;
    public float amplitude = 0.2f;
    public float speed = 1f;
    public bool rotateToMotion;
    public float updateInterval = 0.066f;

    private Vector3 _origin;
    private Vector3 _normalizedAxis;
    private float _phase;
    private float _nextUpdateTime;

    private Transform leftLeg;
    private Transform rightLeg;
    private Transform leftArm;
    private Transform rightArm;
    private Transform leftShin;
    private Transform rightShin;
    private Transform leftForearm;
    private Transform rightForearm;

    private Quaternion leftLegStartRot = Quaternion.identity;
    private Quaternion rightLegStartRot = Quaternion.identity;
    private Quaternion leftArmStartRot = Quaternion.identity;
    private Quaternion rightArmStartRot = Quaternion.identity;
    private Quaternion leftShinStartRot = Quaternion.identity;
    private Quaternion rightShinStartRot = Quaternion.identity;
    private Quaternion leftForearmStartRot = Quaternion.identity;
    private Quaternion rightForearmStartRot = Quaternion.identity;
    private bool hasBones = false;
    private float stepCycle = 0f;

    private void Awake()
    {
        _origin = transform.localPosition;
        _normalizedAxis = axis.sqrMagnitude > 0.0001f ? axis.normalized : Vector3.up;
        _phase = Random.value * Mathf.PI * 2f;
        _nextUpdateTime = Time.time + Random.value * updateInterval;
    }

    private void Start()
    {
        leftLeg = FindPart(transform, "LeftUpLeg", "L_Thigh", "left_leg", "LegA");
        rightLeg = FindPart(transform, "RightUpLeg", "R_Thigh", "right_leg", "LegB");
        leftArm = FindPart(transform, "LeftArm", "L_Arm", "left_arm", "LeftUpperArm", "L_UpperArm");
        rightArm = FindPart(transform, "RightArm", "R_Arm", "right_arm", "RightUpperArm", "R_UpperArm");
        leftShin = FindPart(transform, "LeftLeg", "L_Shin", "left_shin", "left_calf", "L_Calf", "ShinA");
        rightShin = FindPart(transform, "RightLeg", "R_Shin", "right_shin", "right_calf", "R_Calf", "ShinB");
        leftForearm = FindPart(transform, "LeftForeArm", "L_Forearm", "left_forearm", "L_ForeArm", "ForearmA");
        rightForearm = FindPart(transform, "RightForeArm", "R_Forearm", "right_forearm", "R_ForeArm", "ForearmB");

        if (leftLeg != null) { leftLegStartRot = leftLeg.localRotation; hasBones = true; }
        if (rightLeg != null) { rightLegStartRot = rightLeg.localRotation; hasBones = true; }
        if (leftArm != null) { leftArmStartRot = leftArm.localRotation; hasBones = true; }
        if (rightArm != null) { rightArmStartRot = rightArm.localRotation; hasBones = true; }
        if (leftShin != null) leftShinStartRot = leftShin.localRotation;
        if (rightShin != null) rightShinStartRot = rightShin.localRotation;
        if (leftForearm != null) leftForearmStartRot = leftForearm.localRotation;
        if (rightForearm != null) rightForearmStartRot = rightForearm.localRotation;
        stepCycle = Random.value * Mathf.PI * 2f;
    }

    private Transform FindPart(Transform current, params string[] names)
    {
        foreach (var name in names)
        {
            if (current.name.IndexOf(name, System.StringComparison.OrdinalIgnoreCase) >= 0)
            {
                return current;
            }
        }
        for (int i = 0; i < current.childCount; i++)
        {
            var found = FindPart(current.GetChild(i), names);
            if (found != null) return found;
        }
        return null;
    }

    private void Update()
    {
        if (hasBones)
        {
            stepCycle += speed * 12f * Time.deltaTime;
            float legSwing = Mathf.Sin(stepCycle) * 35f;
            float armSwing = Mathf.Sin(stepCycle) * 40f;
            if (leftLeg != null) leftLeg.localRotation = leftLegStartRot * Quaternion.Euler(legSwing, 0f, 0f);
            if (rightLeg != null) rightLeg.localRotation = rightLegStartRot * Quaternion.Euler(-legSwing, 0f, 0f);
            if (leftArm != null) leftArm.localRotation = leftArmStartRot * Quaternion.Euler(-armSwing, 0f, 0f);
            if (rightArm != null) rightArm.localRotation = rightArmStartRot * Quaternion.Euler(armSwing, 0f, 0f);

            // Bending knees (shin) during swing phase
            float leftKneeBend = -Mathf.Max(0f, Mathf.Sin(stepCycle + 0.5f)) * 45f;
            float rightKneeBend = -Mathf.Max(0f, Mathf.Sin(stepCycle + Mathf.PI + 0.5f)) * 45f;
            if (leftShin != null) leftShin.localRotation = leftShinStartRot * Quaternion.Euler(leftKneeBend, 0f, 0f);
            if (rightShin != null) rightShin.localRotation = rightShinStartRot * Quaternion.Euler(rightKneeBend, 0f, 0f);

            // Bending elbows (forearm) in running posture
            float leftElbowBend = -(45f + Mathf.Sin(stepCycle) * 20f);
            float rightElbowBend = -(45f + Mathf.Sin(stepCycle + Mathf.PI) * 20f);
            if (leftForearm != null) leftForearm.localRotation = leftForearmStartRot * Quaternion.Euler(leftElbowBend, 0f, 0f);
            if (rightForearm != null) rightForearm.localRotation = rightForearmStartRot * Quaternion.Euler(rightElbowBend, 0f, 0f);
        }

        if (Time.time < _nextUpdateTime)
        {
            return;
        }

        _nextUpdateTime = Time.time + Mathf.Max(0.016f, updateInterval);
        var wave = Mathf.Sin(Time.time * speed + _phase);
        transform.localPosition = _origin + _normalizedAxis * (wave * amplitude);
        if (rotateToMotion)
        {
            transform.localRotation = Quaternion.Euler(0f, wave > 0f ? 90f : -90f, 0f);
        }
    }
}

public class NPCParkWalker : MonoBehaviour
{
    public Vector3[] waypoints;
    public float speed = 1.5f;
    private int currentWaypointIndex = 0;
    
    private float stepCycle = 0f;
    private float bobSpeed = 10f;
    private float bobAmplitude = 0.05f;
    private float baseLocalY;

    public Transform dogTransform;
    public LineRenderer leashRenderer;

    private Transform leftLeg;
    private Transform rightLeg;
    private Transform leftArm;
    private Transform rightArm;
    private Transform leftShin;
    private Transform rightShin;
    private Transform leftForearm;
    private Transform rightForearm;

    private Quaternion leftLegStartRot = Quaternion.identity;
    private Quaternion rightLegStartRot = Quaternion.identity;
    private Quaternion leftArmStartRot = Quaternion.identity;
    private Quaternion rightArmStartRot = Quaternion.identity;
    private Quaternion leftShinStartRot = Quaternion.identity;
    private Quaternion rightShinStartRot = Quaternion.identity;
    private Quaternion leftForearmStartRot = Quaternion.identity;
    private Quaternion rightForearmStartRot = Quaternion.identity;
    private bool hasBones = false;

    private void Start()
    {
        baseLocalY = transform.localPosition.y;
        stepCycle = Random.Range(0f, Mathf.PI * 2f);

        leftLeg = FindPart(transform, "LeftUpLeg", "L_Thigh", "left_leg", "LegA");
        rightLeg = FindPart(transform, "RightUpLeg", "R_Thigh", "right_leg", "LegB");
        leftArm = FindPart(transform, "LeftArm", "L_Arm", "left_arm", "LeftUpperArm", "L_UpperArm");
        rightArm = FindPart(transform, "RightArm", "R_Arm", "right_arm", "RightUpperArm", "R_UpperArm");
        leftShin = FindPart(transform, "LeftLeg", "L_Shin", "left_shin", "left_calf", "L_Calf", "ShinA");
        rightShin = FindPart(transform, "RightLeg", "R_Shin", "right_shin", "right_calf", "R_Calf", "ShinB");
        leftForearm = FindPart(transform, "LeftForeArm", "L_Forearm", "left_forearm", "L_ForeArm", "ForearmA");
        rightForearm = FindPart(transform, "RightForeArm", "R_Forearm", "right_forearm", "R_ForeArm", "ForearmB");

        if (leftLeg != null) { leftLegStartRot = leftLeg.localRotation; hasBones = true; }
        if (rightLeg != null) { rightLegStartRot = rightLeg.localRotation; hasBones = true; }
        if (leftArm != null) { leftArmStartRot = leftArm.localRotation; hasBones = true; }
        if (rightArm != null) { rightArmStartRot = rightArm.localRotation; hasBones = true; }
        if (leftShin != null) leftShinStartRot = leftShin.localRotation;
        if (rightShin != null) rightShinStartRot = rightShin.localRotation;
        if (leftForearm != null) leftForearmStartRot = leftForearm.localRotation;
        if (rightForearm != null) rightForearmStartRot = rightForearm.localRotation;
    }

    private Transform FindPart(Transform current, params string[] names)
    {
        foreach (var name in names)
        {
            if (current.name.IndexOf(name, System.StringComparison.OrdinalIgnoreCase) >= 0)
            {
                return current;
            }
        }
        for (int i = 0; i < current.childCount; i++)
        {
            var found = FindPart(current.GetChild(i), names);
            if (found != null) return found;
        }
        return null;
    }

    private void Update()
    {
        if (waypoints == null || waypoints.Length == 0) return;

        Vector3 target = waypoints[currentWaypointIndex];
        Vector3 localPos = transform.localPosition;
        
        Vector3 dir = target - localPos;
        dir.y = 0f;

        float dist = dir.magnitude;
        if (dist < 0.5f)
        {
            currentWaypointIndex = (currentWaypointIndex + 1) % waypoints.Length;
        }
        else
        {
            Vector3 move = dir.normalized * speed * Time.deltaTime;
            transform.localPosition += move;

            if (dir.sqrMagnitude > 0.001f)
            {
                Quaternion targetRot = Quaternion.LookRotation(dir, Vector3.up);
                transform.localRotation = Quaternion.Slerp(transform.localRotation, targetRot, 8f * Time.deltaTime);
            }

            // Calculate height adjustment if NPC is on the bridge
            float r = Mathf.Sqrt(localPos.x * localPos.x + localPos.z * localPos.z);
            float currentAngle = Mathf.Atan2(localPos.z, localPos.x);
            bool onBridge = false;
            if (localPos.x > 20f && localPos.z < -20f)
            {
                float angleDiff = Mathf.Abs(Mathf.DeltaAngle(currentAngle * Mathf.Rad2Deg, -45f) * Mathf.Deg2Rad);
                if (angleDiff < 0.25f)
                {
                    onBridge = true;
                }
            }

            if (onBridge)
            {
                float t = Mathf.Clamp01((r - 105f) / 20f);
                baseLocalY = 0.15f + Mathf.Sin(t * Mathf.PI) * 1.6f;
            }
            else
            {
                baseLocalY = 0f;
            }

            stepCycle += bobSpeed * Time.deltaTime;
            Vector3 pos = transform.localPosition;
            pos.y = baseLocalY + Mathf.Abs(Mathf.Sin(stepCycle)) * bobAmplitude;
            transform.localPosition = pos;

            if (hasBones)
            {
                float legSwing = Mathf.Sin(stepCycle) * 28f;
                float armSwing = Mathf.Sin(stepCycle) * 32f;
                if (leftLeg != null) leftLeg.localRotation = leftLegStartRot * Quaternion.Euler(legSwing, 0f, 0f);
                if (rightLeg != null) rightLeg.localRotation = rightLegStartRot * Quaternion.Euler(-legSwing, 0f, 0f);
                if (leftArm != null) leftArm.localRotation = leftArmStartRot * Quaternion.Euler(-armSwing, 0f, 0f);
                if (rightArm != null) rightArm.localRotation = rightArmStartRot * Quaternion.Euler(armSwing, 0f, 0f);

                // Walking knee flexion (slightly lower amplitude than running)
                float leftKneeBend = -Mathf.Max(0f, Mathf.Sin(stepCycle + 0.5f)) * 30f;
                float rightKneeBend = -Mathf.Max(0f, Mathf.Sin(stepCycle + Mathf.PI + 0.5f)) * 30f;
                if (leftShin != null) leftShin.localRotation = leftShinStartRot * Quaternion.Euler(leftKneeBend, 0f, 0f);
                if (rightShin != null) rightShin.localRotation = rightShinStartRot * Quaternion.Euler(rightKneeBend, 0f, 0f);

                // Walking elbow flexion
                float leftElbowBend = -(30f + Mathf.Sin(stepCycle) * 12f);
                float rightElbowBend = -(30f + Mathf.Sin(stepCycle + Mathf.PI) * 12f);
                if (leftForearm != null) leftForearm.localRotation = leftForearmStartRot * Quaternion.Euler(leftElbowBend, 0f, 0f);
                if (rightForearm != null) rightForearm.localRotation = rightForearmStartRot * Quaternion.Euler(rightElbowBend, 0f, 0f);
            }
        }

        if (dogTransform != null)
        {
            Vector3 forward = transform.forward;
            Vector3 right = transform.right;
            Vector3 targetDogPos = transform.localPosition + forward * 1.8f + right * 0.8f;
            
            // Calculate base height for the dog if it is on the bridge
            float dogR = Mathf.Sqrt(targetDogPos.x * targetDogPos.x + targetDogPos.z * targetDogPos.z);
            float dogAngle = Mathf.Atan2(targetDogPos.z, targetDogPos.x);
            float dogBaseY = 0f;
            if (targetDogPos.x > 20f && targetDogPos.z < -20f)
            {
                float dogAngleDiff = Mathf.Abs(Mathf.DeltaAngle(dogAngle * Mathf.Rad2Deg, -45f) * Mathf.Deg2Rad);
                if (dogAngleDiff < 0.25f)
                {
                    float dogT = Mathf.Clamp01((dogR - 105f) / 20f);
                    dogBaseY = 0.15f + Mathf.Sin(dogT * Mathf.PI) * 1.6f;
                }
            }
            targetDogPos.y = dogBaseY;
            
            dogTransform.localPosition = Vector3.Lerp(dogTransform.localPosition, targetDogPos, 5f * Time.deltaTime);
            
            if (forward.sqrMagnitude > 0.001f)
            {
                dogTransform.localRotation = Quaternion.Slerp(dogTransform.localRotation, Quaternion.LookRotation(forward, Vector3.up), 5f * Time.deltaTime);
            }

            Vector3 dogPos = dogTransform.localPosition;
            dogPos.y = targetDogPos.y + Mathf.Abs(Mathf.Sin(stepCycle * 1.2f)) * 0.04f;
            dogTransform.localPosition = dogPos;

            if (leashRenderer != null)
            {
                Vector3 leashStart = transform.position + right * 0.2f + Vector3.up * 0.8f;
                Vector3 leashEnd = dogTransform.position + Vector3.up * 0.4f;

                int pointsCount = 10;
                leashRenderer.positionCount = pointsCount;
                for (int p = 0; p < pointsCount; p++)
                {
                    float t = p / (float)(pointsCount - 1);
                    Vector3 p0 = leashStart;
                    Vector3 p2 = leashEnd;
                    // Compute middle control point with a natural gravitational sag (0.35m down)
                    Vector3 p1 = (p0 + p2) * 0.5f + Vector3.down * 0.35f;
                    
                    // Quadratic Bezier formula: B(t) = (1-t)^2 * P0 + 2*(1-t)*t * P1 + t^2 * P2
                    Vector3 pt = (1f - t) * (1f - t) * p0 + 2f * (1f - t) * t * p1 + t * t * p2;
                    leashRenderer.SetPosition(p, pt);
                }
            }
        }
    }
}
