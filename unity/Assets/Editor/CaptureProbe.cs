using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;

namespace RunCyra.Editor
{
    /// <summary>
    /// Minimal diagnostic for black VisualVerificationCapture studio shots: renders one lit cube
    /// in an empty scene through both render paths (StandardRequest vs direct Camera.Render) and
    /// reports mean brightness per path, so the broken path can be identified from one batch run.
    /// </summary>
    public static class CaptureProbe
    {
        private const string OutputDir = "Assets/Screenshots";

        public static void Run()
        {
            EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            Directory.CreateDirectory(OutputDir);

            var sun = new GameObject("Sun").AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.intensity = 1.4f;
            sun.transform.rotation = Quaternion.Euler(50f, -30f, 0f);
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.6f, 0.7f, 0.9f);
            RenderSettings.ambientEquatorColor = new Color(0.5f, 0.5f, 0.5f);
            RenderSettings.ambientGroundColor = new Color(0.3f, 0.25f, 0.2f);

            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.transform.position = Vector3.zero;
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
            mat.SetColor("_BaseColor", Color.red);
            cube.GetComponent<Renderer>().sharedMaterial = mat;

            Probe("probe_request", useRequest: true);
            Probe("probe_request2", useRequest: true);   // second submit — first-frame warmup check
            Probe("probe_direct", useRequest: false);
            Probe("probe_direct2", useRequest: false);

            // Matrix of the extras Shot() adds over the plain probe — find the black-maker.
            Probe("probe_msaa8", useRequest: true, msaa8: true);
            Probe("probe_post", useRequest: true, postProcessing: true);
            Probe("probe_post_msaa8", useRequest: true, msaa8: true, postProcessing: true);

            var presetSun = new GameObject("PresetSun").AddComponent<Light>();
            presetSun.type = LightType.Directional;
            WeatherLightingPresetService.ApplyPresetToScene(
                WeatherLightingPresetService.GetPreset("clear", "day"), presetSun, null);
            Probe("probe_preset", useRequest: true, skybox: true);
            Probe("probe_preset_post_msaa8", useRequest: true, msaa8: true, postProcessing: true, skybox: true);

            // Axis-truth test: which Z sign abducts limbs on the real rig + skinned body?
            // T-pose arms (L z+90 / R z−90) and spread legs (L z+20 / R z−20): if the render
            // shows a T with spread legs, positive-Z-on-left = outward; if limbs cross, it's inward.
            var axisAthlete = new GameObject("AxisProbe").transform;
            axisAthlete.position = Vector3.zero;
            var axisAnim = RunCyra.Athlete.AthleteRigBuilder.Build(axisAthlete);
            if (axisAnim != null)
            {
                axisAnim.upperArmL.localEulerAngles = new Vector3(0f, 0f, 90f);
                axisAnim.upperArmR.localEulerAngles = new Vector3(0f, 0f, -90f);
                axisAnim.thighL.localEulerAngles = new Vector3(0f, 0f, 20f);
                axisAnim.thighR.localEulerAngles = new Vector3(0f, 0f, -20f);
                var retargeter = axisAnim.GetComponentInChildren<RunCyra.Athlete.SkinnedBodyRetargeter>();
                if (retargeter != null)
                {
                    retargeter.Apply();
                }
            }
            ProbeAt("probe_axis_front", new Vector3(0f, 1.0f, 3.4f), new Vector3(0f, 0.8f, 0f));
            ProbeAt("probe_axis_back", new Vector3(0f, 1.0f, -3.4f), new Vector3(0f, 0.8f, 0f));
            axisAthlete.gameObject.SetActive(false);

