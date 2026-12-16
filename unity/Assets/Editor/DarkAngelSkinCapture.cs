using System.IO;
using System.Reflection;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using RunCyra.Athlete;

namespace RunCyra.Editor
{
    /// <summary>
    /// Renders the Dark Angel mythic skin to a pose sheet so the look can be judged
    /// without opening the editor — idle, in the blocks, sprinting and the victory
    /// spread, each from the front, the side and behind.
    ///
    ///   Unity -batchmode -projectPath … -executeMethod RunCyra.Editor.DarkAngelSkinCapture.Capture
    ///   (no -nographics: the render needs a GPU)
    /// </summary>
    public static class DarkAngelSkinCapture
    {
        private static string OutputDir =>
            Path.Combine(Application.temporaryCachePath, "runcyra_darkangel");

        private static DepthOfField _dof;
        private static ReflectionProbe _probe;
        private static UniversalRenderPipelineAsset _shadowRestore;
        private static float _shadowDistance, _shadowDepthBias, _shadowNormalBias;
        private static int _shadowCascades;

        private static readonly MethodInfo _animUpdate = typeof(AthleteProceduralAnimation)
            .GetMethod("Update", BindingFlags.Instance | BindingFlags.NonPublic);
        private static readonly MethodInfo _animStart = typeof(AthleteProceduralAnimation)
            .GetMethod("Start", BindingFlags.Instance | BindingFlags.NonPublic);
        private static readonly MethodInfo _wingLateUpdate = typeof(DarkAngelWingAnimator)
            .GetMethod("LateUpdate", BindingFlags.Instance | BindingFlags.NonPublic);

