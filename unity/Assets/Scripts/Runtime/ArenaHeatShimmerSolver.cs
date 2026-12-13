using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Arena Heat Shimmer & Atmospheric Refraction Solver.
    /// Spawns procedural hot air particle currents stochastically steeled above the rubber track tartan,
    /// and drives URP grab-pass refraction parameters on hot, sunny event days.
    /// </summary>
    public class ArenaHeatShimmerSolver : MonoBehaviour
    {
        public static ArenaHeatShimmerSolver Instance { get; private set; }

        [Header("Heat Shimmer Settings")]
        public bool shimmerEnabled = true;
        [Range(0f, 1f)] public float baseShimmerStrength = 0.65f;
        public float risingSpeed = 1.4f;

        [Header("Atmospheric Particles")]
        public ParticleSystem shimmerParticles;
        public int maxParticles = 400;

        // ── Private Cache ────────────────────────────────────────────────────────
        private StadiumRaceController _raceController;
        private float _timeAccumulator;
        private static readonly int GlobalHeatShimmerId = Shader.PropertyToID("_GlobalHeatShimmerStrength");

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        private void Start()
        {
            _raceController = StadiumRaceController.Instance;

            // Automatically check weather and build heat shimmer system if sunny/clear
            if (shimmerEnabled && IsWarmWeather())
            {
                SetupShimmerParticleSystem();
            }
        }

        private bool IsWarmWeather()
        {
            if (_raceController == null) _raceController = StadiumRaceController.Instance;
            if (_raceController == null) return true;

            string weather = _raceController.WeatherLabel.ToLowerInvariant();
            return weather == "clear" || weather == "sunny" || weather == "hot" || weather == "dusk";
        }

        private void SetupShimmerParticleSystem()
        {
            if (shimmerParticles == null)
            {
                var go = new GameObject("Tartan_Heat_Shimmer_Currents");
                go.transform.SetParent(transform, false);
                shimmerParticles = go.AddComponent<ParticleSystem>();

                // Configure optimized low-overhead refraction particle billboards
                var main = shimmerParticles.main;
                main.duration = 2.0f;
                main.loop = true;
                main.startSpeed = new ParticleSystem.MinMaxCurve(risingSpeed * 0.7f, risingSpeed * 1.3f);
                main.startSize = new ParticleSystem.MinMaxCurve(1.5f, 3.5f); // Large refractive billboards
                main.startLifetime = new ParticleSystem.MinMaxCurve(1.5f, 2.5f);
                main.startColor = new Color(1f, 1f, 1f, 0.05f); // Transparent
                main.maxParticles = maxParticles;

                var emission = shimmerParticles.emission;
                emission.enabled = true;
                emission.rateOverTime = 80f;

                // Spawn uniformly across the entire home straight track plane
                var shape = shimmerParticles.shape;
                shape.enabled = true;
                shape.shapeType = ParticleSystemShapeType.Box;
                shape.scale = new Vector3(8.5f, 0.1f, 90f); // tartan plane
                shape.position = new Vector3(0f, 0.05f, 45f); // centered on straight

                // Rise upwards (along Y axis)
                var velocity = shimmerParticles.velocityOverLifetime;
                velocity.enabled = true;
                velocity.space = ParticleSystemSimulationSpace.Local;
                velocity.y = new ParticleSystem.MinMaxCurve(0.6f, 1.2f);

                // Gentle horizontal drift (wind/fluid turbulence)
                var noise = shimmerParticles.noise;
                noise.enabled = true;
                noise.strength = 0.25f;
                noise.frequency = 0.6f;
                noise.scrollSpeed = 1.5f;

                // Use transparent unlit or particle material
                var psr = go.GetComponent<ParticleSystemRenderer>();
                if (psr != null)
                {
                    psr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                    psr.receiveShadows = false;

                    Shader refShader = Shader.Find("Universal Render Pipeline/Unlit");
                    if (refShader != null)
                    {
                        var mat = new Material(refShader);
                        mat.name = "HeatShimmerRefractionMat";
                        mat.SetFloat("_Surface", 1f); // Transparent
                        mat.SetFloat("_Blend", 1f);   // Additive/Transparent
                        mat.SetColor("_BaseColor", new Color(1f, 1f, 1f, 0.015f));
                        psr.material = mat;
                    }
                }
            }

            if (shimmerParticles != null && !shimmerParticles.isPlaying)
            {
                shimmerParticles.Play();
            }
        }

        private void Update()
        {
            _timeAccumulator += Time.deltaTime;

            if (shimmerEnabled && IsWarmWeather())
            {
                // Drive global URP shader variable representing atmospheric heat distortion
                // modulated by a Perlin noise pulse to create organic tetelení waves
                float wave = 0.85f + 0.15f * Mathf.Sin(_timeAccumulator * 8.5f) * Mathf.Cos(_timeAccumulator * 3.2f);
                float currentShimmer = baseShimmerStrength * wave;

                Shader.SetGlobalFloat(GlobalHeatShimmerId, currentShimmer);
            }
            else
            {
                Shader.SetGlobalFloat(GlobalHeatShimmerId, 0f);
                if (shimmerParticles != null && shimmerParticles.isPlaying)
                {
                    shimmerParticles.Stop();
                }
            }
        }

        /// <summary>
        /// Unit-test helper to check that the shimmer solver is active.
        /// </summary>
        public bool IsShimmerActiveForTest()
        {
            return shimmerEnabled && IsWarmWeather() && shimmerParticles != null && shimmerParticles.isPlaying;
        }
    }
}
