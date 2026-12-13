using UnityEngine;
using System.Collections.Generic;

namespace RunCyra.Athlete
{
    public class AthleteVisualTrailController : MonoBehaviour
    {
        public Transform footL;
        public Transform footR;
        public string equippedAvatar = "";
        public string equippedSpikes = "";
        public float athleteSpeed = 0f;

        private ParticleSystem _trailL;
        private ParticleSystem _trailR;
        private ParticleSystem.EmissionModule _emissionL;
        private ParticleSystem.EmissionModule _emissionR;

        // Dedicated Aura systems
        private ParticleSystem _auraL;
        private ParticleSystem _auraR;
        private ParticleSystem _auraCenter;
        private ParticleSystem.EmissionModule _auraEmissionL;
        private ParticleSystem.EmissionModule _auraEmissionR;
        private ParticleSystem.EmissionModule _auraEmissionCenter;

        // Procedural audio
        private AudioSource _audioSource;
        private AudioClip _solarStep;
        private AudioClip _frostStep;
        private AudioClip _voidStep;
        private AudioClip _emeraldStep;

        private AudioClip _solarHurdle;
        private AudioClip _frostHurdle;
        private AudioClip _voidHurdle;
        private AudioClip _emeraldHurdle;
        private AudioClip _celestialHurdle;
        private AudioClip _quantumHurdle;

        private string _activeTheme = "";

        // Hurdle tracking state
        private bool _wasClearingHurdle = false;
        private bool _hasTriggeredHurdleVfx = false;

        private void Start()
        {
            SetupAudio();
            InitializeTrails();
        }

        public void SetState(string avatar, string spikes)
        {
            if (equippedAvatar != avatar || equippedSpikes != spikes)
            {
                equippedAvatar = avatar;
                equippedSpikes = spikes;
                InitializeTrails();
            }
        }

        private void SetupAudio()
        {
            _audioSource = GetComponent<AudioSource>();
            if (_audioSource == null)
            {
                _audioSource = gameObject.AddComponent<AudioSource>();
            }
            _audioSource.spatialBlend = 1.0f; // 3D spatialized
            _audioSource.minDistance = 2f;
            _audioSource.maxDistance = 25f;
            _audioSource.playOnAwake = false;

            // Generate steps
            _solarStep = CreateSolarStepClip();
            _frostStep = CreateFrostStepClip();
            _voidStep = CreateVoidStepClip();
            _emeraldStep = CreateEmeraldStepClip();

            // Generate hurdle jumps
            _solarHurdle = CreateHurdleClearanceClip("solar");
            _frostHurdle = CreateHurdleClearanceClip("frost");
            _voidHurdle = CreateHurdleClearanceClip("void");
            _emeraldHurdle = CreateHurdleClearanceClip("emerald");
            _celestialHurdle = CreateHurdleClearanceClip("celestial");
            _quantumHurdle = CreateHurdleClearanceClip("quantum");
        }