        public static void Capture()
        {
            AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
            Directory.CreateDirectory(OutputDir);
            EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            BuildStage(out var camera);

            var runner = new GameObject("DarkAngelRunner").transform;
            var anim = AthleteRigBuilder.Build(runner);
            _animStart.Invoke(anim, null);

            var rig = DarkAngelSkinBuilder.Build(anim, 2);
            if (rig == null)
            {
                Debug.LogError("[DarkAngel] skin failed to build");
                EditorApplication.Exit(1);
                return;
            }
            var wings = anim.gameObject.AddComponent<DarkAngelWingAnimator>();
            wings.Bind(anim, rig);

            var sk = rig.skeleton;
            Debug.Log($"[DarkAngel] fingers={rig.FingerCount} membraneVerts={rig.MembraneVertexCount} crown={rig.haloShards.Count} " +
                      $"accents={rig.emissiveAccents.Count} hidden={rig.hiddenRenderers.Count} " +
                      $"shrouded={rig.shroudedRenderers.Count}");
            Debug.Log($"[DarkAngel] skeleton boundToBody={sk.boundToSkinnedBody} height={sk.height:0.000} " +
                      $"span={sk.shoulderSpan:0.000} chest={sk.chest.position} head={sk.head.position}");
            var found = runner.GetComponentsInChildren<SkinnedBodyRetargeter>(true);
            var retargeter = found.Length > 0 ? found[0] : null;
            var inventory = new System.Text.StringBuilder();
            foreach (var comp in runner.GetComponentsInChildren<Component>(true))
            {
                if (comp is Transform || comp is MeshFilter || comp is MeshRenderer) continue;
                inventory.Append(comp.GetType().Name).Append('@').Append(comp.name).Append(' ');
            }
            Debug.Log($"[DarkAngel] components: {inventory}");
            Debug.Log($"[DarkAngel] retargeter={(retargeter != null ? retargeter.BoundPairCount.ToString() : "none")} " +
                      $"facing={sk.forward} via {sk.facingSource} right={sk.right} up={sk.up}");
            if (anim.toeL != null && anim.footL != null)
            {
                Debug.Log($"[DarkAngel] driverToe={(anim.toeL.position - anim.footL.position).normalized}");
            }

            Bounds body = new Bounds(sk.chest.position, Vector3.zero);
            foreach (var smr in runner.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                body.Encapsulate(smr.bounds);
            }
            Debug.Log($"[DarkAngel] body bounds centre={body.center} size={body.size}");
            foreach (var probe in new[] { "DA_Cuirass", "DA_Helm", "DA_PauldronL", "DA_GreaveL", "DA_WingL" })
            {
                var t = AthleteRigBuilder.FindDeep(runner, probe);
                if (t == null) { Debug.Log($"[DarkAngel] probe {probe}: MISSING"); continue; }
                var r = t.GetComponentInChildren<Renderer>(true);
                Debug.Log($"[DarkAngel] probe {probe}: pos={t.position} " +
                          (r != null ? $"bounds={r.bounds.center} size={r.bounds.size}" : "no renderer"));
            }

            // Not a mannequin: a slow walk puts weight on one leg and swings the arms
            // out of the symmetrical rest pose, which is most of what separates a
            // character portrait from a turntable of a model.
            Pose("idle", anim, wings, speed: 1.1f, blocks: false, PostRaceReaction.None, settle: 140);
            Pose("start", anim, wings, speed: 0f, blocks: true, PostRaceReaction.None, settle: 120);
            Pose("running", anim, wings, speed: 10.6f, blocks: false, PostRaceReaction.None, settle: 200);
            Pose("victory", anim, wings, speed: 0.2f, blocks: false, PostRaceReaction.ChampionPose, settle: 70);

            // Second lighting pass: the skin has to hold up in stadium daylight, not
            // only in a black key-art void where every dark material looks expensive.
            Daylight();
            Pose("day_idle", anim, wings, speed: 0f, blocks: false, PostRaceReaction.None, settle: 60);
            Pose("day_running", anim, wings, speed: 10.6f, blocks: false, PostRaceReaction.None, settle: 120);

            RestoreShadowSettings();
            Debug.Log($"[DarkAngel] done → {OutputDir}");
            EditorApplication.Exit(0);

            void Pose(string name, AthleteProceduralAnimation a, DarkAngelWingAnimator w,
                      float speed, bool blocks, PostRaceReaction reaction, int settle)
            {
                a.speed = speed;
                a.inBlocks = blocks;
                a.effort = Mathf.Clamp01(speed / 11f);
                a.postRaceReaction = reaction;
                var retargeters = runner.GetComponentsInChildren<SkinnedBodyRetargeter>(true);
                for (int i = 0; i < settle; i++)
                {
                    _animUpdate.Invoke(a, null);
                    // LateUpdate does not run in EditMode, so the skinned body would
                    // stay frozen in its bind pose while the armour animated.
                    foreach (var rt in retargeters)
                    {
                        rt.Apply();
                    }
                    _wingLateUpdate.Invoke(w, null);
                }

                // Framed off the athlete's actual bounds so a leaning sprint or a
                // full wing spread cannot walk out of shot.
                // Frame on the athlete, not on the bounding box: with a four-metre
                // wingspan the box centre drifts out sideways and the body leaves shot.
                Bounds framed = Frame(runner);
                Vector3 focus = new Vector3(anim.hip.position.x,
                                            framed.center.y * 0.55f + anim.hip.position.y * 0.45f,
                                            anim.hip.position.z);
                // Solve the camera distance from the lens rather than guessing: the
                // vertical half-angle is fov/2 and the horizontal one is narrower by
                // the portrait aspect, so a spread wingspan is the binding constraint.
                const float aspect = 1000f / 1400f;
                float halfV = Mathf.Tan(camera.fieldOfView * 0.5f * Mathf.Deg2Rad);
                float halfH = halfV * aspect;
                // Frame on the figure, letting a fully spread wingspan run past the
                // edges — fitting four metres of wing shrinks the character to a speck.
                float figure = Mathf.Max(framed.size.y, 2.1f);
                float reach = Mathf.Max(figure * 0.62f / halfV, framed.size.x * 0.26f / halfH);
                Shoot(camera, name + "_front", focus + new Vector3(0f, 0.15f, -reach * 1.15f), focus);
                Shoot(camera, name + "_side", focus + new Vector3(reach * 1.15f, 0.15f, 0.35f), focus);
                Shoot(camera, name + "_back", focus + new Vector3(-reach * 0.45f, 0.35f, reach * 1.05f), focus);
                // Three-quarter hero angle, slightly below eye line.
                Shoot(camera, name + "_hero",
                      focus + new Vector3(reach * 0.72f, -0.12f, -reach * 0.86f), focus + Vector3.up * 0.12f);
            }
        }

