#!/usr/bin/env python3
"""Empirická verifikace vylepšení Blender světa, realistiky, skinů, postav, atleta a šatníku."""
import importlib.util
import json
import os
import sys

import bpy

ROOT = "/Users/pavelnovosad/Desktop/Test"
sys.path.insert(0, os.path.join(ROOT, "blender_athlete"))
sys.path.insert(0, os.path.join(ROOT, "blender_campus"))


def verify_athlete_mh():
    import build_athlete_mh as bam

    expected_presets = {
        "bronze_sprinter",
        "nordic_decathlete",
        "ebony_marathoner",
        "mediterranean_jumper",
        "asian_hurdler",
        "caribbean_sprinter_f",
        "slavic_heptathlete_f",
        "polynesian_thrower",
        "east_african_steepler_f",
        "iberian_vaulter",
        "brazilian_triple_jumper",
        "japanese_race_walker_f",
        "balkan_decathlete",
        "andes_marathoner_f",
        "maghreb_middle_distance",
        "oceanic_heptathlete_f",
        "caribbean_hurdler",
        "alpine_trail_runner_f",
        "celtic_hammer_thrower",
        "savanna_800m_champion_f",
        "patagonian_decathlete",
        "baltic_high_jumper_f",
        "anatolian_javelin_champion",
        "kenyan_steeple_record_f",
        "ethiopian_10000m_legend",
        "scandinavian_pole_queen_f",
        "jamaican_200m_phenom",
        "hellenic_pole_champion_f",
        "cuban_long_jump_king",
        "dutch_400m_hurdle_phenom_f",
        "czech_javelin_legend",
        "kenyan_800m_world_record",
        "swedish_pole_world_record",
        "american_100mh_queen_f",
        "norwegian_400mh_king",
        "ukrainian_high_jump_queen_f",
        "canadian_sprint_anchor",
        "australian_pole_champion_f",
        "botswana_200m_olympic_king",
        "saint_lucia_100m_queen_f",
    }
    assert set(bam.SKIN_PRESETS.keys()) == expected_presets, f"Unexpected presets: {bam.SKIN_PRESETS.keys()}"

    mh_blend = os.path.join(ROOT, "blender_athlete", "athlete_mh.blend")
    assert os.path.exists(mh_blend), f"Missing {mh_blend}"
    bpy.ops.wm.open_mainfile(filepath=mh_blend)

    body = bpy.data.objects.get("Athlete_Body")
    assert body is not None and body.type == "MESH", "Missing Athlete_Body in athlete_mh.blend"

    skin_mat = body.data.materials[0]
    assert skin_mat and skin_mat.use_nodes
    assert skin_mat.node_tree.nodes.get("VascularTendonBump") is not None, "Missing VascularTendonBump node"

    sk = body.data.shape_keys
    assert sk is not None, "Athlete_Body missing shape keys"
    basis = sk.key_blocks["Basis"].data
    for key_name in (
        "Breath_Heavy",
        "Flex_Effort",
        "Face_SprintEffort",
        "Face_FocusSquint",
        "Face_VictorySmile",
        "Face_FinishDip",
        "Flex_CalvesQuadExplode",
        "Face_PreStartBreath",
        "Flex_CoreLatBracing",
        "Face_VictoryRoar",
        "Flex_ShoulderTrapDrive",
        "Face_CheekBlowExhale",
        "Flex_GluteHamstringPush",
        "Face_BrowFurrowFocus",
        "Flex_ForearmGripVein",
        "Face_LipPressDetermination",
        "Flex_LatissimusSpread",
        "Face_JawClenchPower",
        "Flex_PectoralDeltoidDrive",
        "Face_NostrilFlareSprint",
        "Flex_NeckSternocleidoStrain",
        "Face_EyesWideAdrenaline",
        "Flex_TricepsExtensionSnap",
        "Face_ChinLiftTriumph",
        "Flex_ObliqueTorsoTwist",
        "Face_GrimaceLactateBurn",
        "Flex_GastrocnemiusSplit",
        "Face_SquintHeadwindGale",
        "Flex_SerratusRibExpansion",
        "Face_TongueOutVictory",
        "Flex_HipFlexorIliopsoas",
        "Face_BiteLipEffort",
        "Flex_DeltoidPosteriorCut",
        "Face_ExhalePuffRecovery",
        "Flex_AdductorGracilisCut",
        "Face_TeethGritMaxDrive",
        "Flex_BrachioradialisPump",
    ):
        kb = sk.key_blocks.get(key_name)
        assert kb is not None, f"Missing shape key: {key_name}"
        displaced = sum(1 for i in range(len(basis)) if (kb.data[i].co - basis[i].co).length > 0.0005)
        if key_name in ("Face_TongueOutVictory", "Flex_HipFlexorIliopsoas", "Face_BiteLipEffort", "Flex_DeltoidPosteriorCut", "Face_ExhalePuffRecovery", "Flex_AdductorGracilisCut", "Face_TeethGritMaxDrive", "Flex_BrachioradialisPump"):
            assert displaced >= 10, f"Shape key {key_name} displaced only {displaced} vertices"
        else:
            assert displaced >= 1, f"Shape key {key_name} displaced 0 vertices"
        max_delta = max((kb.data[i].co - basis[i].co).length for i in range(len(basis)))
        assert max_delta > 0.002, f"Shape key {key_name} has near-zero deformation ({max_delta})"

    fx_layer = body.data.color_attributes.get("Athletic_FX_Mask")
    assert fx_layer is not None, "Missing Athletic_FX_Mask color attribute"

    for act_name in (
        "Anim_BlockStart",
        "Anim_SprintCycle",
        "Anim_HurdleClearance",
        "Anim_VictoryLap",
        "Anim_WarmupSkip",
        "Anim_LongJumpTakeoff",
        "Anim_PoleVaultPlant",
        "Anim_JavelinRelease",
        "Anim_ShotPutGlide",
        "Anim_HighJumpFlop",
        "Anim_DiscusSpin",
        "Anim_FinishLineDip",
        "Anim_RelayHandoff",
        "Anim_PodiumSalute",
        "Anim_TripleJumpHopStep",
        "Anim_RaceWalkHipRoll",
        "Anim_SteepleWaterJump",
        "Anim_HammerTripleTurn",
        "Anim_CrouchSetHold",
        "Anim_FalseStartDisbelief",
        "Anim_BatonExchangeReach",
        "Anim_LongJumpSandLanding",
        "Anim_ShotPutSpinRelease",
        "Anim_StartingBlockPedalSet",
        "Anim_ExhaustedHandsOnKnees",
        "Anim_CrouchOnYourMarks",
        "Anim_PhotoFinishLeanExtreme",
        "Anim_MedalBitePose",
        "Anim_TrackWalkInWave",
        "Anim_HurdleTrailLegSnap",
        "Anim_DiscusPowerPosition",
        "Anim_CurveLeanSprint",
        "Anim_JavelinImpulseCrossStep",
        "Anim_PoleVaultBarClearance",
        "Anim_FalseStartBlockPullback",
        "Anim_400mLactateFinalGrind",
        "Anim_HighJumpBarArchClearance",
        "Anim_TripleJumpFinalExtension",
        "Anim_HurdleLeadArmDrive",
        "Anim_VictoryFlagDrapeWalk",
        "Anim_ShotPutPowerBlock",
        "Anim_SteepleBarrierDryClear",
        "Anim_StartingBlockKickTest",
        "Anim_RelayBlindTakeoff",
        "Anim_PoleVaultPlantTakeoff",
        "Anim_HammerReleaseFollowThrough",
        "Anim_RelayIncomingPassSweep",
        "Anim_LongJumpHitchKick",
        "Anim_WarmupDynamicLegSwing",
        "Anim_200mSlingshotExit",
        "Anim_JavelinBlockLegSnap",
        "Anim_VictoryCrownGesture",
    ):
        assert bpy.data.actions.get(act_name) is not None, f"Missing action {act_name}"

    import lib_kits as lk
    hb = lk.headband(body, name="Test_Headband")
    assert hb is not None and len(hb.data.polygons) > 20, "Headband mesh failed to build"
    watch = lk.sport_watch(body, name="Test_SportWatch", side=1)
    assert watch is not None and len(watch.data.polygons) > 40, "SportWatch mesh failed to build"
    glasses = lk.visor_glasses(body, name="Test_VisorGlasses")
    assert glasses is not None and len(glasses.data.polygons) > 40, "VisorGlasses mesh failed to build"
    medal = lk.championship_medal(body, name="Test_Medal")
    assert medal is not None and len(medal.data.polygons) > 40, "ChampionshipMedal mesh failed to build"
    baton = lk.relay_baton(body, name="Test_Baton", side=-1)
    assert baton is not None and len(baton.data.polygons) > 40, "RelayBaton mesh failed to build"
    knee = lk.knee_strap(body, name="Test_KneeStrap", side=1)
    assert knee is not None and len(knee.data.polygons) > 40, "KneeStrap mesh failed to build"
    pod = lk.chest_pod(body, name="Test_ChestPod")
    assert pod is not None and len(pod.data.polygons) > 40, "ChestPod mesh failed to build"
    thigh = lk.thigh_sleeve(body, name="Test_ThighSleeve", side=1)
    assert thigh is not None and len(thigh.data.polygons) > 40, "ThighSleeve mesh failed to build"
    gloves = lk.sprint_gloves(body, name="Test_SprintGloves", side=1)
    assert gloves is not None and len(gloves.data.polygons) > 40, "SprintGloves mesh failed to build"
    cap = lk.sprint_cap(body, name="Test_SprintCap")
    assert cap is not None and len(cap.data.polygons) > 40, "SprintCap mesh failed to build"
    ankle = lk.ankle_brace(body, name="Test_AnkleBrace", side=1)
    assert ankle is not None and len(ankle.data.polygons) > 40, "AnkleBrace mesh failed to build"
    gaiter = lk.neck_gaiter(body, name="Test_NeckGaiter")
    assert gaiter is not None and len(gaiter.data.polygons) > 40, "NeckGaiter mesh failed to build"
    nasal = lk.nasal_strip(body, name="Test_NasalStrip")
    assert nasal is not None and len(nasal.data.polygons) >= 24, "NasalStrip mesh failed to build"
    elbow = lk.elbow_sleeve(body, name="Test_ElbowSleeve", side=1)
    assert elbow is not None and len(elbow.data.polygons) > 40, "ElbowSleeve mesh failed to build"
    earp = lk.aero_earpieces(body, name="Test_AeroEarpieces")
    assert earp is not None and len(earp.data.polygons) > 40, "AeroEarpieces mesh failed to build"
    warmer = lk.arm_warmer(body, name="Test_ArmWarmer", side=1)
    assert warmer is not None and len(warmer.data.polygons) > 40, "ArmWarmer mesh failed to build"
    belt = lk.hydration_belt(body, name="Test_HydrationBelt")
    assert belt is not None and len(belt.data.polygons) > 40, "HydrationBelt mesh failed to build"
    kinesio = lk.kinesio_tape(body, name="Test_KinesioTape", side=1)
    assert kinesio is not None and len(kinesio.data.polygons) > 30, "KinesioTape mesh failed to build"
    gps = lk.gps_vest(body, name="Test_GpsVest")
    assert gps is not None and len(gps.data.polygons) > 40, "GpsVest mesh failed to build"
    achilles = lk.achilles_strap(body, name="Test_AchillesStrap", side=1)
    assert achilles is not None and len(achilles.data.polygons) > 30, "AchillesStrap mesh failed to build"
    hiptags = lk.hip_number_tags(body, name="Test_HipTags")
    assert hiptags is not None and len(hiptags.data.polygons) > 20, "HipNumberTags mesh failed to build"
    sweatbands = lk.wrist_sweatbands(body, name="Test_WristSweatbands", side=1)
    assert sweatbands is not None and len(sweatbands.data.polygons) > 30, "WristSweatbands mesh failed to build"
    laurel = lk.laurel_crown(body, name="Test_LaurelCrown")
    assert laurel is not None and len(laurel.data.polygons) > 60, "LaurelCrown mesh failed to build"
    protape = lk.pro_wrist_tape(body, name="Test_ProWristTape", side=1)
    assert protape is not None and len(protape.data.polygons) > 24, "ProWristTape mesh failed to build"
    icecollar = lk.ice_collar(body, name="Test_IceCollar")
    assert icecollar is not None and len(icecollar.data.polygons) > 50, "IceCollar mesh failed to build"
    shinguard = lk.shin_guard(body, name="Test_ShinGuard", side=1)
    assert shinguard is not None and len(shinguard.data.polygons) > 40, "ShinGuard mesh failed to build"
    anklechip = lk.ankle_chip(body, name="Test_AnkleChip", side=1)
    assert anklechip is not None and len(anklechip.data.polygons) > 40, "AnkleChip mesh failed to build"
    bicepband = lk.bicep_band(body, name="Test_BicepBand", side=1)
    assert bicepband is not None and len(bicepband.data.polygons) > 40, "BicepBand mesh failed to build"
    powerbelt = lk.power_belt(body, name="Test_PowerBelt")
    assert powerbelt is not None and len(powerbelt.data.polygons) > 40, "PowerBelt mesh failed to build"
    forearmguard = lk.forearm_guard(body, name="Test_ForearmGuard", side=1)
    assert forearmguard is not None and len(forearmguard.data.polygons) > 40, "ForearmGuard mesh failed to build"
    coolingvest = lk.cooling_vest(body, name="Test_CoolingVest")
    assert coolingvest is not None and len(coolingvest.data.polygons) > 40, "CoolingVest mesh failed to build"
    shoulderbrace = lk.shoulder_brace(body, name="Test_ShoulderBrace", side=1)
    assert shoulderbrace is not None and len(shoulderbrace.data.polygons) > 40, "ShoulderBrace mesh failed to build"
    oxygenmask = lk.oxygen_mask(body, name="Test_OxygenMask")
    assert oxygenmask is not None and len(oxygenmask.data.polygons) > 40, "OxygenMask mesh failed to build"
    quadstrap = lk.quad_strap(body, name="Test_QuadStrap", side=1)
    assert quadstrap is not None and len(quadstrap.data.polygons) > 30, "QuadStrap mesh failed to build"
    coolingshawl = lk.cooling_shawl(body, name="Test_CoolingShawl")
    assert coolingshawl is not None and len(coolingshawl.data.polygons) > 40, "CoolingShawl mesh failed to build"
    hamband = lk.hamstring_band(body, name="Test_HamstringBand", side=1)
    assert hamband is not None and len(hamband.data.polygons) > 40, "HamstringBand mesh failed to build"
    sash = lk.championship_sash(body, name="Test_ChampionshipSash")
    assert sash is not None and len(sash.data.polygons) > 40, "ChampionshipSash mesh failed to build"
    clavtape = lk.clavicle_tape(body, name="Test_ClavicleTape", side=1)
    assert clavtape is not None and len(clavtape.data.polygons) > 40, "ClavicleTape mesh failed to build"
    aerohood = lk.aero_hood(body, name="Test_AeroHood")
    assert aerohood is not None and len(aerohood.data.polygons) > 40, "AeroHood mesh failed to build"
    lumbartape = lk.lumbar_tape(body, name="Test_LumbarTape", side=1)
    assert lumbartape is not None and len(lumbartape.data.polygons) > 40, "LumbarTape mesh failed to build"
    aerovest = lk.aerogel_vest(body, name="Test_AerogelVest")
    assert aerovest is not None and len(aerovest.data.polygons) > 40, "AerogelVest mesh failed to build"
    patband = lk.patella_band(body, name="Test_PatellaBand", side=1)
    assert patband is not None and len(patband.data.polygons) > 40, "PatellaBand mesh failed to build"
    hydrovest = lk.hydration_vest(body, name="Test_HydrationVest")
    assert hydrovest is not None and len(hydrovest.data.polygons) > 40, "HydrationVest mesh failed to build"
    print(f"[PASS] Athlete MH: 40 presets, 52 actions, VascularTendonBump, 37 shape keys, Athletic_FX_Mask, quadstrap ({len(quadstrap.data.polygons)}), coolingshawl ({len(coolingshawl.data.polygons)}), hamband ({len(hamband.data.polygons)}), sash ({len(sash.data.polygons)}), clavtape ({len(clavtape.data.polygons)}), aerohood ({len(aerohood.data.polygons)}), lumbartape ({len(lumbartape.data.polygons)}), aerovest ({len(aerovest.data.polygons)}), patband ({len(patband.data.polygons)}), hydrovest ({len(hydrovest.data.polygons)})")


