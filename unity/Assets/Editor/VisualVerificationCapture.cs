using System;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.SceneManagement;
using RunCyra.Athlete;

namespace RunCyra.Editor
{
    /// <summary>
    /// Headless visual verification: builds the skeletal athlete (and podium) in
    /// a clean scene, drives the animator into its key poses, and renders PNG
    /// screenshots through URP so a human (or AI) reviewer can inspect the
    /// visual result without opening the editor GUI.
    ///
    /// Run with:
    ///   Unity -batchmode -projectPath … -executeMethod RunCyra.Editor.VisualVerificationCapture.Capture
    /// (no -nographics — GPU rendering is required).
    /// </summary>
    public static class VisualVerificationCapture
    {
        private const string OutputDir = "Assets/Screenshots";

        public static void Capture()
        {
            try
            {
                AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
                Directory.CreateDirectory(OutputDir);
                EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

                // ── Stage: light + ground ──────────────────────────────────
                // Use the game's own Clear Day preset so captures show exactly
                // the lighting players get (blue-sky ambient, warm soft-shadow sun).
                var sun = new GameObject("Sun").AddComponent<Light>();
                sun.type = LightType.Directional;
                WeatherLightingPresetService.ApplyPresetToScene(
                    WeatherLightingPresetService.GetPreset("clear", "day"), sun, null);

                var ground = GameObject.CreatePrimitive(PrimitiveType.Plane);
                ground.transform.localScale = new Vector3(4f, 1f, 4f);
                ground.transform.position = new Vector3(0f, -0.425f, 0f);
                var groundMat = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
                groundMat.SetColor("_BaseColor", new Color(0.55f, 0.10f, 0.08f));
                groundMat.color = new Color(0.55f, 0.10f, 0.08f);
                ground.GetComponent<Renderer>().sharedMaterial = groundMat;

                // ── Athlete ────────────────────────────────────────────────
                var runner = new GameObject("Runner").transform;
                var anim = AthleteRigBuilder.Build(runner);
                WorldRuntimeEnhancer.ApplyAthleteAppearance(runner, new WorldGameState
                {
                    runnerGender = "female",
                    runnerBodyType = "sprinter",
                    runnerHairStyle = "ponytail",
                    runnerSkinToneIndex = 1,
                    runnerKitColorValue = unchecked((int)0xFF0EB8D8),
                    runnerBibNumber = 217,
                    runnerHeightScale = 1f,
                });

                var start = typeof(AthleteProceduralAnimation).GetMethod("Start", BindingFlags.Instance | BindingFlags.NonPublic);
                var update = typeof(AthleteProceduralAnimation).GetMethod("Update", BindingFlags.Instance | BindingFlags.NonPublic);
                var phaseField = typeof(AthleteProceduralAnimation).GetField("_phase", BindingFlags.Instance | BindingFlags.NonPublic);
                start.Invoke(anim, null);

                // Diagnostic: report any geometry whose world bounds look outsized
                // or sit far from the body (catches misplaced/mis-scaled parts).
                foreach (var partRenderer in runner.GetComponentsInChildren<Renderer>(true))
                {
                    var b = partRenderer.bounds;
                    if (b.size.x > 0.6f || b.size.z > 0.6f || b.center.y > 2.4f || Mathf.Abs(b.center.z) > 0.5f)
                    {
                        Debug.Log($"[VisualVerification] SUSPECT {partRenderer.name}: center={b.center}, size={b.size}, lossyScale={partRenderer.transform.lossyScale}");
                    }
                    if (partRenderer.name.Contains("Hair") || partRenderer.name == "Head" || partRenderer.name == "Ponytail")
                    {
                        Debug.Log($"[VisualVerification] HEADPART {partRenderer.name}: center={b.center}, size={b.size}");
                    }
                }

                // Full dump: every renderer sorted by world-bounds footprint, so the
                // biggest objects are unmissable whatever their name is.
                var all = runner.GetComponentsInChildren<Renderer>(true);
                System.Array.Sort(all, (x, y) =>
                    (y.bounds.size.x * y.bounds.size.z).CompareTo(x.bounds.size.x * x.bounds.size.z));
                for (var ri = 0; ri < Mathf.Min(8, all.Length); ri++)
                {
                    var b = all[ri].bounds;
                    Debug.Log($"[VisualVerification] TOP{ri} {all[ri].name}: center={b.center}, size={b.size}, lossy={all[ri].transform.lossyScale}");
                }

                // HEADGEO diagnostic: where does the sculpted nose actually point?
                var headGeo = AthleteRigBuilder.FindDeep(runner, "Head");
                if (headGeo != null)
                {
                    var mfDiag = headGeo.GetComponent<MeshFilter>();
                    var meshName = mfDiag != null && mfDiag.sharedMesh != null ? mfDiag.sharedMesh.name : "primitive";
                    var mb = mfDiag != null && mfDiag.sharedMesh != null ? mfDiag.sharedMesh.bounds : new Bounds();
                    var headRenderer = headGeo.GetComponent<Renderer>();
                    var zRange = headRenderer != null ? $"({headRenderer.bounds.min.z:0.000},{headRenderer.bounds.max.z:0.000})" : "(none)";
                    Debug.Log($"[VisualVerification] HEADGEO mesh={meshName} localRot={headGeo.localEulerAngles} meshBounds c={mb.center} s={mb.size} worldZrange={zRange} bodyFrontZ=+");
                }

                // Downloaded CC0 prop gallery in known stage coords — verifies the
                // models import at the right scale/material (not magenta/tiny).
                var propRoot = new GameObject("PropGalleryRoot").transform;
                {
                    string[] propModels = { "painted_wooden_bench", "plastic_monobloc_chair_01", "concrete_road_barrier", "security_camera_01" };
                    for (int pi = 0; pi < propModels.Length; pi++)
                    {
                        var pf = Resources.Load<GameObject>("Models/Props/" + propModels[pi]);
                        if (pf == null) continue;
                        var inst = UnityEngine.Object.Instantiate(pf, propRoot);
                        inst.name = "GalleryProp_" + propModels[pi];
                        inst.transform.position = new Vector3(-2.4f + pi * 1.6f, 0f, 2.5f);
                        inst.transform.rotation = Quaternion.Euler(0f, 180f, 0f);
                        foreach (var rr in inst.GetComponentsInChildren<Renderer>(true))
                            Debug.Log($"[VisualVerification] PROP {propModels[pi]}: size={rr.bounds.size} mat={(rr.sharedMaterial!=null?rr.sharedMaterial.shader.name:"null")} supported={(rr.sharedMaterial!=null&&rr.sharedMaterial.shader!=null&&rr.sharedMaterial.shader.isSupported)}");
                    }
                    Shot(new Vector3(0f, 1.3f, 6.2f), new Vector3(0f, 0.4f, 2.5f), "props_gallery", 1100, 600);
                }
                propRoot.gameObject.SetActive(false);

                // Warm-up render: the very first URP frame compiles shaders and
                // misses ambient setup, so render once and discard.
                Shot(new Vector3(0f, 1.1f, 3.4f), new Vector3(0f, 0.95f, 0f), "warmup_discard");

                // 1) Neutral stand — front and side
                update.Invoke(anim, null);
                Shot(new Vector3(0f, 1.1f, 3.4f), new Vector3(0f, 0.95f, 0f), "athlete_back");
                Shot(new Vector3(0f, 1.1f, -3.4f), new Vector3(0f, 0.95f, 0f), "athlete_front");
                Shot(new Vector3(3.4f, 1.1f, 0f), new Vector3(0f, 0.95f, 0f), "athlete_side");

                // 2) Mid-stride sprint (phase pinned to mid-cycle, speed 11 m/s).
                // Smoothed channels (thigh/arm lerps, torso lean) need repeated
                // ticks to converge now that EditMode uses a nominal 50 Hz step.
                anim.SetSpeed(11f);
                for (var k = 0; k < 45; k++)
                {
                    phaseField.SetValue(anim, 1.25f);
                    update.Invoke(anim, null);
                }
                Shot(new Vector3(2.6f, 1.2f, 2.6f), new Vector3(0f, 1.0f, 0f), "athlete_sprint");

                // 3) Blocks crouch
                anim.SetSpeed(0f);
                anim.inBlocks = true;
                update.Invoke(anim, null);
                Shot(new Vector3(2.8f, 0.9f, 2.2f), new Vector3(0f, 0.55f, 0f), "athlete_blocks");
                anim.inBlocks = false;

                // 4) Hurdle clearance peak
                anim.isClearingHurdle = true;
                anim.hurdleClearancePhase = 0.5f;
                update.Invoke(anim, null);
                Shot(new Vector3(3.0f, 1.2f, 1.6f), new Vector3(0f, 1.0f, 0f), "athlete_hurdle");
                anim.isClearingHurdle = false;

                // 5) Celebration
                anim.SetPostRaceReaction(PostRaceReaction.Celebration);
                update.Invoke(anim, null);
                Shot(new Vector3(0f, 1.4f, 3.6f), new Vector3(0f, 1.2f, 0f), "athlete_celebration");
                anim.SetPostRaceReaction(PostRaceReaction.None);

                // 6) Gait strip: six athletes side by side frozen at successive
                // phases of the sprint cycle — verifies the whole run cycle, not
                // a single frame.
                runner.gameObject.SetActive(false);
                var stripRoot = new GameObject("GaitStrip").transform;
                var blinkField = typeof(AthleteProceduralAnimation).GetField("_blinkDuration", BindingFlags.Instance | BindingFlags.NonPublic);
                for (var gi = 0; gi < 6; gi++)
                {
                    var stripAthlete = new GameObject($"GaitPhase_{gi}").transform;
                    stripAthlete.SetParent(stripRoot, false);
                    stripAthlete.localPosition = new Vector3(-3.0f + gi * 1.2f, 0f, 0f);
                    var stripAnim = AthleteRigBuilder.Build(stripAthlete);
                    start.Invoke(stripAnim, null);
                    stripAnim.SetSpeed(11f);
                    for (var k = 0; k < 45; k++)
                    {
                        phaseField.SetValue(stripAnim, gi * Mathf.PI * 2f / 6f);
                        update.Invoke(stripAnim, null);
                    }
                    blinkField.SetValue(stripAnim, 0f);   // eyes open between scheduled blinks
                    phaseField.SetValue(stripAnim, gi * Mathf.PI * 2f / 6f);
                    update.Invoke(stripAnim, null);
                }
                Shot(new Vector3(0f, 1.2f, 6.4f), new Vector3(0f, 1.0f, 0f), "gait_strip", 1400, 700);
                stripRoot.gameObject.SetActive(false);

                // 6b) Relay baton in hand (sprint pose)
                var batonRunner = new GameObject("BatonRunner").transform;
                var batonAnim = AthleteRigBuilder.Build(batonRunner);
                AthleteRigBuilder.AttachBaton(batonRunner);
                start.Invoke(batonAnim, null);
                batonAnim.SetSpeed(10f);
                for (var k = 0; k < 45; k++)
                {
                    phaseField.SetValue(batonAnim, 4.4f);
                    update.Invoke(batonAnim, null);
                }
                Shot(new Vector3(2.4f, 1.2f, -2.4f), new Vector3(0f, 1.0f, 0f), "relay_baton");
                batonRunner.gameObject.SetActive(false);

                // 6c) Post-race reaction line-up: relief / exhaustion / disappointment
                var reactionRoot = new GameObject("ReactionLineup").transform;
                var reactions = new[] { PostRaceReaction.Relief, PostRaceReaction.Exhaustion, PostRaceReaction.Disappointment };
                for (var ri2 = 0; ri2 < reactions.Length; ri2++)
                {
                    var reactionAthlete = new GameObject($"Reaction_{reactions[ri2]}").transform;
                    reactionAthlete.SetParent(reactionRoot, false);
                    reactionAthlete.localPosition = new Vector3(-1.5f + ri2 * 1.5f, 0f, 0f);
                    var reactionAnim = AthleteRigBuilder.Build(reactionAthlete);
                    start.Invoke(reactionAnim, null);
                    reactionAnim.SetPostRaceReaction(reactions[ri2]);
                    update.Invoke(reactionAnim, null);
                    blinkField.SetValue(reactionAnim, 0f);
                    update.Invoke(reactionAnim, null);
                }
                Shot(new Vector3(3.4f, 1.4f, 3.6f), new Vector3(0f, 0.9f, 0f), "reaction_lineup", 1200, 800);
                reactionRoot.gameObject.SetActive(false);
                if (runner != null) runner.gameObject.SetActive(false);

                // 6d) Hairstyle strip: all five styles side by side
                var hairRoot = new GameObject("HairLineup").transform;
                var styles = new[] { "short", "buzz", "curl", "ponytail", "braid" };
                for (var hi = 0; hi < styles.Length; hi++)
                {
                    var hairAthlete = new GameObject($"Hair_{styles[hi]}").transform;
                    hairAthlete.SetParent(hairRoot, false);
                    hairAthlete.localPosition = new Vector3(-2.4f + hi * 1.2f, 0f, 0f);
                    // Three-quarter back view: tails and back volumes are where
                    // the five styles actually differ.
                    hairAthlete.localRotation = Quaternion.Euler(0f, 150f, 0f);
                    var hairAnim = AthleteRigBuilder.Build(hairAthlete);
                    WorldRuntimeEnhancer.ApplyAthleteAppearance(hairAthlete, new WorldGameState
                    {
                        runnerGender = hi >= 3 ? "female" : "male",
                        runnerHairStyle = styles[hi],
                        runnerSkinToneIndex = hi,
                        runnerKitColorValue = unchecked((int)0xFF0EB8D8),
                        runnerBibNumber = 100 + hi,
                    });
                    start.Invoke(hairAnim, null);
                    update.Invoke(hairAnim, null);
                    blinkField.SetValue(hairAnim, 0f);
                    update.Invoke(hairAnim, null);

                    var hairPart = AthleteRigBuilder.FindDeep(hairAthlete, "Hair");
                    var backPart = AthleteRigBuilder.FindDeep(hairAthlete, "HairBack");
                    var tailPart = AthleteRigBuilder.FindDeep(hairAthlete, "Ponytail");
                    string hairInfo = hairPart != null ? hairPart.localScale.ToString() : "none";
                    string backInfo = (backPart != null && backPart.gameObject.activeSelf) ? backPart.localScale.ToString() : "off";
                    string tailInfo = (tailPart != null && tailPart.gameObject.activeSelf) ? $"{tailPart.localScale}@{tailPart.localPosition}" : "off";
                    Debug.Log($"[VisualVerification] STYLE {styles[hi]}: hair={hairInfo} back={backInfo} tail={tailInfo}");

                    // Probe: anything rendered in the spine zone behind the jersey
                    // (the mystery dark strip seen on the back of short/buzz figures).
                    foreach (var probeRenderer in hairAthlete.GetComponentsInChildren<Renderer>(false))
                    {
                        var pb = probeRenderer.bounds;
                        var local = hairAthlete.InverseTransformPoint(pb.center);
                        if (local.y > 0.9f && local.y < 1.7f && local.z < -0.10f)
                        {
                            Debug.Log($"[VisualVerification] BACKZONE {styles[hi]}/{probeRenderer.name}: local={local}, size={pb.size}");
                        }
                    }
                }
                Shot(new Vector3(0f, 1.7f, 4.2f), new Vector3(0f, 1.6f, 0f), "hairstyle_lineup", 1300, 700);
                hairRoot.gameObject.SetActive(false);

                // 7) Male vs female body shape comparison
                var pairRoot = new GameObject("GenderPair").transform;
                foreach (var (gname, gx, gstate) in new[]
                {
                    ("Male", -0.8f, new WorldGameState { runnerGender = "male", runnerBodyType = "sprinter", runnerHairStyle = "buzz", runnerSkinToneIndex = 3, runnerKitColorValue = unchecked((int)0xFFC23128), runnerBibNumber = 88, runnerHeightScale = 1.02f }),
                    ("Female", 0.8f, new WorldGameState { runnerGender = "female", runnerBodyType = "middle_distance", runnerHairStyle = "braid", runnerSkinToneIndex = 0, runnerKitColorValue = unchecked((int)0xFF0EB8D8), runnerBibNumber = 42, runnerHeightScale = 0.97f }),
                })
                {
                    var pairAthlete = new GameObject($"Pair{gname}").transform;
                    pairAthlete.SetParent(pairRoot, false);
                    pairAthlete.localPosition = new Vector3(gx, 0f, 0f);
                    var pairAnim = AthleteRigBuilder.Build(pairAthlete);
                    WorldRuntimeEnhancer.ApplyAthleteAppearance(pairAthlete, gstate);
                    start.Invoke(pairAnim, null);
                    update.Invoke(pairAnim, null);
                    blinkField.SetValue(pairAnim, 0f);
                    update.Invoke(pairAnim, null);
                }
                Shot(new Vector3(0f, 1.1f, 4.0f), new Vector3(0f, 1.0f, 0f), "gender_pair");
                pairRoot.gameObject.SetActive(false);

                // 7b) Championship 8-lane lineup: full set of distinct Olympic athletes
                var champRoot = new GameObject("ChampionshipLineup").transform;
                var champAthletes = new[]
                {
                    ("Avatar_Void", -4.2f),
                    ("Avatar_Solar", -3.0f),
                    ("Avatar_Cyber", -1.8f),
                    ("Athlete_Nike_Pro", -0.6f),
                    ("Avatar_Veteran", 0.6f),
                    ("Avatar_Emerald", 1.8f),
                    ("Avatar_Dragon", 3.0f),
                    ("Avatar_Quantum", 4.2f),
                };
                foreach (var (avKey, posX) in champAthletes)
                {
                    var aGo = new GameObject("Champ_" + avKey).transform;
                    aGo.SetParent(champRoot, false);
                    aGo.localPosition = new Vector3(posX, 0f, 0f);
                    AthleteRigBuilder.PreferredBodyResource = avKey;
                    var aAnim = AthleteRigBuilder.Build(aGo);
                    start.Invoke(aAnim, null);
                    update.Invoke(aAnim, null);
                }
                AthleteRigBuilder.PreferredBodyResource = null;
                Shot(new Vector3(0f, 1.3f, -5.8f), new Vector3(0f, 1.0f, 0f), "championship_lineup", 1600, 900);
                Shot(new Vector3(0f, 1.3f, 5.8f), new Vector3(0f, 1.0f, 0f), "championship_lineup_back", 1600, 900);
                champRoot.gameObject.SetActive(false);

                // 7c) Equipped Custom Accessories & Kit Swapping Gallery
                var accRoot = new GameObject("AccessoriesGallery").transform;
                var accStates = new[]
                {
                    ("Athlete_Nike_Pro", "kit_nike_pro", "wearable_garmin_forerunner", -2.4f),
                    ("Avatar_Solar", "kit_on_orange", "wearable_aero_sunglasses", -0.8f),
                    ("Avatar_Dragon", "kit_adidas_purple", "wearable_headband_pro", 0.8f),
                    ("Avatar_Cyber", "kit_puma_blue", "wearable_arm_sleeves", 2.4f),
                };
                foreach (var (avModel, kitKey, itemKey, posX) in accStates)
                {
                    var aGo = new GameObject("Acc_" + avModel).transform;
                    aGo.SetParent(accRoot, false);
                    aGo.localPosition = new Vector3(posX, 0f, 0f);
                    AthleteRigBuilder.PreferredBodyResource = avModel;
                    var aAnim = AthleteRigBuilder.Build(aGo);
                    var state = new WorldGameState
                    {
                        runnerKitKey = kitKey,
                        inventory = new List<WorldInventoryEntry>
                        {
                            new WorldInventoryEntry { itemId = "item_equipped_" + kitKey, quantity = 1 },
                            new WorldInventoryEntry { itemId = "item_equipped_" + itemKey, quantity = 1 },
                        }
                    };
                    WorldRuntimeEnhancer.ApplyAthleteAppearance(aGo, state);
                    start.Invoke(aAnim, null);
                    update.Invoke(aAnim, null);
                }
                Shot(new Vector3(0f, 1.4f, 4.4f), new Vector3(0f, 1.1f, 0f), "accessories_gallery", 1600, 900);
                Shot(new Vector3(-0.8f, 1.55f, 1.8f), new Vector3(-0.8f, 1.55f, 0f), "accessory_shades_closeup", 1000, 800);
                Shot(new Vector3(-2.4f, 1.05f, 1.6f), new Vector3(-2.4f, 1.00f, 0f), "accessory_watch_closeup", 1000, 800);
                accRoot.gameObject.SetActive(false);

                // 7d) National Olympic Team Kits Lineup (CZE, USA, JAM, GBR, GER, KEN, JPN, BRA)
                var natRoot = new GameObject("NationalKitsGallery").transform;
                var natKits = new[]
                {
                    ("kit_cze", -4.2f),
                    ("kit_usa", -3.0f),
                    ("kit_jam", -1.8f),
                    ("kit_gbr", -0.6f),
                    ("kit_ger",  0.6f),
                    ("kit_ken",  1.8f),
                    ("kit_jpn",  3.0f),
                    ("kit_bra",  4.2f),
                };
                foreach (var (kitKey, posX) in natKits)
                {
                    var nGo = new GameObject("Nat_" + kitKey).transform;
                    nGo.SetParent(natRoot, false);
                    nGo.localPosition = new Vector3(posX, 0f, 0f);
                    AthleteRigBuilder.PreferredBodyResource = null;
                    var nAnim = AthleteRigBuilder.Build(nGo);
                    var state = new WorldGameState
                    {
                        runnerKitKey = kitKey,
                        inventory = new List<WorldInventoryEntry>
                        {
                            new WorldInventoryEntry { itemId = "item_equipped_" + kitKey, quantity = 1 }
                        }
                    };
                    WorldRuntimeEnhancer.ApplyAthleteAppearance(nGo, state);
                    start.Invoke(nAnim, null);
                    update.Invoke(nAnim, null);
                }
                AthleteRigBuilder.PreferredBodyResource = null;
                Shot(new Vector3(0f, 1.3f, -6.2f), new Vector3(0f, 1.0f, 0f), "national_kits_lineup", 1800, 900);
                Shot(new Vector3(-4.2f, 1.25f, -1.8f), new Vector3(-4.2f, 1.20f, 0f), "fabric_weave_cze_closeup", 1000, 1000);
                natRoot.gameObject.SetActive(false);

                // 7e) Asics Olympic Pro Front & Back matching user reference photos exactly
                var refRoot = new GameObject("RefAthleteRoot").transform;
                AthleteRigBuilder.PreferredBodyResource = null;
                var refAnim = AthleteRigBuilder.Build(refRoot);
                var refState = new WorldGameState
                {
                    runnerKitKey = "kit_nike_pro",
                    inventory = new List<WorldInventoryEntry>
                    {
                        new WorldInventoryEntry { itemId = "item_equipped_kit_nike_pro", quantity = 1 },
                        new WorldInventoryEntry { itemId = "item_equipped_wearable_garmin_forerunner", quantity = 1 },
                    }
                };
                WorldRuntimeEnhancer.ApplyAthleteAppearance(refRoot, refState);
                start.Invoke(refAnim, null);
                update.Invoke(refAnim, null);
                // Front full body shot (matching Photo 2)
                Shot(new Vector3(0f, 0.55f, -2.4f), new Vector3(0f, 0.55f, 0f), "asics_pro_front", 800, 1400);
                // Back full body shot (matching Photo 1)
                Shot(new Vector3(0f, 0.65f, 2.2f), new Vector3(0f, 0.65f, 0f), "asics_pro_back", 900, 1200);

                // 7f) Legendary Inferno Flame Kit with Particle Aura VFX
                refState.runnerKitKey = "kit_inferno_flame";
                refState.inventory = new List<WorldInventoryEntry> { new WorldInventoryEntry { itemId = "item_equipped_kit_inferno_flame", quantity = 1 } };
                WorldRuntimeEnhancer.ApplyAthleteAppearance(refRoot, refState);
                Shot(new Vector3(0f, 0.55f, -2.4f), new Vector3(0f, 0.55f, 0f), "shop_legendary_inferno_preview", 900, 1200);

                // 7g) Legendary Cosmic Void Galaxy Kit with Star Dust VFX
                refState.runnerKitKey = "kit_cosmic_void";
                refState.inventory = new List<WorldInventoryEntry> { new WorldInventoryEntry { itemId = "item_equipped_kit_cosmic_void", quantity = 1 } };
                WorldRuntimeEnhancer.ApplyAthleteAppearance(refRoot, refState);
                Shot(new Vector3(0f, 0.55f, -2.4f), new Vector3(0f, 0.55f, 0f), "shop_legendary_cosmic_preview", 900, 1200);

                // 7h) Starting Blocks Pose: On Your Marks (Low 4-point crouch)
                refAnim.inBlocks = true;
                refAnim.blockSetBlend = 0.0f;
                update.Invoke(refAnim, null);
                Shot(new Vector3(1.6f, 0.35f, -1.0f), new Vector3(0f, 0.25f, 0f), "anim_blocks_on_your_marks", 1200, 900);

                // 7i) Starting Blocks Pose: SET (Elevated hips coiled tension ramp)
                refAnim.blockSetBlend = 1.0f;
                update.Invoke(refAnim, null);
                Shot(new Vector3(1.6f, 0.45f, -1.0f), new Vector3(0f, 0.35f, 0f), "anim_blocks_set", 1200, 900);

                // 7j) Standing Start (2-point stance without blocks)
                refAnim.inBlocks = false;
                refAnim.standingStartPose = true;
                update.Invoke(refAnim, null);
                Shot(new Vector3(1.6f, 0.55f, -1.2f), new Vector3(0f, 0.50f, 0f), "anim_standing_start", 1200, 900);
                refAnim.standingStartPose = false;

                // 7k) Full Sprint High-Speed Kinematics (High knee drive, 90-degree arm carriage).
                // Smoothed channels (thigh/arm lerps, lean) need settling ticks at a pinned
                // phase — a single tick renders a near-idle stride.
                refAnim.speed = 11.2f;
                refAnim.effort = 1.0f;
                for (var sk = 0; sk < 45; sk++)
                {
                    phaseField.SetValue(refAnim, 1.25f);
                    update.Invoke(refAnim, null);
                }
                Shot(new Vector3(2.4f, 0.55f, 0f), new Vector3(0f, 0.55f, 0f), "anim_sprint_max_velocity", 1200, 900);

                // 7l) High Jump Fosbury Flop Crossbar Clearance (Back arch lumbar extension)
                refAnim.speed = 0f;
                refAnim.highJumpFlopPose = true;
                refAnim.highJumpClearancePhase = 0.5f;
                update.Invoke(refAnim, null);
                Shot(new Vector3(0f, 1.4f, -2.6f), new Vector3(0f, 1.1f, 0f), "anim_highjump_flop_clearance", 1200, 900);
                refAnim.highJumpFlopPose = false;

                // 7m) Long Jump Hang Flight Technique
                refAnim.jumpFlightPose = true;
                update.Invoke(refAnim, null);
                Shot(new Vector3(2.4f, 1.35f, -0.4f), new Vector3(0f, 1.0f, 0f), "anim_longjump_hang_flight", 1200, 900);
                refAnim.jumpFlightPose = false;

                refRoot.gameObject.SetActive(false);

                // 7n) Ambient action layer line-up: warm-up drills, stretches, bench rest and
                // crowd play from AthleteActionPoseLibrary, ticked through the LateUpdate layer.
                var actionRoot = new GameObject("ActionLineup").transform;
                var actionLateUpdate = typeof(RunCyra.Athlete.AthleteActionAnimator)
                    .GetMethod("LateUpdate", BindingFlags.Instance | BindingFlags.NonPublic);
                var actionShots = new (RunCyra.Athlete.AthleteAction action, int ticks)[]
                {
                    (RunCyra.Athlete.AthleteAction.QuadStretch, 35),
                    (RunCyra.Athlete.AthleteAction.ForwardLunge, 35),
                    (RunCyra.Athlete.AthleteAction.AirSquat, 60),     // phase 0.5 — deepest point
                    (RunCyra.Athlete.AthleteAction.HighKnees, 9),     // phase 0.25 — left knee up
                    (RunCyra.Athlete.AthleteAction.JumpingJacks, 26), // phase 0.5 — full star
                    (RunCyra.Athlete.AthleteAction.SitBench, 35),
                    (RunCyra.Athlete.AthleteAction.WaveToCrowd, 20),
                };
                for (var ai = 0; ai < actionShots.Length; ai++)
                {
                    var actionAthlete = new GameObject($"Action_{actionShots[ai].action}").transform;
                    actionAthlete.SetParent(actionRoot, false);
                    actionAthlete.localPosition = new Vector3(-4.5f + ai * 1.5f, 0f, 0f);
                    var actionAnim = AthleteRigBuilder.Build(actionAthlete);
                    start.Invoke(actionAnim, null);
                    update.Invoke(actionAnim, null);          // idle base pose under the layer
                    blinkField.SetValue(actionAnim, 0f);      // eyes open for the shot
                    update.Invoke(actionAnim, null);
                    var actionLayer = actionAnim.gameObject.AddComponent<RunCyra.Athlete.AthleteActionAnimator>();
                    actionLayer.BindFrom(actionAnim);
                    actionLayer.fadeSeconds = 0.05f;          // snap to full weight for capture
                    actionLayer.Play(actionShots[ai].action, loop: true);
                    for (var k = 0; k < actionShots[ai].ticks; k++)
                    {
                        actionLateUpdate.Invoke(actionLayer, null);
                    }
                }
                Shot(new Vector3(0f, 1.5f, 5.6f), new Vector3(0f, 0.6f, 0f), "action_lineup", 1800, 800);
                Shot(new Vector3(4.6f, 1.4f, 4.4f), new Vector3(0f, 0.6f, 0f), "action_lineup_angle", 1600, 800);
                actionRoot.gameObject.SetActive(false);

                // 7o) Full action catalog: EVERY library action at three cycle phases, kit
                // applied, ¾ front view — one tile per (action, phase) for offline contact
                // sheets. This is the audit surface for pose-quality iteration.
                foreach (RunCyra.Athlete.AthleteAction catAction in
                         System.Enum.GetValues(typeof(RunCyra.Athlete.AthleteAction)))
                {
                    if (catAction == RunCyra.Athlete.AthleteAction.None)
                    {
                        continue;
                    }
                    var catAthlete = new GameObject($"Catalog_{catAction}").transform;
                    var catAnim = AthleteRigBuilder.Build(catAthlete);
                    WorldRuntimeEnhancer.ApplyAthleteAppearance(catAthlete, new WorldGameState
                    {
                        runnerGender = "male",
                        runnerBodyType = "sprinter",
                        runnerHairStyle = "short",
                        runnerSkinToneIndex = 1,
                        runnerKitColorValue = unchecked((int)0xFF0EB8D8),
                        runnerBibNumber = 7,
                        runnerHeightScale = 1f,
                    });
                    start.Invoke(catAnim, null);
                    update.Invoke(catAnim, null);
                    blinkField.SetValue(catAnim, 0f);
                    update.Invoke(catAnim, null);
                    var catLayer = catAnim.gameObject.AddComponent<RunCyra.Athlete.AthleteActionAnimator>();
                    catLayer.BindFrom(catAnim);
                    catLayer.fadeSeconds = 0.05f;
                    catLayer.Play(catAction, loop: true);

                    float catDuration = RunCyra.Athlete.AthleteActionPoseLibrary.Duration(catAction);
                    int ticksDone = 0;
                    foreach (var phase in new[] { 0.25f, 0.5f, 0.75f })
                    {
                        int targetTicks = Mathf.Max(6, Mathf.RoundToInt(phase * catDuration * 50f));
                        for (; ticksDone < targetTicks; ticksDone++)
                        {
                            actionLateUpdate.Invoke(catLayer, null);
                        }
                        Shot(new Vector3(1.9f, 1.35f, 2.4f), new Vector3(0f, 0.75f, 0f),
                            $"catalog_{catAction}_p{Mathf.RoundToInt(phase * 100)}", 520, 700);
                    }
                    catAthlete.gameObject.SetActive(false);
                }

                // 7p) Motion-continuity strips: one athlete per phase across a full
                // drill cycle, so tempo and phase progression read as motion, not
                // as isolated poses.
                var stripActions = new[]
                {
                    RunCyra.Athlete.AthleteAction.HighKnees,
                    RunCyra.Athlete.AthleteAction.ButtKicks,
                    RunCyra.Athlete.AthleteAction.JumpingJacks,
                    RunCyra.Athlete.AthleteAction.ArmCircles,
                };
                foreach (var stripAction in stripActions)
                {
                    var motionStripRoot = new GameObject($"MotionStrip_{stripAction}").transform;
                    float stripDuration = RunCyra.Athlete.AthleteActionPoseLibrary.Duration(stripAction);
                    const int stripFrames = 8;
                    for (var fi = 0; fi < stripFrames; fi++)
                    {
                        var stripAthlete = new GameObject($"Strip_{stripAction}_{fi}").transform;
                        stripAthlete.SetParent(motionStripRoot, false);
                        stripAthlete.localPosition = new Vector3(-4.2f + fi * 1.2f, 0f, 0f);
                        var stripAnim = AthleteRigBuilder.Build(stripAthlete);
                        start.Invoke(stripAnim, null);
                        update.Invoke(stripAnim, null);
                        blinkField.SetValue(stripAnim, 0f);
                        update.Invoke(stripAnim, null);
                        var stripLayer = stripAnim.gameObject.AddComponent<RunCyra.Athlete.AthleteActionAnimator>();
                        stripLayer.BindFrom(stripAnim);
                        stripLayer.fadeSeconds = 0.05f;
                        stripLayer.Play(stripAction, loop: true);
                        int ticks = Mathf.Max(6, Mathf.RoundToInt((fi / (float)stripFrames) * stripDuration * 50f));
                        for (var k = 0; k < ticks; k++)
                        {
                            actionLateUpdate.Invoke(stripLayer, null);
                        }
                    }
                    Shot(new Vector3(0f, 1.3f, 5.4f), new Vector3(0f, 0.7f, 0f), $"motion_strip_{stripAction}", 1800, 700);
                    motionStripRoot.gameObject.SetActive(false);
                }

                // 8) Podium ceremony
                var podiumParent = new GameObject("PodiumParent").transform;
                podiumParent.position = new Vector3(0f, -0.42f, 0f);
                RunCyra.Stadium.PodiumCeremonyBuilder.Build(podiumParent, Vector3.zero, 2,
                    new Color(0.06f, 0.72f, 0.85f), new[] { new Color(0.72f, 0.10f, 0.08f), new Color(0.94f, 0.72f, 0.16f) });
                foreach (var podiumAnim in podiumParent.GetComponentsInChildren<AthleteProceduralAnimation>(true))
                {
                    start.Invoke(podiumAnim, null);
                    update.Invoke(podiumAnim, null);
                }
                Shot(new Vector3(0f, 2.0f, 5.6f), new Vector3(0f, 1.0f, 0f), "podium");
                UnityEngine.Object.DestroyImmediate(podiumParent.gameObject);
                if (runner != null) UnityEngine.Object.DestroyImmediate(runner.gameObject);

                // 8b) 3D Equipment Studio Showcase Captures
                var equipStage = new GameObject("EquipShowcaseStage").transform;
                equipStage.position = new Vector3(0f, 0.4f, 0f);
                var equipLight = new GameObject("EquipLight").AddComponent<Light>();
                equipLight.type = LightType.Point;
                equipLight.color = Color.white;
                equipLight.intensity = 2.5f;
                equipLight.range = 10f;
                equipLight.transform.position = new Vector3(0f, 1.5f, 1.0f);
                
                // Discus Showcase (Quantum + Carbon Pro)
                var qDiscusPrefab = Resources.Load<GameObject>("Models/Equipment/MOD_Discus_Quantum");
                var cDiscusPrefab = Resources.Load<GameObject>("Models/Equipment/MOD_Discus_Carbon_Pro");
                if (qDiscusPrefab != null)
                {
                    var qd = UnityEngine.Object.Instantiate(qDiscusPrefab, equipStage, false);
                    qd.transform.localPosition = new Vector3(-0.18f, 0f, 0f);
                    qd.transform.localRotation = Quaternion.Euler(30f, 45f, 0f);
                    qd.transform.localScale = Vector3.one * 1.8f;
                }
                if (cDiscusPrefab != null)
                {
                    var cd = UnityEngine.Object.Instantiate(cDiscusPrefab, equipStage, false);
                    cd.transform.localPosition = new Vector3(0.18f, 0f, 0f);
                    cd.transform.localRotation = Quaternion.Euler(30f, -45f, 0f);
                    cd.transform.localScale = Vector3.one * 1.8f;
                }
                Shot(new Vector3(0f, 0.45f, 0.55f), new Vector3(0f, 0.4f, 0f), "equipment_showcase_discus", 1200, 900);
                foreach (Transform child in equipStage) UnityEngine.Object.DestroyImmediate(child.gameObject);

                // Javelin Showcase (Solar Plasma + Valkyrie Storm)
                var sJavPrefab = Resources.Load<GameObject>("Models/Equipment/MOD_Javelin_Solar");
                var vJavPrefab = Resources.Load<GameObject>("Models/Equipment/MOD_Javelin_Valkyrie_Storm");
                if (sJavPrefab != null)
                {
                    var sj = UnityEngine.Object.Instantiate(sJavPrefab, equipStage, false);
                    sj.transform.localPosition = new Vector3(-0.25f, -0.2f, 0f);
                    sj.transform.localRotation = Quaternion.Euler(45f, 30f, 0f);
                    sj.transform.localScale = Vector3.one * 0.45f;
                }
                if (vJavPrefab != null)
                {
                    var vj = UnityEngine.Object.Instantiate(vJavPrefab, equipStage, false);
                    vj.transform.localPosition = new Vector3(0.25f, -0.2f, 0f);
                    vj.transform.localRotation = Quaternion.Euler(45f, -30f, 0f);
                    vj.transform.localScale = Vector3.one * 0.45f;
                }
                Shot(new Vector3(0f, 0.4f, 0.95f), new Vector3(0f, 0.35f, 0f), "equipment_showcase_javelin", 1200, 900);
                foreach (Transform child in equipStage) UnityEngine.Object.DestroyImmediate(child.gameObject);

                // Starting Blocks Showcase (Quantum Warp + Telemetry)
                var qBlockPrefab = Resources.Load<GameObject>("Models/Equipment/MOD_StartingBlock_Quantum");
                var tBlockPrefab = Resources.Load<GameObject>("Models/Equipment/MOD_StartingBlock_Telemetry");
                if (qBlockPrefab != null)
                {
                    var qb = UnityEngine.Object.Instantiate(qBlockPrefab, equipStage, false);
                    qb.transform.localPosition = new Vector3(-0.35f, -0.05f, 0f);
                    qb.transform.localRotation = Quaternion.Euler(20f, 35f, 0f);
                    qb.transform.localScale = Vector3.one * 0.85f;
                }
                if (tBlockPrefab != null)
                {
                    var tb = UnityEngine.Object.Instantiate(tBlockPrefab, equipStage, false);
                    tb.transform.localPosition = new Vector3(0.35f, -0.05f, 0f);
                    tb.transform.localRotation = Quaternion.Euler(20f, -35f, 0f);
                    tb.transform.localScale = Vector3.one * 0.85f;
                }
                Shot(new Vector3(0f, 0.45f, 0.95f), new Vector3(0f, 0.35f, 0f), "equipment_showcase_blocks", 1200, 900);
                foreach (Transform child in equipStage) UnityEngine.Object.DestroyImmediate(child.gameObject);

                // Shot Put & Pole Showcase (Neutron Star + Celestial Gravity)
                var nShotPrefab = Resources.Load<GameObject>("Models/Equipment/MOD_ShotPut_Neutron_Core");
                var cPolePrefab = Resources.Load<GameObject>("Models/Equipment/MOD_Pole_Celestial");
                if (nShotPrefab != null)
                {
                    var ns = UnityEngine.Object.Instantiate(nShotPrefab, equipStage, false);
                    ns.transform.localPosition = new Vector3(-0.25f, 0f, 0f);
                    ns.transform.localScale = Vector3.one * 2.2f;
                }
                if (cPolePrefab != null)
                {
                    var cp = UnityEngine.Object.Instantiate(cPolePrefab, equipStage, false);
                    cp.transform.localPosition = new Vector3(0.25f, -0.3f, 0f);
                    cp.transform.localRotation = Quaternion.Euler(60f, 25f, 0f);
                    cp.transform.localScale = Vector3.one * 0.4f;
                }
                Shot(new Vector3(0f, 0.45f, 0.75f), new Vector3(0f, 0.4f, 0f), "equipment_showcase_shot_pole", 1200, 900);
                UnityEngine.Object.DestroyImmediate(equipStage.gameObject);
                UnityEngine.Object.DestroyImmediate(equipLight.gameObject);

                // Clean up memory from athlete procedural rigs, catalog actions, and equipment models
                CollectGarbageAfterHeavyScene("AthleteCatalogAndEquipmentShowcase");

                // 9) Bootstrap and load real scenes with PBR materials and 3D assets
                WorldBootstrapMenu.BootstrapWorld();
                SkySetupTool.Setup();
                RealismSetupTool.Setup();
                EditorSceneManager.OpenScene("Assets/Scenes/StadiumScene.unity", OpenSceneMode.Single);
                var stadiumRootGo = GameObject.Find("StadiumRoot");
                if (stadiumRootGo != null)
                {
                    var stadiumRoot = stadiumRootGo.transform;
                    WorldRuntimeEnhancer.EnhanceStadium(stadiumRoot, "100m");
                    Light stadiumSun = null;
                    foreach (var sceneLight in UnityEngine.Object.FindObjectsByType<Light>(FindObjectsInactive.Exclude))
                    {
                        if (sceneLight.type == LightType.Directional) { stadiumSun = sceneLight; break; }
                    }
                    WeatherLightingPresetService.ApplyPresetToScene(
                        WeatherLightingPresetService.GetPreset("clear", "day"), stadiumSun, null);
                    Debug.Log($"[VisualVerification] STADIUMSUN found={(stadiumSun != null)} ambient={RenderSettings.ambientSkyColor}");
                    foreach (var anyLight in UnityEngine.Object.FindObjectsByType<Light>(FindObjectsInactive.Exclude))
                    {
                        if (anyLight.type == LightType.Directional || anyLight.intensity > 1.5f)
                        {
                            Debug.Log($"[VisualVerification] LIGHT {anyLight.name}: type={anyLight.type} color={anyLight.color} intensity={anyLight.intensity} rot={anyLight.transform.eulerAngles}");
                        }
                    }
                    var trackState = new WorldGameState
                    {
                        runnerGender = "male",
                        runnerBodyType = "sprinter",
                        runnerHairStyle = "short",
                        runnerSkinToneIndex = 2,
                        runnerKitColorValue = unchecked((int)0xFF0EB8D8),
                        runnerBibNumber = 7,
                        runnerHeightScale = 1f,
                    };
                    // Dress the rig the same way the race controller does (wardrobe
                    // garments bind at Build time), otherwise the capture runner is naked.
                    AthleteRigBuilder.ApplyStateAppearance(trackState);
                    var trackRunner = WorldRuntimeEnhancer.EnsureRunner(stadiumRoot, null);
                    // Clear of the warm-up decoration athletes near the default spawn.
                    trackRunner.localPosition = new Vector3(0f, 0.2f, 6.5f);
                    var trackAnim = trackRunner.GetComponentInChildren<AthleteProceduralAnimation>(true);
                    WorldRuntimeEnhancer.ApplyAthleteAppearance(trackRunner, new WorldGameState
                    {
                        runnerGender = "male",
                        runnerBodyType = "sprinter",
                        runnerHairStyle = "short",
                        runnerSkinToneIndex = 2,
                        runnerKitColorValue = unchecked((int)0xFF0EB8D8),
                        runnerBibNumber = 7,
                        runnerHeightScale = 1f,
                    });
                    if (trackAnim != null)
                    {
                        start.Invoke(trackAnim, null);
                        trackAnim.SetSpeed(11f);
                        for (var k = 0; k < 45; k++)
                        {
                            phaseField.SetValue(trackAnim, 1.25f);
                            update.Invoke(trackAnim, null);
                        }
                    }

                    // Diagnostic: group every renderer in the scene by shader and
                    // flag unsupported ones (those draw magenta).
                    var shaderCounts = new System.Collections.Generic.Dictionary<string, int>();
                    foreach (var sceneRenderer in UnityEngine.Object.FindObjectsByType<Renderer>(FindObjectsInactive.Exclude))
                    {
                        var mat = sceneRenderer.sharedMaterial;
                        var key = mat == null ? "<null material>"
                            : mat.shader == null ? "<null shader>"
                            : $"{mat.shader.name}{(mat.shader.isSupported ? "" : "  [UNSUPPORTED]")}";
                        shaderCounts.TryGetValue(key, out var n);
                        shaderCounts[key] = n + 1;
                    }
                    foreach (var kv in shaderCounts)
                    {
                        Debug.Log($"[VisualVerification] SHADERUSE {kv.Value,5}× {kv.Key}");
                    }

                    // Diagnostic: the biggest renderers in the scene (a pink "sky"
                    // gradient is geometry somewhere — find it by sheer size).
                    var bigList = UnityEngine.Object.FindObjectsByType<Renderer>(FindObjectsInactive.Exclude);
                    System.Array.Sort(bigList, (x, y) => y.bounds.size.sqrMagnitude.CompareTo(x.bounds.size.sqrMagnitude));
                    for (var bi = 0; bi < Mathf.Min(8, bigList.Length); bi++)
                    {
                        var bb = bigList[bi].bounds;
                        var bm = bigList[bi].sharedMaterial;
                        Debug.Log($"[VisualVerification] BIG{bi} {bigList[bi].name}: size={bb.size}, center={bb.center}, color={(bm != null ? bm.color.ToString() : "-")}, mat={(bm != null ? bm.name : "null")}");
                    }

                    // Batch-mode URP renders the exponential-fog shader variant with
                    // corrupted colours (blue fog comes out pink — cyan/pink channel
                    // inversion). Verified by bisection: fog-off renders are correct
                    // and the in-game play-mode path is unaffected. Captures therefore
                    // render fog-free; gameplay keeps the tuned fog settings.
                    RenderSettings.fog = false;

                    // Build the stadium reflection probe the same way the game does
                    // (StadiumLightingDirector) and bake it now the bowl + clean
                    // (fog-free) environment exist, so steel/skin/wet surfaces show
                    // real stadium reflections in the capture.
                    var reflDirectorGo = new GameObject("Capture_LightingDirector");
                    var reflDirector = reflDirectorGo.AddComponent<RunCyra.Stadium.StadiumLightingDirector>();
                    reflDirector.SetupReflectionProbe();
                    reflDirector.RefreshReflectionProbe();
                    Debug.Log($"[VisualVerification] REFLPROBE created={reflDirector.VerifyReflectionProbe()}");

                    // Build the GPU-instanced crowd the same way the game now does
                    // and render it once (Update doesn't run in EditMode) so the
                    // capture shows the real packed bowl, not just primitive rows.
                    var crowdGo = new GameObject("Capture_CrowdSimulator");
                    var crowdState = WorldGameStateStore.Load();
                    int activeTier = crowdState != null ? Mathf.Clamp(crowdState.stadiumTier, 0, 5) : 1;
                    crowdGo.transform.position = new Vector3(
                        RunCyra.Track.TrackGeometry.WorldOriginX,
                        0f,
                        RunCyra.Track.TrackGeometry.WorldOriginZ);
                    var crowdSim = crowdGo.AddComponent<RunCyra.Stadium.CrowdSimulator>();
                    crowdSim.stadiumTier = activeTier;
                    crowdSim.bowlSpec = RunCyra.Track.StadiumBowlSpec.ForTier(activeTier);
                    crowdSim.BuildAndRenderForCapture();
                    Debug.Log("[VisualVerification] CROWDSIM built + rendered for capture");

                    // INFIELD probe: top-level groups whose geometry sits inside the
                    // bowl — a real infield is empty grass, so these need relocating.
                    foreach (Transform topGroup in stadiumRoot)
                    {
                        var grpRenderers = topGroup.GetComponentsInChildren<Renderer>(false);
                        if (grpRenderers.Length == 0) continue;
                        var gb = grpRenderers[0].bounds;
                        foreach (var gr in grpRenderers) gb.Encapsulate(gr.bounds);
                        if (Mathf.Abs(gb.center.x) < 12f && gb.center.z > -16f && gb.center.z < 100f && gb.center.y < 8f && gb.size.y > 0.5f)
                        {
                            Debug.Log($"[VisualVerification] INFIELD {topGroup.name}: center={gb.center} size={gb.size} children={grpRenderers.Length}");
                        }
                        if (topGroup.name == "RuntimeStadiumDetails")
                        {
                            foreach (Transform subGroup in topGroup)
                            {
                                var subs = subGroup.GetComponentsInChildren<Renderer>(false);
                                if (subs.Length == 0) continue;
                                var sb = subs[0].bounds;
                                foreach (var sr in subs) sb.Encapsulate(sr.bounds);
                                if (Mathf.Abs(sb.center.x) < 12f && sb.center.z > -16f && sb.center.z < 100f && sb.center.y < 8f && sb.size.y > 1.2f)
                                {
                                    Debug.Log($"[VisualVerification] INFIELD-SUB {subGroup.name}: center={sb.center} size={sb.size} children={subs.Length}");
                                }
                            }
                        }
                    }

                    var runnerWorld = trackRunner.position;
                    // Targeted probe: sizable ground-level geometry near the camera
                    // corridor (source of the cyan floor / gold band in the frame).
                    foreach (var groundRenderer in UnityEngine.Object.FindObjectsByType<Renderer>(FindObjectsInactive.Exclude))
                    {
                        var gb = groundRenderer.bounds;
                        if (gb.center.y < 2f && gb.size.x > 4f && Mathf.Abs(gb.center.x) < 16f && gb.center.z > -6f && gb.center.z < 16f)
                        {
                            var gm = groundRenderer.sharedMaterial;
                            Debug.Log($"[VisualVerification] FLOOR {groundRenderer.name}: center={gb.center} size={gb.size} mat={(gm != null ? gm.name : "null")} color={(gm != null ? gm.color.ToString() : "-")}");
                        }
                    }
                    // First render after a scene switch uses stale environment state
                    // (same warm-up artifact as the synthetic stage) — discard one.
                    Shot(runnerWorld + new Vector3(4.5f, 2.6f, -10f), runnerWorld + new Vector3(-1f, 0.6f, 4f), "warmup_discard_stadium", 320, 200);
                    Shot(runnerWorld + new Vector3(4.5f, 2.6f, -10f), runnerWorld + new Vector3(-1f, 0.6f, 4f), "stadium_wide", 1400, 800);
                    foreach (var r in UnityEngine.Object.FindObjectsByType<Renderer>(FindObjectsInactive.Exclude))
                    {
                        if (r.bounds.size.magnitude > 30f && !r.name.Contains("Tokyo") && !r.name.Contains("CustomStadium") && !r.name.Contains("Ground"))
                        {
                            Debug.Log($"[VisualVerification] AERIAL_OBSTACLE: {r.gameObject.name} (root={r.transform.root.name}) center={r.bounds.center} size={r.bounds.size} mat={(r.sharedMaterial != null ? r.sharedMaterial.name : "null")}");
                        }
                    }
                    Shot(new Vector3(0f, 55f, -60f), new Vector3(0f, 0f, 10f), "stadium_aerial", 1200, 900);
                    // Iconic interior look-up: wooden roof lattice + oculus + flags.
                    Shot(new Vector3(0f, 2f, 42f), new Vector3(18f, 48f, 42f), "stadium_roof_up", 1100, 800);
                    // Trackside CC0 props (benches / chairs / barriers / cameras).
                    // Props are placed in stadium-local space near the start; frame them
                    // relative to the runner (local 0,_,6.5 ≈ props local -8.._,-4..12).
                    Shot(runnerWorld + new Vector3(-1f, 1.2f, -3f), runnerWorld + new Vector3(-8f, 0.2f, -2f), "props_closeup", 1000, 700);
                    // Texture diagnostics: close-up of the track surface + material state.
                    var straightGo = AthleteRigBuilder.FindDeep(stadiumRoot, "MainStraight");
                    if (straightGo != null)
                    {
                        var sm = straightGo.GetComponent<Renderer>().sharedMaterial;
                        Debug.Log($"[VisualVerification] TRACKMAT tex={(sm.mainTexture != null ? sm.mainTexture.name : "NULL")} baseMap={(sm.GetTexture("_BaseMap") != null ? "set" : "NULL")} scale={sm.mainTextureScale} color={sm.color}");
                    }
                    Shot(runnerWorld + new Vector3(0.8f, 1.6f, -2f), runnerWorld + new Vector3(0f, 0f, 0.5f), "track_closeup", 700, 500);
                    // Hero tribune close-up: verify the Blender seat shells read
                    // as moulded seats (shape, orientation, spacing).
                    Shot(new Vector3(-28f, 6.0f, -10f), new Vector3(-36f, 5.0f, -12f), "world_biolab_cryo_complex", 1100, 800);
                    Shot(new Vector3(-18f, 2.8f, -14f), new Vector3(-22f, 1.0f, -8f), "world_victory_fountain_gardens", 1000, 700);
                    Shot(new Vector3(-10f, 3.0f, 6f), new Vector3(-14.5f, 1.2f, 12f), "world_field_highjump_facility", 1000, 700);
                    Shot(new Vector3(0f, 18f, -18f), new Vector3(0f, 48f, 25f), "world_flock_birds_sky", 1000, 700);
                }
                else
                {
                    Debug.LogWarning("[VisualVerification] StadiumRoot not found in StadiumScene — skipping stadium shots");
                }

                // Explicitly purge GPU/managed buffers and stadium textures before loading Campus
                CollectGarbageAfterHeavyScene("StadiumScene");

                // 10) Campus hub (MainMapScene) — the game's other big world: open
                // it, run the same runtime enhancement as MainMapSceneController,
                // and verify the whole campus renders with valid materials.
                EditorSceneManager.OpenScene("Assets/Scenes/MainMapScene.unity", OpenSceneMode.Single);
                var worldRootGo = GameObject.Find("WorldRoot");
                if (worldRootGo == null)
                {
                    foreach (var r in SceneManager.GetActiveScene().GetRootGameObjects())
                    {
                        if (r.name == "WorldRoot") { worldRootGo = r; break; }
                    }
                }
                if (worldRootGo != null)
                {
                    WorldRuntimeEnhancer.EnhanceCampus(worldRootGo.transform);
                    RenderSettings.fog = false;
                    
                    Light campusSun = null;
                    foreach (var sceneLight in UnityEngine.Object.FindObjectsByType<Light>(FindObjectsInactive.Exclude))
                    {
                        if (sceneLight.type == LightType.Directional) { campusSun = sceneLight; break; }
                    }
                    WeatherLightingPresetService.ApplyPresetToScene(
                        WeatherLightingPresetService.GetPreset("clear", "day"), campusSun, null);

                    Shot(new Vector3(36f, 34f, -44f), new Vector3(0f, 3f, 2f), "warmup_discard_campus", 320, 200);

                    var campusBad = 0;
                    var campusTotal = 0;
                    foreach (var campusRenderer in UnityEngine.Object.FindObjectsByType<Renderer>(FindObjectsInactive.Exclude))
                    {
                        campusTotal++;
                        var mat = campusRenderer.sharedMaterial;
                        if (mat == null || mat.shader == null || !mat.shader.isSupported)
                        {
                            campusBad++;
                        }
                    }
                    Debug.Log($"[VisualVerification] CAMPUS renderers={campusTotal}, broken={campusBad}");

                    Shot(new Vector3(36f, 34f, -44f), new Vector3(0f, 3f, 2f), "campus_wide", 1400, 800);
                    Shot(new Vector3(-14f, 2.8f, -24f), new Vector3(2f, 4.0f, -2f), "campus_walkway", 1000, 700);

                    // Warm-up training group close-up: drive what play mode animates —
                    // drill athletes' routine actions and the joggers' gait — so the
                    // EditMode shot shows the living scene, not bind poses.
                    int drillActionIndex = 0;
                    var drillShowcase = new[]
                    {
                        RunCyra.Athlete.AthleteAction.HighKnees,
                        RunCyra.Athlete.AthleteAction.AirSquat,
                        RunCyra.Athlete.AthleteAction.QuadStretch,
                        RunCyra.Athlete.AthleteAction.JumpingJacks,
                    };
                    foreach (var routine in worldRootGo.GetComponentsInChildren<RunCyra.Athlete.AthleteWarmupRoutineController>(true))
                    {
                        var drillApa = routine.GetComponent<AthleteProceduralAnimation>();
                        if (drillApa != null)
                        {
                            start.Invoke(drillApa, null);
                            update.Invoke(drillApa, null);
                        }
                        var drillLayer = routine.GetComponent<RunCyra.Athlete.AthleteActionAnimator>();
                        if (drillLayer != null)
                        {
                            drillLayer.fadeSeconds = 0.05f;
                            drillLayer.Play(drillShowcase[drillActionIndex % drillShowcase.Length], loop: true);
                            drillActionIndex++;
                            int drillTicks = 12 + (drillActionIndex * 17) % 40;
                            for (var dk = 0; dk < drillTicks; dk++)
                            {
                                actionLateUpdate.Invoke(drillLayer, null);
                            }
                        }
                    }
                    foreach (var jogger in worldRootGo.GetComponentsInChildren<WorldRuntimeMotion>(true))
                    {
                        var jogApa = jogger.GetComponent<AthleteProceduralAnimation>();
                        if (jogApa == null)
                        {
                            continue;
                        }
                        start.Invoke(jogApa, null);
                        for (var jk = 0; jk < 45; jk++)
                        {
                            phaseField.SetValue(jogApa, jogger.transform.localPosition.x * 2.1f);
                            update.Invoke(jogApa, null);
                        }
                    }
                    Shot(new Vector3(18f, 2.6f, -15f), new Vector3(12f, 0.7f, -22.5f), "campus_warmup_group", 1600, 900);
                    Shot(new Vector3(10f, 1.6f, -18.5f), new Vector3(12f, 0.8f, -22.5f), "campus_warmup_close", 1400, 900);
                }
                else
                {
                    Debug.LogWarning("[VisualVerification] WorldRoot not found in MainMapScene — skipping campus shots");
                }

                // Final cleanup after campus scene captures
                CollectGarbageAfterHeavyScene("MainMapScene");

                Debug.Log($"[VisualVerification] captured shots to {OutputDir}");
                EditorApplication.Exit(0);
            }
            catch (Exception e)
            {
                Debug.LogError($"[VisualVerification] FAILED: {e}");
                EditorApplication.Exit(1);
            }
        }