        /// <summary>
        /// Turns on screen-space ambient occlusion for the capture. Contact darkening
        /// where plates meet, under the jaw, between the lames and in the wing joints is
        /// what tells the eye that these parts touch each other; without it a character
        /// reads as separate objects floating at the same coordinates.
        /// </summary>
        private static void RestoreShadowSettings()
        {
            if (_shadowRestore == null)
            {
                return;
            }
            _shadowRestore.shadowDistance = _shadowDistance;
            _shadowRestore.shadowCascadeCount = _shadowCascades;
            _shadowRestore.shadowDepthBias = _shadowDepthBias;
            _shadowRestore.shadowNormalBias = _shadowNormalBias;
            _shadowRestore = null;
        }

        private static void EnsureAmbientOcclusion()
        {
            foreach (var guid in AssetDatabase.FindAssets("t:UniversalRendererData"))
            {
                string path = AssetDatabase.GUIDToAssetPath(guid);
                // Project renderers only: writing into a package asset edits the shared
                // package cache, which is not ours to change.
                if (!path.StartsWith("Assets/"))
                {
                    continue;
                }
                var data = AssetDatabase.LoadAssetAtPath<UniversalRendererData>(path);
                if (data == null)
                {
                    continue;
                }

                bool has = false;
                foreach (var feature in data.rendererFeatures)
                {
                    if (feature != null && feature.GetType().Name.Contains("ScreenSpaceAmbientOcclusion"))
                    {
                        feature.SetActive(true);
                        has = true;
                    }
                }
                if (has)
                {
                    Debug.Log($"[DarkAngel] SSAO already present on {path}");
                    continue;
                }

                var ssaoType = System.Type.GetType(
                    "UnityEngine.Rendering.Universal.ScreenSpaceAmbientOcclusion, Unity.RenderPipelines.Universal.Runtime");
                if (ssaoType == null)
                {
                    Debug.LogWarning("[DarkAngel] SSAO feature type not found — capture runs without contact shading");
                    return;
                }

                var ssao = ScriptableObject.CreateInstance(ssaoType) as ScriptableRendererFeature;
                if (ssao == null)
                {
                    Debug.LogWarning("[DarkAngel] SSAO feature could not be created");
                    return;
                }
                ssao.name = "DA_SSAO";
                data.rendererFeatures.Add(ssao);
                AssetDatabase.AddObjectToAsset(ssao, data);
                EditorUtility.SetDirty(data);
                AssetDatabase.SaveAssets();
                Debug.Log($"[DarkAngel] SSAO added to {path}");
            }
        }