def verify_wardrobe():
    import kit_catalog as kc

    assert os.path.isdir(os.path.join(ROOT, "unity", "Assets")), "Missing unity/Assets directory"
    assert len(kc.MESHES) == 60, f"Expected 60 mesh keys, got {len(kc.MESHES)}"
    assert len(kc.SETS) == 63, f"Expected 63 sets, got {len(kc.SETS)}"
    assert len(kc.ITEMS) == 296, f"Expected 296 items, got {len(kc.ITEMS)}"
    for key in ("singlet_aero", "sleeve_calf", "sleeve_watch", "sleeve_glasses", "sleeve_knee", "sleeve_thigh", "sleeve_gloves", "sleeve_ankle", "sleeve_baton", "sleeve_elbow", "sleeve_arm_warmer", "sleeve_kinesio", "sleeve_achilles", "sleeve_sweatband", "sleeve_pro_tape", "sleeve_shin_guard", "sleeve_bicep_band", "sleeve_forearm_guard", "sleeve_shoulder_brace", "sleeve_quad_strap", "sleeve_hamstring_band", "sleeve_clavicle_tape", "sleeve_lumbar_tape", "sleeve_patella_band", "bib_wr", "bib_medal", "bib_pod", "bib_cap", "bib_gaiter", "bib_nasal", "bib_headband", "bib_earpieces", "bib_hydration_belt", "bib_gps_vest", "bib_hip_tags", "bib_laurel", "bib_ice_collar", "bib_ankle_chip", "bib_power_belt", "bib_cooling_vest", "bib_oxygen_mask", "bib_cooling_shawl", "bib_championship_sash", "bib_aero_hood", "bib_aerogel_vest", "bib_hydration_vest"):
        assert key in kc.MESHES, f"Missing mesh key: {key}"
    for sid in ("olympus", "cyber", "magma", "valkyrie", "hermes", "frost", "dragon", "quantum", "neon", "emerald", "void", "gladiator", "steam", "ninja", "cosmo", "spectre", "robot", "alien", "dark_angel", "phoenix", "diamond", "titan", "sonic", "apollo", "nomad", "hyperion", "valhalla", "celestial", "chronos", "solaris", "tempest", "aether", "vanguard", "olympia", "zenith", "atlas", "zephyr", "spartan", "stratos", "altitude", "vulcan", "bohemia", "aurora", "imperium", "velocity", "nordic", "solstice", "maple", "southern", "kalahari", "carib"):
        assert sid in kc.SETS, f"Missing set: {sid}"

    wardrobe_blend = os.path.join(ROOT, "blender_athlete", "athlete_wardrobe.blend")
    assert os.path.exists(wardrobe_blend), f"Missing {wardrobe_blend}"
    bpy.ops.wm.open_mainfile(filepath=wardrobe_blend)

    obj_names = set(bpy.data.objects.keys())
    for mesh_key in kc.used_meshes():
        found = any(n == mesh_key or n.startswith(mesh_key + "_") for n in obj_names)
        assert found, f"Built mesh object missing in athlete_wardrobe.blend for key: {mesh_key}"

    import build_kits as bk
    for pat in ("carbon_hex", "iridescent", "chevron", "topo_lines", "hologram_grid", "gold_leaf", "dragon_scales", "quantum_pulse", "neon_circuit", "emerald_weave", "void_starfield", "damascus_bronze", "steampunk_brass", "carbon_stealth", "cosmic_nebula", "spectral_ghost", "titanium_plates", "biolum_alien", "feathered_obsidian", "phoenix_ember", "diamond_prism", "titan_granite", "sonic_shockwave", "apollo_radiance", "nomad_dune", "hyperion_plasma", "valhalla_aurora", "celestial_nova", "chronos_grid", "solaris_corona", "tempest_vortex", "aether_prism", "vanguard_kevlar", "olympia_gilded", "zenith_horizon", "atlas_titanium", "zephyr_stream", "spartan_bronze", "stratos_ion", "altitude_hypoxia", "vulcan_obsidian", "bohemia_crystal", "aurora_polar", "imperium_marble", "velocity_slipstream", "nordic_frostline", "solstice_halo", "maple_crimson", "southern_gold", "kalahari_sky", "carib_turquoise"):
        mat = bk.fabric_material(
            f"Test_{pat}",
            dict(primary="#121418", secondary="#1B3FCB", accent="#00E5FF"),
            pat,
        )
        assert mat is not None and mat.use_nodes and mat.node_tree.nodes.get("Principled BSDF") is not None

    cs_path = os.path.join(ROOT, "blender_athlete", "export", "AthleteWardrobeCatalog.cs")
    director_cs_path = os.path.join(ROOT, "blender_athlete", "export", "RunningGameRealismDirector.cs")
    manifest_path = os.path.join(ROOT, "blender_athlete", "export", "unity_athlete_manifest.json")
    assert os.path.exists(cs_path), f"Missing {cs_path}"
    assert os.path.exists(director_cs_path), f"Missing {director_cs_path}"
    assert os.path.exists(manifest_path), f"Missing {manifest_path}"
    with open(manifest_path, encoding="utf-8") as fh:
        manifest = json.load(fh)
    assert len(manifest["presets"]) == 40
    assert len(manifest["shape_keys"]) == 37
    assert len(manifest["animation_actions"]) == 52
    assert len(manifest["animation_clips"]) == 52
    assert len(manifest["mesh_prefabs"]) == 60
    assert len(manifest["items"]) == 296
    assert len(manifest["sets"]) == 63
    cs_txt = open(cs_path, encoding="utf-8").read()
    for sym in ("SkinPresetDef", "MeshPrefabDef", "AnimationClipDef", "AnimationClips", "ShapeKeys", "czech_javelin_legend", "swedish_pole_world_record", "norwegian_400mh_king", "canadian_sprint_anchor", "botswana_200m_olympic_king", "saint_lucia_100m_queen_f", "Anim_VictoryFlagDrapeWalk", "Anim_ShotPutPowerBlock", "Anim_PoleVaultPlantTakeoff", "Anim_WarmupDynamicLegSwing", "Anim_200mSlingshotExit", "Anim_JavelinBlockLegSnap", "Anim_VictoryCrownGesture", "quadstrap_bohemia", "shawl_aurora", "sash_imperium", "hamband_velocity", "clavtape_nordic", "hood_solstice", "lumbartape_maple", "aerovest_southern", "patella_kalahari", "hydrovest_carib"):
        assert sym in cs_txt, f"Missing symbol {sym} in AthleteWardrobeCatalog.cs"
    director_txt = open(director_cs_path, encoding="utf-8").read()
    for sym in ("RunnerWardrobeAndExertionController", "WorldEnvironmentDirector", "SetTrackAndWeatherState", "StadiumBroadcastAndCameraDirector", "FieldEventOfficiatingDirector", "AthleteFootIKAndAudioController", "ConfigureBiomechanicsAndAudio", "RaceTimingAndPhotoFinishDirector", "UpdateSplitTelemetry", "TriggerPhotoFinishCapture", "CareerRaceSessionBridge", "SyncCareerRaceOutcome", "LactateAndBiometricsHudDirector", "UpdateLiveBiometrics", "StartBlockFalseStartAndAudioDirector", "ConfigureStartBlockSensors", "TriggerElectronicGunAndRecall", "CrowdAcousticAndAtmosphereDirector", "UpdateCrowdExcitementAndChants", "StadiumDroneAndLaserShowDirector", "UpdateAerialBroadcastAndLasers", "RelayAndFieldTelemetryDirector", "UpdateRelayAndFieldTelemetry", "StadiumScoreboardAndRibbonDirector", "UpdateGiantScoreboardAndLedRibbon"):
        assert sym in director_txt, f"Missing runtime controller symbol {sym} in RunningGameRealismDirector.cs"

    print(f"[PASS] Wardrobe & Unity Export: {len(kc.MESHES)} meshes, {len(kc.ITEMS)} items, {len(kc.SETS)} sets, CS + JSON manifest verified")