        private void InitializeTrails()
        {
            // Destroy existing if any
            if (_trailL != null) Destroy(_trailL.gameObject);
            if (_trailR != null) Destroy(_trailR.gameObject);
            if (_auraL != null) Destroy(_auraL.gameObject);
            if (_auraR != null) Destroy(_auraR.gameObject);
            if (_auraCenter != null) Destroy(_auraCenter.gameObject);

            var anim = GetComponentInChildren<AthleteProceduralAnimation>(true);
            if (anim != null)
            {
                if (footL == null) footL = anim.footL;
                if (footR == null) footR = anim.footR;
            }

            if (footL == null || footR == null) return;

            // Determine active theme
            _activeTheme = "";
            if (equippedAvatar == "avatar_solar" || equippedSpikes == "spikes_solar" || equippedSpikes == "spikes_dragon" || equippedSpikes == "javelin_solar") _activeTheme = "solar";
            else if (equippedAvatar == "avatar_frost" || equippedSpikes == "spikes_frost") _activeTheme = "frost";
            // Dark Angel rides the void theme so footfalls and hurdle bursts match the
            // skin's own aura (DarkAngelVfxDirector owns everything above the ankles).
            else if (equippedAvatar == "avatar_void" || equippedAvatar == DarkAngelSkinProfile.ItemId
                     || equippedSpikes == "spikes_void" || equippedSpikes == "shot_void") _activeTheme = "void";
            else if (equippedAvatar == "avatar_emerald" || equippedSpikes == "spikes_emerald") _activeTheme = "emerald";
            else if (equippedSpikes == "spikes_valkyrie" || equippedSpikes == "pole_celestial") _activeTheme = "celestial";
            else if (equippedSpikes == "blocks_quantum" || equippedSpikes == "discus_quantum") _activeTheme = "quantum";

            if (string.IsNullOrEmpty(_activeTheme)) return;

            Color startColor = Color.white;
            Color endColor = Color.clear;
            float size = 0.05f;
            float lifetime = 0.8f;
            int maxParticles = 300;

            if (_activeTheme == "solar")
            {
                startColor = new Color(1.0f, 0.4f, 0.0f, 1.0f); // Bright fiery orange
                endColor = new Color(1.0f, 0.9f, 0.0f, 0.0f);   // Yellow fade
                size = 0.09f;
                lifetime = 0.65f;
            }
            else if (_activeTheme == "frost")
            {
                startColor = new Color(0.2f, 0.8f, 1.0f, 1.0f); // Ice cyan
                endColor = new Color(0.8f, 0.95f, 1.0f, 0.0f);  // Soft fade
                size = 0.06f;
                lifetime = 0.7f;
            }
            else if (_activeTheme == "void")
            {
                startColor = new Color(0.5f, 0.0f, 1.0f, 1.0f); // Void violet
                endColor = new Color(0.1f, 0.0f, 0.3f, 0.0f);   // Dark fade
                size = 0.10f;
                lifetime = 0.9f;
            }
            else if (_activeTheme == "emerald")
            {
                startColor = new Color(0.0f, 1.0f, 0.4f, 1.0f); // Emerald green
                endColor = new Color(0.1f, 0.4f, 0.1f, 0.0f);   // Forest fade
                size = 0.07f;
                lifetime = 0.8f;
            }
            else if (_activeTheme == "celestial")
            {
                startColor = new Color(0.95f, 0.85f, 1.0f, 1.0f); // Starlight silvery lavender
                endColor = new Color(0.70f, 0.50f, 0.95f, 0.0f);  // Cosmic shimmer
                size = 0.08f;
                lifetime = 0.75f;
            }
            else if (_activeTheme == "quantum")
            {
                startColor = new Color(0.08f, 0.85f, 1.0f, 1.0f); // Quantum electric cyan
                endColor = new Color(0.0f, 0.20f, 0.80f, 0.0f);   // Deep warp fade
                size = 0.08f;
                lifetime = 0.70f;
            }

            // Create feet trails
            _trailL = CreateFootTrail(footL, startColor, endColor, size, lifetime, maxParticles);
            _trailR = CreateFootTrail(footR, startColor, endColor, size, lifetime, maxParticles);

            if (_trailL != null) _emissionL = _trailL.emission;
            if (_trailR != null) _emissionR = _trailR.emission;

            // Setup Auras
            if (anim != null)
            {
                if (_activeTheme == "solar" && anim.handL != null && anim.handR != null)
                {
                    _auraL = CreateAuraSystem(anim.handL, startColor, endColor, size * 0.7f, 0.4f);
                    _auraR = CreateAuraSystem(anim.handR, startColor, endColor, size * 0.7f, 0.4f);
                    _auraEmissionL = _auraL.emission;
                    _auraEmissionR = _auraR.emission;
                }
                else if (_activeTheme == "frost" && anim.shoulderL != null && anim.shoulderR != null)
                {
                    _auraL = CreateAuraSystem(anim.shoulderL, startColor, endColor, size * 0.6f, 0.5f);
                    _auraR = CreateAuraSystem(anim.shoulderR, startColor, endColor, size * 0.6f, 0.5f);
                    _auraEmissionL = _auraL.emission;
                    _auraEmissionR = _auraR.emission;
                }
                else if (_activeTheme == "void" && anim.chest != null)
                {
                    _auraCenter = CreateAuraSystem(anim.chest, startColor, endColor, size * 0.8f, 0.6f);
                    _auraEmissionCenter = _auraCenter.emission;
                }
                else if (_activeTheme == "emerald" && anim.head != null)
                {
                    _auraCenter = CreateAuraSystem(anim.head, startColor, endColor, size * 0.7f, 0.7f);
                    _auraEmissionCenter = _auraCenter.emission;
                }
            }
        }