        /// <summary>
        /// Sky, image-based lighting and a reflection probe. A gradient cubemap with a
        /// hot spot where the key light sits gives metals a highlight to roll across
        /// and hands the ambient term a direction, which is what separates a lit object
        /// from a flat-shaded one.
        /// </summary>
        private static void BuildEnvironment()
        {
            const int face = 64;
            var cube = new Cubemap(face, TextureFormat.RGBAHalf, false) { name = "DA_SkyCube" };
            Vector3 sunDir = Quaternion.Euler(40f, 128f, 0f) * Vector3.forward;

            for (int f = 0; f < 6; f++)
            {
                var side = (CubemapFace)f;
                var pixels = new Color[face * face];
                for (int y = 0; y < face; y++)
                {
                    for (int x = 0; x < face; x++)
                    {
                        Vector3 dir = FaceDirection(side, (x + 0.5f) / face * 2f - 1f,
                                                          (y + 0.5f) / face * 2f - 1f).normalized;
                        float up = dir.y * 0.5f + 0.5f;

                        // Deep indigo overhead, warmer haze at the horizon, dark below.
                        Color sky = Color.Lerp(new Color(0.032f, 0.034f, 0.040f),
                                               new Color(0.120f, 0.126f, 0.140f),
                                               Mathf.SmoothStep(0f, 1f, up));
                        sky = Color.Lerp(new Color(0.012f, 0.011f, 0.014f), sky,
                                         Mathf.SmoothStep(0.32f, 0.60f, up));
                        float horizon = Mathf.Exp(-Mathf.Pow((up - 0.5f) * 9f, 2f));
                        sky += new Color(0.10f, 0.085f, 0.070f) * horizon;

                        // The key light's own disc, so speculars have something to catch.
                        float sun = Mathf.Pow(Mathf.Clamp01(Vector3.Dot(dir, -sunDir)), 220f);
                        float glow = Mathf.Pow(Mathf.Clamp01(Vector3.Dot(dir, -sunDir)), 9f);
                        sky += new Color(2.6f, 2.5f, 2.35f) * sun + new Color(0.28f, 0.26f, 0.30f) * glow;

                        // A cold bounce card opposite it, the way a studio is dressed.
                        float fill = Mathf.Pow(Mathf.Clamp01(Vector3.Dot(dir, sunDir)), 6f);
                        sky += new Color(0.10f, 0.12f, 0.22f) * fill;

                        pixels[y * face + x] = sky;
                    }
                }
                cube.SetPixels(pixels, side);
            }
            cube.Apply(false);

            var skyShader = Shader.Find("Skybox/Cubemap");
            if (skyShader != null)
            {
                var sky = new Material(skyShader) { name = "DA_Sky" };
                sky.SetTexture("_Tex", cube);
                // The backdrop is a backdrop: bright enough to light and reflect,
                // dark enough that a black-armoured figure does not become a cut-out.
                sky.SetFloat("_Exposure", 0.42f);
                RenderSettings.skybox = sky;
                RenderSettings.ambientMode = AmbientMode.Skybox;
                RenderSettings.ambientIntensity = 1f;
                RenderSettings.reflectionIntensity = 1f;
            }
            else
            {
                RenderSettings.ambientMode = AmbientMode.Trilight;
                RenderSettings.ambientSkyColor = new Color(0.115f, 0.105f, 0.155f);
                RenderSettings.ambientEquatorColor = new Color(0.05f, 0.04f, 0.08f);
                RenderSettings.ambientGroundColor = new Color(0.02f, 0.02f, 0.03f);
            }
            RenderSettings.customReflectionTexture = cube;
            RenderSettings.defaultReflectionMode = DefaultReflectionMode.Custom;
            DynamicGI.UpdateEnvironment();

            // A local probe so the armour also reflects the ground and itself, not just
            // the sky — that is what puts an object *in* a place.
            var probeGo = new GameObject("DA_ReflectionProbe");
            probeGo.transform.position = new Vector3(0f, 1.0f, 0f);
            _probe = probeGo.AddComponent<ReflectionProbe>();
            _probe.mode = UnityEngine.Rendering.ReflectionProbeMode.Realtime;
            _probe.refreshMode = UnityEngine.Rendering.ReflectionProbeRefreshMode.ViaScripting;
            _probe.timeSlicingMode = UnityEngine.Rendering.ReflectionProbeTimeSlicingMode.NoTimeSlicing;
            _probe.resolution = 256;
            _probe.size = new Vector3(24f, 14f, 24f);
            _probe.boxProjection = true;
            _probe.intensity = 1f;
        }

        private static Vector3 FaceDirection(CubemapFace face, float u, float v) => face switch
        {
            CubemapFace.PositiveX => new Vector3(1f, -v, -u),
            CubemapFace.NegativeX => new Vector3(-1f, -v, u),
            CubemapFace.PositiveY => new Vector3(u, 1f, v),
            CubemapFace.NegativeY => new Vector3(u, -1f, -v),
            CubemapFace.PositiveZ => new Vector3(u, -v, 1f),
            _ => new Vector3(-u, -v, -1f),
        };

        private static Bounds Frame(Transform runner)
        {
            var bounds = new Bounds(runner.position + Vector3.up, Vector3.one * 0.5f);
            foreach (var r in runner.GetComponentsInChildren<Renderer>(true))
            {
                if (!r.enabled || r is ParticleSystemRenderer)
                {
                    continue;
                }
                bounds.Encapsulate(r.bounds);
            }
            return bounds;
        }

        /// <summary>Swaps the key-art void for an overcast stadium afternoon.</summary>
        private static void Daylight()
        {
            RenderSettings.fog = false;
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.55f, 0.60f, 0.72f);
            RenderSettings.ambientEquatorColor = new Color(0.42f, 0.44f, 0.48f);
            RenderSettings.ambientGroundColor = new Color(0.24f, 0.23f, 0.21f);

