using System.Collections;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// Weather visual effects controller.
    /// Creates and animates particle systems for all weather conditions
    /// without requiring pre-authored VFX assets.
    ///
    /// Systems managed:
    ///   Rain      – directional rain streaks + splash impacts
    ///   Cold      – athlete breath condensation puffs
    ///   Heat      – ground-level heat shimmer (vertex displacement overlay)
    ///   Wind      – debris / leaves / dust drifting
    ///   Snow      – light snow flurries (for altitude venues)
    ///   Overcast  – no extra VFX but dampens bloom
    ///   Night     – moth swarm near floodlights (subtle)
    ///
    /// Usage:
    ///   WeatherVFXController.Instance.SetWeather(WeatherType.Rain);
    ///   WeatherVFXController.Instance.TransitionTo(WeatherType.Clear, 3f);
    /// </summary>
    public class WeatherVFXController : MonoBehaviour
    {
        public enum WeatherType { Clear, Rain, Cold, Hot, Wind, Snow, Overcast, Night }

        public static WeatherVFXController Instance { get; private set; }

        [Header("Emitter Anchors")]
        public Transform rainEmitterAnchor;    // above track centre
        public Transform athleteAnchor;        // athlete torso (breath)
        public Transform groundPlane;          // for splash / heat

        [Header("Intensity Multipliers")]
        [Range(0,2)] public float rainIntensity  = 1f;
        [Range(0,2)] public float windIntensity  = 1f;
        [Range(0,2)] public float snowIntensity  = 1f;

        // ── Internal particle systems ─────────────────────────────────────────────
        private ParticleSystem _rainPS;
        private ParticleSystem _splashPS;
        private ParticleSystem _breathPS;
        private ParticleSystem _heatPS;
        private ParticleSystem _windPS;
        private ParticleSystem _snowPS;
        private ParticleSystem _mothPS;

        private WeatherType _current = WeatherType.Clear;
        private Coroutine   _transitionCo;

        // ── Unity lifecycle ───────────────────────────────────────────────────────
        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;

            BuildAllSystems();
            ApplyWeather(WeatherType.Clear, 1f);
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void SetWeather(WeatherType weather)
        {
            if (_transitionCo != null) StopCoroutine(_transitionCo);
            ApplyWeather(weather, 1f);
            _current = weather;
        }

        public void TransitionTo(WeatherType weather, float duration = 2f)
        {
            if (_transitionCo != null) StopCoroutine(_transitionCo);
            _transitionCo = StartCoroutine(TransitionCoroutine(_current, weather, duration));
        }

        public void SetRainIntensity(float t)
        {
            rainIntensity = t;
            SetEmissionRate(_rainPS,   Mathf.RoundToInt(1200 * t));
            SetEmissionRate(_splashPS, Mathf.RoundToInt(300  * t));
        }

        // ── Internal ──────────────────────────────────────────────────────────────
        private void ApplyWeather(WeatherType w, float strength)
        {
            DisableAll();
            switch (w)
            {
                case WeatherType.Rain:
                    EnableRain(strength);
                    break;
                case WeatherType.Cold:
                    EnableCold(strength);
                    break;
                case WeatherType.Hot:
                    EnableHeat(strength);
                    break;
                case WeatherType.Wind:
                    EnableWind(strength);
                    break;
                case WeatherType.Snow:
                    EnableSnow(strength);
                    break;
                case WeatherType.Night:
                    EnableMoth(strength);
                    break;
            }

            // Drive photorealistic wet materials
            float wetTarget = w == WeatherType.Rain  ? strength * 0.90f
                            : w == WeatherType.Snow  ? strength * 0.40f
                            : w == WeatherType.Cold  ? strength * 0.15f
                            : 0f;
            DynamicWeatherMaterialController.Instance?.SetWeather(w.ToString().ToLowerInvariant(), wetTarget);
        }

        private IEnumerator TransitionCoroutine(WeatherType from, WeatherType to, float dur)
        {
            float t = 0f;
            while (t < dur)
            {
                t += Time.deltaTime;
                float alpha = t / dur;
                // Blend strengths
                ApplyWeather(from, 1f - alpha);
                ApplyWeather(to,   alpha);
                yield return null;
            }
            ApplyWeather(to, 1f);
            _current = to;
        }

        // ── Individual weather enables ────────────────────────────────────────────
        private void EnableRain(float str)
        {
            SetActive(_rainPS,   true);
            SetActive(_splashPS, true);
            SetEmissionRate(_rainPS,   Mathf.RoundToInt(1200 * str * rainIntensity));
            SetEmissionRate(_splashPS, Mathf.RoundToInt(300  * str * rainIntensity));
        }

        private void EnableCold(float str)
        {
            SetActive(_breathPS, true);
            SetEmissionRate(_breathPS, Mathf.RoundToInt(4 * str));
        }

        private void EnableHeat(float str)
        {
            SetActive(_heatPS, true);
            SetEmissionRate(_heatPS, Mathf.RoundToInt(80 * str));
        }

        private void EnableWind(float str)
        {
            SetActive(_windPS, true);
            SetEmissionRate(_windPS, Mathf.RoundToInt(40 * str * windIntensity));
        }

        private void EnableSnow(float str)
        {
            SetActive(_snowPS, true);
            SetEmissionRate(_snowPS, Mathf.RoundToInt(600 * str * snowIntensity));
        }

        private void EnableMoth(float str)
        {
            SetActive(_mothPS, true);
            SetEmissionRate(_mothPS, Mathf.RoundToInt(20 * str));
        }

        private void DisableAll()
        {
            SetActive(_rainPS,   false);
            SetActive(_splashPS, false);
            SetActive(_breathPS, false);
            SetActive(_heatPS,   false);
            SetActive(_windPS,   false);
            SetActive(_snowPS,   false);
            SetActive(_mothPS,   false);
        }

        // ── Particle system factory ───────────────────────────────────────────────
        private void BuildAllSystems()
        {
            Transform anchor = rainEmitterAnchor ? rainEmitterAnchor : transform;

            _rainPS   = BuildRain(anchor);
            _splashPS = BuildSplash(groundPlane ? groundPlane : transform);
            _breathPS = BuildBreath(athleteAnchor ? athleteAnchor : transform);
            _heatPS   = BuildHeat(groundPlane ? groundPlane : transform);
            _windPS   = BuildWind(anchor);
            _snowPS   = BuildSnow(anchor);
            _mothPS   = BuildMoth(anchor);
        }

        private ParticleSystem BuildRain(Transform parent)
        {
            var go = new GameObject("PS_Rain");
            go.transform.SetParent(parent, false);
            go.transform.localPosition = new Vector3(0, 30f, 0);
            var ps = go.AddComponent<ParticleSystem>();
            go.GetComponent<ParticleSystemRenderer>().renderMode = ParticleSystemRenderMode.Stretch;
            go.GetComponent<ParticleSystemRenderer>().velocityScale = 0.03f;

            var main = ps.main;
            main.startLifetime  = new ParticleSystem.MinMaxCurve(0.6f, 1.0f);
            main.startSpeed     = new ParticleSystem.MinMaxCurve(14f, 18f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.02f, 0.06f);
            main.startColor     = new Color(0.75f, 0.85f, 1f, 0.55f);
            main.gravityModifier= 2.5f;
            main.maxParticles   = 3000;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled      = true;
            shape.shapeType    = ParticleSystemShapeType.Box;
            shape.scale        = new Vector3(200f, 1f, 200f);

            var vel = ps.velocityOverLifetime;
            vel.enabled = true;
            vel.x = new ParticleSystem.MinMaxCurve(-0.5f, 0.5f);

            var emit = ps.emission;
            emit.rateOverTime = 1200f;
            ps.Stop(); return ps;
        }

        private ParticleSystem BuildSplash(Transform parent)
        {
            var go = new GameObject("PS_Splash");
            go.transform.SetParent(parent, false);
            go.transform.localPosition = new Vector3(0, 0.02f, 0);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime  = new ParticleSystem.MinMaxCurve(0.2f, 0.5f);
            main.startSpeed     = new ParticleSystem.MinMaxCurve(0.3f, 1.2f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.04f, 0.12f);
            main.startColor     = new Color(0.8f, 0.9f, 1f, 0.4f);
            main.gravityModifier= 3f;
            main.maxParticles   = 800;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale     = new Vector3(200f, 0.1f, 20f);

            var emit = ps.emission; emit.rateOverTime = 300f;
            ps.Stop(); return ps;
        }

        private ParticleSystem BuildBreath(Transform parent)
        {
            var go = new GameObject("PS_Breath");
            go.transform.SetParent(parent, false);
            go.transform.localPosition = new Vector3(0, 1.75f, 0.2f);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime  = 0.8f;
            main.startSpeed     = new ParticleSystem.MinMaxCurve(0.3f, 0.6f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.06f, 0.12f);
            main.startColor     = new Color(1f, 1f, 1f, 0.55f);
            main.gravityModifier= -0.1f;
            main.maxParticles   = 30;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Cone;
            shape.angle     = 12f;
            shape.radius    = 0.03f;

            var sizeOL = ps.sizeOverLifetime;
            sizeOL.enabled = true;
            sizeOL.size    = new ParticleSystem.MinMaxCurve(1f,
                new AnimationCurve(new Keyframe(0, 0.3f), new Keyframe(0.3f, 1f), new Keyframe(1f, 2.0f)));

            var colOL = ps.colorOverLifetime;
            colOL.enabled = true;
            var grad = new Gradient();
            grad.SetKeys(
                new[]{ new GradientColorKey(Color.white, 0f), new GradientColorKey(Color.white, 1f) },
                new[]{ new GradientAlphaKey(0.6f, 0f), new GradientAlphaKey(0f, 1f) });
            colOL.color = grad;

            var emit = ps.emission; emit.rateOverTime = 4f;
            ps.Stop(); return ps;
        }

        private ParticleSystem BuildHeat(Transform parent)
        {
            var go = new GameObject("PS_HeatShimmer");
            go.transform.SetParent(parent, false);
            go.transform.localPosition = new Vector3(0, 0.05f, 0);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime  = new ParticleSystem.MinMaxCurve(1.5f, 3f);
            main.startSpeed     = new ParticleSystem.MinMaxCurve(0.2f, 0.5f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.5f, 2f);
            main.startColor     = new Color(1f, 0.95f, 0.8f, 0.05f);
            main.gravityModifier= -0.3f;
            main.maxParticles   = 200;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale     = new Vector3(100f, 0.1f, 15f);

            var emit = ps.emission; emit.rateOverTime = 80f;
            ps.Stop(); return ps;
        }

        private ParticleSystem BuildWind(Transform parent)
        {
            var go = new GameObject("PS_WindDebris");
            go.transform.SetParent(parent, false);
            go.transform.localPosition = new Vector3(-80f, 1f, 0);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime  = new ParticleSystem.MinMaxCurve(4f, 8f);
            main.startSpeed     = new ParticleSystem.MinMaxCurve(3f, 8f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.05f, 0.2f);
            main.startColor     = new Color(0.7f, 0.65f, 0.55f, 0.6f);
            main.gravityModifier= 0.1f;
            main.maxParticles   = 150;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale     = new Vector3(1f, 20f, 200f);

            var emit = ps.emission; emit.rateOverTime = 40f;
            ps.Stop(); return ps;
        }

        private ParticleSystem BuildSnow(Transform parent)
        {
            var go = new GameObject("PS_Snow");
            go.transform.SetParent(parent, false);
            go.transform.localPosition = new Vector3(0, 25f, 0);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime  = new ParticleSystem.MinMaxCurve(3f, 6f);
            main.startSpeed     = new ParticleSystem.MinMaxCurve(0.5f, 1.5f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.04f, 0.12f);
            main.startColor     = new Color(0.95f, 0.97f, 1f, 0.8f);
            main.gravityModifier= 0.15f;
            main.maxParticles   = 2000;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale     = new Vector3(200f, 1f, 200f);

            var noise = ps.noise;
            noise.enabled   = true;
            noise.strength  = 0.5f;
            noise.frequency = 0.3f;

            var emit = ps.emission; emit.rateOverTime = 600f;
            ps.Stop(); return ps;
        }

        private ParticleSystem BuildMoth(Transform parent)
        {
            var go = new GameObject("PS_Moths");
            go.transform.SetParent(parent, false);
            go.transform.localPosition = new Vector3(0, 20f, 0);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime  = new ParticleSystem.MinMaxCurve(3f, 8f);
            main.startSpeed     = new ParticleSystem.MinMaxCurve(0.5f, 2f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.02f, 0.08f);
            main.startColor     = new Color(1f, 0.95f, 0.8f, 0.4f);
            main.maxParticles   = 60;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var noise = ps.noise;
            noise.enabled   = true;
            noise.strength  = 2f;
            noise.frequency = 1.5f;

            var emit = ps.emission; emit.rateOverTime = 20f;
            ps.Stop(); return ps;
        }

        // ── Helpers ───────────────────────────────────────────────────────────────
        private static void SetActive(ParticleSystem ps, bool active)
        {
            if (ps == null) return;
            if (active)  { if (!ps.isPlaying) ps.Play(); }
            else         { if (ps.isPlaying)  ps.Stop(true, ParticleSystemStopBehavior.StopEmitting); }
        }

        private static void SetEmissionRate(ParticleSystem ps, int rate)
        {
            if (ps == null) return;
            var em = ps.emission;
            em.rateOverTime = rate;
        }
    }
}