        private ParticleSystem CreateFootTrail(Transform parent, Color startColor, Color endColor, float size, float lifetime, int maxParticles)
        {
            var go = new GameObject("VisualTrailParticles");
            go.transform.SetParent(parent, false);
            go.transform.localPosition = Vector3.zero;
            go.transform.localRotation = Quaternion.identity;

            var ps = go.AddComponent<ParticleSystem>();
            var main = ps.main;
            main.loop = true;
            main.startLifetime = lifetime;
            main.startSpeed = 0.1f;
            main.startSize = size;
            main.startColor = new ParticleSystem.MinMaxGradient(startColor, startColor * 0.8f);
            main.maxParticles = maxParticles;
            main.simulationSpace = ParticleSystemSimulationSpace.World;

            var emission = ps.emission;
            emission.enabled = true;
            emission.rateOverTime = 0f;

            var shape = ps.shape;
            shape.shapeType = ParticleSystemShapeType.Sphere;
            shape.radius = 0.05f;

            var colorOverLifetime = ps.colorOverLifetime;
            colorOverLifetime.enabled = true;
            Gradient grad = new Gradient();
            grad.SetKeys(
                new GradientColorKey[] { new GradientColorKey(startColor, 0.0f), new GradientColorKey(endColor, 1.0f) },
                new GradientAlphaKey[] { new GradientAlphaKey(1.0f, 0.0f), new GradientAlphaKey(0.0f, 1.0f) }
            );
            colorOverLifetime.color = new ParticleSystem.MinMaxGradient(grad);

            var sizeOverLifetime = ps.sizeOverLifetime;
            sizeOverLifetime.enabled = true;
            AnimationCurve curve = new AnimationCurve(new Keyframe(0f, 1f), new Keyframe(1f, 0.2f));
            sizeOverLifetime.size = new ParticleSystem.MinMaxCurve(1f, curve);

            var renderer = ps.GetComponent<ParticleSystemRenderer>();
            renderer.renderMode = ParticleSystemRenderMode.Billboard;
            renderer.material = new Material(Shader.Find("Sprites/Default"));

            ps.Play();
            return ps;
        }

        private ParticleSystem CreateAuraSystem(Transform parent, Color startColor, Color endColor, float size, float lifetime)
        {
            var go = new GameObject("VisualAuraParticles");
            go.transform.SetParent(parent, false);
            go.transform.localPosition = Vector3.zero;
            go.transform.localRotation = Quaternion.identity;

            var ps = go.AddComponent<ParticleSystem>();
            var main = ps.main;
            main.loop = true;
            main.startLifetime = lifetime;
            main.startSpeed = 0.15f;
            main.startSize = size;
            main.startColor = new ParticleSystem.MinMaxGradient(startColor * 0.8f, startColor * 1.2f);
            main.maxParticles = 100;
            main.simulationSpace = ParticleSystemSimulationSpace.World;

            var emission = ps.emission;
            emission.enabled = true;
            emission.rateOverTime = 0f;

            var shape = ps.shape;
            shape.shapeType = ParticleSystemShapeType.Sphere;
            shape.radius = 0.08f;

            var colorOverLifetime = ps.colorOverLifetime;
            colorOverLifetime.enabled = true;
            Gradient grad = new Gradient();
            grad.SetKeys(
                new GradientColorKey[] { new GradientColorKey(startColor, 0.0f), new GradientColorKey(endColor, 1.0f) },
                new GradientAlphaKey[] { new GradientAlphaKey(0.8f, 0.0f), new GradientAlphaKey(0.0f, 1.0f) }
            );
            colorOverLifetime.color = new ParticleSystem.MinMaxGradient(grad);

            var sizeOverLifetime = ps.sizeOverLifetime;
            sizeOverLifetime.enabled = true;
            AnimationCurve curve = new AnimationCurve(new Keyframe(0f, 1f), new Keyframe(1f, 0.1f));
            sizeOverLifetime.size = new ParticleSystem.MinMaxCurve(1f, curve);

            var renderer = ps.GetComponent<ParticleSystemRenderer>();
            renderer.renderMode = ParticleSystemRenderMode.Billboard;
            renderer.material = new Material(Shader.Find("Sprites/Default"));

            ps.Play();
            return ps;
        }