            foreach (var light in Object.FindObjectsByType<Light>())
            {
                if (light.name == "KeyLight")
                {
                    light.color = new Color(1f, 0.97f, 0.92f);
                    light.intensity = 2.6f;
                    // Swing the sun round to the front: the key-art rig deliberately
                    // back-lights the figure, which hides the very detail this pass
                    // exists to check.
                    light.transform.rotation = Quaternion.Euler(38f, 18f, 0f);
                }
                else if (light.type == LightType.Directional)
                {
                    light.intensity = 0.35f;
                    light.color = new Color(0.7f, 0.75f, 0.85f);
                }
                else if (!light.name.StartsWith("DA_"))
                {
                    light.intensity = 0f;
                }
            }

            var floor = GameObject.Find("Plane");
            if (floor != null)
            {
                floor.GetComponent<Renderer>().sharedMaterial.SetColor("_BaseColor", new Color(0.16f, 0.17f, 0.16f));
            }
        }

        /// <summary>Black stage with violet rim lighting — the skin's own key art setup.</summary>
        private static void BuildStage(out UnityEngine.Camera camera)
        {
            // Key with real shadows: unshadowed CG is instantly readable as CG.
            var key = new GameObject("KeyLight").AddComponent<Light>();
            key.type = LightType.Directional;
            key.intensity = 3.4f;
            key.color = new Color(0.74f, 0.76f, 0.92f);
            // Off to one side and high, the way a portrait is lit. Head-on light from
            // the camera position flattens every form it touches — which is exactly how
            // product shots of figurines are lit, and exactly what we must avoid.
            key.transform.rotation = Quaternion.Euler(40f, 128f, 0f);
            key.shadows = LightShadows.Soft;
            key.shadowStrength = 0.92f;

            var rim = new GameObject("RimLight").AddComponent<Light>();
            rim.type = LightType.Directional;
            rim.intensity = 1.5f;
            // A neutral rim. Lighting the whole figure in the skin's own violet paints
            // every material the same colour and hides what each one actually is.
            rim.color = new Color(0.58f, 0.64f, 0.92f);
            rim.transform.rotation = Quaternion.Euler(8f, -26f, 0f);
            rim.shadows = LightShadows.None;

            var fill = new GameObject("FillLight").AddComponent<Light>();
            fill.type = LightType.Directional;
            fill.intensity = 0.55f;
            fill.color = new Color(0.34f, 0.30f, 0.54f);
            fill.transform.rotation = Quaternion.Euler(-16f, 66f, 0f);

            // A second rim from the other side, so the silhouette is drawn on both
            // edges instead of dissolving into the backdrop.
            var kicker = new GameObject("KickerLight").AddComponent<Light>();
            kicker.type = LightType.Directional;
            kicker.intensity = 2.1f;
            kicker.color = new Color(0.62f, 0.70f, 1f);
            kicker.transform.rotation = Quaternion.Euler(14f, 62f, 0f);
            kicker.shadows = LightShadows.None;

            // A couple of practicals close in, so the armour picks up moving speculars
            // instead of one flat highlight per surface.
            var practicalA = new GameObject("PracticalA").AddComponent<Light>();
            practicalA.type = LightType.Point;
            practicalA.color = new Color(0.86f, 0.88f, 1f);
            practicalA.intensity = 3.0f;
            practicalA.range = 7f;
            practicalA.transform.position = new Vector3(-1.6f, 2.3f, -1.4f);

            var practicalB = new GameObject("PracticalB").AddComponent<Light>();
            practicalB.type = LightType.Point;
            practicalB.color = new Color(0.45f, 0.55f, 0.95f);
            practicalB.intensity = 4.5f;
            practicalB.range = 8f;
            practicalB.transform.position = new Vector3(2.1f, 0.9f, 2.2f);

            // One warm source against all that violet: a scene lit in a single hue
            // flattens every material into the same shade of "dark purple thing".
            var ember = new GameObject("EmberLight").AddComponent<Light>();
            ember.type = LightType.Point;
            ember.color = new Color(1f, 0.62f, 0.32f);
            ember.intensity = 5.5f;
            ember.range = 6.5f;
            ember.transform.position = new Vector3(1.1f, 0.35f, -1.9f);

            // Haze so the figure sits in air rather than in a vacuum.
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.ExponentialSquared;
            RenderSettings.fogColor = new Color(0.045f, 0.042f, 0.065f);
            RenderSettings.fogDensity = 0.045f;

            // An environment to reflect. Without a sky and a probe every metallic
            // surface samples black, so armour, scales and machined spars all come back
            // as dark plastic no matter what the material maps say — which is most of
            // why this was reading as CG.
            BuildEnvironment();

            EnsureAmbientOcclusion();

            // Shadow settings decide whether the figure has interior form at all. The
            // project ships a long shadow distance for a whole stadium; over a single
            // character that spreads the cascade so thin that nothing self-shadows,
            // which is exactly the flat, pasted-on look we are chasing out.
            if (UnityEngine.Rendering.GraphicsSettings.currentRenderPipeline is UniversalRenderPipelineAsset urp)
            {
                // Remember what the project ships with: this is a shared asset, and a
                // capture tool has no business leaving the game's shadow settings
                // rewritten behind it.
                _shadowRestore = urp;
                _shadowDistance = urp.shadowDistance;
                _shadowCascades = urp.shadowCascadeCount;
                _shadowDepthBias = urp.shadowDepthBias;
                _shadowNormalBias = urp.shadowNormalBias;

                urp.shadowDistance = 14f;
                urp.shadowCascadeCount = 1;
                urp.shadowDepthBias = 0.4f;
                urp.shadowNormalBias = 0.6f;
                Debug.Log($"[DarkAngel] shadows distance={urp.shadowDistance} " +
                          $"cascades={urp.shadowCascadeCount} atlas={urp.mainLightShadowmapResolution}");
            }

            var floor = GameObject.CreatePrimitive(PrimitiveType.Plane);
            floor.transform.localScale = new Vector3(4f, 1f, 4f);
            floor.transform.position = new Vector3(0f, -0.46f, 0f);
            // Wet concrete rather than a grey plane: the puddles reflect the figure
            // and the sky, which is what puts it in a place instead of on a backdrop.
            var floorMaterial = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
            floorMaterial.SetColor("_BaseColor", Color.white);
            floorMaterial.SetTexture("_BaseMap", DarkAngelTextureLab.GroundAlbedo);
            floorMaterial.SetTexture("_MainTex", DarkAngelTextureLab.GroundAlbedo);
            floorMaterial.SetTexture("_BumpMap", DarkAngelTextureLab.GroundNormal);
            floorMaterial.EnableKeyword("_NORMALMAP");
            floorMaterial.SetTexture("_MetallicGlossMap", DarkAngelTextureLab.GroundMaos);
            floorMaterial.EnableKeyword("_METALLICSPECGLOSSMAP");
            floorMaterial.SetTexture("_OcclusionMap", DarkAngelTextureLab.GroundMaos);
            floorMaterial.EnableKeyword("_OCCLUSIONMAP");
            floorMaterial.SetFloat("_Smoothness", 1f);
            floorMaterial.SetFloat("_Metallic", 1f);
            var floorTiling = new Vector2(16f, 16f);
            floorMaterial.SetTextureScale("_BaseMap", floorTiling);
            floorMaterial.SetTextureScale("_MainTex", floorTiling);
            floorMaterial.SetTextureScale("_BumpMap", floorTiling);
            floorMaterial.SetTextureScale("_MetallicGlossMap", floorTiling);
            floorMaterial.SetTextureScale("_OcclusionMap", floorTiling);
            floor.GetComponent<Renderer>().sharedMaterial = floorMaterial;

            var volumeGo = new GameObject("CaptureVolume");
            var volume = volumeGo.AddComponent<Volume>();
            volume.isGlobal = true;
            volume.priority = 50f;
            volume.profile = ScriptableObject.CreateInstance<VolumeProfile>();
            var bloom = volume.profile.Add<Bloom>();
            bloom.active = true;
            // Bloom this wide was smearing the violet emissives over the entire frame —
            // subject, backdrop and all — which is why every material kept coming back
            // the same colour no matter what its albedo said.
            bloom.intensity.Override(0.45f);
            bloom.threshold.Override(1.15f);
            bloom.scatter.Override(0.55f);
            var vignette = volume.profile.Add<Vignette>();
            vignette.active = true;
            vignette.intensity.Override(0.38f);
            var color = volume.profile.Add<ColorAdjustments>();
            color.active = true;
            color.contrast.Override(9f);
            color.saturation.Override(4f);
            // Black hide sits low in the range by design; the exposure has to come up
            // to meet it, exactly as a photographer would open the aperture rather than
            // repaint the subject.
            color.postExposure.Override(1.35f);

            // The photographic layer: filmic response curve, a shallow lens, grain and
            // a touch of lateral colour. Between them they do more for "not CG" than
            // any amount of extra geometry.
            var tonemap = volume.profile.Add<Tonemapping>();
            tonemap.active = true;
            tonemap.mode.Override(TonemappingMode.ACES);

            // Depth of field, film grain and chromatic aberration all pull their
            // lookup resources from the renderer's post-processing data, which a
            // batchmode render does not always have — they take the editor down mid
            // frame. Tonemapping is resource-free, and the game itself ships without
            // the other three anyway, so the capture stays honest about the look.
            _dof = null;

            camera = new GameObject("CaptureCam").AddComponent<UnityEngine.Camera>();
            camera.fieldOfView = 30f;
            camera.clearFlags = CameraClearFlags.Skybox;
            camera.backgroundColor = new Color(0.016f, 0.014f, 0.022f);
            var data = camera.GetUniversalAdditionalCameraData();
            if (data != null)
            {
                data.renderPostProcessing = true;
            }
        }

