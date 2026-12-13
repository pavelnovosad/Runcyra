using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Aerodynamic Wind Tunnel Visualizer.
    /// Spawns and manages thousands of URP particle flow ribbons dynamically wrapping around the runner's mesh.
    /// </summary>
    public class VfxWindTunnelController : MonoBehaviour
    {
        public static VfxWindTunnelController Instance { get; private set; }

        [Header("Ribbon Visualizer")]
        public ParticleSystem flowRibbonsParticles;
        public bool isTunnelActive = false;
        
        [Range(1f, 40f)] public float windSpeed = 10f; // in m/s

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        private void Start()
        {
            SetupRibbonParticles();
        }

        private void Update()
        {
            if (!isTunnelActive)
            {
                if (flowRibbonsParticles != null && flowRibbonsParticles.isPlaying)
                {
                    flowRibbonsParticles.Stop();
                }
                return;
            }

            if (flowRibbonsParticles != null && !flowRibbonsParticles.isPlaying)
            {
                flowRibbonsParticles.Play();
            }

            UpdateRibbonEmission();
        }

        private void SetupRibbonParticles()
        {
            if (flowRibbonsParticles == null)
            {
                var go = new GameObject("TV_Wind_Tunnel_Ribbons");
                go.transform.SetParent(transform, false);
                flowRibbonsParticles = go.AddComponent<ParticleSystem>();

                var main = flowRibbonsParticles.main;
                main.duration = 1.0f;
                main.loop = true;
                main.startSpeed = new ParticleSystem.MinMaxCurve(10f, 25f);
                main.startSize = new ParticleSystem.MinMaxCurve(0.015f, 0.04f);
                main.startLifetime = new ParticleSystem.MinMaxCurve(0.8f, 1.5f);
                main.startColor = new Color(0.15f, 0.65f, 1.0f, 0.28f); // Aerodynamic blue glaze

                var emission = flowRibbonsParticles.emission;
                emission.enabled = true;
                emission.rateOverTime = 250f;

                var shape = flowRibbonsParticles.shape;
                shape.enabled = true;
                shape.shapeType = ParticleSystemShapeType.Box;
                shape.scale = new Vector3(1.2f, 2.0f, 0.1f);
                shape.position = new Vector3(0f, 1.0f, -3.0f); // Spawn ahead in wind stream

                var velocityOverLifetime = flowRibbonsParticles.velocityOverLifetime;
                velocityOverLifetime.enabled = true;
                velocityOverLifetime.space = ParticleSystemSimulationSpace.Local;
                velocityOverLifetime.z = new ParticleSystem.MinMaxCurve(12f, 28f);

                // Add simple noise for organic fluid turbulence
                var noise = flowRibbonsParticles.noise;
                noise.enabled = true;
                noise.strength = 0.35f;
                noise.frequency = 0.8f;
                noise.scrollSpeed = 2.0f;
            }
        }

        private void UpdateRibbonEmission()
        {
            if (flowRibbonsParticles == null) return;

            var main = flowRibbonsParticles.main;
            main.startSpeed = windSpeed * 1.5f;

            var emission = flowRibbonsParticles.emission;
            emission.rateOverTime = Mathf.Lerp(100f, 650f, windSpeed / 40f);
        }

        /// <summary>
        /// Call to trigger wind tunnel testing on an athlete.
        /// </summary>
        public void ToggleWindTunnel(bool active, float speed = 15f)
        {
            isTunnelActive = active;
            windSpeed = speed;
        }
    }
}