        public void PlayFootstepSound(Vector3 position, bool isLeft)
        {
            if (_audioSource == null) return;

            AudioClip clip = null;
            if (_activeTheme == "solar") clip = _solarStep;
            else if (_activeTheme == "frost") clip = _frostStep;
            else if (_activeTheme == "void") clip = _voidStep;
            else if (_activeTheme == "emerald") clip = _emeraldStep;

            if (clip != null)
            {
                _audioSource.transform.position = position;
                _audioSource.PlayOneShot(clip, 0.35f);
            }
        }

        private void TriggerHurdleClearanceVfx(Transform athlete)
        {
            if (_audioSource != null)
            {
                AudioClip clip = null;
                if (_activeTheme == "solar") clip = _solarHurdle;
                else if (_activeTheme == "frost") clip = _frostHurdle;
                else if (_activeTheme == "void") clip = _voidHurdle;
                else if (_activeTheme == "emerald") clip = _emeraldHurdle;
                else if (_activeTheme == "celestial") clip = _celestialHurdle;
                else if (_activeTheme == "quantum") clip = _quantumHurdle;

                if (clip != null)
                {
                    _audioSource.transform.position = athlete.position;
                    _audioSource.PlayOneShot(clip, 0.65f);
                }
            }

            // Spawn radial blast of particles at athlete's center
            var blastGO = new GameObject("HurdleClearanceBlast");
            blastGO.transform.position = athlete.position + Vector3.up * 0.9f;
            var ps = blastGO.AddComponent<ParticleSystem>();

            Color startColor = Color.white;
            if (_activeTheme == "solar") startColor = new Color(1.0f, 0.5f, 0.0f, 1.0f);
            else if (_activeTheme == "frost") startColor = new Color(0.3f, 0.8f, 1.0f, 1.0f);
            else if (_activeTheme == "void") startColor = new Color(0.6f, 0.0f, 1.0f, 1.0f);
            else if (_activeTheme == "emerald") startColor = new Color(0.0f, 1.0f, 0.3f, 1.0f);

            var main = ps.main;
            main.loop = false;
            main.duration = 0.4f;
            main.startLifetime = 0.5f;
            main.startSpeed = 3.6f;
            main.startSize = 0.08f;
            main.startColor = startColor;
            main.maxParticles = 50;
            main.simulationSpace = ParticleSystemSimulationSpace.World;

            var emission = ps.emission;
            emission.enabled = true;
            emission.SetBursts(new ParticleSystem.Burst[] { new ParticleSystem.Burst(0.0f, 35) });

            var shape = ps.shape;
            shape.shapeType = ParticleSystemShapeType.Sphere;
            shape.radius = 0.1f;

            var colorOverLifetime = ps.colorOverLifetime;
            colorOverLifetime.enabled = true;
            Gradient grad = new Gradient();
            grad.SetKeys(
                new GradientColorKey[] { new GradientColorKey(startColor, 0.0f), new GradientColorKey(Color.black, 1.0f) },
                new GradientAlphaKey[] { new GradientAlphaKey(1.0f, 0.0f), new GradientAlphaKey(0.0f, 1.0f) }
            );
            colorOverLifetime.color = new ParticleSystem.MinMaxGradient(grad);

            var renderer = ps.GetComponent<ParticleSystemRenderer>();
            renderer.renderMode = ParticleSystemRenderMode.Billboard;
            renderer.material = new Material(Shader.Find("Sprites/Default"));

            ps.Play();
            Destroy(blastGO, 0.8f);
        }