        private static void Shoot(UnityEngine.Camera camera, string shot, Vector3 position, Vector3 lookAt)
        {
            camera.transform.position = position;
            camera.transform.LookAt(lookAt);
            if (_probe != null)
            {
                _probe.transform.position = lookAt;
                _probe.RenderProbe();
            }
            if (_dof != null)
            {
                _dof.focusDistance.Override(Mathf.Max(0.2f, Vector3.Distance(position, lookAt)));
            }

            // Render at 2× and box down. Scale mail, lame edges and cloth folds all
            // live near the pixel grid; MSAA only fixes geometry edges, so without
            // supersampling the surface detail crawls and the whole frame looks
            // digital rather than photographed.
            const int outWidth = 1000, outHeight = 1400, ss = 2;
            var texture = new RenderTexture(outWidth * ss, outHeight * ss, 24, RenderTextureFormat.ARGB32)
            {
                antiAliasing = 4,
            };
            camera.targetTexture = texture;

            // URP's first frame comes back unlit — warm up, then keep the second.
            for (int i = 0; i < 2; i++)
            {
                var request = new RenderPipeline.StandardRequest { destination = texture };
                if (RenderPipeline.SupportsRenderRequest(camera, request))
                {
                    RenderPipeline.SubmitRenderRequest(camera, request);
                }
                else
                {
                    camera.Render();
                }
            }

            var previous = RenderTexture.active;
            RenderTexture.active = texture;
            var full = new Texture2D(texture.width, texture.height, TextureFormat.RGB24, false);
            full.ReadPixels(new Rect(0, 0, texture.width, texture.height), 0, 0);
            full.Apply();
            RenderTexture.active = previous;

            var image = new Texture2D(outWidth, outHeight, TextureFormat.RGB24, false);
            var source = full.GetPixels();
            var resolved = new Color[outWidth * outHeight];
            for (int y = 0; y < outHeight; y++)
            {
                for (int x = 0; x < outWidth; x++)
                {
                    Color sum = Color.black;
                    for (int oy = 0; oy < ss; oy++)
                    {
                        for (int ox = 0; ox < ss; ox++)
                        {
                            sum += source[(y * ss + oy) * texture.width + (x * ss + ox)];
                        }
                    }
                    resolved[y * outWidth + x] = sum / (ss * ss);
                }
            }
            image.SetPixels(resolved);
            image.Apply();
            Object.DestroyImmediate(full);

            File.WriteAllBytes(Path.Combine(OutputDir, shot + ".png"), image.EncodeToPNG());

            camera.targetTexture = null;
            Object.DestroyImmediate(image);
            texture.Release();
            Object.DestroyImmediate(texture);
        }
    }
}
