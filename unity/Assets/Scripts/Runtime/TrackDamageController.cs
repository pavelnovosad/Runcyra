using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Track Spike Damage & Mud Splattering Controller.
    /// Manages real-time physical tartan scuff marks from spike shoes and puddle splashing mud texturing.
    /// </summary>
    public class TrackDamageController : MonoBehaviour
    {
        public static TrackDamageController Instance { get; private set; }

        [Header("Spike Marks")]
        public ParticleSystem spikeSparksParticles;
        public float scuffLifetime = 300f;

        [Header("Mud & Rain Splattering")]
        public ParticleSystem waterSplashParticles;

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        private void Start()
        {
            SetupDamageParticles();
        }

        private void SetupDamageParticles()
        {
            if (spikeSparksParticles == null)
            {
                var go = new GameObject("TV_Spike_Damage_Particles");
                go.transform.SetParent(transform, false);
                spikeSparksParticles = go.AddComponent<ParticleSystem>();
                var main = spikeSparksParticles.main;
                main.duration = 0.5f;
                main.loop = false;
                main.startSpeed = new ParticleSystem.MinMaxCurve(1.5f, 3.5f);
                main.startSize = new ParticleSystem.MinMaxCurve(0.02f, 0.08f);
                main.gravityModifier = 1.0f;
                main.startColor = new Color(0.38f, 0.05f, 0.02f); // Tartan red specs
                
                var emission = spikeSparksParticles.emission;
                emission.enabled = false;
            }

            if (waterSplashParticles == null)
            {
                var go = new GameObject("TV_Rain_Splash_Particles");
                go.transform.SetParent(transform, false);
                waterSplashParticles = go.AddComponent<ParticleSystem>();
                var main = waterSplashParticles.main;
                main.duration = 0.8f;
                main.loop = false;
                main.startSpeed = new ParticleSystem.MinMaxCurve(1.0f, 4.0f);
                main.startSize = new ParticleSystem.MinMaxCurve(0.05f, 0.15f);
                main.gravityModifier = 1.8f;
                main.startColor = new Color(0.72f, 0.76f, 0.82f, 0.45f); // Wet muddy water
                
                var emission = waterSplashParticles.emission;
                emission.enabled = false;
            }
        }

        /// <summary>
        /// Call this on every stride ground contact to generate spike specs and scuffs.
        /// </summary>
        public void EmitSpikeDamage(Vector3 contactWorldPos, float speed)
        {
            if (spikeSparksParticles == null) return;

            var emitParams = new ParticleSystem.EmitParams();
            emitParams.position = contactWorldPos;
            int count = Mathf.Clamp((int)(speed * 2.5f), 5, 25);
            spikeSparksParticles.Emit(emitParams, count);
        }

        /// <summary>
        /// Call when runner passes through wet puddle areas to trigger water splash.
        /// </summary>
        public void EmitWaterSplash(Vector3 contactWorldPos, float speed)
        {
            if (waterSplashParticles == null) return;

            var emitParams = new ParticleSystem.EmitParams();
            emitParams.position = contactWorldPos;
            int count = Mathf.Clamp((int)(speed * 3.5f), 10, 45);
            waterSplashParticles.Emit(emitParams, count);
        }
    }
}