        private void Update()
        {
            var anim = GetComponentInChildren<AthleteProceduralAnimation>(true);
            if (anim != null)
            {
                athleteSpeed = anim.speed;

                // Hurdle Clearance Shockwave triggering
                if (anim.isClearingHurdle)
                {
                    if (!_wasClearingHurdle)
                    {
                        _wasClearingHurdle = true;
                        _hasTriggeredHurdleVfx = false;
                    }
                    if (!_hasTriggeredHurdleVfx && anim.hurdleClearancePhase >= 0.5f)
                    {
                        _hasTriggeredHurdleVfx = true;
                        TriggerHurdleClearanceVfx(anim.transform);
                    }
                }
                else
                {
                    _wasClearingHurdle = false;
                }

                // Aura state management
                bool showAura = anim.inBlocks && athleteSpeed < 0.1f;
                float auraRate = showAura ? 30f : 0f;

                if (_auraEmissionL.enabled) _auraEmissionL.rateOverTime = auraRate;
                if (_auraEmissionR.enabled) _auraEmissionR.rateOverTime = auraRate;
                if (_auraEmissionCenter.enabled) _auraEmissionCenter.rateOverTime = auraRate;
            }

            if (_trailL == null || _trailR == null) return;

            float targetRate = 0f;
            if (athleteSpeed > 0.5f)
            {
                targetRate = athleteSpeed * 25f;
            }

            _emissionL.rateOverTime = targetRate;
            _emissionR.rateOverTime = targetRate;
        }

        // ── Procedural audio generators ─────────────────────────────────────────

