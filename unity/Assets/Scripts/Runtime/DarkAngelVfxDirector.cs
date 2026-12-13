using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// The atmosphere half of the Dark Angel skin: the void aura that boils off the
    /// armour, wing-tip shadow trails, embers shed on every wingbeat, the shockwave
    /// that fires out of the blocks and on victory, and the procedural audio bed
    /// (wing whoosh + void drone) that carries all of it.
    ///
    /// It listens to <see cref="DarkAngelWingAnimator.onAccent"/> rather than
    /// re-deriving race state, so visuals and motion can never disagree.
    /// </summary>
    [DisallowMultipleComponent]
    public sealed class DarkAngelVfxDirector : MonoBehaviour
    {
        private DarkAngelSkinRig _rig;
        private DarkAngelWingAnimator _animator;
        private AthleteProceduralAnimation _anim;
        private int _quality = 2;

        private ParticleSystem _aura;
        private ParticleSystem _embers;
        private ParticleSystem _burst;
        private TrailRenderer _trailL;
        private TrailRenderer _trailR;

        private Transform _shockwave;
        private MeshRenderer _shockwaveRenderer;
        private float _shockLife = -1f;
        private float _shockScale = 1f;

        private AudioSource _audio;
        private AudioSource _drone;
        private AudioClip _whoosh;
        private AudioClip _boom;
        private float _lastWhoosh = -1f;
        private MaterialPropertyBlock _block;

        public void Bind(AthleteProceduralAnimation anim, DarkAngelSkinRig rig,
                         DarkAngelWingAnimator animator, int qualityPreset)
        {
            _anim = anim;
            _rig = rig;
            _animator = animator;
            _quality = Mathf.Clamp(qualityPreset, 0, 2);

            BuildAura();
            BuildTrails();
            BuildShockwave();
            BuildAudio();

            if (_animator != null)
            {
                _animator.onAccent -= OnAccent;
                _animator.onAccent += OnAccent;
            }
        }

        private void OnDestroy()
        {
            if (_animator != null)
            {
                _animator.onAccent -= OnAccent;
            }
        }

        private void OnAccent(string accent, Vector3 where)
        {
            switch (accent)
            {
                case "launch":
                    Shockwave(where, 3.2f, 0.55f);
                    Emit(_burst, 46);
                    PlayWhoosh(1f, 0.82f);
                    if (_boom != null && _audio != null) _audio.PlayOneShot(_boom, 0.7f);
                    break;
                case "victory":
                    Shockwave(where, 4.6f, 0.9f);
                    Emit(_burst, 70);
                    PlayWhoosh(0.95f, 0.7f);
                    if (_boom != null && _audio != null) _audio.PlayOneShot(_boom, 0.9f);
                    break;
                case "beat":
                    Emit(_embers, _quality >= 2 ? 8 : 4);
                    PlayWhoosh(Mathf.Clamp01(_anim != null ? _anim.speed / 11f : 0.4f) * 0.5f,
                               1.15f + Random.Range(-0.08f, 0.08f));
                    break;
            }
        }

        private void LateUpdate()
        {
            if (_rig == null || _animator == null)
            {
                return;
            }

            float dt = Time.deltaTime;
#if UNITY_EDITOR
            if (!Application.isPlaying && dt <= 0f) dt = 1f / 50f;
#endif
            float speed01 = Mathf.Clamp01((_anim != null ? _anim.speed : 0f) / 11f);
            float glow = _animator.GlowLevel;

            if (_aura != null)
            {
                var emission = _aura.emission;
                emission.rateOverTime = (10f + speed01 * 34f) * (_quality >= 2 ? 1f : 0.5f) * glow;
                var main = _aura.main;
                main.startSpeed = 0.35f + speed01 * 1.4f;
                main.startColor = new ParticleSystem.MinMaxGradient(
                    DarkAngelSkinProfile.Void * Mathf.Clamp(glow, 0.4f, 3f),
                    DarkAngelSkinProfile.VoidCore * Mathf.Clamp(glow * 0.6f, 0.3f, 2f));
            }

            bool trailsOn = speed01 > 0.08f || _animator.CurrentMood == DarkAngelWingAnimator.Mood.Victory;
            SetTrail(_trailL, trailsOn, speed01, glow);
            SetTrail(_trailR, trailsOn, speed01, glow);

            TickShockwave(dt);

            if (_drone != null)
            {
                _drone.volume = Mathf.Lerp(_drone.volume, 0.05f + glow * 0.045f, 1f - Mathf.Exp(-4f * dt));
                _drone.pitch = 0.72f + speed01 * 0.32f;
            }
        }

        // ── particles ────────────────────────────────────────────────────────────

        private void BuildAura()
        {
            Transform anchor = _anim != null && _anim.hip != null ? _anim.hip : transform;

            _aura = MakeSystem("DA_VoidAura", anchor, lifetime: 1.5f, size: 0.42f,
                               gravity: -0.06f, shapeRadius: 0.45f);
            _embers = MakeSystem("DA_Embers", _rig.left?.tip != null ? _rig.left.tip : anchor,
                                 lifetime: 0.9f, size: 0.16f, gravity: 0.12f, shapeRadius: 0.12f);
            _burst = MakeSystem("DA_Burst", anchor, lifetime: 1.1f, size: 0.55f,
                                gravity: -0.02f, shapeRadius: 0.25f);

            if (_embers != null)
            {
                var em = _embers.emission;
                em.rateOverTime = 0f;
            }
            if (_burst != null)
            {
                var em = _burst.emission;
                em.rateOverTime = 0f;
                var main = _burst.main;
                main.startSpeed = 4.5f;
            }
        }

        private ParticleSystem MakeSystem(string name, Transform parent, float lifetime,
                                          float size, float gravity, float shapeRadius)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            var ps = go.AddComponent<ParticleSystem>();
            ps.Stop(true, ParticleSystemStopBehavior.StopEmittingAndClear);

            var main = ps.main;
            main.startLifetime = lifetime;
            main.startSize = size;
            main.startSpeed = 0.6f;
            main.gravityModifier = gravity;
            main.maxParticles = _quality >= 2 ? 220 : _quality == 1 ? 120 : 60;
            main.simulationSpace = ParticleSystemSimulationSpace.World;
            main.startColor = new ParticleSystem.MinMaxGradient(
                DarkAngelSkinProfile.Void, DarkAngelSkinProfile.VoidCore);

            var shape = ps.shape;
            shape.shapeType = ParticleSystemShapeType.Sphere;
            shape.radius = shapeRadius;

            var sol = ps.sizeOverLifetime;
            sol.enabled = true;
            sol.size = new ParticleSystem.MinMaxCurve(1f, AnimationCurve.EaseInOut(0f, 1f, 1f, 0f));

            var col = ps.colorOverLifetime;
            col.enabled = true;
            var gradient = new Gradient();
            gradient.SetKeys(
                new[]
                {
                    new GradientColorKey(DarkAngelSkinProfile.VoidCore, 0f),
                    new GradientColorKey(DarkAngelSkinProfile.Void, 0.45f),
                    new GradientColorKey(DarkAngelSkinProfile.Obsidian, 1f),
                },
                new[] { new GradientAlphaKey(0f, 0f), new GradientAlphaKey(0.85f, 0.2f), new GradientAlphaKey(0f, 1f) });
            col.color = new ParticleSystem.MinMaxGradient(gradient);

            var renderer = go.GetComponent<ParticleSystemRenderer>();
            renderer.material = DarkAngelSkinProfile.Sheer;
            renderer.renderMode = ParticleSystemRenderMode.Billboard;
            renderer.sortingFudge = -4f;

            if (Application.isPlaying)
            {
                ps.Play(true);
            }
            return ps;
        }

        private static void Emit(ParticleSystem ps, int count)
        {
            if (ps != null && Application.isPlaying)
            {
                ps.Emit(count);
            }
        }

        // ── trails ───────────────────────────────────────────────────────────────

        private void BuildTrails()
        {
            _trailL = MakeTrail(_rig.left?.tip, "DA_TrailL");
            _trailR = MakeTrail(_rig.right?.tip, "DA_TrailR");
        }

        private TrailRenderer MakeTrail(Transform anchor, string name)
        {
            if (anchor == null)
            {
                return null;
            }

            var go = new GameObject(name);
            go.transform.SetParent(anchor, false);
            var trail = go.AddComponent<TrailRenderer>();
            trail.time = 0.42f;
            trail.startWidth = 0.16f;
            trail.endWidth = 0.005f;
            trail.material = DarkAngelSkinProfile.Sheer;
            trail.numCapVertices = 3;
            trail.minVertexDistance = 0.05f;
            trail.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            trail.emitting = false;

            var gradient = new Gradient();
            gradient.SetKeys(
                new[]
                {
                    new GradientColorKey(DarkAngelSkinProfile.VoidCore, 0f),
                    new GradientColorKey(DarkAngelSkinProfile.Void, 0.4f),
                    new GradientColorKey(DarkAngelSkinProfile.Obsidian, 1f),
                },
                new[] { new GradientAlphaKey(0.9f, 0f), new GradientAlphaKey(0f, 1f) });
            trail.colorGradient = gradient;
            return trail;
        }

        private static void SetTrail(TrailRenderer trail, bool on, float speed01, float glow)
        {
            if (trail == null)
            {
                return;
            }
            trail.emitting = on;
            trail.time = Mathf.Lerp(0.22f, 0.6f, speed01);
            trail.startWidth = Mathf.Lerp(0.10f, 0.24f, speed01) * Mathf.Clamp(glow, 0.5f, 2f);
        }

        // ── shockwave ────────────────────────────────────────────────────────────

        private void BuildShockwave()
        {
            var go = new GameObject("DA_Shockwave");
            go.transform.SetParent(transform, false);
            go.AddComponent<MeshFilter>().sharedMesh =
                DarkAngelMeshFactory.BuildQuad(1f, 1f, "DA_ShockwaveQuad");
            _shockwaveRenderer = go.AddComponent<MeshRenderer>();
            _shockwaveRenderer.sharedMaterial = DarkAngelSkinProfile.Sheer;
            _shockwaveRenderer.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            _shockwaveRenderer.enabled = false;
            _shockwave = go.transform;
            _block = new MaterialPropertyBlock();
        }

        private void Shockwave(Vector3 where, float scale, float life)
        {
            if (_shockwave == null)
            {
                return;
            }
            _shockwave.position = where;
            _shockwave.localScale = Vector3.one * 0.2f;
            _shockScale = scale;
            _shockLife = life;
            _shockwaveRenderer.enabled = true;
        }

        private void TickShockwave(float dt)
        {
            if (_shockLife < 0f || _shockwave == null)
            {
                return;
            }

            _shockLife -= dt;
            float k = Mathf.Clamp01(1f - _shockLife / 0.9f);
            _shockwave.localScale = Vector3.one * Mathf.Lerp(0.2f, _shockScale, Mathf.Sqrt(k));
            // Fully qualified: RunCyra.Camera shadows UnityEngine.Camera in this namespace.
            var cam = UnityEngine.Camera.main;
            if (cam != null)
            {
                _shockwave.rotation = Quaternion.LookRotation(_shockwave.position - cam.transform.position);
            }

            float alpha = Mathf.Clamp01(1f - k);
            _shockwaveRenderer.GetPropertyBlock(_block);
            _block.SetColor("_BaseColor", new Color(DarkAngelSkinProfile.VoidCore.r,
                                                    DarkAngelSkinProfile.VoidCore.g,
                                                    DarkAngelSkinProfile.VoidCore.b, alpha));
            _block.SetColor("_Color", new Color(1f, 1f, 1f, alpha));
            _shockwaveRenderer.SetPropertyBlock(_block);

            if (_shockLife <= 0f)
            {
                _shockLife = -1f;
                _shockwaveRenderer.enabled = false;
            }
        }

        // ── procedural audio ─────────────────────────────────────────────────────

        private void BuildAudio()
        {
            _audio = gameObject.GetComponent<AudioSource>();
            if (_audio == null)
            {
                _audio = gameObject.AddComponent<AudioSource>();
            }
            _audio.playOnAwake = false;
            _audio.spatialBlend = 1f;
            _audio.minDistance = 2.5f;
            _audio.maxDistance = 32f;

            _whoosh = BuildWhooshClip();
            _boom = BuildBoomClip();

            var droneGo = new GameObject("DA_Drone");
            droneGo.transform.SetParent(transform, false);
            _drone = droneGo.AddComponent<AudioSource>();
            _drone.clip = BuildDroneClip();
            _drone.loop = true;
            _drone.volume = 0.05f;
            _drone.spatialBlend = 1f;
            _drone.minDistance = 3f;
            _drone.maxDistance = 26f;
            if (Application.isPlaying && _drone.clip != null)
            {
                _drone.Play();
            }
        }

        private void PlayWhoosh(float volume, float pitch)
        {
            if (_audio == null || _whoosh == null || !Application.isPlaying)
            {
                return;
            }
            if (Time.time - _lastWhoosh < 0.12f)
            {
                return;
            }
            _lastWhoosh = Time.time;
            _audio.pitch = pitch;
            _audio.PlayOneShot(_whoosh, Mathf.Clamp01(volume));
        }

        /// <summary>Filtered noise with a fast attack and a long tail — a wingbeat.</summary>
        private static AudioClip BuildWhooshClip()
        {
            const int rate = 22050;
            int samples = (int)(rate * 0.42f);
            var data = new float[samples];
            float lp = 0f;
            var rng = new System.Random(7717);
            for (int i = 0; i < samples; i++)
            {
                float t = i / (float)samples;
                float noise = (float)(rng.NextDouble() * 2.0 - 1.0);
                // Sweeping low-pass: bright on the attack, dark on the tail.
                float cutoff = Mathf.Lerp(0.42f, 0.06f, t);
                lp += (noise - lp) * cutoff;
                float envelope = Mathf.Pow(1f - t, 2.1f) * Mathf.Min(1f, t * 26f);
                data[i] = lp * envelope * 0.85f;
            }
            var clip = AudioClip.Create("DA_Whoosh", samples, 1, rate, false);
            clip.SetData(data, 0);
            return clip;
        }

        /// <summary>Sub-heavy impact for the launch and the victory spread.</summary>
        private static AudioClip BuildBoomClip()
        {
            const int rate = 22050;
            int samples = (int)(rate * 0.9f);
            var data = new float[samples];
            var rng = new System.Random(4211);
            for (int i = 0; i < samples; i++)
            {
                float t = i / (float)samples;
                float freq = Mathf.Lerp(88f, 34f, Mathf.Sqrt(t));
                float body = Mathf.Sin(2f * Mathf.PI * freq * (i / (float)rate));
                float grit = (float)(rng.NextDouble() * 2.0 - 1.0) * Mathf.Exp(-t * 14f) * 0.25f;
                data[i] = (body + grit) * Mathf.Exp(-t * 4.2f) * 0.7f;
            }
            var clip = AudioClip.Create("DA_Boom", samples, 1, rate, false);
            clip.SetData(data, 0);
            return clip;
        }

        /// <summary>Two detuned sines an octave apart — the void hum under everything.</summary>
        private static AudioClip BuildDroneClip()
        {
            const int rate = 22050;
            int samples = rate * 2;
            var data = new float[samples];
            for (int i = 0; i < samples; i++)
            {
                float t = i / (float)rate;
                float a = Mathf.Sin(2f * Mathf.PI * 55f * t);
                float b = Mathf.Sin(2f * Mathf.PI * 82.5f * t + 0.6f) * 0.55f;
                float shimmer = Mathf.Sin(2f * Mathf.PI * 0.37f * t) * 0.25f + 0.75f;
                // Cosine-fade the seam so the loop point is inaudible.
                float seam = 0.5f - 0.5f * Mathf.Cos(2f * Mathf.PI * (i / (float)samples));
                data[i] = (a + b) * shimmer * seam * 0.3f;
            }
            var clip = AudioClip.Create("DA_Drone", samples, 1, rate, false);
            clip.SetData(data, 0);
            return clip;
        }
    }
}