        private static void CollectGarbageAfterHeavyScene(string stageName)
        {
            EditorUtility.UnloadUnusedAssetsImmediate();
            GC.Collect();
            GC.WaitForPendingFinalizers();
            Debug.Log($"[VisualVerification] Memory cleaned after {stageName}: heap={GC.GetTotalMemory(false) / (1024 * 1024)} MB");
        }

        private static void PumpRetargeters()
        {
            foreach (var retargeter in UnityEngine.Object.FindObjectsByType<SkinnedBodyRetargeter>(FindObjectsInactive.Exclude))
            {
                retargeter.Apply();
            }
        }

        private static void Shot(Vector3 cameraPos, Vector3 lookAt, string name, int width = 900, int height = 1100)
        {
            PumpRetargeters();
            var camGo = new GameObject("ShotCam");
            // Fully qualified — the project also defines a RunCyra.Camera namespace.
            var cam = camGo.AddComponent<UnityEngine.Camera>();
            var urpCam = camGo.AddComponent<UnityEngine.Rendering.Universal.UniversalAdditionalCameraData>();
            urpCam.renderPostProcessing = true;
            urpCam.antialiasing = UnityEngine.Rendering.Universal.AntialiasingMode.SubpixelMorphologicalAntiAliasing;
            urpCam.antialiasingQuality = UnityEngine.Rendering.Universal.AntialiasingQuality.High;

            cam.transform.position = cameraPos;
            cam.transform.LookAt(lookAt);
            cam.fieldOfView = 42f;
            // Real sky: the procedural skybox (driven by RenderSettings.sun)
            // gives the blue daytime gradient reference photos show.
            cam.clearFlags = CameraClearFlags.Skybox;
            cam.backgroundColor = new Color(0.13f, 0.16f, 0.21f);
            cam.nearClipPlane = 0.05f;

            // Re-issue the GPU-instanced crowd draw for THIS render — DrawMeshInstanced
            // only persists for the current frame, so each Shot must re-submit it.
            RunCyra.Stadium.CrowdSimulator.Instance?.BuildAndRenderForCapture();

            // NO MSAA on the destination RT: under the Forward+ renderer a multisampled
            // destination never resolves in batchmode (pure black shots — verified by
            // CaptureProbe: msaa8=0.00 vs plain=44.07). SMAA on the camera covers AA.
            var rt = new RenderTexture(width, height, 24, RenderTextureFormat.ARGB32);
            rt.name = "ShotRT_" + name;
            Texture2D tex = null;
            var previous = RenderTexture.active;
            try
            {
                var request = new RenderPipeline.StandardRequest { destination = rt };
                if (RenderPipeline.SupportsRenderRequest(cam, request))
                {
                    RenderPipeline.SubmitRenderRequest(cam, request);
                }
                else
                {
                    cam.targetTexture = rt;
                    cam.Render();
                    cam.targetTexture = null;
                }

                RenderTexture.active = rt;
                tex = new Texture2D(width, height, TextureFormat.RGB24, false);
                tex.ReadPixels(new Rect(0, 0, width, height), 0, 0);
                tex.Apply();

                File.WriteAllBytes(Path.Combine(OutputDir, name + ".png"), tex.EncodeToPNG());
            }
            finally
            {
                if (RenderTexture.active == rt)
                {
                    RenderTexture.active = previous;
                }
                if (tex != null)
                {
                    UnityEngine.Object.DestroyImmediate(tex);
                }
                cam.targetTexture = null;
                rt.DiscardContents();
                rt.Release();
                UnityEngine.Object.DestroyImmediate(rt);
                UnityEngine.Object.DestroyImmediate(camGo);
            }
        }
    }
}