            // A/B/C isolation for the inverted-blocks-pose mystery: same APA blocks
            // pose on (A) a bare rig, (B) a rig with the Nike kit appearance, and
            // (C) a rig with the plain catalog appearance.
            var start = typeof(RunCyra.Athlete.AthleteProceduralAnimation)
                .GetMethod("Start", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
            var update = typeof(RunCyra.Athlete.AthleteProceduralAnimation)
                .GetMethod("Update", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);

            void LogChain(string name, RunCyra.Athlete.AthleteProceduralAnimation apa)
            {
                var retargeter = apa.GetComponentInChildren<RunCyra.Athlete.SkinnedBodyRetargeter>();
                var dstSpine = retargeter != null ? retargeter.BoundBone("Spine") : null;
                var dstChest = retargeter != null ? retargeter.BoundBone("Chest") : null;
                var dstArm = retargeter != null ? retargeter.BoundBone("RUpperArm") : null;
                var dstHand = retargeter != null ? retargeter.BoundBone("RHand") : null;
                // World DIRECTION vectors — euler readback near gimbal poles lies, directions don't.
                Vector3 srcSpineDir = (apa.chest.position - apa.torso.position).normalized;
                Vector3 srcArmDir = (apa.handR.position - apa.upperArmR.position).normalized;
                string dstSpineDir = dstSpine != null && dstChest != null
                    ? (dstChest.position - dstSpine.position).normalized.ToString("0.00") : "none";
                string dstArmDir = dstArm != null && dstHand != null
                    ? (dstHand.position - dstArm.position).normalized.ToString("0.00") : "none";
                Debug.Log($"[CaptureProbe] {name}: srcSpineDir={srcSpineDir:0.00} dstSpineDir={dstSpineDir} " +
                          $"srcArmRDir={srcArmDir:0.00} dstArmRDir={dstArmDir}");

                // Root-follow numbers for the shallow-hip-drop-on-dressed-athletes bug.
                var dstHips = retargeter != null ? retargeter.BoundBone("Hips") : null;
                var skinned = apa.transform.GetComponentInChildren<SkinnedMeshRenderer>(true);
                var body = skinned != null ? skinned.transform : null;
                while (body != null && body.name != "SkinnedBody" && body.parent != null)
                {
                    body = body.parent;
                }
                Debug.Log($"[CaptureProbe] {name}: srcHipWorldY={apa.hip.position.y:0.000} " +
                          $"bodyRootWorldY={(body != null ? body.position.y.ToString("0.000") : "none")} " +
                          $"dstHipsWorldY={(dstHips != null ? dstHips.position.y.ToString("0.000") : "none")} " +
                          $"athleteScale={apa.transform.root.localScale.x:0.00}/{apa.transform.lossyScale.x:0.00}");
            }

            void BlocksProbe(string name, WorldGameState appearance)
            {
                var athleteRoot = new GameObject("BlocksProbe_" + name).transform;
                athleteRoot.position = new Vector3(0f, 0f, 6f); // clear of the probe cube
                var apa = RunCyra.Athlete.AthleteRigBuilder.Build(athleteRoot);
                if (appearance != null)
                {
                    WorldRuntimeEnhancer.ApplyAthleteAppearance(athleteRoot, appearance);
                }
                start.Invoke(apa, null);
                update.Invoke(apa, null);          // idle standing reference
                LogChain(name + "_standing", apa);
                apa.inBlocks = true;
                apa.blockSetBlend = 1f;
                update.Invoke(apa, null);
                LogChain(name, apa);
                ProbeAt(name, new Vector3(1.9f, 0.7f, 4.4f), new Vector3(0f, 0.35f, 6f));
                athleteRoot.gameObject.SetActive(false);
            }

            // D) Same bare rig posed through the ACTION layer (the path that renders
            // correctly in the catalog) — numerical reference for the chain log.
            {
                var dRoot = new GameObject("BlocksProbe_actionref").transform;
                dRoot.position = new Vector3(0f, 0f, 6f);
                var dApa = RunCyra.Athlete.AthleteRigBuilder.Build(dRoot);
                start.Invoke(dApa, null);
                update.Invoke(dApa, null);
                var dLayer = dApa.gameObject.AddComponent<RunCyra.Athlete.AthleteActionAnimator>();
                dLayer.BindFrom(dApa);
                dLayer.fadeSeconds = 0.05f;
                dLayer.Play(RunCyra.Athlete.AthleteAction.BowThanks, loop: true);
                var dLate = typeof(RunCyra.Athlete.AthleteActionAnimator)
                    .GetMethod("LateUpdate", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
                for (var k = 0; k < 85; k++)
                {
                    dLate.Invoke(dLayer, null);
                }
                LogChain("actionref_bow_p50", dApa);
                ProbeAt("probe_action_bow", new Vector3(1.9f, 0.9f, 4.4f), new Vector3(0f, 0.6f, 6f));
                dRoot.gameObject.SetActive(false);
            }

            // E) One athlete, pure side view (+X), two poses through the two pose
            // paths, retargeter applied explicitly before each render — kills every
            // perspective ambiguity in one run.
            {
                var eRoot = new GameObject("SideViewProbe").transform;
                eRoot.position = new Vector3(0f, 0f, 10f);
                var eApa = RunCyra.Athlete.AthleteRigBuilder.Build(eRoot);
                var eRetarget = eApa.GetComponentInChildren<RunCyra.Athlete.SkinnedBodyRetargeter>();
                start.Invoke(eApa, null);

                eApa.inBlocks = true;
                eApa.blockSetBlend = 1f;
                update.Invoke(eApa, null);
                if (eRetarget != null) eRetarget.Apply();
                LogChain("sideview_blocks", eApa);
                ProbeAt("probe_side_blocks", new Vector3(3.2f, 0.9f, 10f), new Vector3(0f, 0.5f, 10f));

                eApa.inBlocks = false;
                var eLayer = eApa.gameObject.AddComponent<RunCyra.Athlete.AthleteActionAnimator>();
                eLayer.BindFrom(eApa);
                eLayer.fadeSeconds = 0.05f;
                eLayer.Play(RunCyra.Athlete.AthleteAction.BowThanks, loop: true);
                var eLate = typeof(RunCyra.Athlete.AthleteActionAnimator)
                    .GetMethod("LateUpdate", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
                for (var k = 0; k < 85; k++)
                {
                    eLate.Invoke(eLayer, null);
                }
                if (eRetarget != null) eRetarget.Apply();
                LogChain("sideview_bow", eApa);
                ProbeAt("probe_side_bow", new Vector3(3.2f, 0.9f, 10f), new Vector3(0f, 0.5f, 10f));
                eRoot.gameObject.SetActive(false);
            }

            BlocksProbe("probe_blocks_bare", null);
            BlocksProbe("probe_blocks_nike", new WorldGameState
            {
                runnerKitKey = "kit_nike_pro",
                inventory = new List<WorldInventoryEntry>
                {
                    new WorldInventoryEntry { itemId = "item_equipped_kit_nike_pro", quantity = 1 },
                },
            });
            BlocksProbe("probe_blocks_plain", new WorldGameState
            {
                runnerGender = "male",
                runnerBodyType = "sprinter",
                runnerHairStyle = "short",
                runnerSkinToneIndex = 1,
                runnerKitColorValue = unchecked((int)0xFF0EB8D8),
                runnerBibNumber = 7,
                runnerHeightScale = 1f,
            });
        }

        /// <summary>
        /// Focused stadium-runner diagnosis: rebuilds the exact section-9 runner flow
        /// and logs where every piece of the athlete actually sits in world space.
        /// </summary>
        public static void RunStadium()
        {
            WorldBootstrapMenu.BootstrapWorld();
            EditorSceneManager.OpenScene("Assets/Scenes/StadiumScene.unity", OpenSceneMode.Single);
            Directory.CreateDirectory(OutputDir);
            var stadiumRootGo = GameObject.Find("StadiumRoot");
            if (stadiumRootGo == null)
            {
                Debug.LogWarning("[CaptureProbe] StadiumRoot not found");
                return;
            }
            var stadiumRoot = stadiumRootGo.transform;
            WorldRuntimeEnhancer.EnhanceStadium(stadiumRoot, "100m");

            var runner = WorldRuntimeEnhancer.EnsureRunner(stadiumRoot, null);
            runner.localPosition = new Vector3(0f, 0.2f, 6.5f);
            var apa = runner.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
            WorldRuntimeEnhancer.ApplyAthleteAppearance(runner, new WorldGameState
            {
                runnerGender = "male",
                runnerBodyType = "sprinter",
                runnerHairStyle = "short",
                runnerSkinToneIndex = 2,
                runnerKitColorValue = unchecked((int)0xFF0EB8D8),
                runnerBibNumber = 7,
                runnerHeightScale = 1f,
            });

            var start = typeof(RunCyra.Athlete.AthleteProceduralAnimation)
                .GetMethod("Start", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
            var update = typeof(RunCyra.Athlete.AthleteProceduralAnimation)
                .GetMethod("Update", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
            var phaseField = typeof(RunCyra.Athlete.AthleteProceduralAnimation)
                .GetField("_phase", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
            if (apa != null)
            {
                start.Invoke(apa, null);
                apa.SetSpeed(11f);
                for (var k = 0; k < 45; k++)
                {
                    phaseField.SetValue(apa, 1.25f);
                    update.Invoke(apa, null);
                }
                var retargeter = apa.GetComponentInChildren<RunCyra.Athlete.SkinnedBodyRetargeter>();
                if (retargeter != null)
                {
                    retargeter.Apply();
                }
                var dstHips = retargeter != null ? retargeter.BoundBone("Hips") : null;
                var dstFoot = retargeter != null ? retargeter.BoundBone("LFoot") : null;
                Debug.Log($"[CaptureProbe] STADIONRUN runnerY={runner.position.y:0.000} " +
                          $"srcHipY={apa.hip.position.y:0.000} srcFootY={apa.footL.position.y:0.000} " +
                          $"retarget={(retargeter != null ? retargeter.BoundPairCount.ToString() : "MISSING")} " +
                          $"dstHipsY={(dstHips != null ? dstHips.position.y.ToString("0.000") : "-")} " +
                          $"dstFootY={(dstFoot != null ? dstFoot.position.y.ToString("0.000") : "-")} " +
                          $"runnerScale={runner.localScale.x:0.00}");
            }
            else
            {
                Debug.LogWarning("[CaptureProbe] runner has no AthleteProceduralAnimation");
            }

            // Who else stands near the runner? Every skinned body's root height tells
            // us which object the buried figure actually is.
            foreach (var smr in UnityEngine.Object.FindObjectsByType<SkinnedMeshRenderer>(FindObjectsInactive.Exclude))
            {
                var p = smr.bounds.center;
                if (Mathf.Abs(p.x) < 14f && p.z > -4f && p.z < 16f)
                {
                    var owner = smr.transform;
                    while (owner.parent != null && owner.parent != stadiumRoot)
                    {
                        owner = owner.parent;
                    }
                    Debug.Log($"[CaptureProbe] NEARBODY {owner.name}/{smr.name}: boundsCenter={p:0.00} boundsMin.y={smr.bounds.min.y:0.000}");
                }
            }

            var rw = runner.position;
            ProbeAt("probe_stadium_runner", rw + new Vector3(3.2f, 1.2f, -3.4f), rw + new Vector3(0f, 0.7f, 0f));
            ProbeAt("probe_stadium_wide", rw + new Vector3(4.5f, 2.6f, -10f), rw + new Vector3(-1f, 0.6f, 4f));

            // Elimination renders for the dark band across the top of the frame.
            var suspectTrees = GameObject.Find("Park_Botanical_Trees");
            if (suspectTrees != null)
            {
                suspectTrees.SetActive(false);
            }
            ProbeAt("probe_stadium_notrees", rw + new Vector3(4.5f, 2.6f, -10f), rw + new Vector3(-1f, 0.6f, 4f));
            var suspectPremium = GameObject.Find("Premium_Realism_Details");
            if (suspectPremium != null)
            {
                suspectPremium.SetActive(false);
            }
            ProbeAt("probe_stadium_noprem", rw + new Vector3(4.5f, 2.6f, -10f), rw + new Vector3(-1f, 0.6f, 4f));

            // What hangs overhead? Every root-level group whose bounds reach above 8 m.
            foreach (var r in UnityEngine.Object.FindObjectsByType<Renderer>(FindObjectsInactive.Exclude))
            {
                var b = r.bounds;
                if (b.max.y > 8f && b.size.x > 5f)
                {
                    Debug.Log($"[CaptureProbe] OVERHEAD {r.transform.root.name}/{r.name}: c={b.center:0.0} s={b.size:0.0} mat={(r.sharedMaterial != null ? r.sharedMaterial.name : "null")}");
                }
            }
            var suspectPark = GameObject.Find("Park_Landscape");
            if (suspectPark != null)
            {
                suspectPark.SetActive(false);
            }
            ProbeAt("probe_stadium_nopark", rw + new Vector3(4.5f, 2.6f, -10f), rw + new Vector3(-1f, 0.6f, 4f));
            foreach (var r in UnityEngine.Object.FindObjectsByType<Renderer>(FindObjectsInactive.Exclude))
            {
                if (r.name.IndexOf("roof", System.StringComparison.OrdinalIgnoreCase) >= 0
                    || r.name.IndexOf("canopy", System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    r.enabled = false;
                }
            }
            ProbeAt("probe_stadium_noroof", rw + new Vector3(4.5f, 2.6f, -10f), rw + new Vector3(-1f, 0.6f, 4f));
        }

        /// <summary>
        /// Body material forensics: every SkinnedMeshRenderer on a freshly built +
        /// dressed athlete — renderer, mesh, material, texture — to explain the
        /// scrambled "colormap" look.
        /// </summary>
        public static void RunBody()
        {
            EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            Directory.CreateDirectory(OutputDir);
            var sun = new GameObject("Sun").AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.intensity = 1.4f;
            sun.transform.rotation = Quaternion.Euler(50f, -30f, 0f);

            void Dump(string label, bool applyAppearance)
            {
                var athleteRoot = new GameObject("BodyProbe_" + label).transform;
                athleteRoot.position = new Vector3(0f, 0f, applyAppearance ? 0f : 3f);
                RunCyra.Athlete.AthleteRigBuilder.Build(athleteRoot);
                if (applyAppearance)
                {
                    WorldRuntimeEnhancer.ApplyAthleteAppearance(athleteRoot, new WorldGameState
                    {
                        runnerGender = "male",
                        runnerBodyType = "sprinter",
                        runnerHairStyle = "short",
                        runnerSkinToneIndex = 1,
                        runnerKitColorValue = unchecked((int)0xFF0EB8D8),
                        runnerBibNumber = 7,
                        runnerHeightScale = 1f,
                    });
                }
                foreach (var smr in athleteRoot.GetComponentsInChildren<SkinnedMeshRenderer>(true))
                {
                    var m = smr.sharedMaterial;
                    var tex = m != null && m.HasProperty("_BaseMap") ? m.GetTexture("_BaseMap") : null;
                    Debug.Log($"[CaptureProbe] BODYSMR {label}/{smr.name}: mesh={(smr.sharedMesh != null ? smr.sharedMesh.name : "-")} " +
                              $"mat={(m != null ? m.name : "null")} tex={(tex != null ? tex.name : "none")} " +
                              $"enabled={smr.enabled} subMeshes={(smr.sharedMesh != null ? smr.sharedMesh.subMeshCount : 0)} matCount={smr.sharedMaterials.Length}");
                }
                ProbeAt("probe_body_" + label, athleteRoot.position + new Vector3(0f, 1.0f, 2.6f), athleteRoot.position + new Vector3(0f, 0.9f, 0f));
                ProbeAt("probe_body_" + label + "_back", athleteRoot.position + new Vector3(0f, 1.0f, -2.6f), athleteRoot.position + new Vector3(0f, 0.9f, 0f));
            }

            Dump("bare", false);
            Dump("dressed", true);
        }

        /// <summary>
        /// Campus ground forensics: what actually renders under the warm-up area,
        /// and which materials the big ground-level surfaces use.
        /// </summary>
        public static void RunCampus()
        {
            EditorSceneManager.OpenScene("Assets/Scenes/MainMapScene.unity", OpenSceneMode.Single);
            Directory.CreateDirectory(OutputDir);
            var worldRootGo = GameObject.Find("WorldRoot");
            if (worldRootGo == null)
            {
                Debug.LogWarning("[CaptureProbe] WorldRoot not found");
                return;
            }
            WorldRuntimeEnhancer.EnhanceCampus(worldRootGo.transform);

            foreach (var r in UnityEngine.Object.FindObjectsByType<Renderer>(FindObjectsInactive.Exclude))
            {
                var b = r.bounds;
                bool bigGround = b.size.x > 8f && b.size.z > 8f && b.center.y < 2f;
                bool nearWarmup = Mathf.Abs(b.center.x) < 24f && b.center.z > -40f && b.center.z < -16f && b.size.x > 2f;
                if (bigGround || nearWarmup)
                {
                    var m = r.sharedMaterial;
                    string tex = m != null && m.HasProperty("_BaseMap") && m.GetTexture("_BaseMap") != null ? "tex" : "flat";
                    Debug.Log($"[CaptureProbe] GROUND {r.transform.root.name}/{r.name}: c={b.center:0.0} s={b.size:0.0} " +
                              $"mat={(m != null ? m.name : "null")} {tex} col={(m != null ? m.color.ToString("0.00") : "-")} " +
                              $"smooth={(m != null && m.HasProperty("_Smoothness") ? m.GetFloat("_Smoothness").ToString("0.00") : "-")}");
                }
            }
            ProbeAt("probe_campus_ground", new Vector3(6f, 3f, -18f), new Vector3(-4f, 0f, -28f));
        }

        private static void ProbeAt(string name, Vector3 camPos, Vector3 lookAt)
        {
            var camGo = new GameObject("ProbeCam");
            var cam = camGo.AddComponent<UnityEngine.Camera>();
            cam.transform.position = camPos;
            cam.transform.LookAt(lookAt);
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.1f, 0.3f, 0.1f);
            var rt = new RenderTexture(700, 700, 24, RenderTextureFormat.ARGB32);
            try
            {
                var request = new RenderPipeline.StandardRequest { destination = rt };
                if (RenderPipeline.SupportsRenderRequest(cam, request))
                {
                    RenderPipeline.SubmitRenderRequest(cam, request);
                }
                var previous = RenderTexture.active;
                RenderTexture.active = rt;
                var tex = new Texture2D(700, 700, TextureFormat.RGB24, false);
                tex.ReadPixels(new Rect(0, 0, 700, 700), 0, 0);
                tex.Apply();
                RenderTexture.active = previous;
                File.WriteAllBytes(Path.Combine(OutputDir, name + ".png"), tex.EncodeToPNG());
                Object.DestroyImmediate(tex);
            }
            finally
            {
                rt.Release();
                Object.DestroyImmediate(rt);
                Object.DestroyImmediate(camGo);
            }
        }

        private static void Probe(string name, bool useRequest, bool msaa8 = false,
                                  bool postProcessing = false, bool skybox = false)
        {
            var camGo = new GameObject("ProbeCam");
            var cam = camGo.AddComponent<UnityEngine.Camera>();
            if (postProcessing)
            {
                var urpCam = camGo.AddComponent<UnityEngine.Rendering.Universal.UniversalAdditionalCameraData>();
                urpCam.renderPostProcessing = true;
                urpCam.antialiasing = UnityEngine.Rendering.Universal.AntialiasingMode.SubpixelMorphologicalAntiAliasing;
                urpCam.antialiasingQuality = UnityEngine.Rendering.Universal.AntialiasingQuality.High;
            }
            cam.transform.position = new Vector3(0f, 1.2f, 3f);
            cam.transform.LookAt(Vector3.zero);
            cam.clearFlags = skybox ? CameraClearFlags.Skybox : CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.1f, 0.3f, 0.1f);

            var rt = new RenderTexture(320, 200, 24, RenderTextureFormat.ARGB32);
            if (msaa8)
            {
                rt.antiAliasing = 8;
            }
            try
            {
                if (useRequest)
                {
                    var request = new RenderPipeline.StandardRequest { destination = rt };
                    if (RenderPipeline.SupportsRenderRequest(cam, request))
                    {
                        RenderPipeline.SubmitRenderRequest(cam, request);
                        Debug.Log($"[CaptureProbe] {name}: used StandardRequest");
                    }
                    else
                    {
                        Debug.Log($"[CaptureProbe] {name}: StandardRequest UNSUPPORTED");
                    }
                }
                else
                {
                    cam.targetTexture = rt;
                    cam.Render();
                    cam.targetTexture = null;
                    Debug.Log($"[CaptureProbe] {name}: used direct Camera.Render");
                }

                var previous = RenderTexture.active;
                RenderTexture.active = rt;
                var tex = new Texture2D(320, 200, TextureFormat.RGB24, false);
                tex.ReadPixels(new Rect(0, 0, 320, 200), 0, 0);
                tex.Apply();
                RenderTexture.active = previous;

                var px = tex.GetPixels32();
                long sum = 0;
                foreach (var p in px)
                {
                    sum += p.r + p.g + p.b;
                }
                Debug.Log($"[CaptureProbe] {name}: meanByte={(float)sum / (px.Length * 3):0.00}");

                File.WriteAllBytes(Path.Combine(OutputDir, name + ".png"), tex.EncodeToPNG());
                Object.DestroyImmediate(tex);
            }
            finally
            {
                rt.Release();
                Object.DestroyImmediate(rt);
                Object.DestroyImmediate(camGo);
            }
        }
    }
}
