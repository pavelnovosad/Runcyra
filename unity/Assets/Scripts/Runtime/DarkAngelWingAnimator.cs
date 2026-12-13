using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Drives every moving part of the Dark Angel skin: the two draconic wings, the
    /// hand of fingers stretching the membrane between them, and the floating crown.
    ///
    /// The motion model is deliberately physical rather than keyframed:
    ///   • the wing folds like a real one — a Z-fold where the humerus sweeps back,
    ///     the forearm folds forward against it and the hand tucks along the forearm;
    ///   • the flap propagates outwards with a phase lag per segment, which is what
    ///     makes a wing beat read as a whip instead of a rigid plank;
    ///   • each finger runs its own spring behind that flap, so the hand closes late
    ///     and overshoots, and the skinned membrane stretches and slackens with it;
    ///   • the crown is not parented to the head — it spring-follows it, tilts against
    ///     acceleration and overshoots.
    ///
    /// It runs in LateUpdate so it reads the final bone pose the biomechanical gait
    /// engine (<see cref="AthleteProceduralAnimation"/>) produced this frame.
    /// </summary>
    [DisallowMultipleComponent]
    public sealed class DarkAngelWingAnimator : MonoBehaviour
    {
        public enum Mood { Idle, Set, Launch, Run, Victory, Defeat }

        /// <summary>Raised on dramatic beats so the VFX director can punctuate them:
        /// "launch", "beat", "victory", "step".</summary>
        public System.Action<string, Vector3> onAccent;

        private AthleteProceduralAnimation _anim;
        private DarkAngelSkinRig _rig;

        // Smoothed pose channels (targets are set per mood, springs do the rest).
        private float _fold = 0.34f, _foldVel;
        private float _sweep = 14f, _sweepVel;
        private float _dihedral = 8f, _dihedralVel;
        private float _flapAmp = 3.5f, _flapAmpVel;
        private float _twist, _twistVel;
        private float _glow = 1f, _glowVel;

        private float _flapPhase;
        private float _launchTimer = -1f;
        private float _victoryTimer;
        private float _idleRuffle;
        private float _nextRuffle = 4f;
        private bool _wasInBlocks;
        private float _lastStridePhase;

        private Vector3 _haloVelocity;
        private Vector3 _haloPrevTarget;
        private float _haloSpin;
        private float _emissionPulse;

        public Mood CurrentMood { get; private set; } = Mood.Idle;
        /// <summary>0 = wings folded against the back, 1 = fully spread.</summary>
        public float Spread => _fold;
        /// <summary>Emission multiplier the VFX director mirrors onto its particles.</summary>
        public float GlowLevel => _glow;

        public void Bind(AthleteProceduralAnimation anim, DarkAngelSkinRig rig)
        {
            _anim = anim;
            _rig = rig;
            if (rig != null && rig.halo != null && anim != null && anim.head != null)
            {
                _haloPrevTarget = HaloTarget();
                rig.halo.position = _haloPrevTarget;
            }
            if (rig != null)
            {
                SeedBoneHistory(rig.left);
                SeedBoneHistory(rig.right);
            }
        }

        private static void SeedBoneHistory(DarkAngelSkinRig.Wing wing)
        {
            if (wing == null)
            {
                return;
            }
            if (wing.digit != null) wing.prevDigitWorld = wing.digit.rotation;
            if (wing.radius != null) wing.prevRadiusWorld = wing.radius.rotation;
        }

        private void LateUpdate()
        {
            if (_anim == null || _rig == null || !_rig.IsValid)
            {
                return;
            }

            float dt = Time.deltaTime;
#if UNITY_EDITOR
            // EditMode ticks report dt == 0, which would freeze every spring. The gait
            // engine makes the same substitution so previews and pose tests converge.
            if (!Application.isPlaying && dt <= 0f)
            {
                dt = 1f / 50f;
            }
#endif
            dt = Mathf.Min(dt, 0.05f);

            UpdateMood(dt);
            UpdatePoseTargets(dt);
            DriveWing(_rig.left, dt);
            DriveWing(_rig.right, dt);
            DriveMantle(dt);
            DriveHalo(dt);
            DriveEmission(dt);
        }

        // ── state ────────────────────────────────────────────────────────────────

        private void UpdateMood(float dt)
        {
            float speed = _anim.speed;
            var reaction = _anim.postRaceReaction;

            if (reaction == PostRaceReaction.Celebration || reaction == PostRaceReaction.ChampionPose)
            {
                if (CurrentMood != Mood.Victory)
                {
                    _victoryTimer = 0f;
                    onAccent?.Invoke("victory", WingMidpoint());
                }
                CurrentMood = Mood.Victory;
                _victoryTimer += dt;
            }
            else if (reaction == PostRaceReaction.Disappointment || reaction == PostRaceReaction.Exhaustion)
            {
                CurrentMood = Mood.Defeat;
            }
            else if (_anim.inBlocks && speed < 0.4f)
            {
                CurrentMood = Mood.Set;
            }
            else if (_launchTimer >= 0f && _launchTimer < 0.75f)
            {
                CurrentMood = Mood.Launch;
                _launchTimer += dt;
            }
            else if (speed > 0.6f)
            {
                CurrentMood = Mood.Run;
            }
            else
            {
                CurrentMood = Mood.Idle;
            }

            // Leaving the blocks fires the one-shot snap-open.
            bool inBlocks = _anim.inBlocks && speed < 0.4f;
            if (_wasInBlocks && !inBlocks)
            {
                _launchTimer = 0f;
                CurrentMood = Mood.Launch;
                onAccent?.Invoke("launch", WingMidpoint());
            }
            _wasInBlocks = inBlocks;
            if (_launchTimer >= 0.75f)
            {
                _launchTimer = -1f;
            }

            // Idle ruffle: every few seconds the wings settle with a shiver.
            if (CurrentMood == Mood.Idle)
            {
                _idleRuffle = Mathf.Max(0f, _idleRuffle - dt * 1.6f);
                _nextRuffle -= dt;
                if (_nextRuffle <= 0f)
                {
                    _idleRuffle = 1f;
                    _nextRuffle = Random.Range(4.5f, 9f);
                }
            }
            else
            {
                _idleRuffle = Mathf.Max(0f, _idleRuffle - dt * 3f);
            }
        }

        private void UpdatePoseTargets(float dt)
        {
            float speed01 = Mathf.Clamp01(_anim.speed / 11f);
            float effort = Mathf.Clamp01(_anim.effort);
            float fatigue = Mathf.Clamp01(_anim.fatigue);

            float fold, sweep, dihedral, flapAmp, twist, glow, stiffness;

            switch (CurrentMood)
            {
                case Mood.Set:
                    // Coiled: the wings wrap forward like a shroud and the glow charges.
                    fold = 0.06f; sweep = 40f; dihedral = -12f; flapAmp = 1.2f;
                    twist = 16f; glow = 1.7f; stiffness = 26f;
                    break;

                case Mood.Launch:
                {
                    // One explosive snap with overshoot, then settle into the run shape.
                    float k = Mathf.Clamp01(_launchTimer / 0.75f);
                    float punch = Mathf.Sin(k * Mathf.PI) * (1f - k * 0.35f);
                    fold = Mathf.Lerp(0.55f, 1.05f, punch);
                    sweep = Mathf.Lerp(24f, 2f, punch);
                    dihedral = Mathf.Lerp(6f, 30f, punch);
                    flapAmp = Mathf.Lerp(10f, 52f, punch);
                    twist = -18f * punch; glow = 1f + 2.6f * punch; stiffness = 60f;
                    break;
                }

                case Mood.Run:
                    // Swept delta — the faster the athlete, the further back and flatter.
                    fold = Mathf.Lerp(0.44f, 0.86f, speed01);
                    sweep = 22f + speed01 * 26f;
                    dihedral = Mathf.Lerp(6f, -3f, speed01) - fatigue * 5f;
                    flapAmp = 7f + speed01 * 9f + effort * 4f;
                    twist = -6f - speed01 * 10f;
                    glow = 1f + effort * 1.3f + speed01 * 0.6f;
                    stiffness = 30f;
                    break;

                case Mood.Victory:
                {
                    // Two enormous beats, then a held, fully open spread.
                    float beat = Mathf.Exp(-_victoryTimer * 1.1f) * Mathf.Sin(_victoryTimer * 7.4f);
                    // Swept slightly back, not forward: the wings have to open away
                    // from the camera or they close into a tent in front of the face.
                    fold = 1f; sweep = 12f + beat * 16f;
                    dihedral = 30f + beat * 24f;
                    flapAmp = 12f + Mathf.Exp(-_victoryTimer * 0.9f) * 30f;
                    twist = 8f * beat;
                    glow = 2.6f + Mathf.Exp(-_victoryTimer * 1.4f) * 1.8f;
                    stiffness = 34f;
                    break;
                }

                case Mood.Defeat:
                    fold = 0.16f; sweep = 34f; dihedral = -26f; flapAmp = 1f;
                    twist = 10f; glow = 0.35f; stiffness = 12f;
                    break;

                default: // Idle
                    fold = 0.34f + _idleRuffle * 0.12f;
                    sweep = 14f; dihedral = 8f;
                    flapAmp = 3.5f + _idleRuffle * 9f;
                    twist = 0f; glow = 1f; stiffness = 18f;
                    break;
            }

            _fold = Spring(_fold, fold, ref _foldVel, stiffness, dt);
            _sweep = Spring(_sweep, sweep, ref _sweepVel, stiffness, dt);
            _dihedral = Spring(_dihedral, dihedral, ref _dihedralVel, stiffness, dt);
            _flapAmp = Spring(_flapAmp, flapAmp, ref _flapAmpVel, stiffness * 1.4f, dt);
            _twist = Spring(_twist, twist, ref _twistVel, stiffness, dt);
            _glow = Spring(_glow, glow, ref _glowVel, 20f, dt);

            AdvanceFlapPhase(dt, speed01);
        }

        /// <summary>
        /// Wingbeat clock. While running it locks to the gait so every beat lands with
        /// a stride; otherwise it free-runs at the mood's own tempo.
        /// </summary>
        private void AdvanceFlapPhase(float dt, float speed01)
        {
            if (CurrentMood == Mood.Run)
            {
                float stride = _anim.Phase;
                _flapPhase = stride;
                // A stride wrap is a footstrike — punctuate it with shed embers.
                if (stride < _lastStridePhase - 0.5f)
                {
                    onAccent?.Invoke("beat", WingMidpoint());
                }
                _lastStridePhase = stride;
                return;
            }

            float hz = CurrentMood switch
            {
                Mood.Victory => 1.15f,
                Mood.Launch => 1.9f,
                Mood.Set => 0.18f,
                Mood.Defeat => 0.12f,
                _ => 0.26f,
            };
            _flapPhase = Mathf.Repeat(_flapPhase + dt * hz, 1f);
        }

        // ── wings ────────────────────────────────────────────────────────────────

        private void DriveWing(DarkAngelSkinRig.Wing wing, float dt)
        {
            if (wing == null || wing.root == null)
            {
                return;
            }

            float sign = wing.chordSign;
            float fold = _fold;
            float amp = _flapAmp;

            // Phase lag down the chain: the hand is a fifth of a cycle behind the
            // shoulder, which is what gives a beat its whip.
            // The right wing runs a few hundredths of a cycle behind the left. Two wings
            // in perfect lockstep are a giveaway that one curve drives both.
            float bias = wing.isLeft ? 0f : 0.035f;
            float w0 = Flap(bias), w1 = Flap(bias + 0.07f), w2 = Flap(bias + 0.13f), w3 = Flap(bias + 0.19f);

            wing.root.localRotation = wing.rootRest * Quaternion.Euler(
                -(_dihedral + amp * w0),
                _sweep * sign,
                _twist * sign);

            // Z-fold: humerus back, forearm forward against it, hand tucked along it.
            float humerusBack = Mathf.Lerp(46f, 6f, fold);
            float radiusFwd = Mathf.Lerp(128f, 4f, fold);
            float carpusBack = Mathf.Lerp(28f, 2f, fold);
            float digitBack = Mathf.Lerp(112f, 3f, fold);
            float droop = Mathf.Lerp(0f, -7f, fold);

            wing.humerus.localRotation = wing.humerusRest * Quaternion.Euler(
                -amp * w1 * 0.55f, humerusBack * sign, 0f);
            wing.radius.localRotation = wing.radiusRest * Quaternion.Euler(
                -amp * w2 * 0.75f + droop * 0.4f, -radiusFwd * sign, 0f);
            wing.carpus.localRotation = wing.carpusRest * Quaternion.Euler(
                -amp * w3 * 0.9f, carpusBack * sign, 0f);
            wing.digit.localRotation = wing.digitRest * Quaternion.Euler(
                -amp * w3 * 1.15f + droop, digitBack * sign, _twist * 0.5f * sign);

            DriveFingers(wing, dt);
        }

        private float Flap(float lag) => Mathf.Sin((_flapPhase - lag) * Mathf.PI * 2f);

        /// <summary>
        /// Fans, folds and whips the draconic hand. Each finger runs a spring that
        /// chases the wing's flap with its own lag, so the hand closes late, opens late
        /// and overshoots — and because the membrane is skinned to these bones, the
        /// skin between them stretches and slackens for free.
        /// </summary>
        private void DriveFingers(DarkAngelSkinRig.Wing wing, float dt)
        {
            if (wing.fingerProximal == null || wing.fingerProximal.Length == 0)
            {
                return;
            }

            float sign = wing.chordSign;
            float fold = Mathf.Clamp01(_fold);
            float airspeed = Mathf.Clamp01(_anim.speed / 11f);
            float t = Time.time;

            for (int i = 0; i < wing.fingerProximal.Length; i++)
            {
                var proximal = wing.fingerProximal[i];
                var distal = i < wing.fingerDistal.Length ? wing.fingerDistal[i] : null;
                if (proximal == null)
                {
                    continue;
                }

                // Folding sweeps every finger back onto the forearm; spreading fans
                // them out to their built rest angles.
                float close = (1f - fold) * wing.fingerFan[i] * 0.62f;
                float lagPhase = 0.19f + i * 0.045f + (wing.isLeft ? 0f : 0.035f);
                float target = _flapAmp * Flap(lagPhase) * (0.9f + i * 0.12f);

                float stiffness = 90f - i * 12f;
                float damping = 2f * Mathf.Sqrt(stiffness) * 0.78f;
                wing.fingerLagVelocity[i] += (target - wing.fingerLag[i]) * stiffness * dt
                                           - wing.fingerLagVelocity[i] * damping * dt;
                wing.fingerLag[i] += wing.fingerLagVelocity[i] * dt;

                // Air buffeting on the trailing fingers, strongest at speed.
                float buffet = (Mathf.PerlinNoise(wing.fingerSeed[i], t * (1.8f + airspeed * 5f)) - 0.5f)
                             * (2.2f + airspeed * 7f) * (0.35f + i * 0.22f);

                proximal.localRotation = wing.fingerProximalRest[i] * Quaternion.Euler(
                    -wing.fingerLag[i] * 0.6f + buffet * 0.5f,
                    (close + buffet * 0.35f) * sign,
                    0f);

                if (distal != null)
                {
                    // The outer joint carries more of the lag and curls when folded.
                    distal.localRotation = wing.fingerDistalRest[i] * Quaternion.Euler(
                        -wing.fingerLag[i] * 0.9f + (1f - fold) * 26f + buffet,
                        (close * 0.45f) * sign,
                        0f);
                }
            }
        }

        private static float AngularSpeed(Transform bone, ref Quaternion previous, float dt)
        {
            if (bone == null || dt <= 0f)
            {
                return 0f;
            }
            Quaternion now = bone.rotation;
            // A zero quaternion (never initialised) would poison Quaternion.Angle.
            if (previous.x == 0f && previous.y == 0f && previous.z == 0f && previous.w == 0f)
            {
                previous = now;
                return 0f;
            }
            float deg = Quaternion.Angle(previous, now);
            previous = now;
            return float.IsNaN(deg) ? 0f : deg / dt;
        }

        /// <summary>
        /// Steps the cloth. It needs the body's own velocity, not the athlete's forward
        /// speed: the mantle answers to how the shoulders actually moved this frame,
        /// which is what makes it swing when the runner turns or stops.
        /// </summary>
        private void DriveMantle(float dt)
        {
            if (_rig.mantle == null || !_rig.mantle.IsValid)
            {
                return;
            }

            Transform reference = _rig.skeleton != null && _rig.skeleton.chest != null
                ? _rig.skeleton.chest
                : transform;
            Vector3 velocity = dt > 0f && _mantleSeeded
                ? (reference.position - _mantlePrevious) / dt
                : Vector3.zero;
            _mantlePrevious = reference.position;
            _mantleSeeded = true;

            _rig.mantle.Simulate(dt, velocity, Mathf.Clamp01(_anim.speed / 11f));
        }

        private Vector3 _mantlePrevious;
        private bool _mantleSeeded;

        // ── halo ─────────────────────────────────────────────────────────────────

        private Vector3 HaloTarget()
        {
            if (_anim == null || _anim.head == null)
            {
                return transform.position + Vector3.up * 2f;
            }
            // World up, not head up: a halo hangs off gravity, not off the neck, so it
            // keeps floating level while the athlete leans through a bend.
            Transform head = _rig.skeleton != null && _rig.skeleton.head != null
                ? _rig.skeleton.head
                : _anim.head;
            float stature = _rig.skeleton != null ? _rig.skeleton.height : _rig.unit;
            // Slow levitation bob, so the crown hovers rather than being pinned to a
            // fixed offset above the skull.
            float bob = Mathf.Sin(Time.time * 0.6f) * stature * 0.012f;
            return head.position + Vector3.up * (stature * 0.20f + bob);
        }

        private void DriveHalo(float dt)
        {
            if (_rig.halo == null)
            {
                return;
            }

            Vector3 target = HaloTarget();
            Vector3 headVelocity = dt > 0f ? (target - _haloPrevTarget) / dt : Vector3.zero;
            _haloPrevTarget = target;

            // Spring follow with a trailing offset, so it drags behind acceleration.
            const float stiff = 62f;
            float damp = 2f * Mathf.Sqrt(stiff) * 0.78f;
            Vector3 to = target - _rig.halo.position;
            _haloVelocity += to * stiff * dt - _haloVelocity * damp * dt;
            _rig.halo.position += _haloVelocity * dt;

            // Tilt against the direction it is being dragged; spin on its own axis.
            Vector3 drag = Vector3.ClampMagnitude(headVelocity, 12f);
            Vector3 tiltAxis = Vector3.Cross(Vector3.up, drag);
            float tiltAngle = Mathf.Clamp(drag.magnitude * 1.6f, 0f, 26f);
            if (CurrentMood == Mood.Victory)
            {
                tiltAngle *= 0.3f;
            }
            _haloSpin += dt * (CurrentMood == Mood.Victory ? 120f : 14f + _anim.speed * 6f);

            Quaternion tilt = tiltAxis.sqrMagnitude > 1e-5f
                ? Quaternion.AngleAxis(tiltAngle, tiltAxis.normalized)
                : Quaternion.identity;
            _rig.halo.rotation = tilt * Quaternion.Euler(0f, _haloSpin, 0f);

            // Shards breathe outward: tight and hot in the blocks, wide on victory.
            float ringScale = CurrentMood switch
            {
                Mood.Set => 0.74f,
                Mood.Victory => 1.35f + Mathf.Sin(_victoryTimer * 6f) * 0.06f,
                Mood.Defeat => 0.9f,
                _ => 1f,
            };
            // The base scale cancels the parent rig's own scale; the mood breathes on top.
            float ringTarget = ringScale * _rig.haloBaseScale;
            float current = _rig.halo.localScale.x;
            float scale = Mathf.Lerp(current <= 0f ? ringTarget : current, ringTarget, 1f - Mathf.Exp(-8f * dt));
            _rig.halo.localScale = Vector3.one * scale;

            for (int i = 0; i < _rig.haloShards.Count; i++)
            {
                var shard = _rig.haloShards[i];
                if (shard == null)
                {
                    continue;
                }
                // Wobble on top of the built arrangement — recomputing the angle from
                // the index would scatter a crown that was placed deliberately.
                Quaternion rest = i < _rig.haloShardRest.Count ? _rig.haloShardRest[i] : Quaternion.identity;
                float wobble = Mathf.Sin(Time.time * (1.1f + i * 0.23f) + i) * (CurrentMood == Mood.Victory ? 7f : 2.4f);
                shard.localRotation = rest * Quaternion.Euler(wobble * 0.5f, wobble, wobble * 0.3f);
            }
        }

        // ── emission ─────────────────────────────────────────────────────────────

        private void DriveEmission(float dt)
        {
            // A slow heartbeat under the mood level: the armour never sits at a
            // constant brightness, which is what sells it as lit from inside.
            _emissionPulse += dt * (1.1f + _anim.effort * 2.4f + _anim.speed * 0.18f);
            float pulse = 1f + Mathf.Sin(_emissionPulse) * 0.13f;
            float level = _glow * pulse;

            var block = _sharedBlock ??= new MaterialPropertyBlock();
            for (int i = 0; i < _rig.emissiveAccents.Count; i++)
            {
                var r = _rig.emissiveAccents[i];
                if (r == null)
                {
                    continue;
                }
                bool halo = r.sharedMaterial == DarkAngelSkinProfile.Halo;
                bool sigil = r.sharedMaterial == DarkAngelSkinProfile.Sigil;
                Color tint = halo ? DarkAngelSkinProfile.HaloGlow : DarkAngelSkinProfile.Void;
                r.GetPropertyBlock(block);
                if (sigil)
                {
                    // Additive glyph: brightness lives in the tint, not in emission.
                    Color glyph = Color.Lerp(DarkAngelSkinProfile.Void, DarkAngelSkinProfile.VoidCore, 0.55f)
                                * (1.4f + level * 0.7f);
                    block.SetColor("_BaseColor", glyph);
                    block.SetColor("_Color", glyph);
                }
                else
                {
                    Color emission = Color.Lerp(tint, DarkAngelSkinProfile.VoidCore, 0.35f) *
                                     level * (halo ? 4.4f : 2.8f);
                    block.SetColor("_EmissionColor", emission);
                    block.SetColor("_BaseColor", tint * 0.2f * level);
                }
                r.SetPropertyBlock(block);
            }

            if (_rig.haloLight != null)
            {
                _rig.haloLight.intensity = Mathf.Lerp(_rig.haloLight.intensity, 1.5f * level, 1f - Mathf.Exp(-9f * dt));
                _rig.haloLight.color = Color.Lerp(DarkAngelSkinProfile.HaloGlow, DarkAngelSkinProfile.VoidCore,
                                                  Mathf.Clamp01(level * 0.22f));
            }
        }

        private MaterialPropertyBlock _sharedBlock;

        private Vector3 WingMidpoint()
        {
            if (_rig?.left?.radius != null && _rig.right?.radius != null)
            {
                return (_rig.left.radius.position + _rig.right.radius.position) * 0.5f;
            }
            return transform.position;
        }

        /// <summary>Critically-damped-ish smoothing used for every pose channel.</summary>
        private static float Spring(float current, float target, ref float velocity, float stiffness, float dt)
        {
            float damping = 2f * Mathf.Sqrt(Mathf.Max(0.001f, stiffness)) * 0.9f;
            velocity += (target - current) * stiffness * dt - velocity * damping * dt;
            return current + velocity * dt;
        }
    }
}