        private AudioClip CreateSolarStepClip()
        {
            int sampleRate = 22050;
            float duration = 0.18f;
            int sampleCount = Mathf.RoundToInt(sampleRate * duration);
            float[] data = new float[sampleCount];
            for (int i = 0; i < sampleCount; i++)
            {
                float t = i / (float)sampleRate;
                float noise = UnityEngine.Random.Range(-1.0f, 1.0f);
                float env = Mathf.Pow(1f - i / (float)sampleCount, 2f);
                float sizzle = Mathf.Sin(t * 3000f * Mathf.PI * 2f) * 0.3f;
                data[i] = (noise * 0.7f + sizzle * 0.3f) * env * 0.25f;
            }
            AudioClip clip = AudioClip.Create("SolarStep", sampleCount, 1, sampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }

        private AudioClip CreateFrostStepClip()
        {
            int sampleRate = 22050;
            float duration = 0.12f;
            int sampleCount = Mathf.RoundToInt(sampleRate * duration);
            float[] data = new float[sampleCount];
            for (int i = 0; i < sampleCount; i++)
            {
                float t = i / (float)sampleRate;
                float env = 1f - i / (float)sampleCount;
                float wave = Mathf.Sin(t * 2200f * Mathf.PI * 2f) * 0.4f +
                             Mathf.Sin(t * 3400f * Mathf.PI * 2f) * 0.3f +
                             Mathf.Sin(t * 4800f * Mathf.PI * 2f) * 0.3f;
                float noise = UnityEngine.Random.Range(-1.0f, 1.0f) * 0.2f;
                data[i] = (wave + noise) * env * 0.18f;
            }
            AudioClip clip = AudioClip.Create("FrostStep", sampleCount, 1, sampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }

        private AudioClip CreateVoidStepClip()
        {
            int sampleRate = 22050;
            float duration = 0.32f;
            int sampleCount = Mathf.RoundToInt(sampleRate * duration);
            float[] data = new float[sampleCount];
            for (int i = 0; i < sampleCount; i++)
            {
                float t = i / (float)sampleRate;
                float env = Mathf.Cos((i / (float)sampleCount) * Mathf.PI * 0.5f);
                float freq = Mathf.Lerp(180f, 60f, i / (float)sampleCount);
                float wave = Mathf.Sin(t * freq * Mathf.PI * 2f);
                data[i] = wave * env * 0.35f;
            }
            AudioClip clip = AudioClip.Create("VoidStep", sampleCount, 1, sampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }

        private AudioClip CreateEmeraldStepClip()
        {
            int sampleRate = 22050;
            float duration = 0.16f;
            int sampleCount = Mathf.RoundToInt(sampleRate * duration);
            float[] data = new float[sampleCount];
            for (int i = 0; i < sampleCount; i++)
            {
                float t = i / (float)sampleRate;
                float env = 1f - i / (float)sampleCount;
                float noise = UnityEngine.Random.Range(-1.0f, 1.0f) * 0.5f;
                float mod = Mathf.Sin(t * 800f * Mathf.PI * 2f) * 0.5f;
                data[i] = noise * (1f + mod) * env * 0.22f;
            }
            AudioClip clip = AudioClip.Create("EmeraldStep", sampleCount, 1, sampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }

        private AudioClip CreateHurdleClearanceClip(string theme)
        {
            int sampleRate = 22050;
            float duration = 0.45f;
            int sampleCount = Mathf.RoundToInt(sampleRate * duration);
            float[] data = new float[sampleCount];

            if (theme == "solar")
            {
                // Fire whoosh
                for (int i = 0; i < sampleCount; i++)
                {
                    float t = i / (float)sampleRate;
                    float env = Mathf.Sin(t / duration * Mathf.PI);
                    float noise = UnityEngine.Random.Range(-1.0f, 1.0f);
                    float mod = Mathf.Sin(t * 120f * Mathf.PI * 2f);
                    data[i] = noise * (0.8f + mod * 0.2f) * env * 0.35f;
                }
            }
            else if (theme == "frost")
            {
                // Ice shatter: high bell tone with fast decay
                for (int i = 0; i < sampleCount; i++)
                {
                    float t = i / (float)sampleRate;
                    float env = Mathf.Pow(1f - t / duration, 4f);
                    float bell = Mathf.Sin(t * 1800f * Mathf.PI * 2f) * 0.5f +
                                 Mathf.Sin(t * 2900f * Mathf.PI * 2f) * 0.3f +
                                 Mathf.Sin(t * 4300f * Mathf.PI * 2f) * 0.2f;
                    data[i] = bell * env * 0.4f;
                }
            }
            else if (theme == "void")
            {
                // Space sweep warp
                for (int i = 0; i < sampleCount; i++)
                {
                    float t = i / (float)sampleRate;
                    float env = Mathf.Sin(t / duration * Mathf.PI);
                    float freq = Mathf.Lerp(450f, 120f, t / duration);
                    float wave = Mathf.Sin(t * freq * Mathf.PI * 2f);
                    data[i] = wave * env * 0.45f;
                }
            }
            else if (theme == "celestial")
            {
                // Starlight chime chord: ethereal harmonics
                for (int i = 0; i < sampleCount; i++)
                {
                    float t = i / (float)sampleRate;
                    float env = Mathf.Pow(1f - t / duration, 2f);
                    float chime = Mathf.Sin(t * 1046.5f * Mathf.PI * 2f) * 0.4f +
                                  Mathf.Sin(t * 1318.5f * Mathf.PI * 2f) * 0.3f +
                                  Mathf.Sin(t * 1567.98f * Mathf.PI * 2f) * 0.3f;
                    data[i] = chime * env * 0.38f;
                }
            }
            else if (theme == "quantum")
            {
                // Electric warp discharge: laser zap & sub-bass pulse
                for (int i = 0; i < sampleCount; i++)
                {
                    float t = i / (float)sampleRate;
                    float env = Mathf.Sin(t / duration * Mathf.PI);
                    float freq = Mathf.Lerp(880f, 220f, t / duration);
                    float wave = Mathf.Sin(t * freq * Mathf.PI * 2f) * 0.7f + UnityEngine.Random.Range(-0.3f, 0.3f) * 0.3f;
                    data[i] = wave * env * 0.42f;
                }
            }
            else // emerald
            {
                // Nature burst rustling
                for (int i = 0; i < sampleCount; i++)
                {
                    float t = i / (float)sampleRate;
                    float env = Mathf.Sin(t / duration * Mathf.PI);
                    float noise = UnityEngine.Random.Range(-1.0f, 1.0f);
                    data[i] = noise * env * 0.3f;
                }
            }

            AudioClip clip = AudioClip.Create("HurdleHiss_" + theme, sampleCount, 1, sampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }
    }
}
