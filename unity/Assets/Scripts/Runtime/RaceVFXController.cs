using System.Collections;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// Race-event visual effects: all the dramatic moments in a race.
    ///
    /// Track events:
    ///   OnStartPistol      – smoke puff from starter pistol position
    ///   OnFalseStart       – red flash + warning smoke
    ///   OnFinishLineCross  – finish tape break + confetti + strobe
    ///   OnWorldRecord      – golden particle explosion + sustained glow
    ///   OnPersonalBest     – cyan particle burst
    ///   OnHurdleStrike     – dust/splinter from hurdle impact (DQ visual)
    ///   OnLapSplit         – brief blue flash on LED ribbon
    ///   OnCrowdRoar        – amplifies crowd particle cheer wave
    ///   OnSpeedMilestone   – spark ring at speed threshold (8/10/12 m/s)
    ///
    /// Field events (Long Jump / Triple Jump):
    ///   OnFieldBoardHit    – compressed sand/rubber dust kick at the takeoff board
    ///   OnFieldSandLanding – sand explosion cloud in the pit on landing
    ///   OnFieldFoul        – red plasticine smear mark + warning flash
    ///   OnFieldPB          – golden sand glitter burst on personal best distance
    ///
    /// All effects are self-contained: no animator required.
    /// </summary>
    public class RaceVFXController : MonoBehaviour
    {
        public static RaceVFXController Instance { get; private set; }

        [Header("Anchors")]
        public Transform startLineTransform;
        public Transform finishLineTransform;
        public Transform starterPistolPos;
        public Transform[] hurdlePositions;
        [Header("Field Event Anchors")]
        public Transform takeoffBoardTransform;
        public Transform sandPitCenterTransform;

        [Header("Colours")]
        public Color confettiPrimaryColor   = new Color(0.00f, 0.82f, 0.98f, 1f);  // BroadcastPrimary
        public Color confettiSecondaryColor = new Color(1.00f, 0.84f, 0.00f, 1f);  // Gold
        public Color worldRecordColor       = new Color(1.00f, 0.84f, 0.00f, 1f);
        public Color pbColor               = new Color(0.00f, 0.82f, 0.98f, 1f);

        [Header("Flash Light")]
        public Light flashLight;    // assigned or auto-created

        // ── Private PS pool ───────────────────────────────────────────────────────
        private ParticleSystem _pistolSmoke;
        private ParticleSystem _falseStartSmoke;
        private ParticleSystem _confetti;
        private ParticleSystem _wrBurst;
        private ParticleSystem _pbBurst;
        private ParticleSystem _tapeBits;
        private ParticleSystem _hurdleDust;
        private ParticleSystem _crowdCheer;
        private ParticleSystem _speedRing;        // speed milestone spark ring
        // Field event effects
        private ParticleSystem _boardHitDust;     // rubber/sand burst at takeoff board
        private ParticleSystem _sandLanding;      // sand explosion on pit landing
        private ParticleSystem _foulPlasticine;   // red mark at board on foul
        private ParticleSystem _fieldPBGlitter;   // golden sand glitter on PB distance

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            DontDestroyOnLoad(gameObject);
            BuildAllEffects();
            if (flashLight == null) flashLight = CreateFlashLight();
        }

        // ── Public event API ──────────────────────────────────────────────────────
        public void OnStartPistol()
        {
            PlayAt(_pistolSmoke, starterPistolPos ? starterPistolPos.position : transform.position);
            StartCoroutine(FlashCoroutine(new Color(1f, 0.9f, 0.7f), 0.06f, 5000f));
        }

        public void OnFalseStart()
        {
            PlayAt(_falseStartSmoke, startLineTransform ? startLineTransform.position : transform.position);
            StartCoroutine(FlashCoroutine(Color.red, 0.4f, 8000f));
        }

        public void OnFinishLineCross(int place, bool isWinner)
        {
            Vector3 pos = finishLineTransform ? finishLineTransform.position : transform.position;
            PlayAt(_confetti, pos + Vector3.up * 3f);
            PlayAt(_tapeBits, pos);
            if (isWinner)
                StartCoroutine(CelebrationSequence(pos));
            else
                StartCoroutine(FlashCoroutine(pbColor * 0.5f, 0.2f, 3000f));
        }

        public void OnWorldRecord(Vector3 position)
        {
            PlayAt(_wrBurst, position + Vector3.up * 0.5f);
            StartCoroutine(WorldRecordSequence(position));
        }

        public void OnPersonalBest(Vector3 position)
        {
            PlayAt(_pbBurst, position + Vector3.up * 0.5f);
            StartCoroutine(FlashCoroutine(pbColor, 0.5f, 4000f));
        }

        public void OnHurdleStrike(int hurdleIndex)
        {
            Vector3 pos = hurdlePositions != null && hurdleIndex < hurdlePositions.Length
                        ? hurdlePositions[hurdleIndex].position : transform.position;
            PlayAt(_hurdleDust, pos);
        }

        public void OnLapSplit()
        {
            // Brief cyan flash on trackside LED ribbon
            StartCoroutine(FlashCoroutine(new Color(0.12f, 0.72f, 1f), 0.08f, 2500f));
        }

        public void OnCrowdRoar(float intensity)
        {
            if (_crowdCheer == null) return;
            var emit = _crowdCheer.emission;
            emit.rateOverTime = intensity * 200f;
            if (!_crowdCheer.isPlaying) _crowdCheer.Play();
        }

        /// <summary>
        /// Called when the player crosses a speed threshold (8 m/s, 10 m/s, 12 m/s).
        /// Emits a brief directional spark ring around the athlete and flashes the
        /// track light to give kinesthetic feedback for the acceleration phase.
        /// </summary>
        /// <param name="speedMs">Instantaneous speed in m/s at the threshold crossing.</param>
        /// <param name="athletePosition">World position of the athlete.</param>
        public void OnSpeedMilestone(float speedMs, Vector3 athletePosition)
        {
            Color color;
            float flashIntensity;
            if (speedMs >= 12f)
            {
                color          = worldRecordColor;   // gold — world-class speed
                flashIntensity = 5500f;
            }
            else if (speedMs >= 10f)
            {
                color          = pbColor;            // cyan — elite speed
                flashIntensity = 3500f;
            }
            else
            {
                color          = new Color(0.25f, 1f, 0.45f, 1f);  // green — solid acceleration
                flashIntensity = 2000f;
            }

            PlayAt(_speedRing, athletePosition + Vector3.up * 0.5f);
            StartCoroutine(FlashCoroutine(color, 0.07f, flashIntensity));
        }

        // ── Field event API ───────────────────────────────────────────────────────
        /// <summary>
        /// Board hit at the takeoff line — compressed rubber/sand burst, brief blue flash.
        /// Call when the player taps the board in LJ/TJ approach.
        /// </summary>
        public void OnFieldBoardHit()
        {
            Vector3 pos = takeoffBoardTransform ? takeoffBoardTransform.position : transform.position;
            PlayAt(_boardHitDust, pos + Vector3.up * 0.05f);
            StartCoroutine(FlashCoroutine(new Color(0.12f, 0.72f, 1f), 0.04f, 1800f));
        }

        /// <summary>
        /// Sand explosion on pit landing. <paramref name="isPB"/> adds golden glitter.
        /// </summary>
        public void OnFieldSandLanding(bool isPB, bool isWR)
        {
            Vector3 pos = sandPitCenterTransform ? sandPitCenterTransform.position : transform.position;
            PlayAt(_sandLanding, pos + Vector3.up * 0.05f);
            if (isWR)
            {
                PlayAt(_wrBurst, pos + Vector3.up * 1.5f);
                StartCoroutine(WorldRecordSequence(pos + Vector3.up));
            }
            else if (isPB)
            {
                PlayAt(_fieldPBGlitter, pos + Vector3.up * 0.8f);
                StartCoroutine(FlashCoroutine(worldRecordColor, 0.6f, 4200f));
            }
            else
            {
                StartCoroutine(FlashCoroutine(new Color(0.78f, 0.64f, 0.40f), 0.15f, 1200f));
            }
        }

        /// <summary>
        /// Plasticine foul mark — red smear at board + warning flash.
        /// </summary>
        public void OnFieldFoul()
        {
            Vector3 pos = takeoffBoardTransform ? takeoffBoardTransform.position : transform.position;
            PlayAt(_foulPlasticine, pos + Vector3.up * 0.02f);
            StartCoroutine(FlashCoroutine(Color.red, 0.55f, 6000f));
        }

        /// <summary>
        /// Bar clearance glow burst for High Jump / Pole Vault.
        /// </summary>
        public void OnFieldBarClearance(Vector3 barPosition, bool isPB = false)
        {
            PlayAt(_fieldPBGlitter ?? _confetti, barPosition + Vector3.up * 0.2f);
            StartCoroutine(FlashCoroutine(isPB ? worldRecordColor : pbColor, 0.35f, 3200f));
        }

        /// <summary>
        /// Turf impact dust and debris plume when a javelin or shot put lands.
        /// </summary>
        public void OnFieldTurfImpact(Vector3 impactPosition, bool isHeavy = false, bool isPB = false)
        {
            PlayAt(_boardHitDust ?? _sandLanding, impactPosition + Vector3.up * 0.05f);
            if (isPB) PlayAt(_fieldPBGlitter, impactPosition + Vector3.up * 0.5f);
            StartCoroutine(FlashCoroutine(new Color(0.2f, 0.8f, 0.3f), 0.1f, isHeavy ? 2400f : 1500f));
        }

        // ── Sequences ─────────────────────────────────────────────────────────────
        private IEnumerator CelebrationSequence(Vector3 pos)
        {
            // Three confetti bursts
            for (int i = 0; i < 3; i++)
            {
                PlayAt(_confetti, pos + Vector3.up * (3f + i * 1f));
                StartCoroutine(FlashCoroutine(Color.white, 0.12f, 6000f));
                yield return new WaitForSeconds(0.35f);
            }
        }

        private IEnumerator WorldRecordSequence(Vector3 pos)
        {
            float t = 0f;
            float dur = 4f;
            while (t < dur)
            {
                t += Time.deltaTime;
                if (flashLight)
                {
                    flashLight.color     = worldRecordColor;
                    flashLight.intensity = Mathf.Sin(t * 3f) * 4000f + 2000f;
                }
                yield return null;
            }
            if (flashLight) flashLight.intensity = 0f;
        }

        private IEnumerator FlashCoroutine(Color color, float duration, float intensity)
        {
            if (flashLight == null) yield break;
            flashLight.color     = color;
            flashLight.intensity = intensity;
            yield return new WaitForSeconds(duration);
            float t = 0f, fadeDur = 0.3f;
            while (t < fadeDur)
            {
                t += Time.deltaTime;
                flashLight.intensity = Mathf.Lerp(intensity, 0f, t / fadeDur);
                yield return null;
            }
            flashLight.intensity = 0f;
        }

        // ── Effect builders ───────────────────────────────────────────────────────
        private void BuildAllEffects()
        {
            _pistolSmoke     = BuildSmoke("PS_PistolSmoke",  new Color(0.9f,0.85f,0.75f,0.8f), 60, 0.25f);
            _falseStartSmoke = BuildSmoke("PS_FalseStart",   new Color(1f,0.2f,0.1f,0.7f),    120, 0.4f);
            _confetti        = BuildConfetti();
            _wrBurst         = BuildBurst("PS_WRBurst",  worldRecordColor, 300, 8f, 4f);
            _pbBurst         = BuildBurst("PS_PBBurst",  pbColor,          150, 5f, 2f);
            _tapeBits        = BuildTapeBits();
            _hurdleDust      = BuildSmoke("PS_HurdleDust", new Color(0.8f,0.7f,0.6f,0.5f), 40, 0.15f);
            _crowdCheer      = BuildCrowdCheer();
            _speedRing       = BuildSpeedRing();
            // Field event effects
            _boardHitDust    = BuildSandCloud("PS_BoardHit",    new Color(0.58f,0.48f,0.34f,0.7f), 60, 0.18f, 0.6f);
            _sandLanding     = BuildSandCloud("PS_SandLanding", new Color(0.78f,0.64f,0.40f,0.8f), 220, 0.35f, 1.8f);
            _foulPlasticine  = BuildBurst("PS_FoulPlasticine",  new Color(0.88f, 0.12f, 0.08f, 1f), 80, 1.5f, 0.9f);
            _fieldPBGlitter  = BuildBurst("PS_FieldPBGlitter",  worldRecordColor, 200, 4.5f, 3f);
        }

        /// <summary>Sand cloud effect shared by board hit and pit landing.</summary>
        private ParticleSystem BuildSandCloud(string name, Color col, int count, float size, float life)
        {
            var go = new GameObject(name);
            go.transform.SetParent(transform, false);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime   = life;
            main.startSpeed      = new ParticleSystem.MinMaxCurve(0.6f, 3.2f);
            main.startSize       = new ParticleSystem.MinMaxCurve(size * 0.4f, size);
            main.startColor      = col;
            main.gravityModifier = 0.55f;
            main.maxParticles    = count * 2;
            main.simulationSpace = ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Hemisphere;
            shape.radius    = 0.22f;

            var sizeOL = ps.sizeOverLifetime;
            sizeOL.enabled = true;
            sizeOL.size    = new ParticleSystem.MinMaxCurve(1f,
                new AnimationCurve(new Keyframe(0f, 0.3f), new Keyframe(0.4f, 1f), new Keyframe(1f, 0f)));

            var colOL = ps.colorOverLifetime;
            colOL.enabled = true;
            var grad = new Gradient();
            grad.SetKeys(
                new[]{ new GradientColorKey(col, 0f), new GradientColorKey(col, 1f) },
                new[]{ new GradientAlphaKey(col.a, 0f), new GradientAlphaKey(0f, 1f) });
            colOL.color = grad;

            var emit = ps.emission;
            emit.rateOverTime = 0;
            emit.SetBursts(new[]{ new ParticleSystem.Burst(0f, count) });

            ps.Stop(); return ps;
        }

        private ParticleSystem BuildSmoke(string name, Color col, int burst, float lifeTime)
        {
            var go = new GameObject(name);
            go.transform.SetParent(transform, false);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime  = lifeTime;
            main.startSpeed     = new ParticleSystem.MinMaxCurve(0.3f, 1.5f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.1f, 0.5f);
            main.startColor     = col;
            main.gravityModifier= -0.05f;
            main.maxParticles   = burst * 3;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Sphere;
            shape.radius    = 0.1f;

            var sizeOL = ps.sizeOverLifetime;
            sizeOL.enabled = true;
            sizeOL.size    = new ParticleSystem.MinMaxCurve(1f,
                new AnimationCurve(new Keyframe(0, 0.2f), new Keyframe(0.3f, 1f), new Keyframe(1f, 2f)));

            var colOL = ps.colorOverLifetime;
            colOL.enabled = true;
            var grad = new Gradient();
            grad.SetKeys(
                new[]{ new GradientColorKey(col, 0), new GradientColorKey(col, 1) },
                new[]{ new GradientAlphaKey(col.a, 0), new GradientAlphaKey(0f, 1f) });
            colOL.color = grad;

            var emit = ps.emission;
            emit.rateOverTime = 0;
            emit.SetBursts(new[]{ new ParticleSystem.Burst(0f, burst) });

            ps.Stop(); return ps;
        }

        private ParticleSystem BuildConfetti()
        {
            var go = new GameObject("PS_Confetti");
            go.transform.SetParent(transform, false);
            var ps = go.AddComponent<ParticleSystem>();
            var renderer = ps.GetComponent<ParticleSystemRenderer>();
            renderer.renderMode = ParticleSystemRenderMode.Mesh;

            var main = ps.main;
            main.startLifetime  = new ParticleSystem.MinMaxCurve(3f, 6f);
            main.startSpeed     = new ParticleSystem.MinMaxCurve(5f, 15f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.05f, 0.2f);
            main.startColor     = new ParticleSystem.MinMaxGradient(confettiPrimaryColor, confettiSecondaryColor);
            main.startRotation  = new ParticleSystem.MinMaxCurve(0f, 360f * Mathf.Deg2Rad);
            main.gravityModifier= 0.4f;
            main.maxParticles   = 600;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Cone;
            shape.angle     = 35f;

            var rot = ps.rotationOverLifetime;
            rot.enabled = true;
            rot.x = new ParticleSystem.MinMaxCurve(-360f * Mathf.Deg2Rad, 360f * Mathf.Deg2Rad);

            var emit = ps.emission;
            emit.rateOverTime = 0;
            emit.SetBursts(new[]{ new ParticleSystem.Burst(0f, 300) });

            ps.Stop(); return ps;
        }

        private ParticleSystem BuildBurst(string name, Color col, int count, float speed, float life)
        {
            var go = new GameObject(name);
            go.transform.SetParent(transform, false);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime  = life;
            main.startSpeed     = new ParticleSystem.MinMaxCurve(speed * 0.5f, speed);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.05f, 0.25f);
            main.startColor     = col;
            main.gravityModifier= 0.2f;
            main.maxParticles   = count;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Sphere;
            shape.radius    = 0.1f;

            var colOL = ps.colorOverLifetime;
            colOL.enabled = true;
            var grad = new Gradient();
            grad.SetKeys(
                new[]{ new GradientColorKey(col, 0), new GradientColorKey(Color.white, 0.3f), new GradientColorKey(col, 1) },
                new[]{ new GradientAlphaKey(1f, 0), new GradientAlphaKey(1f, 0.5f), new GradientAlphaKey(0f, 1f) });
            colOL.color = grad;

            var emit = ps.emission;
            emit.rateOverTime = 0;
            emit.SetBursts(new[]{ new ParticleSystem.Burst(0f, count) });

            ps.Stop(); return ps;
        }

        private ParticleSystem BuildTapeBits()
        {
            var go = new GameObject("PS_TapeBits");
            go.transform.SetParent(transform, false);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime  = new ParticleSystem.MinMaxCurve(1f, 2f);
            main.startSpeed     = new ParticleSystem.MinMaxCurve(1f, 4f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.01f, 0.05f);
            main.startColor     = Color.white;
            main.gravityModifier= 0.8f;
            main.maxParticles   = 100;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale     = new Vector3(10f, 0.1f, 0.1f);

            var emit = ps.emission;
            emit.rateOverTime = 0;
            emit.SetBursts(new[]{ new ParticleSystem.Burst(0f, 80) });

            ps.Stop(); return ps;
        }

        private ParticleSystem BuildCrowdCheer()
        {
            var go = new GameObject("PS_CrowdCheer");
            go.transform.SetParent(transform, false);
            go.transform.localPosition = new Vector3(0, 15f, 0);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime  = 3f;
            main.startSpeed     = new ParticleSystem.MinMaxCurve(1f, 3f);
            main.startSize      = new ParticleSystem.MinMaxCurve(0.1f, 0.5f);
            main.startColor     = new ParticleSystem.MinMaxGradient(confettiPrimaryColor, Color.white);
            main.maxParticles   = 400;
            main.simulationSpace= ParticleSystemSimulationSpace.World;

            var shape = ps.shape;
            shape.enabled   = true;
            shape.shapeType = ParticleSystemShapeType.Donut;
            shape.radius    = 50f;
            shape.radiusThickness = 0.2f;

            var emit = ps.emission;
            emit.rateOverTime = 0;
            ps.Stop(); return ps;
        }

        private ParticleSystem BuildSpeedRing()
        {
            var go = new GameObject("PS_SpeedRing");
            go.transform.SetParent(transform, false);
            var ps = go.AddComponent<ParticleSystem>();

            var main = ps.main;
            main.startLifetime   = new ParticleSystem.MinMaxCurve(0.25f, 0.55f);
            main.startSpeed      = new ParticleSystem.MinMaxCurve(2.5f, 7f);
            main.startSize       = new ParticleSystem.MinMaxCurve(0.04f, 0.14f);
            main.startColor      = new ParticleSystem.MinMaxGradient(pbColor, Color.white);
            main.gravityModifier = 0f;
            main.maxParticles    = 80;
            main.simulationSpace = ParticleSystemSimulationSpace.World;

            // Ring shape — thin torus around the athlete waist height
            var shape = ps.shape;
            shape.enabled        = true;
            shape.shapeType      = ParticleSystemShapeType.Circle;
            shape.radius         = 0.55f;
            shape.radiusThickness = 0.05f;
            shape.rotation       = new Vector3(90f, 0f, 0f); // emit outward in xz plane

            // Velocity outward in the emitter plane
            var vel = ps.velocityOverLifetime;
            vel.enabled    = true;
            vel.speedModifier = new ParticleSystem.MinMaxCurve(1f,
                new AnimationCurve(new Keyframe(0f, 1f), new Keyframe(1f, 0f)));

            // Fade out quickly
            var colOL = ps.colorOverLifetime;
            colOL.enabled = true;
            var grad = new Gradient();
            grad.SetKeys(
                new[]{ new GradientColorKey(Color.white, 0f), new GradientColorKey(pbColor, 1f) },
                new[]{ new GradientAlphaKey(1f, 0f), new GradientAlphaKey(0f, 1f) });
            colOL.color = grad;

            var emit = ps.emission;
            emit.rateOverTime = 0;
            emit.SetBursts(new[]{ new ParticleSystem.Burst(0f, 60) });

            ps.Stop(); return ps;
        }

        // ── Helpers ───────────────────────────────────────────────────────────────
        private static void PlayAt(ParticleSystem ps, Vector3 worldPos)
        {
            if (ps == null) return;
            ps.transform.position = worldPos;
            ps.Stop(true, ParticleSystemStopBehavior.StopEmittingAndClear);
            ps.Play();
        }

        private Light CreateFlashLight()
        {
            var go = new GameObject("FlashLight");
            go.transform.SetParent(transform, false);
            go.transform.localPosition = new Vector3(0, 20f, 0);
            var l = go.AddComponent<Light>();
            l.type      = LightType.Point;
            l.intensity = 0f;
            l.range     = 200f;
            l.shadows   = LightShadows.None;
            return l;
        }
    }
}