def verify_campus_world_realism():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene

    def add_mat_obj(obj_name, mat_name):
        mat = bpy.data.materials.new(mat_name)
        mat.use_nodes = True
        me = bpy.data.meshes.new(obj_name + "_Mesh")
        me.from_pydata([(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)], [], [(0, 1, 2, 3)])
        me.materials.append(mat)
        obj = bpy.data.objects.new(obj_name, me)
        sc.collection.objects.link(obj)
        return obj, mat

    add_mat_obj("Test_Track", "MAT_Track_Main")
    add_mat_obj("Test_Plaza", "Concrete_Plaza")
    add_mat_obj("Test_Statue", "Bronze_TestStatue")
    add_mat_obj("Test_Bench", "Wood_Bench")
    add_mat_obj("Test_Road", "Asphalt_Road")
    add_mat_obj("Test_Glass", "Glass_Facade")

    storm_mat = bpy.data.materials.new("GW_Storm_Cloud")
    storm_mat.use_nodes = True
    st_nodes = storm_mat.node_tree.nodes
    st_nodes.clear()
    st_out = st_nodes.new("ShaderNodeOutputMaterial")
    st_vol = st_nodes.new("ShaderNodeVolumePrincipled")
    st_vol.inputs["Density"].default_value = 0.16
    storm_mat.node_tree.links.new(st_vol.outputs["Volume"], st_out.inputs["Volume"])

    # Synthetic fountain + stone material with albedo image node so finish_fountain_stone runs cleanly
    stone_mat = bpy.data.materials.new("GW_Fountain_Stone_Mat")
    stone_mat.use_nodes = True
    sm_nodes, sm_links = stone_mat.node_tree.nodes, stone_mat.node_tree.links
    sm_bsdf = sm_nodes["Principled BSDF"]
    img_node = sm_nodes.new("ShaderNodeTexImage")
    fake_img = bpy.data.images.new("dummy_albedo.png", 4, 4)
    fake_img.filepath = "//dummy_albedo.png"
    img_node.image = fake_img
    sm_links.new(img_node.outputs["Color"], sm_bsdf.inputs["Base Color"])

    for f_name, loc in [
        ("GW_Fountain_Basin_SE", (120.0, -120.0, 0.45)),
        ("GW_Fountain_Pool_SE", (120.0, -120.0, 0.47)),
        ("GW_Fountain_Jets_SE", (120.0, -120.0, 0.0)),
        ("GW_Fountain_Tiers_SE", (120.0, -120.0, 0.0)),
    ]:
        me = bpy.data.meshes.new(f_name)
        me.from_pydata([(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)], [], [(0, 1, 2, 3)])
        me.materials.append(stone_mat)
        ob = bpy.data.objects.new(f_name, me)
        ob.location = loc
        sc.collection.objects.link(ob)

    spec = importlib.util.spec_from_file_location("runcyra_surface", os.path.join(ROOT, "blender_campus", "realism_surface.py"))
    rs = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(rs)
    res = rs.apply(sc)

    assert bpy.data.materials["MAT_Track_Main"].node_tree.nodes.get("RC_TartanBump") is not None
    assert bpy.data.materials["Concrete_Plaza"].node_tree.nodes.get("RC_ConcreteBump") is not None
    assert bpy.data.materials["Bronze_TestStatue"].node_tree.nodes.get("RC_StatueMicroNormal") is not None
    assert bpy.data.materials["Wood_Bench"].node_tree.nodes.get("RC_WoodBump") is not None
    assert bpy.data.materials["Asphalt_Road"].node_tree.nodes.get("RC_AsphaltBump") is not None
    assert bpy.data.materials["Glass_Facade"].node_tree.nodes.get("RC_GlassSpecNoise") is not None
    glass_bsdf = next(n for n in bpy.data.materials["Glass_Facade"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    assert abs(glass_bsdf.inputs["Coat Weight"].default_value - 0.35) < 0.01

    clear_water = bpy.data.materials.get("RC_Fountain_ClearWater")
    assert clear_water and clear_water.node_tree.nodes.get("RC_Fountain_WaveDrift") is not None
    for j in range(6):
        assert sc.objects.get(f"GW_Fountain_SprayCone_SE_{j}") is not None
        assert sc.objects.get(f"GW_Fountain_Droplets_SE_{j}") is not None

    statue_poses = set()
    statue_sigs = set()
    for hname in (
        "RC_HeroStatue_Museum",
        "RC_HeroStatue_StadiumPlaza",
        "RC_HeroStatue_Promenade",
        "RC_HeroStatue_Warmup",
        "RC_HeroStatue_Lab",
    ):
        st = sc.objects.get(hname)
        assert st is not None, f"Missing hero statue {hname}"
        statue_poses.add(st.get("statue_pose"))
        verts = st.data.vertices
        assert verts and not any(v.co.x != v.co.x or v.co.y != v.co.y or v.co.z != v.co.z for v in verts[:200]), f"NaN in {hname}"
        bb = tuple(round(max(v.co[k] for v in verts) - min(v.co[k] for v in verts), 3) for k in range(3))
        statue_sigs.add(bb)
    assert len(statue_poses) == 5 and None not in statue_poses, f"Expected 5 distinct statue poses, got {statue_poses}"
    assert len(statue_sigs) >= 4, f"Expected distinct posed geometry bounds, got {statue_sigs}"

    for s_idx in range(4):
        sp = sc.objects.get(f"RC_Track_Sprinter_{s_idx:02d}")
        assert sp is not None and sp.animation_data and len(sp.animation_data.drivers) >= 4, f"Missing animated sprinter {s_idx}"

    sc.frame_set(1)
    p1 = sc.objects["RC_Track_Sprinter_00"].location.copy()
    sc.frame_set(40)
    p40 = sc.objects["RC_Track_Sprinter_00"].location.copy()
    assert (p40 - p1).length > 5.0, f"Sprinter animation did not advance along oval: {p1} -> {p40}"

    assert sc.objects.get("RC_Olympic_Cauldron_Flame_0") is not None
    assert sc.objects.get("RC_Victory_Podium") is not None
    assert sc.objects.get("RC_Track_Hurdler_00") is not None
    assert sc.objects.get("RC_Track_Hurdler_01") is not None
    assert sc.objects.get("RC_Infield_FlyingJavelin") is not None
    assert sc.objects.get("RC_Infield_DiscusThrower") is not None
    assert sc.objects.get("RC_Infield_HighJumper") is not None
    assert sc.objects.get("RC_Infield_PoleVaulter") is not None
    assert "TIME_OF_DAY" in sc
    sc.frame_set(1)
    j1 = sc.objects["RC_Infield_FlyingJavelin"].location.copy()
    sc.frame_set(25)
    j25 = sc.objects["RC_Infield_FlyingJavelin"].location.copy()
    assert (j25 - j1).length > 5.0, f"Flying javelin animation did not advance: {j1} -> {j25}"
    pv1 = sc.objects["RC_Infield_PoleVaulter"].location.copy()
    sc.frame_set(45)
    pv45 = sc.objects["RC_Infield_PoleVaulter"].location.copy()
    assert (pv45 - pv1).length > 1.0, f"Pole vaulter animation did not advance: {pv1} -> {pv45}"

    assert "SEASON" in sc
    assert sc.objects.get("RC_Seasonal_Tree_00") is not None
    assert all(sc.objects.get(f"RC_SkyBeam_{i:02d}") is not None for i in range(8))
    assert all(sc.objects.get(f"RC_River_Skiff_{i:02d}") is not None for i in range(3))
    assert all(sc.objects.get(f"RC_Sky_Bird_{i:02d}") is not None for i in range(6))
    for i in range(12):
        wk = sc.objects.get(f"RC_Promenade_Walker_{i:02d}")
        assert wk is not None and wk.animation_data and len(wk.animation_data.drivers) >= 4
    for i in range(3):
        dr = sc.objects.get(f"RC_Broadcast_Drone_{i:02d}")
        assert dr is not None and dr.animation_data and len(dr.animation_data.drivers) >= 4
    for i in range(4):
        ws = sc.objects.get(f"RC_Warmup_Sprinter_{i:02d}")
        assert ws is not None and ws.animation_data and len(ws.animation_data.drivers) >= 3
    for i in range(2):
        wt = sc.objects.get(f"RC_Warmup_Stretcher_{i:02d}")
        assert wt is not None and wt.animation_data and len(wt.animation_data.drivers) >= 2
    for i in range(2):
        ro = sc.objects.get(f"RC_Relay_Outgoing_{i:02d}")
        ri = sc.objects.get(f"RC_Relay_Incoming_{i:02d}")
        rb = sc.objects.get(f"RC_Relay_Baton_{i:02d}")
        assert ro is not None and ro.animation_data and len(ro.animation_data.drivers) >= 3
        assert ri is not None and ri.animation_data and len(ri.animation_data.drivers) >= 3
        assert rb is not None and rb.animation_data and len(rb.animation_data.drivers) >= 2
    for i in range(3):
        pm = sc.objects.get(f"RC_Podium_Medalist_{i:02d}")
        assert pm is not None and pm.animation_data and len(pm.animation_data.drivers) >= 2
    sc.frame_set(1)
    wk1 = sc.objects["RC_Promenade_Walker_00"].location.copy()
    dr1 = sc.objects["RC_Broadcast_Drone_00"].location.copy()
    ws1 = sc.objects["RC_Warmup_Sprinter_00"].location.copy()
    rb1 = sc.objects["RC_Relay_Baton_00"].location.copy()
    sc.frame_set(40)
    wk40 = sc.objects["RC_Promenade_Walker_00"].location.copy()
    dr40 = sc.objects["RC_Broadcast_Drone_00"].location.copy()
    ws40 = sc.objects["RC_Warmup_Sprinter_00"].location.copy()
    rb40 = sc.objects["RC_Relay_Baton_00"].location.copy()
    assert (wk40 - wk1).length > 1.0, f"Promenade walker did not advance: {wk1} -> {wk40}"
    assert (dr40 - dr1).length > 5.0, f"Broadcast drone did not advance: {dr1} -> {dr40}"
    assert (ws40 - ws1).length > 1.0, f"Warmup sprinter did not advance: {ws1} -> {ws40}"
    assert (rb40 - rb1).length > 1.0, f"Relay baton did not advance: {rb1} -> {rb40}"
    sc["SEASON"] = 2
    sc["TIME_OF_DAY"] = 21.0
    sc.frame_set(15)

    assert "WEATHER" in sc
    sc["WEATHER"] = 0
    sc.frame_set(10)
    sc["WEATHER"] = 2
    sc.frame_set(11)
    veil0 = sc.objects.get("RC_GlobalRainVeil_0")
    assert veil0 is not None and veil0.animation_data and len(veil0.animation_data.drivers) >= 1

    for i in range(24):
        fl = sc.objects.get(f"RC_Matchday_Flag_{i:02d}")
        assert fl is not None and fl.animation_data and len(fl.animation_data.drivers) >= 1

    for i in range(4):
        for k in range(3):
            puff = sc.objects.get(f"RC_Kiosk_Steam_{i}_{k}")
            assert puff is not None and puff.animation_data and len(puff.animation_data.drivers) >= 2

    for npc in ("RC_NPC_Deer_0", "RC_NPC_Goat_0", "RC_NPC_JumpingFish_0", "RC_NPC_Crab_0", "RC_NPC_Lizard_0"):
        ob = sc.objects.get(npc)
        assert ob is not None and ob.animation_data and len(ob.animation_data.drivers) >= 1, f"Missing animated NPC {npc}"

    assert sc.objects.get("RC_Marathon_InflatableArch") is not None
    for i in range(2):
        assert sc.objects.get(f"RC_AidStation_Table_{i:02d}") is not None
        assert sc.objects.get(f"RC_AidStation_Canopy_{i:02d}") is not None
    for i in range(4):
        assert sc.objects.get(f"RC_AidStation_CupCluster_{i:02d}") is not None
        vol = sc.objects.get(f"RC_AidStation_Volunteer_{i:02d}")
        assert vol is not None and vol.animation_data and len(vol.animation_data.drivers) >= 2
    for i in range(2):
        sr = sc.objects.get(f"RC_Steeple_Runner_{i:02d}")
        sp = sc.objects.get(f"RC_Steeple_SplashRing_{i:02d}")
        assert sr is not None and sr.animation_data and len(sr.animation_data.drivers) >= 2
        assert sp is not None and sp.animation_data and len(sp.animation_data.drivers) >= 3
    for i in range(3):
        fp = sc.objects.get(f"RC_Finish_Photographer_{i:02d}")
        ff = sc.objects.get(f"RC_Finish_Flash_{i:02d}")
        assert fp is not None and fp.animation_data and len(fp.animation_data.drivers) >= 1
        assert ff is not None and ff.animation_data and len(ff.animation_data.drivers) >= 3

    assert res.get("world_life", {}).get("warmup_hurdle_drills") == {"hurdles": 3, "hurdlers": 2, "coaches": 2}
    for i in range(3):
        assert sc.objects.get(f"RC_Warmup_Hurdle_{i:02d}") is not None
    for i in range(2):
        wh = sc.objects.get(f"RC_Warmup_Hurdler_{i:02d}")
        tc = sc.objects.get(f"RC_Trackside_Coach_{i:02d}")
        sw = sc.objects.get(f"RC_Coach_Stopwatch_{i:02d}")
        assert wh is not None and wh.animation_data and len(wh.animation_data.drivers) >= 3
        assert tc is not None and tc.animation_data and len(tc.animation_data.drivers) >= 1
        assert sw is not None and sw.animation_data and len(sw.animation_data.drivers) >= 1
    sc.frame_set(1)
    wh1 = sc.objects["RC_Warmup_Hurdler_00"].location.copy()
    sc.frame_set(40)
    wh40 = sc.objects["RC_Warmup_Hurdler_00"].location.copy()
    assert (wh40 - wh1).length > 1.0, f"Warmup hurdler did not advance: {wh1} -> {wh40}"

    assert res.get("world_life", {}).get("throws_practice_cage") == {"cages": 2, "throwers": 2, "javelins": 2}
    for i in range(2):
        assert sc.objects.get(f"RC_Warmup_ThrowCage_{i:02d}") is not None
        wt = sc.objects.get(f"RC_Warmup_Thrower_{i:02d}")
        pj = sc.objects.get(f"RC_Warmup_PracticeJav_{i:02d}")
        assert wt is not None and wt.animation_data and len(wt.animation_data.drivers) >= 1
        assert pj is not None and pj.animation_data and len(pj.animation_data.drivers) >= 3
    sc.frame_set(1)
    pj1 = sc.objects["RC_Warmup_PracticeJav_00"].location.copy()
    sc.frame_set(30)
    pj30 = sc.objects["RC_Warmup_PracticeJav_00"].location.copy()
    assert (pj30 - pj1).length > 3.0, f"Practice javelin did not fly: {pj1} -> {pj30}"

    assert res.get("world_life", {}).get("physio_and_mist_fans") == {"tents": 2, "tables": 2, "athletes": 2, "fans": 2, "plumes": 2}
    for i in range(2):
        assert sc.objects.get(f"RC_Physio_Canopy_{i:02d}") is not None
        assert sc.objects.get(f"RC_Physio_Table_{i:02d}") is not None
        pa = sc.objects.get(f"RC_Physio_Athlete_{i:02d}")
        mf = sc.objects.get(f"RC_Cooling_MistFan_{i:02d}")
        mp = sc.objects.get(f"RC_Cooling_MistPlume_{i:02d}")
        assert pa is not None and pa.animation_data and len(pa.animation_data.drivers) >= 1
        assert mf is not None and mf.animation_data and len(mf.animation_data.drivers) >= 1
        assert mp is not None and mp.animation_data and len(mp.animation_data.drivers) >= 4
    sc.frame_set(1)
    mp1 = sc.objects["RC_Cooling_MistPlume_00"].location.copy()
    sc.frame_set(20)
    mp20 = sc.objects["RC_Cooling_MistPlume_00"].location.copy()
    assert (mp20 - mp1).length > 0.2, f"Mist plume did not drift: {mp1} -> {mp20}"

    assert res.get("world_life", {}).get("fan_zone_and_accreditation") == {"stage": 1, "supporters": 4, "accreditation_arch": 1, "scanners": 2}
    assert sc.objects.get("RC_FanZone_Stage") is not None
    assert sc.objects.get("RC_FanZone_Screen") is not None
    assert sc.objects.get("RC_Accreditation_Arch") is not None
    for s_idx in range(2):
        assert sc.objects.get(f"RC_Accreditation_Scanner_{s_idx:02d}") is not None
    for i in range(4):
        sup = sc.objects.get(f"RC_FanZone_Supporter_{i:02d}")
        assert sup is not None and sup.animation_data and len(sup.animation_data.drivers) >= 2
    sc.frame_set(1)
    sup1 = sc.objects["RC_FanZone_Supporter_00"].location.copy()
    sc.frame_set(10)
    sup10 = sc.objects["RC_FanZone_Supporter_00"].location.copy()
    assert (sup10 - sup1).length > 0.05, f"Fan-zone supporter did not bounce: {sup1} -> {sup10}"

    assert res.get("world_life", {}).get("team_bus_and_media_scrum") == {"buses": 2, "carpet": 1, "athletes": 3, "cameramen": 2}
    assert sc.objects.get("RC_VIP_ArrivalCarpet") is not None
    for b_idx in range(2):
        assert sc.objects.get(f"RC_Team_CoachBus_{b_idx:02d}") is not None
        mc = sc.objects.get(f"RC_Media_Cameraman_{b_idx:02d}")
        assert mc is not None and mc.animation_data and len(mc.animation_data.drivers) >= 1
    for a_idx in range(3):
        aa = sc.objects.get(f"RC_Arriving_Athlete_{a_idx:02d}")
        assert aa is not None and aa.animation_data and len(aa.animation_data.drivers) >= 3
    sc.frame_set(1)
    aa1 = sc.objects["RC_Arriving_Athlete_00"].location.copy()
    sc.frame_set(30)
    aa30 = sc.objects["RC_Arriving_Athlete_00"].location.copy()
    assert (aa30 - aa1).length > 0.5, f"Arriving athlete did not advance: {aa1} -> {aa30}"

    assert res.get("world_life", {}).get("doping_control_and_hydration") == {"pavilion": 1, "slush_bar": 1, "chaperones": 2, "walkers": 2}
    assert sc.objects.get("RC_DopingControl_Pavilion") is not None
    assert sc.objects.get("RC_Hydration_SlushBar") is not None
    for idx in range(2):
        mc = sc.objects.get(f"RC_Medical_Chaperone_{idx:02d}")
        cw = sc.objects.get(f"RC_Cooldown_Walker_{idx:02d}")
        assert mc is not None and mc.animation_data and len(mc.animation_data.drivers) >= 1
        assert cw is not None and cw.animation_data and len(cw.animation_data.drivers) >= 3
    sc.frame_set(1)
    cw1 = sc.objects["RC_Cooldown_Walker_00"].location.copy()
    sc.frame_set(30)
    cw30 = sc.objects["RC_Cooldown_Walker_00"].location.copy()
    assert (cw30 - cw1).length > 0.5, f"Cooldown walker did not advance: {cw1} -> {cw30}"

    assert res.get("world_life", {}).get("hypoxic_and_biomech_lab") == {"chamber": 1, "force_runway": 1, "runners": 2, "scientists": 2}
    assert sc.objects.get("RC_Hypoxic_ChamberPod") is not None
    assert sc.objects.get("RC_Biomech_ForcePlateRunway") is not None
    for idx in range(2):
        tr = sc.objects.get(f"RC_Hypoxic_TreadmillRunner_{idx:02d}")
        bs = sc.objects.get(f"RC_Biomech_Scientist_{idx:02d}")
        assert tr is not None and tr.animation_data and len(tr.animation_data.drivers) >= 2
        assert bs is not None and bs.animation_data and len(bs.animation_data.drivers) >= 1
    sc.frame_set(1)
    tr1 = sc.objects["RC_Hypoxic_TreadmillRunner_00"].location.copy()
    sc.frame_set(25)
    tr25 = sc.objects["RC_Hypoxic_TreadmillRunner_00"].location.copy()
    assert (tr25 - tr1).length > 0.03, f"Treadmill runner did not bounce: {tr1} -> {tr25}"

    assert res.get("world_life", {}).get("press_mixed_zone_and_trophy") == {"backdrop": 1, "trophy": 1, "reporters": 2, "interviewees": 2}
    assert sc.objects.get("RC_MixedZone_SponsorWall") is not None
    assert sc.objects.get("RC_TrophyPlaza_Pedestal") is not None
    cup = sc.objects.get("RC_TrophyPlaza_CrystalCup")
    assert cup is not None and cup.animation_data and len(cup.animation_data.drivers) >= 2
    for idx in range(2):
        rp = sc.objects.get(f"RC_MixedZone_Reporter_{idx:02d}")
        iv = sc.objects.get(f"RC_MixedZone_Interviewee_{idx:02d}")
        assert rp is not None and rp.animation_data and len(rp.animation_data.drivers) >= 1
        assert iv is not None and iv.animation_data and len(iv.animation_data.drivers) >= 2
    sc.frame_set(1)
    cup_r1 = sc.objects["RC_TrophyPlaza_CrystalCup"].rotation_euler.z
    sc.frame_set(25)
    cup_r25 = sc.objects["RC_TrophyPlaza_CrystalCup"].rotation_euler.z
    assert abs(cup_r25 - cup_r1) > 0.5, f"Trophy cup did not spin: {cup_r1} -> {cup_r25}"

    assert res.get("world_life", {}).get("ceremonial_band_and_pyro") == {"stage": 1, "musicians": 4, "nozzles": 3, "sparks": 3}
    assert sc.objects.get("RC_BandStage_Platform") is not None
    for idx in range(4):
        bm = sc.objects.get(f"RC_Band_Musician_{idx:02d}")
        assert bm is not None and bm.animation_data and len(bm.animation_data.drivers) >= 2
    for idx in range(3):
        nz = sc.objects.get(f"RC_Pyro_FountainNozzle_{idx:02d}")
        sp = sc.objects.get(f"RC_Pyro_SparkColumn_{idx:02d}")
        assert nz is not None and sp is not None and sp.animation_data and len(sp.animation_data.drivers) >= 2
    sc.frame_set(1)
    sp_r1 = sc.objects["RC_Pyro_SparkColumn_00"].rotation_euler.z
    sc.frame_set(25)
    sp_r25 = sc.objects["RC_Pyro_SparkColumn_00"].rotation_euler.z
    assert abs(sp_r25 - sp_r1) > 0.5, f"Pyro spark column did not spin: {sp_r1} -> {sp_r25}"

    assert res.get("world_life", {}).get("call_room_and_roster_boards") == {"canopy": 1, "boards": 2, "marshalls": 2, "athletes": 3}
    assert sc.objects.get("RC_CallRoom_CanopyTent") is not None
    for idx in range(2):
        bd = sc.objects.get(f"RC_CallRoom_RosterBoard_{idx:02d}")
        ms = sc.objects.get(f"RC_CallRoom_Marshall_{idx:02d}")
        assert bd is not None and bd.animation_data and len(bd.animation_data.drivers) >= 2
        assert ms is not None and ms.animation_data and len(ms.animation_data.drivers) >= 1
    for idx in range(3):
        aq = sc.objects.get(f"RC_CallRoom_AthleteQueue_{idx:02d}")
        assert aq is not None and aq.animation_data and len(aq.animation_data.drivers) >= 2
    sc.frame_set(1)
    aq_z1 = sc.objects["RC_CallRoom_AthleteQueue_00"].location.z
    sc.frame_set(7)
    aq_z7 = sc.objects["RC_CallRoom_AthleteQueue_00"].location.z
    assert abs(aq_z7 - aq_z1) > 0.03, f"Call-room athlete did not animate: {aq_z1} -> {aq_z7}"

    assert res.get("world_life", {}).get("implement_control_and_wind_pod") == {"pavilion": 1, "tables": 2, "rotors": 2, "inspectors": 2}
    assert sc.objects.get("RC_TechControl_Pavilion") is not None
    for idx in range(2):
        tb = sc.objects.get(f"RC_TechControl_ScannerTable_{idx:02d}")
        rt = sc.objects.get(f"RC_WindPod_TurbineRotor_{idx:02d}")
        ins = sc.objects.get(f"RC_TechControl_Inspector_{idx:02d}")
        assert tb is not None
        assert rt is not None and rt.animation_data and len(rt.animation_data.drivers) >= 1
        assert ins is not None and ins.animation_data and len(ins.animation_data.drivers) >= 2
    sc.frame_set(1)
    rt_r1 = sc.objects["RC_WindPod_TurbineRotor_00"].rotation_euler.y
    sc.frame_set(25)
    rt_r25 = sc.objects["RC_WindPod_TurbineRotor_00"].rotation_euler.y
    assert abs(rt_r25 - rt_r1) > 1.0, f"Wind-pod turbine rotor did not spin: {rt_r1} -> {rt_r25}"

    assert res.get("world_life", {}).get("medal_engraving_and_cryo_pods") == {"booth": 1, "laser_arms": 2, "capsules": 2, "vapor_rings": 2}
    assert sc.objects.get("RC_Engraving_KioskBooth") is not None
    for idx in range(2):
        arm = sc.objects.get(f"RC_Engraving_LaserArm_{idx:02d}")
        cap = sc.objects.get(f"RC_CryoSauna_Capsule_{idx:02d}")
        vap = sc.objects.get(f"RC_CryoSauna_VaporRing_{idx:02d}")
        assert cap is not None
        assert arm is not None and arm.animation_data and len(arm.animation_data.drivers) >= 2
        assert vap is not None and vap.animation_data and len(vap.animation_data.drivers) >= 2
    sc.frame_set(1)
    vap_r1 = sc.objects["RC_CryoSauna_VaporRing_00"].rotation_euler.z
    arm_r1 = sc.objects["RC_Engraving_LaserArm_00"].rotation_euler.z
    sc.frame_set(9)
    arm_r9 = sc.objects["RC_Engraving_LaserArm_00"].rotation_euler.z
    sc.frame_set(25)
    vap_r25 = sc.objects["RC_CryoSauna_VaporRing_00"].rotation_euler.z
    assert abs(vap_r25 - vap_r1) > 1.0, f"Cryo vapor ring did not spin: {vap_r1} -> {vap_r25}"
    assert abs(arm_r9 - arm_r1) > 0.1, f"Engraving laser arm did not sweep: {arm_r1} -> {arm_r9}"

    print(f"[PASS] Campus World Realism: {res}")


def verify_stadium_v2():
    val_path = os.path.join(ROOT, "stadium_v2", "VALIDATION.txt")
    assert os.path.exists(val_path), f"Missing {val_path}"
    with open(val_path) as fh:
        val_txt = fh.read()
    assert "0 failures" in val_txt, f"stadium_v2 validation reported failures:\n{val_txt}"

    st_blend = os.path.join(ROOT, "stadium_v2", "stadion_v2.blend")
    assert os.path.exists(st_blend), f"Missing {st_blend}"
    bpy.ops.wm.open_mainfile(filepath=st_blend)
    for req in (
        "BRC_SpiderCam_Pod",
        "BRC_PhotoFinish_Tower_In",
        "BRC_PhotoFinish_Tower_Out",
        "BRC_Wavelight_Rail",
        "BRC_DollyCam_Carriage",
        "FE_PV_West_VaultPole_0",
        "FE_LJ_West_WindGauge",
        "FE_Shot_ImplementRack",
        "FE_Jav_Javelin_0",
        "BOWL_VIP_Skybox_Glass",
        "BOWL_VictoryPodium_Base",
        "ROOF_Cauldron_Bowl",
        "ROOF_Cauldron_Flame",
        "AMN_CallRoom_Canopy",
        "BLK_Speaker_L1",
        "BLK_StartPrism_L1",
        "MK_LapBell_Dome",
        "MK_LapCounter_Board",
        "PIT_Dugout_Canopy_1",
        "PIT_CornerFlagPost_1_1",
        "BOWL_Spectators_Wave_00",
        "BRC_JibCrane_West",
        "BRC_OBVan_0",
        "FE_PV_West_ChalkStand",
        "FE_LJ_West_LaserStation",
        "FE_PV_West_AthleteBench",
        "BLK_Basket_L1",
        "MK_Starter_Podium",
        "BOWL_MixedZone_Backdrop",
        "BOWL_Medical_Booth",
        "ROOF_LineArray_00",
        "AMN_MediaCenter_Backdrop",
        "FE_HJ_West_Scoreboard",
        "FE_HJ_West_AthleteBench",
        "FE_Hammer_ImplementRack",
        "FE_Discus_LaserStation",
        "FE_Throws_Scoreboard",
        "BOWL_MarathonTunnel_Mouth",
        "BOWL_MarathonGate_LED",
        "BOWL_PhotogBench_South",
        "FE_WindSock_Cone_West",
        "FE_WindSock_Cone_East",
        "CAM_Cauldron_Hero",
        "CAM_Podium_Ceremony",
        "FE_PV_CoachingBox",
        "FE_PV_ChalkTrough",
        "FE_Steeple_BellStand",
        "BOWL_CallRoom_Desk",
        "BOWL_CallRoom_Canopy",
        "BRC_ScoreTower_NW",
        "BRC_ScoreScreen_NW",
        "BRC_ScoreTower_SE",
        "FE_LJ_SandRake",
        "FE_LJ_JudgeUmbrella_Canopy",
        "BRC_Commentator_Desk",
        "BRC_Commentator_Canopy",
        "BRC_Commentator_Monitor_0",
        "FE_Throws_JudgeTable",
        "FE_Throws_Scale",
        "FE_Throws_Flag_White",
        "FE_Throws_Flag_Red",
        "BRC_Steadicam_Rig",
        "BRC_Anemometer_Tripod",
        "BRC_Anemometer_Rotor",
        "FE_HJ_JudgeDesk",
        "FE_HJ_HeightDisplay",
        "FE_HJ_SpareBar_0",
        "MK_FinishPost_Inner",
        "MK_FinishPost_Outer",
        "MK_FalseStart_Rack",
        "FE_RC_Retriever_0",
        "FE_Recovery_CoolerCart",
        "BRC_Meteo_Mast",
        "BRC_Meteo_Display",
        "BRC_Meteo_SensorVane",
        "TRK_Drain_Grate",
        "ROOF_Cauldron_BurnerRing",
        "ROOF_Cauldron_Core",
        "FE_Medal_FlagGantry",
        "FE_Medal_Flag_Gold",
        "FE_Medal_Flag_Silver",
        "FE_Medal_Flag_Bronze",
        "BRC_Commentator_Mic_0",
        "BRC_Commentator_OnAirLamp",
        "PIT_LED_Ribbon_0",
        "PIT_LED_Screen_0",
        "PIT_Sprinkler_Nozzle_0",
        "PIT_Sprinkler_Plume_0",
        "SITE_Pool_BridgeDeck",
        "SITE_Fountain_Nozzle_0",
        "SITE_Fountain_Jet_0",
        "MK_FinishClock_Housing",
        "MK_FinishClock_Strobe",
        "MK_RelayUmpire_Post_1",
        "MK_Transponder_Strip",
        "MK_SplitPylon_200m",
        "MK_SplitBeacon_200m",
        "MK_FalseStart_SpeakerTower",
        "FE_VideoReferee_Desk",
        "FE_VideoReferee_Screen",
        "FE_Jav_RadarHead",
        "FE_Jav_RadarScanner",
        "FE_Jav_SpeedDisplay",
        "BRC_BroadcastDrone_0",
        "BRC_BroadcastDrone_1",
        "BRC_DroneGimbal_0",
        "BRC_DroneGimbal_1",
        "BRC_LaserProjector_N",
        "BRC_LaserProjector_S",
        "BRC_LaserBeam_N",
        "BRC_LaserBeam_S",
        "FE_PV_AutoLift_Base",
        "FE_PV_AutoLift_Column",
        "FE_PV_AutoLift_Carriage",
        "FE_PV_HeightLED_Panel",
        "FE_Relay_OpticalTripod",
        "FE_Relay_OpticalHead",
        "FE_Relay_ZoneBeacon",
        "FE_Relay_JudgeTerminal",
        "MK_Photocell_In",
        "MK_Photocell_Out",
        "MK_Photocell_LaserIn",
        "MK_Photocell_LaserOut",
        "MK_SplitPylon_300m",
        "MK_SplitScreen_300m",
        "MK_SplitBeacon_300m",
        "PIT_CoachDesk_Table",
        "PIT_CoachDesk_Screen",
        "PIT_CoachPace_Stand",
        "PIT_CoachPace_Panel",
        "PIT_CoachPace_Beacon",
        "PIT_MicroClimate_Tripod",
        "PIT_MicroClimate_Pod",
        "PIT_MicroClimate_Spinner",
    ):
        assert bpy.data.objects.get(req) is not None, f"Missing stadium_v2 object: {req}"

    m_track = bpy.data.materials.get("MAT_Track_Mondo_Red")
    assert m_track is not None and m_track.use_nodes and m_track.node_tree.nodes.get("MondoGranuleVoronoi") is not None, "Missing MondoGranuleVoronoi micro-PBR node"
    m_grass = bpy.data.materials.get("MAT_Grass_Pitch")
    assert m_grass is not None and m_grass.use_nodes and m_grass.node_tree.nodes.get("GrassBladeVoronoi") is not None, "Missing GrassBladeVoronoi micro-PBR node"

    for anim_ob_name in (
        "BRC_DollyCam_Carriage",
        "BRC_SpiderCam_Pod",
        "BRC_JibHead_West",
        "BRC_JibHead_East",
        "BRC_OBDish_0",
        "BRC_OBDish_1",
        "BRC_Steadicam_Rig",
        "BRC_Anemometer_Rotor",
        "FE_RC_Retriever_0",
        "FE_RC_Retriever_1",
        "BRC_Meteo_SensorVane",
        "FE_Medal_Flag_Gold",
        "PIT_Sprinkler_Plume_0",
        "SITE_Fountain_Jet_0",
        "MK_FinishClock_Strobe",
        "MK_SplitBeacon_200m",
        "FE_Jav_RadarScanner",
        "BRC_BroadcastDrone_0",
        "BRC_BroadcastDrone_1",
        "BRC_DroneGimbal_0",
        "BRC_LaserBeam_N",
        "BRC_LaserBeam_S",
        "FE_PV_AutoLift_Carriage",
        "FE_Relay_ZoneBeacon",
        "MK_Photocell_LaserIn",
        "MK_Photocell_LaserOut",
        "MK_SplitBeacon_300m",
        "PIT_CoachPace_Beacon",
        "PIT_MicroClimate_Spinner",
    ):
        anim_ob = bpy.data.objects.get(anim_ob_name)
        assert anim_ob is not None and anim_ob.animation_data and anim_ob.animation_data.action is not None, f"Missing keyframe action on {anim_ob_name}"

    gp_path = os.path.join(ROOT, "stadium_v2", "stadium_gameplay.json")
    assert os.path.exists(gp_path), f"Missing {gp_path}"
    with open(gp_path) as fh:
        gp = json.load(fh)
    spawns = gp.get("spawns", {})
    for spk in ("victory_podium", "mixed_zone", "medical_booth", "starter_podium", "olympic_cauldron", "marathon_gate", "photographers_moat", "call_room", "pv_coaching_box", "lj_official_desk", "commentator_desk", "throws_judge_table", "hj_judge_desk", "wind_anemometer", "infield_rc_retriever", "recovery_ice_station", "meteo_tower", "medal_flag_gantry", "north_led_ribbon", "south_fountain_bridge", "finish_clock", "split_pylon_200m", "video_referee_desk", "javelin_radar", "broadcast_drone_west", "broadcast_drone_east", "pv_autolift", "relay_optical_judge", "finish_photocells", "split_pylon_300m", "coach_telemetry_desk", "infield_microclimate_pod"):
        assert spk in spawns, f"Missing spawn key in stadium_gameplay.json: {spk}"
    assert "golden_hour" in gp.get("meta", {}).get("lighting_presets", [])
    us = gp.get("unity_scene", {})
    assert us.get("coordinate_system", {}).get("unity") == "Y_UP_LEFT_HANDED"
    assert set(us.get("lighting_presets_detail", {}).keys()) == {"day", "golden_hour", "night"}
    for cam in ("CAM_Finish_Line", "CAM_Broadcast_Main", "CAM_Cauldron_Hero", "CAM_Podium_Ceremony"):
        assert cam in us.get("camera_anchors", {}), f"Missing camera anchor {cam}"
    ba = us.get("broadcast_animations", {})
    assert "BRC_DollyCam_Carriage" in ba and "BRC_SpiderCam_Pod" in ba and "BRC_JibHead_West" in ba and "BRC_OBDish_0" in ba and "BRC_Steadicam_Rig" in ba and "BRC_Anemometer_Rotor" in ba and "FE_RC_Retriever_0" in ba and "BRC_Meteo_SensorVane" in ba and "FE_Medal_Flag_Gold" in ba and "PIT_Sprinkler_Plume_0" in ba and "SITE_Fountain_Jet_0" in ba and "MK_FinishClock_Strobe" in ba and "MK_SplitBeacon_200m" in ba and "FE_Jav_RadarScanner" in ba and "BRC_BroadcastDrone_0" in ba and "BRC_LaserBeam_N" in ba and "FE_PV_AutoLift_Carriage" in ba and "FE_Relay_ZoneBeacon" in ba and "MK_Photocell_LaserIn" in ba and "MK_SplitBeacon_300m" in ba and "PIT_CoachPace_Beacon" in ba and "PIT_MicroClimate_Spinner" in ba
    fe = gp.get("field_events", {})
    assert fe["long_jump"][0]["name"] == "LJ_West"
    assert fe["pole_vault"][0]["name"] == "PV_West"
    assert fe["javelin"]["heading_deg"] == 180.0
    print("[PASS] Stadium v2: VALIDATION.txt passed (0 failures) and all Wave 28 coach_desk/microclimate/photocells/split300m/broadcast/drones/lasers/unity_scene data verified")


if __name__ == "__main__":
    verify_athlete_mh()
    verify_wardrobe()
    verify_campus_world_realism()
    verify_stadium_v2()
    print("=== ALL BLENDER WORLD, REALISM, SKINS, CHARACTERS & ATHLETE CHECKS PASSED ===")
