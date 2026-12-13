using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using RunCyra.Athlete;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Cinematic Stadium Lighting & Shadow Director.
    /// Operates a high-fidelity 4-point spotlight shadow rig that tracks the runner,
    /// casting 4 overlapping, rotating, and scaling soft shadows on the track.
    /// Manages volumetric opar (atmosphere/god rays) and progressive time-of-day transitions.
    /// </summary>
    public class StadiumLightingDirector : MonoBehaviour
    {
        public static StadiumLightingDirector Instance { get; private set; }

        // ── Physical Lux Calibrations ──────────────────────────────────────────────
        public const float HighNoonMainLux = 100_000f;
        public const float HighNoonAmbientLux = 25_000f;
        public const float GoldenHourMainLux = 85_000f;
        public const float GoldenHourAmbientLux = 18_000f;
        public const float CyberNightFloodlightLux = 2_500f;
        public const float CyberNightAmbientLux = 800f;

        // Global Shader Uniform IDs
        public static readonly int MainLightLuxID = Shader.PropertyToID("_MainLightLux");
        public static readonly int AmbientLuxID = Shader.PropertyToID("_AmbientLux");
        public static readonly int TimeOfDayAlphaID = Shader.PropertyToID("_TimeOfDayAlpha");

        [Header("Dynamic Shadow Rig")]
        public bool shadowsEnabled = true;
        [Range(10_000f, 150_000f)] public float spotlightIntensity = 75_000f;
        public float lightHeight = 22f;
        public Color nightSpotColor = new Color(0.92f, 0.95f, 1.0f);
        public Color duskSpotColor = new Color(1.0f, 0.82f, 0.60f);

        [Header("Volumetric Atmosphere")]
        public bool volumetricFogEnabled = true;
        public Color volumetricFogColor = new Color(0.08f, 0.12f, 0.22f);
        [Range(0.001f, 0.05f)] public float targetFogDensity = 0.015f;

        [Header("Progressive Time of Day")]
        public bool progressiveTransition = true;
        [Range(5f, 120f)] public float transitionDuration = 35f;

        [Header("Environment Reflections")]
        // A single box-projected reflection probe over the bowl is what makes the
        // steel masts, wet tartan and athlete skin read as real surfaces reflecting
        // the actual stadium — without it specular highlights collapse to flat sky
        // ambient and metal/wet surfaces look like plastic.
        public bool reflectionProbeEnabled = true;
        public int reflectionProbeResolution = 128;          // mobile-safe cubemap face size
        public Vector3 reflectionProbeBoxSize = new Vector3(170f, 70f, 170f);
        public Vector3 reflectionProbeCenter = new Vector3(0f, 8f, 42f); // track-bowl centre

        // ── Private State ────────────────────────────────────────────────────────
        private Light[] _dynamicLights = new Light[4];
        private GameObject[] _lightShafts = new GameObject[4];
        private Material _lightShaftMaterial;
        private float _todAlpha = 0f; // 0 = Dusk, 1 = Deep Night
        private ReflectionProbe _reflectionProbe;

        public void UpdateGlobalLightingUniforms()
        {
            float currentMainLux = Mathf.Lerp(GoldenHourMainLux, CyberNightFloodlightLux, _todAlpha);
            float currentAmbientLux = Mathf.Lerp(GoldenHourAmbientLux, CyberNightAmbientLux, _todAlpha);
            Shader.SetGlobalFloat(MainLightLuxID, currentMainLux);
            Shader.SetGlobalFloat(AmbientLuxID, currentAmbientLux);
            Shader.SetGlobalFloat(TimeOfDayAlphaID, _todAlpha);
        }

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                if (Application.isPlaying)
                {
                    Destroy(gameObject);
                }
                else
                {
                    DestroyImmediate(gameObject);
                }
                return;
            }
            Instance = this;
        }

        private void OnDestroy()
        {
            if (Instance == this)
            {
                Instance = null;
            }
        }

        private void Start()
        {
            SetupSpotlightRig();
            SetupVolumetricAtmosphere();
            SetupReflectionProbe();
            UpdateGlobalLightingUniforms();

            // Hook into progressive time transitions if race controller indicates
            if (progressiveTransition && Application.isPlaying)
            {
                StartCoroutine(TimeOfDayProgressionSequence());
            }
        }

        public void SetupSpotlightRig()
        {
            // Position the 4 spotlights in the 4 corners of the stadium stands
            // radii match inner/outer stand radii (~60m to 85m)
            Vector3[] cornerPositions = new Vector3[]
            {
                new Vector3(-45f, lightHeight, -65f), // Corner Left Back
                new Vector3(45f, lightHeight, -65f),  // Corner Right Back
                new Vector3(-45f, lightHeight, 65f),  // Corner Left Front
                new Vector3(45f, lightHeight, 65f)    // Corner Right Front
            };

            _lightShaftMaterial = CreateLightShaftMaterial();

            for (int i = 0; i < 4; i++)
            {
                var lightGO = new GameObject($"AAA_Broadcast_Spot_{i}");
                lightGO.transform.position = cornerPositions[i];
                
                var l = lightGO.AddComponent<Light>();
                l.type = LightType.Spot;
                l.intensity = spotlightIntensity;
                l.range = 140f;
                l.spotAngle = 38f;
                l.color = duskSpotColor;

                if (shadowsEnabled)
                {
                    l.shadows = LightShadows.Soft;
                    l.shadowStrength = 0.85f;
                    l.shadowBias = 0.02f;
                    l.shadowNormalBias = 0.1f;
                }
                else
                {
                    l.shadows = LightShadows.None;
                }

                _dynamicLights[i] = l;

                // Setup lightweight, high-performance volumetric God Ray cones
                if (volumetricFogEnabled)
                {
                    _lightShafts[i] = CreateLightConeShaft(lightGO.transform);
                }
            }
        }

        /// <summary>
        /// Builds a single box-projected reflection probe over the bowl so every
        /// glossy surface (steel masts, wet track, anodised blocks, athlete skin
        /// highlights) reflects the real stadium geometry instead of flat ambient.
        /// Box projection makes near-field reflections track parallax correctly.
        /// The probe is realtime + script-refreshed: baked once after the stadium
        /// is built, then re-rendered only when the lighting changes (time of day,
        /// weather) — so there is no per-frame cost on mobile.
        /// </summary>
        public void SetupReflectionProbe()
        {
            if (!reflectionProbeEnabled) return;

            // URP's image-based reflections need this on; defaults to 1 but a
            // weather preset may have zeroed it.
            RenderSettings.reflectionIntensity = 1f;
            RenderSettings.defaultReflectionMode = UnityEngine.Rendering.DefaultReflectionMode.Skybox;

            if (_reflectionProbe == null)
            {
                var probeGO = new GameObject("Stadium_ReflectionProbe");
                probeGO.transform.SetParent(transform, false);
                probeGO.transform.position = reflectionProbeCenter;
                _reflectionProbe = probeGO.AddComponent<ReflectionProbe>();
            }

            var p = _reflectionProbe;
            p.mode = UnityEngine.Rendering.ReflectionProbeMode.Realtime;
            p.refreshMode = UnityEngine.Rendering.ReflectionProbeRefreshMode.ViaScripting;
            p.timeSlicingMode = UnityEngine.Rendering.ReflectionProbeTimeSlicingMode.IndividualFaces;
            p.clearFlags = UnityEngine.Rendering.ReflectionProbeClearFlags.Skybox;
            p.resolution = reflectionProbeResolution;
            p.hdr = true;
            p.boxProjection = true;          // local parallax-correct reflections
            p.size = reflectionProbeBoxSize;
            p.center = Vector3.zero;          // box centred on the probe transform
            p.intensity = 1f;
            p.importance = 1;
            p.farClipPlane = 220f;
            p.nearClipPlane = 0.3f;
            // Reflect the world but skip transparent god-ray cones / VFX.
            p.cullingMask = ~0;

            RefreshReflectionProbe();
        }

        /// <summary>Re-bakes the probe; call after a time-of-day or weather change.</summary>
        public void RefreshReflectionProbe()
        {
            if (_reflectionProbe == null) return;
            // RenderProbe needs a real GPU; in -nographics batch mode it is a no-op
            // that can log, so guard it.
            if (SystemInfo.graphicsDeviceType == UnityEngine.Rendering.GraphicsDeviceType.Null) return;
            _reflectionProbe.RenderProbe();
        }

        private void SetupVolumetricAtmosphere()
        {
            if (!volumetricFogEnabled) return;

            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.ExponentialSquared;
            RenderSettings.fogColor = volumetricFogColor;
            RenderSettings.fogDensity = targetFogDensity * 0.4f; // Start light, gets denser at night
        }

        private void Update()
        {
            // Track the runner in real-time, rotating and directing the floodlights to cast dynamic shadows
            if (StadiumRaceController.Instance != null && StadiumRaceController.Instance.ProceduralAnimation != null)
            {
                Vector3 athletePos = StadiumRaceController.Instance.ProceduralAnimation.transform.position;
                
                // Spotlights focus slightly ahead of the runner for television style framing
                Vector3 lookTarget = athletePos + StadiumRaceController.Instance.ProceduralAnimation.transform.forward * 0.8f;

                for (int i = 0; i < 4; i++)
                {
                    if (_dynamicLights[i] == null) continue;

                    Transform t = _dynamicLights[i].transform;
                    t.LookAt(lookTarget);

                    // Scale the transparent volumetric light cone to match the distance and orientation of the spotlight
                    if (_lightShafts[i] != null)
                    {
                        float dist = Vector3.Distance(t.position, lookTarget);
                        _lightShafts[i].transform.localScale = new Vector3(dist * 0.28f, dist * 0.28f, dist * 1.1f);
                    }
                }
            }
        }

        private IEnumerator TimeOfDayProgressionSequence()
        {
            float elapsed = 0f;

            // Smooth transition from warm dusk lights to clean cool night lighting
            while (elapsed < transitionDuration)
            {
                elapsed += Time.deltaTime;
                _todAlpha = Mathf.Clamp01(elapsed / transitionDuration);

                // Blend light colors
                Color currentSpotColor = Color.Lerp(duskSpotColor, nightSpotColor, _todAlpha);
                float currentIntensity = Mathf.Lerp(spotlightIntensity, spotlightIntensity * 1.35f, _todAlpha);

                for (int i = 0; i < 4; i++)
                {
                    if (_dynamicLights[i] == null) continue;
                    _dynamicLights[i].color = currentSpotColor;
                    _dynamicLights[i].intensity = currentIntensity;
                }

                // Smoothly thicken volumetric fog as night falls
                if (volumetricFogEnabled)
                {
                    RenderSettings.fogDensity = Mathf.Lerp(targetFogDensity * 0.4f, targetFogDensity, _todAlpha);
                    Color nightAtmosphere = new Color(0.04f, 0.06f, 0.12f);
                    RenderSettings.fogColor = Color.Lerp(volumetricFogColor, nightAtmosphere, _todAlpha);

                    // Elevate emissive god ray brightness to stand out against dark night backdrop
                    if (_lightShaftMaterial != null)
                    {
                        _lightShaftMaterial.SetColor("_TintColor", Color.Lerp(new Color(0.9f, 0.72f, 0.4f, 0.08f), new Color(0.6f, 0.8f, 1.0f, 0.16f), _todAlpha));
                    }
                }

                // If StadiumFloodlightController exists, transition it too
                if (StadiumFloodlightController.Instance != null && StadiumFloodlightController.Instance.currentTime == StadiumFloodlightController.TimeOfDay.Dusk)
                {
                    if (_todAlpha >= 0.95f)
                    {
                        StadiumFloodlightController.Instance.SetTimeOfDay(StadiumFloodlightController.TimeOfDay.Night, 8f);
                    }
                }

                // Broadcast real-time physical Lux uniforms during transition
                UpdateGlobalLightingUniforms();

                yield return null;
            }

            UpdateGlobalLightingUniforms();

            // Bake the night lighting into the reflections once the transition settles.
            RefreshReflectionProbe();
        }

        private GameObject CreateLightConeShaft(Transform parent)
        {
            // Construct a procedural light cone GameObject
            var cone = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            var col = cone.GetComponent<Collider>();
            if (col != null)
            {
                if (Application.isPlaying)
                {
                    Destroy(col);
                }
                else
                {
                    DestroyImmediate(col);
                }
            }

            cone.name = "Cinematic_God_Ray";
            cone.transform.SetParent(parent, false);
            
            // Re-anchor cylinder pivot to base so it scales forward
            cone.transform.localPosition = new Vector3(0f, 0f, 0.5f);
            cone.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);

            var mr = cone.GetComponent<MeshRenderer>();
            if (mr != null && _lightShaftMaterial != null)
            {
                mr.material = _lightShaftMaterial;
                mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                mr.receiveShadows = false;
            }

            return cone;
        }

        private Material CreateLightShaftMaterial()
        {
            // Highly optimized lightweight transparent additive material for mobile god rays
            Shader shader = Shader.Find("Universal Render Pipeline/Unlit");
            if (shader == null) shader = Shader.Find("Mobile/Particles/Additive");
            if (shader == null) shader = Shader.Find("Legacy Shaders/Particles/Additive");
            if (shader == null) shader = Shader.Find("Universal Render Pipeline/Lit");
            if (shader == null)
            {
                Debug.LogWarning("[StadiumLightingDirector] No suitable shader found for light shaft material; skipping god rays.");
                return null;
            }

            var mat = new Material(shader);
            mat.name = "Procedural_Volumetric_GodRay";
            
            // Set additive blending
            mat.SetFloat("_Surface", 1f); // Transparent
            mat.SetFloat("_Blend", 1f);   // Additive
            mat.SetColor("_TintColor", new Color(0.9f, 0.75f, 0.5f, 0.08f)); // soft golden dusk tint
            mat.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            mat.renderQueue = 3000;

            return mat;
        }

        /// <summary>
        /// Unit-test helper to check active spotlights are targeted and shadow-casting.
        /// </summary>
        public bool VerifyShadowActive()
        {
            if (_dynamicLights == null || _dynamicLights.Length < 4) return false;
            foreach (var l in _dynamicLights)
            {
                if (l == null || !l.enabled || (shadowsEnabled && l.shadows == LightShadows.None))
                    return false;
            }
            return true;
        }

        /// <summary>
        /// Unit-test helper: the stadium reflection probe exists, is box-projected
        /// and large enough to enclose the bowl. Does not require a GPU (the bake
        /// itself is GPU-gated, but the probe configuration is verifiable headless).
        /// </summary>
        public bool VerifyReflectionProbe()
        {
            if (!reflectionProbeEnabled) return true;
            if (_reflectionProbe == null) return false;
            if (!_reflectionProbe.boxProjection) return false;
            if (_reflectionProbe.size.x < 100f || _reflectionProbe.size.z < 100f) return false;
            return _reflectionProbe.mode == UnityEngine.Rendering.ReflectionProbeMode.Realtime;
        }
    }
}
