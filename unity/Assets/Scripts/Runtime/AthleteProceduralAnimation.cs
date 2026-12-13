using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Fully procedural running animation — no Animator or animation clips required.
    ///
    /// Technique: physics-informed kinematic rig driven by analytical gait equations.
    ///
    /// Biomechanics model (Hay 1994, Weyand 2010, IAAF coaching manuals):
    ///   – Speed-dependent stride frequency (spm: 160 jog → 265 elite sprint)
    ///   – Drive-phase lean: 12-18° forward at maximal acceleration
    ///   – Pelvis rotation + lateral tilt (hip drop contralateral stance)
    ///   – Shoulder counter-rotation opposite to pelvis (Hinrichs 1987)
    ///   – Arm swing: forward drive + inward scoop crossing midline at speed
    ///   – Knee flexion: 120° at recovery, 30° at stance (video analysis values)
    ///   – Ankle plantarflexion: push-off at toe-off, dorsiflexion at swing
    ///   – Ground contact IK: foot clamped near ground during stance phase
    ///   – Breathing: ribcage expansion + neck movement at effort-dependent rate
    ///   – Shoulder shrug tension at high effort
    ///   – Hurdle: IAAF-legal lead-leg clearance + trail-leg abduction
    ///   – Finish dip: explosive torso extension at finish line
    ///   – Fatigue: cadence drops, arm carriage rises, posture deteriorates
    /// </summary>
    public class AthleteProceduralAnimation : MonoBehaviour
    {
        // ── Rig ───────────────────────────────────────────────────────────────────
        [Header("Rig — Root")]
        public Transform root;
        public Transform hip;
        public Transform pelvis;
        public Transform torso;
        public Transform chest;
        public Transform neck;
        public Transform head;

        [Header("Rig — Arms")]
        public Transform shoulderL, shoulderR;
        public Transform upperArmL, upperArmR;
        public Transform foreArmL,  foreArmR;
        public Transform handL,     handR;

        [Header("Rig — Legs")]
        public Transform thighL, thighR;
        public Transform shinL,  shinR;
        public Transform footL,  footR;
        public Transform toeL,   toeR;   // optional

        [Header("Rig — Optional Dynamic Physics Bones")]
        public Transform ponytailBone;
        public Transform hairLeft;
        public Transform hairRight;

        [Header("Rig — Face & Expressions")]
        public Transform eyeL;
        public Transform eyeR;
        public Transform jaw;

        private Transform _leftShortLeg;
        private Transform _rightShortLeg;
        private Transform _wingL;
        private Transform _wingR;

        private bool _wasStanceL;
        private bool _wasStanceR;
        private float _blinkTimer;
        private float _blinkDuration;
        private Vector3 _eyeRestScaleL = Vector3.one;
        private Vector3 _eyeRestScaleR = Vector3.one;
        private float _saccadeTimer;
        private Vector3 _saccadeOffset;
        private Transform _gazeTarget;

        public static bool IsKineticSurgeActive = false;
        public static bool IsWindRiderActive = false;
        public static bool IsIronWillActive = false;
        public static bool IsWindShieldActive = false;
        public static bool IsStroboscopicFocusActive = false;
        public static bool IsHyperdriveActive = false;
        public static bool IsOxygenationSurgeActive = false;
        public static bool IsZenTranscendenceActive = false;

        // ── Runtime parameters ────────────────────────────────────────────────────
        [Header("Motion State")]
        [Range(0, 12)]  public float speed        = 0f;
        [Range(0, 1)]   public float fatigue       = 0f;
        [Range(0, 1)]   public float effort        = 0f;
        public bool falseStartPose   = false;
        public bool standingStartPose= false;
        public bool finishLineDip    = false;

        /// <summary>
        /// How close to the line the dip starts, in metres. A sprinter throws the
        /// chest across on the last stride or two, so this is a distance and not a
        /// fraction of the race: at 3 % of the distance the same athlete dipped
        /// for the last 3 m of a 100 m and the last 45 m of a 1500 m, running
        /// nearly a lap bent forward at 25 degrees.
        /// </summary>
        public const float FinishDipMetres = 3f;
        public bool isHurdler        = false;
        public bool inBlocks         = false;
        public float blockSetBlend   = 0f;
        public float reactionTimeSec = 0.155f;

        // ── Field event jump poses ────────────────────────────────────────────────
        /// Set true for LJ / TJ athletes to use approach-specific gait tweaks
        /// (higher knee drive, more forward lean, explosive acceleration profile).
        public bool isFieldJumper    = false;
        public bool isTripleJumper    = false;
        
        /// Takeoff pose: the instant of board contact — explosive drive-off.
        /// Torso forward, lead leg drives high, arms sweep up.
        public bool jumpTakeoffPose  = false;
        /// Step pose: the lateral bound phase in Triple Jump.
        public bool jumpStepPose     = false;
        /// Flight/hang pose: body in the air after takeoff.
        /// For LJ: hang technique (arms wide, legs trail). For TJ: phase-appropriate.
        public bool jumpFlightPose   = false;
        /// Landing pose: feet-first into the pit.
        /// Knees bent, arms sweep back, torso compressed over thighs.
        public bool jumpLandingPose  = false;

        // ── High Jump (Fosbury Flop) & Pole Vault Biomechanics ────────────────────
        public bool highJumpTakeoffPose   = false;
        public bool highJumpFlopPose      = false;
        [Range(0, 1)] public float highJumpClearancePhase = 0.5f;
        public bool highJumpLandingPose   = false;
        public bool poleVaultPlantPose    = false;
        public bool poleVaultInvertPose   = false;
        public bool poleVaultBarClearPose = false;
        public bool poleVaultLandingPose  = false;

        // ── Javelin Throw & Shot Put Biomechanics ────────────────────────────────
        public bool javelinWithdrawalPose = false;
        public bool javelinBlockPose      = false;
        public bool javelinDeliveryPose   = false;
        public bool javelinFollowThroughPose = false;

        public bool shotPutSpinPose       = false;
        public bool shotPutPowerPose      = false;
        public bool shotPutPunchPose      = false;
        public bool shotPutReversePose    = false;

        [Header("Hurdle Clearance Biomechanics")]
        public bool isClearingHurdle = false;
        [Range(0, 1)] public float hurdleClearancePhase = 0f;

        [Header("Tuning")]
        public float strideFreqMult  = 1.0f;
        public float strideAmpMult   = 1.0f;
        public float strideScaleX    = 1.0f;
        public float strideScaleY    = 1.0f;
        public float armSwingMult    = 1.0f;
        public float leanMult        = 1.0f;
        public float curveLean       = 0f;
        // HundredMetersBiomechanicalPhasesEngine is deliberately not wired in here.
        // It is a second model of the same thing: cadence, stride and torso angle
        // as a function of metres into a 100 m, taken from published sprint
        // telemetry. The gait table below derives all three from the athlete's
        // actual speed, which is what the race simulation produces and what the
        // HUD reports, and the two cannot both drive the legs. The switch that
        // used to select it — SetRaceDistance / useBiomechanicalPhases — was never
        // called by anything, so the branch had never run; the one call site even
        // passed instantaneous speed into a parameter that means top-speed
        // capacity. Keep the engine as the reference the tests check this
        // animation against, not as a second driver of it.

        /// <summary>
        /// Trunk lean the race wants, in degrees from upright, or negative to let
        /// the gait table choose.
        ///
        /// Forward lean is not a property of speed — it is a property of
        /// acceleration, because the runner tips far enough forward for the ground
        /// reaction to pass through their centre of mass: tan θ = a/g. That is the
        /// race's number to compute, and the race splits it between the body as a
        /// whole and the trunk, so the two cannot add up to more than the physics
        /// asks for. Left unset, the gait table's speed-indexed column stands in.
        /// </summary>
        public float forwardLeanOverrideDeg = -1f;

        [Header("Block Launch Clearance")]
        [Range(0, 1)] public float blockClearanceFactor = 1.0f;

        [Header("Post-Race Reaction")]
        public PostRaceReaction postRaceReaction = PostRaceReaction.None;
        private float _postRaceClock;

        [Header("AAA Physical Interactions")]
        [Range(0, 1)] public float staggerFactor = 0f;
        public Vector3 staggerLeanDir = Vector3.zero;
        [Range(0, 1)] public float hurdleStumbleFactor = 0f;

        // ── Private state ──────────────────────────────────────────────────────────
        private float _phase;
        public float Phase => _phase;
        private float _leanAngle;
        public float LeanAngle => Mathf.Abs(_leanAngle);
        private float _breathPhase;
        private float _verticalBob;
        private float _hipYaw;

        private float _smoothThighLX, _smoothThighRX;
        private float _smoothArmLX,   _smoothArmRX;
        private float _smoothElbowL,  _smoothElbowR;

        private KitMaterialApplicator _kitApplicator;
        private SkinnedBodyRetargeter _retargeter;

        private readonly Dictionary<Transform, Quaternion> _restRot = new();
        private readonly Dictionary<Transform, Vector3>    _restPos = new();

        // ── High-Fidelity Biomechanics Gait table (IAAF Elite Tracking) ───────────
        // (speed m/s, steps/sec, thighAmp, kneeBend, armSwing, lean, hipYaw, pelvisTilt) — all degrees
        //
        // The steps/sec column is anchored on step LENGTH, because that is the
        // quantity sprint biomechanics actually reports and the one the eye reads:
        // speed = step length × step frequency, so getting the frequency wrong
        // means the athlete takes visibly too many short strides.
        //
        //   speed  step length  →  steps/sec
        //    1.4      0.74           1.89     walking
        //    3.2      1.20           2.67
        //    5.5      1.75           3.14
        //    7.5      2.02           3.71
        //    9.5      2.20           4.32
        //   11.2      2.38           4.71     elite 100 m
        //   12.5      2.60           4.81     world record pace
        //
        // Sanity check: a 10.2 s hundred averages 9.8 m/s, which this table puts at
        // ~4.4 steps/s — 45 steps for the race. Sprinters at that level take 45-47.
        // The previous column ran to 5.45 steps/s, a cadence no human sustains, and
        // implied a 2.29 m step at world-record speed instead of 2.60 m.
        private static readonly (float spd, float sps, float thigh, float knee,
                                  float arm, float lean, float hipYaw, float pelvisTilt)[] _gait =
        {
            ( 0.0f,  0.00f,   0f,   4f,   4f,  0f,  0f,  0f),  // Idle rest
            ( 1.4f,  1.89f,  14f,  24f,  12f,  2f,  3f,  2f),  // Walk
            ( 3.2f,  2.67f,  24f,  48f,  20f,  4f,  6f,  4f),  // Jog
            ( 5.5f,  3.14f,  34f,  76f,  30f,  7f,  9f,  6f),  // Pace run
            ( 7.5f,  3.71f,  44f,  94f,  38f, 10f, 13f,  8f),  // Submaximal tempo
            ( 9.5f,  4.32f,  52f, 108f,  42f, 13f, 17f, 10f),  // Max speed buildup
            (11.2f,  4.71f,  58f, 118f,  44f, 16f, 20f, 12f),  // Elite 100m sprint
            (12.5f,  4.81f,  62f, 124f,  46f, 18f, 22f, 14f),  // World-record sprint
        };

        /// <summary>
        /// The gait table's speed → step-frequency curve, so other systems can
        /// report cadence from the same numbers the legs are actually moving at
        /// instead of keeping a second copy that drifts.
        /// </summary>
        /// <summary>
        /// Current position in the gait cycle, radians in [0, 2π). The left leg
        /// passes lowest around 3π/2 and the right leg half a cycle later, so a
        /// foot solver can tell stance from swing without guessing from geometry.
        /// </summary>
        public float GaitPhase => _phase;

        public static float StepsPerSecondAt(float speedMs)
        {
            if (speedMs <= 0f) return 0f;
            for (int i = 0; i < _gait.Length - 1; i++)
            {
                if (speedMs <= _gait[i + 1].spd)
                {
                    float t = Mathf.InverseLerp(_gait[i].spd, _gait[i + 1].spd, speedMs);
                    return Mathf.Lerp(_gait[i].sps, _gait[i + 1].sps, t);
                }
            }
            return _gait[_gait.Length - 1].sps;
        }

        // ── Unity Lifecycle ────────────────────────────────────────────────────────
        private void Start()
        {
            IsKineticSurgeActive = false;
            IsWindRiderActive = false;
            IsIronWillActive = false;
            IsHyperdriveActive = false;
            IsOxygenationSurgeActive = false;
            IsZenTranscendenceActive = false;

            // Dynamic face binding fallbacks
            if (eyeL == null) eyeL = FindDeepChild(transform, "Eye_L");
            if (eyeL == null) eyeL = FindDeepChild(transform, "EyeLeft");
            if (eyeR == null) eyeR = FindDeepChild(transform, "Eye_R");
            if (eyeR == null) eyeR = FindDeepChild(transform, "EyeRight");
            if (jaw == null) jaw = FindDeepChild(transform, "Jaw");

            // Dynamic ponytail binding fallback
            if (ponytailBone == null)
            {
                ponytailBone = FindDeepChild(transform, "Ponytail");
            }
            // No HairBack auto-binding: it is a fitted hair volume on the skeletal
            // rig, and strand-sway physics would make it stick out like a board.
            // Loose strands can still be bound explicitly via the hairLeft field.

            _CaptureRestPose();
            if (eyeL != null) _eyeRestScaleL = eyeL.localScale;
            if (eyeR != null) _eyeRestScaleR = eyeR.localScale;
            effort = speed / 12f;
            _kitApplicator = GetComponent<KitMaterialApplicator>();

            _leftShortLeg = FindDeepChild(transform, "LeftShortLeg");
            _rightShortLeg = FindDeepChild(transform, "RightShortLeg");
            _wingL = FindDeepChild(transform, "Shoes_Wings_L");
            if (_wingL == null) _wingL = FindDeepChild(transform, "Shoes_Valkyrie_L");
            _wingR = FindDeepChild(transform, "Shoes_Wings_R");
            if (_wingR == null) _wingR = FindDeepChild(transform, "Shoes_Valkyrie_R");
        }

        /// <summary>
        /// Fixed time step for editor tools and tests, in seconds; 0 means use
        /// <see cref="Time.deltaTime"/>.
        ///
        /// Outside play mode <c>Time.deltaTime</c> is whatever the editor last
        /// measured, so a suite that ticks Update in a loop advances the gait by an
        /// amount that depends on how busy the machine is. Tests that count foot
        /// strikes then pass alone and fail in a full run. This makes the step
        /// explicit instead.
        /// </summary>
        [System.NonSerialized] public float fixedDeltaTimeOverride;

        private void Update()
        {
            float dt = fixedDeltaTimeOverride > 0f ? fixedDeltaTimeOverride : Time.deltaTime;
#if UNITY_EDITOR
            // EditMode ticks have deltaTime == 0, which freezes every smoothed
            // channel (thigh/arm lerps, torso lean). Use a nominal 50 Hz step so
            // editor previews, pose tests and the visual capture tool converge.
            if (!Application.isPlaying && dt <= 0f)
            {
                dt = 1f / 50f;
            }
#endif

            // Physical interaction factors decay over time
            staggerFactor = Mathf.MoveTowards(staggerFactor, 0f, dt * 2.0f);
            hurdleStumbleFactor = Mathf.MoveTowards(hurdleStumbleFactor, 0f, dt * 1.5f);

            // Physiological effort: speed-fraction + fatigue boost.
            // A tired runner breathes harder and tenses more even at the same speed.
            float targetEffort = Mathf.Clamp01(speed / 12f + fatigue * 0.30f);
            effort = Mathf.MoveTowards(effort, targetEffort, dt * 1.5f);

            if (_kitApplicator != null)
            {
                _kitApplicator.SetSweatFactor(fatigue);
            }

            if (inBlocks)
            {
                blockClearanceFactor = 0f;
                postRaceReaction = PostRaceReaction.None;
                _ApplyBlocksPose();
                SyncRetargeter();
                return;
            }
            
            // Smooth starting block launch clearance phase
            if (blockClearanceFactor < 1f && speed > 0.05f)
            {
                blockClearanceFactor = Mathf.MoveTowards(blockClearanceFactor, 1f, dt * 0.40f); // clears blocks over 2.5 seconds
            }

            if (falseStartPose)        { _ApplyFalseStartPose();        SyncRetargeter(); return; }
            if (standingStartPose)     { _ApplyStandingStartPose();     SyncRetargeter(); return; }
            if (isClearingHurdle)      { _ApplyHurdleClearancePose(hurdleClearancePhase); SyncRetargeter(); return; }
            if (jumpTakeoffPose)       { _ApplyJumpTakeoffPose();       SyncRetargeter(); return; }
            if (jumpStepPose)          { _ApplyJumpStepPose();          SyncRetargeter(); return; }
            if (jumpFlightPose)        { _ApplyJumpFlightPose();        SyncRetargeter(); return; }
            if (jumpLandingPose)       { _ApplyJumpLandingPose();       SyncRetargeter(); return; }
            if (highJumpTakeoffPose)   { _ApplyHighJumpTakeoffPose();   SyncRetargeter(); return; }
            if (highJumpFlopPose)      { _ApplyHighJumpFlopPose(highJumpClearancePhase); SyncRetargeter(); return; }
            if (highJumpLandingPose)   { _ApplyHighJumpLandingPose();   SyncRetargeter(); return; }
            if (poleVaultPlantPose)        { _ApplyPoleVaultPlantPose();        SyncRetargeter(); return; }
            if (poleVaultInvertPose)       { _ApplyPoleVaultInvertPose();       SyncRetargeter(); return; }
            if (poleVaultBarClearPose)     { _ApplyPoleVaultBarClearPose();     SyncRetargeter(); return; }
            if (poleVaultLandingPose)      { _ApplyPoleVaultLandingPose();      SyncRetargeter(); return; }
            if (javelinWithdrawalPose)     { _ApplyJavelinWithdrawalPose();     SyncRetargeter(); return; }
            if (javelinBlockPose)          { _ApplyJavelinBlockPose();          SyncRetargeter(); return; }
            if (javelinDeliveryPose)       { _ApplyJavelinDeliveryPose();       SyncRetargeter(); return; }
            if (javelinFollowThroughPose)  { _ApplyJavelinFollowThroughPose();  SyncRetargeter(); return; }
            if (shotPutSpinPose)           { _ApplyShotPutSpinPose();           SyncRetargeter(); return; }
            if (shotPutPowerPose)          { _ApplyShotPutPowerPose();          SyncRetargeter(); return; }
            if (shotPutPunchPose)          { _ApplyShotPutPunchPose();          SyncRetargeter(); return; }
            if (shotPutReversePose)        { _ApplyShotPutReversePose();        SyncRetargeter(); return; }

            // Post-race body language takes over once the athlete has slowed to a walk.
            if (postRaceReaction != PostRaceReaction.None && speed <= 3.5f)
            {
                _postRaceClock += dt;
                _ApplyPostRaceReactionPose();
                SyncRetargeter();
                return;
            }

            var g = _SampleGait(speed);
            // Field jumper: accentuate knee drive and forward lean during approach run
            if (isFieldJumper && !inBlocks)
            {
                g = (g.spd,
                     g.sps,
                     Mathf.Min(g.thigh * 1.12f, 65f),
                     Mathf.Min(g.knee  * 1.08f, 120f),
                     Mathf.Min(g.arm   * 1.08f, 70f),
                     Mathf.Min(g.lean  * 1.10f, 20f),
                     g.hipYaw,
                     g.pelvisTilt);
            }
            _Animate(g, dt);
            _AnimateFaceAndEyes(dt);
            _AnimateDynamicClothAndFabricFlutter(dt, speed);
            _AnimateWings(dt);
            SyncRetargeter();
        }

        private void SyncRetargeter()
        {
            if (_retargeter == null)
            {
                _retargeter = GetComponent<SkinnedBodyRetargeter>() ?? GetComponentInChildren<SkinnedBodyRetargeter>();
            }
            if (_retargeter != null)
            {
                _retargeter.Apply();
            }
        }

        private void _AnimateWings(float dt)
        {
            if (_wingL != null && _wingL.gameObject.activeInHierarchy)
            {
                float flapAngle = Mathf.Sin(Time.time * 35f) * 20f * (speed / 10f);
                _wingL.localEulerAngles = new Vector3(0f, 0f, flapAngle);
            }
            if (_wingR != null && _wingR.gameObject.activeInHierarchy)
            {
                float flapAngle = -Mathf.Sin(Time.time * 35f) * 20f * (speed / 10f);
                _wingR.localEulerAngles = new Vector3(0f, 0f, flapAngle);
            }
        }

        // ── Convenience jump state setters ────────────────────────────────────────
        /// <summary>
        /// Clears all jump pose flags and resets to running mode.
        /// Call when the run-up begins.
        /// </summary>
        public void SetJumpRunup()
        {
            jumpTakeoffPose = false;
            jumpStepPose    = false;
            jumpFlightPose  = false;
            jumpLandingPose = false;
            highJumpTakeoffPose = false;
            highJumpFlopPose = false;
            highJumpLandingPose = false;
            poleVaultPlantPose = false;
            poleVaultInvertPose = false;
            poleVaultBarClearPose = false;
            poleVaultLandingPose = false;
            javelinWithdrawalPose = false;
            javelinBlockPose = false;
            javelinDeliveryPose = false;
            javelinFollowThroughPose = false;
            shotPutSpinPose = false;
            shotPutPowerPose = false;
            shotPutPunchPose = false;
            shotPutReversePose = false;
        }

        /// <summary>Transitions through takeoff → flight → landing in sequence.</summary>
        public void TriggerJumpSequence() => StartCoroutine(_JumpSequenceCoroutine());

        private System.Collections.IEnumerator _JumpSequenceCoroutine()
        {
            // Board strike — takeoff
            jumpTakeoffPose = true;
            jumpStepPose    = false;
            jumpFlightPose  = false;
            jumpLandingPose = false;
            yield return new WaitForSeconds(0.18f);

            // Hang phase
            jumpTakeoffPose = false;
            jumpFlightPose  = true;
            yield return new WaitForSeconds(0.55f);

            // Pit landing
            jumpFlightPose  = false;
            jumpLandingPose = true;
            yield return new WaitForSeconds(0.40f);

            // Return to idle stand
            jumpLandingPose = false;
            ResetToRestPose();
        }

        /// <summary>Transitions through Hop, Step, and Jump phases of a Triple Jump.</summary>
        public void TriggerTripleJumpSequence() => StartCoroutine(_TripleJumpSequenceCoroutine());

        private System.Collections.IEnumerator _TripleJumpSequenceCoroutine()
        {
            // 1. Hop phase takeoff: explosive push-off (0.18s)
            jumpTakeoffPose = true;
            jumpStepPose    = false;
            jumpFlightPose  = false;
            jumpLandingPose = false;
            yield return new WaitForSeconds(0.18f);

            // 2. Hop flight: cycle legs in air (0.42s)
            jumpTakeoffPose = false;
            jumpFlightPose  = true;
            yield return new WaitForSeconds(0.42f);

            // 3. Step phase bound: landing leg to opposite leg extension (0.20s)
            jumpFlightPose  = false;
            jumpStepPose    = true;
            yield return new WaitForSeconds(0.20f);

            // 4. Step flight: hold wide horizontal stride bounding angle (0.35s)
            yield return new WaitForSeconds(0.35f);

            // 5. Jump takeoff: explosive lift into sand pit (0.16s)
            jumpStepPose    = false;
            jumpTakeoffPose = true;
            yield return new WaitForSeconds(0.16f);

            // 6. Jump flight: classic hang technique (0.48s)
            jumpTakeoffPose = false;
            jumpFlightPose  = true;
            yield return new WaitForSeconds(0.48f);

            // 7. Pit landing: heels-first impact, forward torso compression (0.40s)
            jumpFlightPose  = false;
            jumpLandingPose = true;
            yield return new WaitForSeconds(0.40f);

            // Return to idle stand
            jumpLandingPose = false;
            ResetToRestPose();
        }

        /// <summary>Transitions through Fosbury Flop takeoff → bar clearance arch → mat landing.</summary>
        public void TriggerHighJumpSequence() => StartCoroutine(_HighJumpSequenceCoroutine());

        private System.Collections.IEnumerator _HighJumpSequenceCoroutine()
        {
            SetJumpRunup();
            // 1. Takeoff plant & vertical impulse (0.18s)
            highJumpTakeoffPose = true;
            yield return new WaitForSeconds(0.18f);

            // 2. Flop bar clearance arch (0.48s)
            highJumpTakeoffPose = false;
            highJumpFlopPose = true;
            float elapsed = 0f;
            float duration = 0.48f;
            while (elapsed < duration)
            {
                elapsed += Time.deltaTime;
                highJumpClearancePhase = Mathf.Clamp01(elapsed / duration);
                yield return null;
            }

            // 3. Mat landing (0.40s)
            highJumpFlopPose = false;
            highJumpLandingPose = true;
            yield return new WaitForSeconds(0.40f);

            highJumpLandingPose = false;
            ResetToRestPose();
        }

        /// <summary>Transitions through Pole Vault plant → rockback inversion → bar clearance → mat landing.</summary>
        public void TriggerPoleVaultSequence() => StartCoroutine(_PoleVaultSequenceCoroutine());

        private System.Collections.IEnumerator _PoleVaultSequenceCoroutine()
        {
            SetJumpRunup();
            // 1. Pole plant & high knee drive (0.22s)
            poleVaultPlantPose = true;
            yield return new WaitForSeconds(0.22f);

            // 2. Swing & full inversion (0.42s)
            poleVaultPlantPose = false;
            poleVaultInvertPose = true;
            yield return new WaitForSeconds(0.42f);

            // 3. Turn & push-off over bar (0.35s)
            poleVaultInvertPose = false;
            poleVaultBarClearPose = true;
            yield return new WaitForSeconds(0.35f);

            // 4. Mat landing (0.45s)
            poleVaultBarClearPose = false;
            poleVaultLandingPose = true;
            yield return new WaitForSeconds(0.45f);

            poleVaultLandingPose = false;
            ResetToRestPose();
        }

        /// <summary>Transitions through Javelin withdrawal → block plant → overhead delivery whip → follow-through.</summary>
        public void TriggerJavelinThrowSequence() => StartCoroutine(_JavelinThrowSequenceCoroutine());

        private System.Collections.IEnumerator _JavelinThrowSequenceCoroutine()
        {
            SetJumpRunup();
            // 1. Cross-step withdrawal: arm reaches back (0.22s)
            javelinWithdrawalPose = true;
            yield return new WaitForSeconds(0.22f);

            // 2. Block leg plant & stretch torso (0.18s)
            javelinWithdrawalPose = false;
            javelinBlockPose = true;
            yield return new WaitForSeconds(0.18f);

            // 3. Explosive shoulder whip & spear delivery (0.25s)
            javelinBlockPose = false;
            javelinDeliveryPose = true;
            yield return new WaitForSeconds(0.25f);

            // 4. Follow-through deceleration hop (0.40s)
            javelinDeliveryPose = false;
            javelinFollowThroughPose = true;
            yield return new WaitForSeconds(0.40f);

            javelinFollowThroughPose = false;
            ResetToRestPose();
        }

        /// <summary>Transitions through Shot Put rotational spin → power coil → punch release → reverse recovery.</summary>
        public void TriggerShotPutSequence() => StartCoroutine(_ShotPutSequenceCoroutine());

        private System.Collections.IEnumerator _ShotPutSequenceCoroutine()
        {
            SetJumpRunup();
            // 1. Low entry spin (0.24s)
            shotPutSpinPose = true;
            yield return new WaitForSeconds(0.24f);

            // 2. Power position coil (0.20s)
            shotPutSpinPose = false;
            shotPutPowerPose = true;
            yield return new WaitForSeconds(0.20f);

            // 3. Explosive hip drive & punch release (0.22s)
            shotPutPowerPose = false;
            shotPutPunchPose = true;
            yield return new WaitForSeconds(0.22f);

            // 4. Reverse step recovery inside circle (0.35s)
            shotPutPunchPose = false;
            shotPutReversePose = true;
            yield return new WaitForSeconds(0.35f);

            shotPutReversePose = false;
            ResetToRestPose();
        }

        private void _ApplyJumpStepPose()
        {
            // Torso: powerful horizontal bound lean
            if (torso)     torso.localEulerAngles     = new Vector3(-12f, 0, 0);
            if (head)      head.localEulerAngles       = new Vector3(5f, 0, 0);
            // Left leg (takeoff leg): driven far backward to open stride angle (up to -45 degrees)
            if (thighL)    thighL.localEulerAngles    = new Vector3(-45f, 0, 0);
            if (shinL)     shinL.localEulerAngles     = new Vector3(-15f, 0, 0);
            if (footL)     footL.localEulerAngles     = new Vector3(-10f, 0, 0);
            // Right leg (landing leg): driven high forward (up to 75 degrees)
            if (thighR)    thighR.localEulerAngles    = new Vector3(75f, 0, 0);
            if (shinR)     shinR.localEulerAngles     = new Vector3(-60f, 0, 0);
            if (footR)     footR.localEulerAngles     = new Vector3(5f, 0, 0);
            // Arms: massive scissor swing to hold balance during long bound
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-80f, 0, 0);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(45f, 0, 0);
            if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(-45f, 0, 0);
            if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(-30f, 0, 0);
        }

        private void _ApplyHurdleClearancePose(float t)
        {
            // Torso: forward chest compression over thigh (up to -38 degrees at hurdle peak)
            float compression = t < 0.5f ? Mathf.Lerp(-10f, -38f, t / 0.5f) : Mathf.Lerp(-38f, -12f, (t - 0.5f) / 0.5f);
            if (torso) torso.localEulerAngles = new Vector3(compression, 0, 0);
            if (head)  head.localEulerAngles  = new Vector3(-compression * 0.35f, 0, 0);

            // Lead leg (Left leg): drives high, extends straight over the bar, then touchdowns
            float thighL_x, shinL_x, footL_x;
            if (t < 0.5f)
            {
                // Ascending / crossing phase: hip flexed high, knee fully extended over bar
                thighL_x = Mathf.Lerp(25f, 85f, t / 0.5f);
                shinL_x  = Mathf.Lerp(-50f, -10f, t / 0.5f); // Straight leg sweep
                footL_x  = 18f; // Dorsiflexion to protect heel
            }
            else
            {
                // Descending / touchdown phase: leg snaps down rapidly for recovery
                thighL_x = Mathf.Lerp(85f, -15f, (t - 0.5f) / 0.5f);
                shinL_x  = Mathf.Lerp(-10f, -25f, (t - 0.5f) / 0.5f);
                footL_x  = Mathf.Lerp(18f, -12f, (t - 0.5f) / 0.5f); // Plantarflexion for ground touchdown
            }

            // Trail leg (Right leg): abducts horizontally and sweeps outward-forward
            float thighR_x, thighR_y, thighR_z, shinR_x;
            if (t < 0.3f)
            {
                // Initial trail lift: leg trailing behind
                thighR_x = Mathf.Lerp(-25f, -10f, t / 0.3f);
                thighR_y = 0f;
                thighR_z = 0f;
                shinR_x  = -35f;
            }
            else if (t < 0.7f)
            {
                // Hurdle peak crossover: Trail leg horizontal abduction (IAAF rule clearance sweep)
                float localT = (t - 0.3f) / 0.4f;
                thighR_x = Mathf.Lerp(-10f, 15f, localT);
                thighR_y = Mathf.Lerp(0f, -85f, localT); // Outward knee abduction
                thighR_z = Mathf.Lerp(0f, 40f, localT);  // High ankle lift
                shinR_x  = Mathf.Lerp(-35f, -95f, localT); // Tucked tight
            }
            else
            {
                // Trail snap: leg sweeps forward to resume next stride
                float localT = (t - 0.7f) / 0.3f;
                thighR_x = Mathf.Lerp(15f, 65f, localT); // Active high knee drive out of hurdle
                thighR_y = Mathf.Lerp(-85f, 0f, localT);
                thighR_z = Mathf.Lerp(40f, 0f, localT);
                shinR_x  = Mathf.Lerp(-95f, -50f, localT);
            }

            _SetLocalX(thighL, thighL_x); _SetLocalX(shinL, shinL_x); _SetLocalX(footL, footL_x);
            _SetLocalX(thighR, thighR_x); _SetLocalX(shinR, shinR_x);
            if (thighR) thighR.localEulerAngles = new Vector3(thighR_x, thighR_y, thighR_z);

            // Arms: the arm OPPOSITE the lead (left) leg — the right — drives forward and
            // down to meet the lead toe; the left arm sweeps back for balance.
            // (+X swings the arm forward on this rig; the old authoring sent the left
            // arm to −115°, i.e. straight up behind the head.)
            float armPhase = t < 0.5f ? t / 0.5f : 1f - (t - 0.5f) / 0.5f;
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(Mathf.Lerp(40f, 95f, armPhase), -35f, 0f);
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(Mathf.Lerp(-20f, -55f, armPhase), 15f, 0f);
        }

        // ── Public API ─────────────────────────────────────────────────────────────
        public void SetSpeed(float ms)   => speed   = Mathf.Clamp(ms, 0f, 12f);
        public void SetFatigue(float f)  => fatigue = IsIronWillActive ? 0f : Mathf.Clamp01(f);
        /// <summary>Override the internally-derived effort value for one frame.
        /// Useful during the start-sequence when effort is maximal before speed peaks.</summary>
        public void SetEffort(float e)   => effort  = Mathf.Clamp01(e);

        public void ResetToRestPose()
        {
            foreach (var kv in _restRot) if (kv.Key) kv.Key.localRotation = kv.Value;
            foreach (var kv in _restPos) if (kv.Key) kv.Key.localPosition = kv.Value;
        }

        /// <summary>Triggers active RPG skills from Flutter bridge.</summary>
        public void ActivateSkill(string skillId)
        {
            GameLog.Log($"[AthleteSkill] Activating skill: {skillId}");
            switch (skillId.ToLowerInvariant())
            {
                case "adrenaline_overdrive":
                    StartCoroutine(AdrenalineOverdriveCoroutine());
                    break;
                case "aerobic_lung_matrix":
                    fatigue = Mathf.Max(0f, fatigue - 0.35f);
                    var solver = GetComponent<MetabolicBioSolver>();
                    if (solver != null)
                    {
                        // Direct lactate drop
                        solver.bloodLactate = Mathf.Max(1.2f, solver.bloodLactate - 5f);
                    }
                    break;
                case "zone_focus":
                    StartCoroutine(ZoneFocusCoroutine());
                    break;
                case "kinetic_surge":
                    StartCoroutine(KineticSurgeCoroutine());
                    break;
                case "wind_rider":
                    StartCoroutine(WindRiderCoroutine());
                    break;
                case "iron_will":
                    StartCoroutine(IronWillCoroutine());
                    break;
                case "hyperdrive":
                    StartCoroutine(HyperdriveCoroutine());
                    break;
                case "oxygenation_surge":
                    StartCoroutine(OxygenationSurgeCoroutine());
                    break;
                case "zen_transcendence":
                    StartCoroutine(ZenTranscendenceCoroutine());
                    break;
            }
        }

        /// <summary>
        /// Appends procedural stride scaling adjustment for penultimate/takeoff steps.
        /// Type can be "normal", "stutter" (shorten steps), or "stretch" (lengthen steps).
        /// </summary>
        public void ApplyStrideAdjustment(string type)
        {
            if (string.Equals(type, "stutter", System.StringComparison.OrdinalIgnoreCase))
            {
                strideScaleX = Random.Range(0.70f, 0.85f); // zkrácení kroku o 15-30%
                strideScaleY = Random.Range(0.85f, 0.95f);
            }
            else if (string.Equals(type, "stretch", System.StringComparison.OrdinalIgnoreCase))
            {
                strideScaleX = Random.Range(1.10f, 1.20f); // prodloužení kroku o 10-20%
                strideScaleY = Random.Range(1.05f, 1.15f);
            }
            else
            {
                strideScaleX = 1.0f;
                strideScaleY = 1.0f;
            }
        }

        private System.Collections.IEnumerator AdrenalineOverdriveCoroutine()
        {
            float originalFreq = strideFreqMult;
            float originalAmp = strideAmpMult;

            strideFreqMult *= 1.20f;
            strideAmpMult *= 1.15f;
            
            // Trigger sonic boom visual flash
            if (_kitApplicator != null)
            {
                _kitApplicator.FlashEmissive(Color.red * 2.0f, 3.0f);
            }

            yield return new WaitForSeconds(3.0f);

            strideFreqMult = originalFreq;
            strideAmpMult = originalAmp;
            fatigue = Mathf.Clamp01(fatigue + 0.25f); // fatigue penalty
        }

        private System.Collections.IEnumerator ZoneFocusCoroutine()
        {
            float originalTimeScale = Time.timeScale;
            Time.timeScale = 0.50f; // Bullet-time slowdown!
            
            if (_kitApplicator != null)
            {
                _kitApplicator.FlashEmissive(Color.cyan * 2.0f, 2.0f);
            }

            yield return new WaitForSecondsRealtime(2.0f); // 2 seconds of real time!

            Time.timeScale = originalTimeScale;
        }

        private System.Collections.IEnumerator KineticSurgeCoroutine()
        {
            IsKineticSurgeActive = true;
            float originalAmp = strideAmpMult;
            strideAmpMult *= 1.20f;

            if (_kitApplicator != null)
            {
                _kitApplicator.FlashEmissive(new Color(1.0f, 0.84f, 0.0f) * 2.0f, 4.0f);
            }

            yield return new WaitForSeconds(4.0f);

            strideAmpMult = originalAmp;
            IsKineticSurgeActive = false;
        }

        private System.Collections.IEnumerator WindRiderCoroutine()
        {
            IsWindRiderActive = true;

            if (_kitApplicator != null)
            {
                _kitApplicator.FlashEmissive(Color.cyan * 2.0f, 5.0f);
            }

            yield return new WaitForSeconds(5.0f);

            IsWindRiderActive = false;
        }

        private System.Collections.IEnumerator IronWillCoroutine()
        {
            IsIronWillActive = true;
            float originalFatigue = fatigue;
            fatigue = 0f;

            if (_kitApplicator != null)
            {
                _kitApplicator.FlashEmissive(Color.white * 2.0f, 6.0f);
            }

            yield return new WaitForSeconds(6.0f);

            IsIronWillActive = false;
        }

        private System.Collections.IEnumerator HyperdriveCoroutine()
        {
            IsHyperdriveActive = true;
            float originalFreq = strideFreqMult;
            float originalAmp = strideAmpMult;

            strideFreqMult *= 1.25f;
            strideAmpMult *= 1.15f;

            if (_kitApplicator != null)
            {
                _kitApplicator.FlashEmissive(Color.cyan * 3.0f, 3.0f);
            }

            yield return new WaitForSeconds(3.0f);

            strideFreqMult = originalFreq;
            strideAmpMult = originalAmp;
            IsHyperdriveActive = false;
        }

        private System.Collections.IEnumerator OxygenationSurgeCoroutine()
        {
            IsOxygenationSurgeActive = true;
            
            fatigue = Mathf.Max(0f, fatigue - 0.20f);
            var solver = GetComponent<MetabolicBioSolver>();
            if (solver != null)
            {
                solver.bloodLactate = Mathf.Max(1.2f, solver.bloodLactate - 3f);
            }

            if (StadiumRaceController.Instance != null && StadiumRaceController.Instance.RaceEngine != null)
            {
                StadiumRaceController.Instance.RaceEngine.RestoreEnergy(0.20f);
            }

            if (_kitApplicator != null)
            {
                _kitApplicator.FlashEmissive(new Color(0.0f, 1.0f, 0.8f) * 2.0f, 6.0f);
            }

            yield return new WaitForSeconds(6.0f);

            IsOxygenationSurgeActive = false;
        }

        private System.Collections.IEnumerator ZenTranscendenceCoroutine()
        {
            IsZenTranscendenceActive = true;

            if (_kitApplicator != null)
            {
                _kitApplicator.FlashEmissive(new Color(0.96f, 0.45f, 0.71f) * 2.5f, 5.0f);
            }

            yield return new WaitForSeconds(5.0f);

            IsZenTranscendenceActive = false;
        }

        // ── Core animation ──────────────────────────────────────────────────────────
        private void _Animate(
            (float spd, float sps, float thigh, float knee, float arm,
             float lean, float hipYaw, float pelvisTilt) g,
            float dt)
        {
            // Idle breathing & micro-sway vs dynamic running gait
            if (speed < 0.15f)
            {
                float idleSway = Mathf.Sin(Time.time * 1.4f) * 0.006f;
                float idleBreath = Mathf.Sin(Time.time * 2.2f) * 0.012f;

                if (hip != null)
                {
                    hip.localPosition = new Vector3(idleSway, idleBreath * 0.4f, 0f);
                    hip.localEulerAngles = new Vector3(0f, Mathf.Sin(Time.time * 0.9f) * 1.5f, 0f);
                }
                if (torso != null) torso.localEulerAngles = new Vector3(Mathf.Sin(Time.time * 2.2f) * 1.2f, 0f, 0f);
                if (chest != null)
                {
                    Vector3 restPos = _restPos.ContainsKey(chest) ? _restPos[chest] : Vector3.zero;
                    chest.localPosition = restPos + new Vector3(0f, idleBreath, idleBreath * 1.2f);
                }
                if (head != null) head.localEulerAngles = new Vector3(Mathf.Sin(Time.time * 1.1f) * 2f, Mathf.Sin(Time.time * 0.7f) * 3f, 0f);

                // Relaxed standing legs
                _SetLocalX(thighL, 0f); _SetLocalX(shinL, 0f); _SetLocalX(footL, 0f);
                _SetLocalX(thighR, 0f); _SetLocalX(shinR, 0f); _SetLocalX(footR, 0f);

                // Relaxed arms by side
                float armBreathe = Mathf.Sin(Time.time * 2.2f) * 1.5f;
                if (upperArmL) upperArmL.localEulerAngles = new Vector3(-armBreathe, 0f, 6f);
                if (upperArmR) upperArmR.localEulerAngles = new Vector3(-armBreathe, 0f, -6f);
                if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(-12f, 0f, 0f);
                if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(-12f, 0f, 0f);
                return;
            }

            float speedFrac = Mathf.Clamp01(speed / 12f);

            float fatigueFreqMult    = 1f - fatigue * 0.14f;
            float fatigueAmpMult     = 1f - fatigue * 0.12f;
            float fatigueArmCarriage = fatigue * 8f;
            float fatigueRise        = fatigue * 4f;

            float freq = g.sps * Mathf.PI * 2f * strideFreqMult * fatigueFreqMult;
            
            // Adjust stride cadence and length under starting block clearance phase
            float currentThighMult = strideAmpMult;
            if (blockClearanceFactor < 1f)
            {
                freq *= Mathf.Lerp(1.22f, 1f, blockClearanceFactor);
                currentThighMult *= Mathf.Lerp(0.78f, 1f, blockClearanceFactor);
            }
            
            _phase = (_phase + freq * dt) % (Mathf.PI * 2f);

            float breathRate = Mathf.Lerp(0.4f, 2.2f, effort);
            _breathPhase = (_breathPhase + breathRate * Mathf.PI * 2f * dt) % (Mathf.PI * 2f);
            float breath = Mathf.Sin(_breathPhase) * Mathf.Lerp(0.8f, 3.8f, effort);

            float targetLean;
            if (forwardLeanOverrideDeg >= 0f)
            {
                // The race has worked out the lean from the athlete's acceleration
                // and handed the trunk its share of it.
                targetLean = forwardLeanOverrideDeg * leanMult + fatigueRise;
            }
            else if (blockClearanceFactor < 1f)
            {
                // Start with a massive 42-degree drive-phase acceleration lean, smoothly easing up
                float launchLean = Mathf.Lerp(42f, g.lean, blockClearanceFactor);
                targetLean = launchLean * leanMult + fatigueRise;
            }
            else
            {
                targetLean = g.lean * leanMult + fatigueRise;
            }
            if (finishLineDip) targetLean += 25f;
            targetLean += hurdleStumbleFactor * 35f;
            _leanAngle = Mathf.Lerp(_leanAngle, -targetLean, dt * 8f);

            // Natural vertical bounce & spring-mass oscillation
            float bounce = Mathf.Abs(Mathf.Sin(_phase)) * Mathf.Lerp(0.005f, 0.052f, speedFrac);
            _verticalBob = Mathf.Lerp(_verticalBob, bounce, dt * 18f);

            // Loss of core stability increases lateral sway under high fatigue
            float currentLateralSwayAmt = Mathf.Lerp(0.018f, 0.038f, fatigue);
            float lateralSway = Mathf.Sin(_phase) * Mathf.Lerp(0.004f, currentLateralSwayAmt, speedFrac);
            float pelvisTilt  = Mathf.Sin(_phase) * g.pelvisTilt * fatigueAmpMult;

            float targetHipYaw = Mathf.Sin(_phase + Mathf.PI * 0.5f) * g.hipYaw;
            _hipYaw = Mathf.Lerp(_hipYaw, targetHipYaw, dt * 14f);

            if (hip != null)
            {
                hip.localPosition    = new Vector3(lateralSway, _verticalBob, 0f);
                hip.localEulerAngles = new Vector3(0f, _hipYaw, pelvisTilt);
            }
            if (pelvis != null) pelvis.localEulerAngles = new Vector3(0f, 0f, -pelvisTilt * 0.55f - curveLean * 0.8f);
            if (torso  != null)
            {
                torso.localEulerAngles  = new Vector3(_leanAngle, -_hipYaw * 0.48f, -curveLean);
                
                // Stagger lean offset
                if (staggerFactor > 0.01f)
                {
                    torso.localEulerAngles += new Vector3(staggerLeanDir.z * staggerFactor * 25f, 0f, staggerLeanDir.x * staggerFactor * 25f);
                }
                
                // Jersey flapping micro-vibrations under high wind resistance
                if (speed > 3.5f)
                {
                    float flappingFreq = Mathf.Lerp(16f, 48f, (speed - 3.5f) / 8.5f);
                    float flappingAmp = Mathf.Lerp(0.03f, 0.14f, (speed - 3.5f) / 8.5f);
                    float flapX = Mathf.Sin(Time.time * flappingFreq) * flappingAmp;
                    float flapZ = Mathf.Cos(Time.time * flappingFreq * 1.3f) * flappingAmp;
                    torso.localEulerAngles += new Vector3(flapX, 0f, flapZ);
                }
            }
            if (chest  != null)
            {
                chest.localEulerAngles  = new Vector3(breath * 0.35f, 0, 0);
                
                // Physical chest heave breathing expansion
                Vector3 restPos = _restPos.ContainsKey(chest) ? _restPos[chest] : Vector3.zero;
                float heaveForward = Mathf.Max(0f, Mathf.Sin(_breathPhase)) * Mathf.Lerp(0.003f, 0.028f, effort);
                float heaveUp = Mathf.Max(0f, Mathf.Sin(_breathPhase)) * Mathf.Lerp(0.002f, 0.018f, effort);
                chest.localPosition = restPos + new Vector3(0f, heaveUp, heaveForward);
            }
            if (head   != null)
            {
                // Vestibulo-ocular reflex: head stabilizes against vertical bounce
                float headBob = -Mathf.Sin(_phase * 2f) * 1.4f * speedFrac;
                float fatigueRoll = fatigue > 0.6f ? Mathf.Sin(_phase) * (fatigue - 0.6f) * 15f : 0f;
                float fatigueTilt = fatigue > 0.6f ? Mathf.Cos(_phase * 2f) * (fatigue - 0.6f) * 8f : 0f;
                
                float currentAsymmetry = fatigue > 0.85f ? (fatigue - 0.85f) * 0.4f : 0f;
                float headTilt = currentAsymmetry * 25f;
                
                float staggerHeadZ = staggerFactor * 15f;
                float staggerHeadX = staggerFactor * 10f;
                
                head.localEulerAngles = new Vector3(-_leanAngle * 0.32f + headBob + effort * 3f + fatigueTilt + staggerHeadZ, fatigueRoll * 0.5f, fatigueRoll + headTilt + staggerHeadX);
            }
            if (neck != null) neck.localEulerAngles = new Vector3(breath * 0.22f + effort * 2.5f, 0, 0);

            // ── Legs (Frontside Knee Drive + Triple Extension) ───────────────
            float thighAmp = g.thigh * currentThighMult * fatigueAmpMult * strideScaleX;
            float kneeAmp  = g.knee  * strideAmpMult * fatigueAmpMult * strideScaleY;

            var bioSolver = GetComponent<MetabolicBioSolver>();
            bool isCramped = bioSolver != null && bioSolver.hasLactateCramp;

            float fatigueAsym = fatigue > 0.85f ? (fatigue - 0.85f) * 0.35f : 0f;
            if (isCramped) fatigueAsym = Mathf.Max(fatigueAsym, 0.65f);

            float leftLegMultiplier = 1f - fatigueAsym * 0.8f;

            // Frontside high knee lift with steep upward punch and snap-down claw
            float sinL = Mathf.Sin(_phase);
            float sinR = Mathf.Sin(_phase + Mathf.PI);

            float thighL_x = (sinL > 0f ? Mathf.Pow(sinL, 0.88f) : -Mathf.Pow(-sinL, 1.15f) * 0.65f) * thighAmp * leftLegMultiplier;
            float thighR_x = (sinR > 0f ? Mathf.Pow(sinR, 0.88f) : -Mathf.Pow(-sinR, 1.15f) * 0.65f) * thighAmp;

            // Tight heel recovery under ischium during swing phase
            float shinL_x = -Mathf.Max(0f, Mathf.Sin(_phase + 0.65f)) * kneeAmp * leftLegMultiplier;
            float shinR_x = -Mathf.Max(0f, Mathf.Sin(_phase + Mathf.PI + 0.65f)) * kneeAmp;

            if (blockClearanceFactor < 1f)
            {
                // Heels stay low out of the blocks: there is no time to cycle them
                // under the hip while the athlete is still driving.
                float lowHeelLimit = Mathf.Lerp(0.45f, 1f, blockClearanceFactor);
                shinL_x *= lowHeelLimit;
                shinR_x *= lowHeelLimit;
            }

            // Ankle: Dorsiflexion in swing (+18°), plantarflexion at toe-off (-24°)
            float footL_x = Mathf.Cos(_phase) * Mathf.Lerp(10f, 26f, speedFrac);
            float footR_x = Mathf.Cos(_phase + Mathf.PI) * Mathf.Lerp(10f, 26f, speedFrac);

            if (isCramped) footL_x = -18f;

            if (isHurdler)
            {
                float hp = (_phase % (Mathf.PI * 2f)) / (Mathf.PI * 2f);
                if (hp < 0.15f)
                {
                    thighL_x += Mathf.Lerp(30f, 0f, hp / 0.15f);
                    shinL_x  -= 14f;
                    footL_x  += 12f;
                }
                else if (hp > 0.55f && hp < 0.70f)
                {
                    thighL_x -= 14f;
                    if (thighL) thighL.localEulerAngles += new Vector3(0f, -40f, 0f);
                }
            }

            // Coordinated Leg stance ground contact IK
            _GroundContactIK(ref footL_x, ref shinL_x, ref thighL_x, _phase);
            _GroundContactIK(ref footR_x, ref shinR_x, ref thighR_x, _phase + Mathf.PI);

            // Smoothing has to keep pace with the cadence it is smoothing.
            //
            // A fixed rate is a low-pass filter on a signal whose frequency rises
            // with speed, so the faster the athlete ran the less they moved: at
            // 4.7 steps a second the arms reached 43 % of their authored swing and
            // the thighs 56 %, while the shins — which were never filtered — kept
            // their full range, so the knee angles came apart as well. Scaling the
            // rate with the stride keeps the attenuation the same at every speed:
            // enough to take the step out of a pose change, not enough to eat the
            // stride.
            float poseSmooth = Mathf.Max(14f, freq * 2.2f);

            _smoothThighLX = Mathf.Lerp(_smoothThighLX, thighL_x, dt * poseSmooth);
            _smoothThighRX = Mathf.Lerp(_smoothThighRX, thighR_x, dt * poseSmooth);

            _SetLocalX(thighL, _smoothThighLX);  _SetLocalX(shinL, shinL_x);  _SetLocalX(footL, footL_x);
            _SetLocalX(thighR, _smoothThighRX);  _SetLocalX(shinR, shinR_x);  _SetLocalX(footR, footR_x);

            if (toeL) _SetLocalX(toeL, Mathf.Clamp(-footL_x * 0.45f, -22f, 22f));
            if (toeR) _SetLocalX(toeR, Mathf.Clamp(-footR_x * 0.45f, -22f, 22f));

            // ── Arms (Elbow Lock & Counter-Rotation) ─────────────────────────
            float armAmp  = g.arm * armSwingMult * fatigueAmpMult;
            float armL_x  = -Mathf.Sin(_phase + Mathf.PI) * armAmp;
            float armR_x  = -Mathf.Sin(_phase) * armAmp;

            // In sprint, lock elbows at sharp 90-degree angle
            float elbBase = Mathf.Lerp(65f, 92f, speedFrac);
            float elbowL  = -(elbBase + Mathf.Sin(_phase + Mathf.PI) * Mathf.Lerp(14f, 4f, speedFrac));
            float elbowR  = -(elbBase + Mathf.Sin(_phase) * Mathf.Lerp(14f, 4f, speedFrac));
            float inY     = Mathf.Lerp(0f, 6f + fatigueArmCarriage, speedFrac);

            // Stumble/stagger arm carriage adjustments
            if (staggerFactor > 0.01f)
            {
                armL_x -= staggerFactor * 35f;
                armR_x -= staggerFactor * 35f;
                elbowL -= staggerFactor * 30f;
                elbowR -= staggerFactor * 30f;
            }
            if (hurdleStumbleFactor > 0.01f)
            {
                armL_x -= hurdleStumbleFactor * 40f;
                armR_x -= hurdleStumbleFactor * 30f;
                elbowL -= hurdleStumbleFactor * 25f;
            }

            _smoothArmLX  = Mathf.Lerp(_smoothArmLX,  armL_x, dt * poseSmooth);
            _smoothArmRX  = Mathf.Lerp(_smoothArmRX,  armR_x, dt * poseSmooth);
            _smoothElbowL = Mathf.Lerp(_smoothElbowL, elbowL, dt * poseSmooth);
            _smoothElbowR = Mathf.Lerp(_smoothElbowR, elbowR, dt * poseSmooth);

            if (finishLineDip)
            {
                // Arms flung back and down as the chest is thrown at the line.
                //
                // The angle is +30, not the -75 that "negative sweeps behind the
                // back" implies, because by this point the torso is folded about 50°
                // forward and the arms hang from shoulders that are already ahead of
                // the hips. Swept through the whole range on the rig, -75 puts the
                // hands 0.18 m IN FRONT of the hips and 0.64 m above them — arms
                // raised, which reads as celebrating rather than dipping. +30 is the
                // lowest the hands get while still trailing behind the shoulders.
                float armBackL = Mathf.Lerp(_smoothArmLX, 30f, 8f * dt);
                float armBackR = Mathf.Lerp(_smoothArmRX, 30f, 8f * dt);
                float elbowBackL = Mathf.Lerp(_smoothElbowL, -10f, 8f * dt);
                float elbowBackR = Mathf.Lerp(_smoothElbowR, -10f, 8f * dt);

                // Flared out, the way a dip throws the arms wide of the body.
                if (upperArmL) upperArmL.localEulerAngles = new Vector3(armBackL, -inY, 28f);
                if (upperArmR) upperArmR.localEulerAngles = new Vector3(armBackR,  inY, -28f);
                if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(elbowBackL, 0, 0);
                if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(elbowBackR, 0, 0);
            }
            else
            {
                if (upperArmL) upperArmL.localEulerAngles = new Vector3(_smoothArmLX, -inY, staggerFactor * -45f);
                if (upperArmR) upperArmR.localEulerAngles = new Vector3(_smoothArmRX,  inY, staggerFactor * 45f);
                if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(_smoothElbowL, 0, 0);
                if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(_smoothElbowR, 0, 0);
            }

            float wZ = Mathf.Lerp(0f, -12f, speedFrac);
            if (handL) handL.localEulerAngles = new Vector3(-15f, Mathf.Sin(_phase) * 6f, wZ);
            if (handR) handR.localEulerAngles = new Vector3(-15f, Mathf.Sin(_phase + Mathf.PI) * 6f, -wZ);

            // Shrug up shoulders under fatigue to express muscular neck tension
            float shrug = Mathf.Lerp(0f, 10f, effort * 0.4f + fatigue * 0.6f);
            // Shoulder counter-rotation opposite to pelvis yaw (Hinrichs 1987):
            // at sprint speed the shoulder girdle rotates ~0.55× counter to the hip.
            float shoulderCounterYaw = -_hipYaw * 0.55f;
            if (shoulderL) shoulderL.localEulerAngles = new Vector3(0f,  shoulderCounterYaw, -shrug);
            if (shoulderR) shoulderR.localEulerAngles = new Vector3(0f, -shoulderCounterYaw,  shrug);

            // ── Dynamic Hair/Ponytail Physics ──────────────────────────────
            if (ponytailBone != null)
            {
                // Ponytail swings in response to vertical bobbing and lateral hips sway
                float swingFreq = speed > 0.1f ? (g.sps * 2f) : 1.6f;
                float verticalOsc = Mathf.Cos(_phase * 2f) * Mathf.Lerp(2f, 15f, speedFrac);
                float lateralOsc = Mathf.Sin(_phase) * Mathf.Lerp(3f, 25f, speedFrac);
                
                // Trail backward in wind based on running speed
                float windAngle = Mathf.Lerp(12f, 65f, speedFrac);
                
                // Spring damping simulation (lag behind torso/head rotation)
                Quaternion restRot = _restRot.ContainsKey(ponytailBone) ? _restRot[ponytailBone] : Quaternion.identity;
                Quaternion targetRot = restRot * Quaternion.Euler(windAngle + verticalOsc, lateralOsc, 0f);
                ponytailBone.localRotation = Quaternion.Slerp(ponytailBone.localRotation, targetRot, dt * 10f);
            }
            
            if (hairLeft != null)
            {
                // Left braid/hair strand sways laterally
                float lateralOsc = Mathf.Sin(_phase + 0.5f) * Mathf.Lerp(1f, 12f, speedFrac);
                float windAngle = Mathf.Lerp(2f, 22f, speedFrac);
                Quaternion restRot = _restRot.ContainsKey(hairLeft) ? _restRot[hairLeft] : Quaternion.identity;
                Quaternion targetRot = restRot * Quaternion.Euler(windAngle, lateralOsc, lateralOsc * 0.5f);
                hairLeft.localRotation = Quaternion.Slerp(hairLeft.localRotation, targetRot, dt * 8f);
            }
            
            if (hairRight != null)
            {
                // Right braid/hair strand sways laterally
                float lateralOsc = Mathf.Sin(_phase + Mathf.PI + 0.5f) * Mathf.Lerp(1f, 12f, speedFrac);
                float windAngle = Mathf.Lerp(2f, 22f, speedFrac);
                Quaternion restRot = _restRot.ContainsKey(hairRight) ? _restRot[hairRight] : Quaternion.identity;
                Quaternion targetRot = restRot * Quaternion.Euler(windAngle, lateralOsc, -lateralOsc * 0.5f);
                hairRight.localRotation = Quaternion.Slerp(hairRight.localRotation, targetRot, dt * 8f);
            }

            // ── Dynamic Shorts Flapping ──────────────────────────────────
            if (speed > 3f)
            {
                float flapFreq = Mathf.Lerp(18f, 50f, (speed - 3f) / 9f);
                float flapAmp = Mathf.Lerp(0.5f, 2.8f, (speed - 3f) / 9f);
                float flapX = Mathf.Sin(Time.time * flapFreq) * flapAmp;
                float flapY = Mathf.Cos(Time.time * flapFreq * 1.2f) * flapAmp;
                
                if (_leftShortLeg != null)
                {
                    _leftShortLeg.localRotation *= Quaternion.Euler(flapX, flapY, 0f);
                }
                if (_rightShortLeg != null)
                {
                    _rightShortLeg.localRotation *= Quaternion.Euler(-flapX, -flapY, 0f);
                }
            }
        }

        // ── Jump event poses ──────────────────────────────────────────────────────
        /// <summary>
        /// Board takeoff: explosive drive-off — planted foot, lead knee drives high,
        /// arms sweep up for momentum transfer.
        /// Based on IAAF coaching manual takeoff mechanics (Hay 1994).
        /// </summary>
        private void _ApplyJumpTakeoffPose()
        {
            // Torso: powerful forward lean into the jump (18-22°)
            if (torso)     torso.localEulerAngles     = new Vector3(-20f, 0, 0);
            if (head)      head.localEulerAngles       = new Vector3(10f, 0, 0);
            // Takeoff (drive) leg — nearly straight, plantarflexed, pushing off
            if (thighL)    thighL.localEulerAngles    = new Vector3(-15f, 0, 0);
            if (shinL)     shinL.localEulerAngles     = new Vector3(-10f, 0, 0);
            if (footL)     footL.localEulerAngles     = new Vector3(-20f, 0, 0); // plantarflexion
            // Lead (free) leg: high knee drive (90°)
            if (thighR)    thighR.localEulerAngles    = new Vector3(90f, 0, 0);
            if (shinR)     shinR.localEulerAngles     = new Vector3(-75f, 0, 0);
            if (footR)     footR.localEulerAngles     = new Vector3(10f, 0, 0);
            // Arms: simultaneous forward-upward drive for lift
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-120f, 0, 12f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-120f, 0, -12f);
            if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(-90f, 0, 0);
            if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(-90f, 0, 0);
        }

        /// <summary>
        /// Flight / hang phase: airborne after takeoff.
        /// Classic long jump "hang" technique: arms wide, legs trail behind before
        /// being swept forward for landing. Torso is upright / slightly arched.
        /// For Triple Jump this is used during the hop and step phases.
        /// </summary>
        private void _ApplyJumpFlightPose()
        {
            // Torso: slight arch backward to extend flight parabola
            if (torso)     torso.localEulerAngles     = new Vector3(8f, 0, 0);
            if (head)      head.localEulerAngles       = new Vector3(-8f, 0, 0);
            if (pelvis)    pelvis.localEulerAngles     = new Vector3(-5f, 0, 0);
            // Legs: extended back and apart (hang technique)
            if (thighL)    thighL.localEulerAngles    = new Vector3(-30f, 0, 4f);
            if (shinL)     shinL.localEulerAngles     = new Vector3(-15f, 0, 0);
            if (footL)     footL.localEulerAngles     = new Vector3(-10f, 0, 0);
            if (thighR)    thighR.localEulerAngles    = new Vector3(-30f, 0, -4f);
            if (shinR)     shinR.localEulerAngles     = new Vector3(-15f, 0, 0);
            if (footR)     footR.localEulerAngles     = new Vector3(-10f, 0, 0);
            // Arms: wide sweep for balance and hang
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-60f,  -80f, 0f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-60f,   80f, 0f);
            if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(-20f, 0, 0);
            if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(-20f, 0, 0);
        }

        /// <summary>
        /// Landing pose: feet-first into the pit.
        /// Both heels forward of the body CoM, knees slightly bent, arms swept
        /// back to avoid sit-back (which would shorten the mark).
        /// Body is compressed forward over thighs at impact.
        /// </summary>
        private void _ApplyJumpLandingPose()
        {
            // Torso: forward over the thighs to avoid sit-back
            if (torso)     torso.localEulerAngles     = new Vector3(-35f, 0, 0);
            if (head)      head.localEulerAngles       = new Vector3(20f, 0, 0);
            // Both legs: extended forward and together, heels leading
            if (thighL)    thighL.localEulerAngles    = new Vector3(65f, 0, 3f);
            if (shinL)     shinL.localEulerAngles     = new Vector3(-20f, 0, 0);
            if (footL)     footL.localEulerAngles     = new Vector3(15f, 0, 0); // dorsiflexion
            if (thighR)    thighR.localEulerAngles    = new Vector3(65f, 0, -3f);
            if (shinR)     shinR.localEulerAngles     = new Vector3(-20f, 0, 0);
            if (footR)     footR.localEulerAngles     = new Vector3(15f, 0, 0);
            // Arms: sweep back and down to carry body over the landing mark
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(40f, -20f, 0f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(40f,  20f, 0f);
            if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(-45f, 0, 0);
            if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(-45f, 0, 0);
        }

        /// <summary>Sets the post-race emotional reaction (winner celebration,
        /// exhaustion collapse, …). Cleared automatically when the athlete
        /// returns to the blocks for the next race.</summary>
        public void SetPostRaceReaction(PostRaceReaction reaction)
        {
            postRaceReaction = reaction;
            _postRaceClock = 0f;
        }

        /// <summary>
        /// Post-race body language. All angles follow the rig convention
        /// (character faces local −Z): torso/head negative X = bow forward,
        /// positive X = lean back.
        /// </summary>
        private void _ApplyPostRaceReactionPose()
        {
            float c = _postRaceClock;
            switch (postRaceReaction)
            {
                case PostRaceReaction.Celebration:
                {
                    // Arms-up V, head back, bouncing on the spot.
                    float bounce = Mathf.Abs(Mathf.Sin(c * 6.5f)) * 0.055f;
                    if (hip)       hip.localPosition          = new Vector3(0f, bounce, 0f);
                    if (torso)     torso.localEulerAngles     = new Vector3(6f, Mathf.Sin(c * 2.1f) * 6f, 0f);
                    if (head)      head.localEulerAngles      = new Vector3(9f, 0f, 0f);
                    if (upperArmL) upperArmL.localEulerAngles = new Vector3(-152f, 0f, 32f);
                    if (upperArmR) upperArmR.localEulerAngles = new Vector3(-152f, 0f, -32f);
                    if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(-12f, 0f, 0f);
                    if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(-12f, 0f, 0f);
                    if (thighL)    thighL.localEulerAngles    = new Vector3(7f, 0f, 0f);
                    if (thighR)    thighR.localEulerAngles    = new Vector3(7f, 0f, 0f);
                    if (shinL)     shinL.localEulerAngles     = new Vector3(-12f, 0f, 0f);
                    if (shinR)     shinR.localEulerAngles     = new Vector3(-12f, 0f, 0f);
                    break;
                }
                case PostRaceReaction.ChampionPose:
                {
                    // Usain Bolt's iconic Lightning Bolt victory pose.
                    if (hip)       hip.localPosition          = new Vector3(0f, -0.05f, 0f);
                    if (torso)     torso.localEulerAngles     = new Vector3(15f, -20f, 0f); // Leaned back, rotated left
                    if (head)      head.localEulerAngles      = new Vector3(20f, -15f, 0f); // Looking up-left
                    if (upperArmL) upperArmL.localEulerAngles = new Vector3(-130f, 0f, 60f); // Left arm fully extended pointing up-left
                    if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(-5f, 0f, 0f);   // Straight
                    if (upperArmR) upperArmR.localEulerAngles = new Vector3(45f, -40f, -30f); // Right arm bent across chest (+X = forward on this rig)
                    if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(-85f, 0f, 0f);
                    if (thighL)    thighL.localEulerAngles    = new Vector3(15f, 0f, 10f); // Wide stance
                    if (thighR)    thighR.localEulerAngles    = new Vector3(-5f, 0f, -10f);
                    if (shinL)     shinL.localEulerAngles     = new Vector3(-10f, 0f, 0f);
                    if (shinR)     shinR.localEulerAngles     = new Vector3(-15f, 0f, 0f);
                    break;
                }
                case PostRaceReaction.Relief:
                {
                    // Hands on hips, chest open, slow recovery breathing.
                    float breathe = Mathf.Sin(c * 2.4f) * 2.5f;
                    if (hip)       hip.localPosition          = Vector3.zero;
                    if (torso)     torso.localEulerAngles     = new Vector3(3f + breathe * 0.4f, 0f, 0f);
                    if (head)      head.localEulerAngles      = new Vector3(6f, 0f, 0f);
                    if (upperArmL) upperArmL.localEulerAngles = new Vector3(12f, 0f, 56f);
                    if (upperArmR) upperArmR.localEulerAngles = new Vector3(12f, 0f, -56f);
                    if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(-96f, 0f, 0f);
                    if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(-96f, 0f, 0f);
                    if (chest)     chest.localEulerAngles     = new Vector3(breathe, 0f, 0f);
                    break;
                }
                case PostRaceReaction.Exhaustion:
                {
                    // Bent double, hands braced toward the knees, heavy heaving.
                    float heave = Mathf.Sin(c * 3.2f) * 3.5f;
                    if (hip)       hip.localPosition          = new Vector3(0f, -0.06f, 0f);
                    if (torso)     torso.localEulerAngles     = new Vector3(-55f + heave, 0f, 0f);
                    if (head)      head.localEulerAngles      = new Vector3(18f, 0f, 0f);
                    if (upperArmL) upperArmL.localEulerAngles = new Vector3(58f, 0f, 10f);
                    if (upperArmR) upperArmR.localEulerAngles = new Vector3(58f, 0f, -10f);
                    if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(-12f, 0f, 0f);
                    if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(-12f, 0f, 0f);
                    if (thighL)    thighL.localEulerAngles    = new Vector3(16f, 0f, 0f);
                    if (thighR)    thighR.localEulerAngles    = new Vector3(16f, 0f, 0f);
                    if (shinL)     shinL.localEulerAngles     = new Vector3(-24f, 0f, 0f);
                    if (shinR)     shinR.localEulerAngles     = new Vector3(-24f, 0f, 0f);
                    if (footL)     footL.localEulerAngles     = new Vector3(8f, 0f, 0f);
                    if (footR)     footR.localEulerAngles     = new Vector3(8f, 0f, 0f);
                    break;
                }
                case PostRaceReaction.Disappointment:
                {
                    // Head dropped, shoulders slumped, arms hanging, slow sway.
                    float sway = Mathf.Sin(c * 1.3f) * 2f;
                    if (hip)       hip.localPosition          = Vector3.zero;
                    if (torso)     torso.localEulerAngles     = new Vector3(-10f, sway, 0f);
                    if (head)      head.localEulerAngles      = new Vector3(-24f, 0f, 0f);
                    if (shoulderL) shoulderL.localEulerAngles = new Vector3(0f, 0f, 8f);
                    if (shoulderR) shoulderR.localEulerAngles = new Vector3(0f, 0f, -8f);
                    if (upperArmL) upperArmL.localEulerAngles = new Vector3(4f, 0f, 6f);
                    if (upperArmR) upperArmR.localEulerAngles = new Vector3(4f, 0f, -6f);
                    if (foreArmL)  foreArmL.localEulerAngles  = new Vector3(-14f, 0f, 0f);
                    if (foreArmR)  foreArmR.localEulerAngles  = new Vector3(-14f, 0f, 0f);
                    break;
                }
            }
        }

        // ── Poses ─────────────────────────────────────────────────────────────────
        private void _ApplyBlocksPose()
        {
            // The set position, to the shape a sprint start actually has:
            //   "On your marks" (t = 0): four-point crouch, hands on the line
            //       behind it, rear knee down near the track, hips low.
            //   "Set"           (t = 1): hips rise ABOVE the shoulders, the torso
            //       comes close to horizontal, the front knee closes toward a right
            //       angle and the rear leg opens out against its pedal.
            //
            // The previous angles produced neither: a 35-45° forward bend with the
            // hands somewhere near the knees, which reads as a standing start. The
            // numbers below are checked in world space by the capture probe's
            // SET POSITION line — hips 0.60-0.75 m, shoulders below the hips, hands
            // on the track, torso 5-25° above horizontal, front knee 85-100°, rear
            // knee 115-140° — because joint angles on this rig read back through
            // gimbal poles and cannot be trusted on their own.
            float t = Mathf.Clamp01(blockSetBlend);

            // Hips: low on the marks, lifted and carried forward over the hands in
            // set. Y is in rig units, so the world drop is this times RigScale.
            float hipY = Mathf.Lerp(-0.66f, -0.50f, t);
            float hipZ = Mathf.Lerp(0.02f, 0.18f, t);
            if (hip) hip.localPosition = new Vector3(0f, hipY, hipZ);

            // Torso down toward the line: X− is forward bend on this rig, so a
            // near-horizontal back needs far more than the 35° it used to get.
            // Measured, not guessed: on this chain torsoX −100 puts the spine level
            // and −120 drops it 28° below horizontal. A set position wants the
            // shoulders a little under the hips, which is about −112.
            float torsoX = Mathf.Lerp(-100f, -112f, t);
            if (torso) torso.localEulerAngles = new Vector3(torsoX, 0f, 0f);

            // Front leg (left): deep hip flexion brings the knee up under the
            // chest; the shin closes the knee toward a right angle.
            // Both feet are on pedals that stand proud of the tartan — the front
            // about 0.18 m up, the rear about 0.25. Swept on the rig, the angles
            // these replace put the front sole 7 cm through the track on the marks
            // and the rear sole 26 cm through it, which no correction downstream
            // can fix because the foot plant deliberately stands down in the
            // blocks: the feet there are on pedals, not on the ground.
            float thighLX = Mathf.Lerp(96f, 88f, t);
            if (thighL) thighL.localEulerAngles = new Vector3(thighLX, 0f, 0f);

            float shinLX = Mathf.Lerp(-98f, -88f, t);
            if (shinL) shinL.localEulerAngles = new Vector3(shinLX, 0f, 0f);

            float footLX = Mathf.Lerp(22f, 16f, t);
            if (footL) footL.localEulerAngles = new Vector3(footLX, 0f, 0f);

            // Rear leg (right): knee on the track at the marks, driven up and open
            // against the rear pedal in set.
            // In set this puts the rear sole 25 cm up, on its pedal, with the knee
            // at 123° — swept, not guessed.
            //
            // On the marks it reaches −4 cm, and that is as close as these two
            // joints get. A real four-point crouch rests the rear KNEE on the
            // track with the foot on the pedal in front of and above it, so the
            // shin points forward and up; folding this chain carries the foot
            // backwards instead, and dropping the hip to bring the knee down
            // takes both feet down with it — at a hip of −0.90 the knee touches
            // and the soles are a quarter of a metre under. Fixing that properly
            // means the shin folding the other way, not another angle here.
            float thighRX = Mathf.Lerp(20f, 90f, t);
            if (thighR) thighR.localEulerAngles = new Vector3(thighRX, 0f, 0f);

            float shinRX = Mathf.Lerp(-120f, -57f, t);
            if (shinR) shinR.localEulerAngles = new Vector3(shinRX, 0f, 0f);

            float footRX = Mathf.Lerp(32f, 22f, t);
            if (footR) footR.localEulerAngles = new Vector3(footRX, 0f, 0f);

            // Arms straight down from the shoulders to the track, carrying the
            // upper body. On this rig upperArm +X swings the arm forward, so with
            // the torso pitched ~70° forward the arm has to rotate BACK by about
            // the same amount to end up vertical. (The old +24° left the hands out
            // in front of the head — correct for an upright torso, wrong here.)
            // Also measured: with the torso down, the arm chain reaches furthest at
            // about +95, dropping the wrist 0.47 m below the shoulder — which puts
            // the hands on the track. Negative angles, which are "forward" for an
            // upright athlete, swing them UP here.
            float upperArmX = Mathf.Lerp(88f, 96f, t);
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(upperArmX, 0f, 5f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(upperArmX, 0f, -5f);

            // Elbows nearly locked: in set the arms are struts, not springs.
            float foreArmX = Mathf.Lerp(-8f, 0f, t);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(foreArmX, 0f, 0f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(foreArmX, 0f, 0f);

            // Head follows the spine — neck neutral, gaze a metre down the lane
            // rather than at the horizon or straight down at the hands.
            float headX = Mathf.Lerp(52f, 46f, t);
            if (head) head.localEulerAngles = new Vector3(headX, 0f, 0f);
        }

        private void _ApplyStandingStartPose()
        {
            // 2-point stance for middle distance, relays, and non-block sprint starts
            if (hip) hip.localPosition = new Vector3(0f, -0.06f, 0.04f);
            if (torso) torso.localEulerAngles = new Vector3(32f, 0f, 0f);
            if (head) head.localEulerAngles = new Vector3(-15f, 0f, 0f);

            // Lead leg (Left) - bent forward supporting 70% weight
            if (thighL) thighL.localEulerAngles = new Vector3(38f, 0f, 0f);
            if (shinL) shinL.localEulerAngles = new Vector3(-46f, 0f, 0f);
            if (footL) footL.localEulerAngles = new Vector3(12f, 0f, 0f);

            // Trail leg (Right) - staggered back on ball of foot
            if (thighR) thighR.localEulerAngles = new Vector3(-24f, 0f, 0f);
            if (shinR) shinR.localEulerAngles = new Vector3(-18f, 0f, 0f);
            if (footR) footR.localEulerAngles = new Vector3(22f, 0f, 0f);

            // Opposing arm carriage (Right arm forward, Left arm back) — +X = forward
            // on this rig, so the lead arm carries positive pitch.
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(45f, 0f, -10f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(-90f, 0f, 0f);
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-35f, 0f, 10f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-70f, 0f, 0f);
        }

        private void _ApplyHighJumpTakeoffPose()
        {
            // Explosive vertical plant with backward lean away from crossbar
            if (hip) hip.localPosition = new Vector3(0f, 0.05f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(-18f, 12f, -15f); // backward-lateral lean
            if (head) head.localEulerAngles = new Vector3(20f, -10f, 10f);

            // Plant leg (Left) - stiff extension driving into track
            if (thighL) thighL.localEulerAngles = new Vector3(-18f, 0f, 0f);
            if (shinL) shinL.localEulerAngles = new Vector3(-8f, 0f, 0f);
            if (footL) footL.localEulerAngles = new Vector3(-25f, 0f, 0f);

            // Lead leg (Right) - high explosive knee punch
            if (thighR) thighR.localEulerAngles = new Vector3(95f, 0f, 0f);
            if (shinR) shinR.localEulerAngles = new Vector3(-85f, 0f, 0f);
            if (footR) footR.localEulerAngles = new Vector3(15f, 0f, 0f);

            // Double arm punch straight up for maximum vertical momentum
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-160f, 0f, 15f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-160f, 0f, -15f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-25f, 0f, 0f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(-25f, 0f, 0f);
        }

        private void _ApplyHighJumpFlopPose(float t)
        {
            // Fosbury Flop crossbar clearance arch
            // t = 0: entering arch, t = 0.5: peak arch over bar, t = 1.0: snapping legs over bar
            float archAngle = Mathf.Lerp(-30f, -65f, Mathf.Sin(t * Mathf.PI));
            if (torso) torso.localEulerAngles = new Vector3(archAngle, 0f, 0f); // Lumbar hyperextension
            if (head) head.localEulerAngles = new Vector3(45f, 0f, 0f); // Head back leading the clearance
            if (pelvis) pelvis.localEulerAngles = new Vector3(archAngle * 0.5f, 0f, 0f);

            if (t < 0.6f)
            {
                // Legs trailing down below crossbar
                if (thighL) thighL.localEulerAngles = new Vector3(-45f, 0f, 10f);
                if (shinL) shinL.localEulerAngles = new Vector3(-40f, 0f, 0f);
                if (thighR) thighR.localEulerAngles = new Vector3(-45f, 0f, -10f);
                if (shinR) shinR.localEulerAngles = new Vector3(-40f, 0f, 0f);
            }
            else
            {
                // Snap legs straight up to clear the bar
                float snap = (t - 0.6f) / 0.4f;
                float legAngle = Mathf.Lerp(-45f, 75f, snap);
                float kneeAngle = Mathf.Lerp(-40f, -10f, snap);
                if (thighL) thighL.localEulerAngles = new Vector3(legAngle, 0f, 8f);
                if (shinL) shinL.localEulerAngles = new Vector3(kneeAngle, 0f, 0f);
                if (thighR) thighR.localEulerAngles = new Vector3(legAngle, 0f, -8f);
                if (shinR) shinR.localEulerAngles = new Vector3(kneeAngle, 0f, 0f);
            }

            // Arms positioned alongside body / slightly spread
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-35f, -45f, 0f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-35f, 45f, 0f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-20f, 0f, 0f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(-20f, 0f, 0f);
        }

        private void _ApplyHighJumpLandingPose()
        {
            // Landing on foam mat on upper back / shoulders
            if (hip) hip.localPosition = new Vector3(0f, -0.40f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(65f, 0f, 0f);
            if (head) head.localEulerAngles = new Vector3(-25f, 0f, 0f);

            // Legs curled upward safely
            if (thighL) thighL.localEulerAngles = new Vector3(85f, 0f, 15f);
            if (shinL) shinL.localEulerAngles = new Vector3(-90f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(85f, 0f, -15f);
            if (shinR) shinR.localEulerAngles = new Vector3(-90f, 0f, 0f);

            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-60f, -30f, 0f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-60f, 30f, 0f);
        }

        private void _ApplyPoleVaultPlantPose()
        {
            if (hip) hip.localPosition = new Vector3(0f, 0.08f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(-15f, 0f, 0f);
            if (thighL) thighL.localEulerAngles = new Vector3(-22f, 0f, 0f);
            if (shinL) shinL.localEulerAngles = new Vector3(-5f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(92f, 0f, 0f);
            if (shinR) shinR.localEulerAngles = new Vector3(-70f, 0f, 0f);

            // Arms extended high holding pole
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-170f, 0f, 10f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-155f, 0f, -10f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-15f, 0f, 0f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(-35f, 0f, 0f);
        }

        private void _ApplyPoleVaultInvertPose()
        {
            // Full vertical inversion over crossbar
            if (hip) hip.localPosition = new Vector3(0f, 0.35f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(160f, 0f, 0f); // Inverted upside down
            if (thighL) thighL.localEulerAngles = new Vector3(-10f, 0f, 4f);
            if (shinL) shinL.localEulerAngles = new Vector3(0f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(-10f, 0f, -4f);
            if (shinR) shinR.localEulerAngles = new Vector3(0f, 0f, 0f);

            if (upperArmL) upperArmL.localEulerAngles = new Vector3(30f, 0f, 15f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(30f, 0f, -15f);
        }

        private void _ApplyPoleVaultBarClearPose()
        {
            // Prone body arching face down over bar, pushing pole away
            if (hip) hip.localPosition = new Vector3(0f, 0.20f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(-45f, 0f, 0f);
            if (head) head.localEulerAngles = new Vector3(30f, 0f, 0f);
            if (thighL) thighL.localEulerAngles = new Vector3(45f, 0f, 5f);
            if (shinL) shinL.localEulerAngles = new Vector3(-30f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(45f, 0f, -5f);
            if (shinR) shinR.localEulerAngles = new Vector3(-30f, 0f, 0f);

            // Arms pushing down/backwards
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-65f, 0f, 20f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-65f, 0f, -20f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-15f, 0f, 0f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(-15f, 0f, 0f);
        }

        private void _ApplyPoleVaultLandingPose()
        {
            if (hip) hip.localPosition = new Vector3(0f, -0.45f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(70f, 0f, 0f);
            if (head) head.localEulerAngles = new Vector3(-20f, 0f, 0f);
            if (thighL) thighL.localEulerAngles = new Vector3(90f, 0f, 12f);
            if (shinL) shinL.localEulerAngles = new Vector3(-85f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(90f, 0f, -12f);
            if (shinR) shinR.localEulerAngles = new Vector3(-85f, 0f, 0f);

            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-50f, -25f, 0f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-50f, 25f, 0f);
        }

        private void _ApplyJavelinWithdrawalPose()
        {
            // Cross-step withdrawal: torso leaned back 25°, throwing arm extended far behind
            if (hip) hip.localPosition = new Vector3(0f, 0f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(-25f, -30f, 5f);
            if (head) head.localEulerAngles = new Vector3(10f, 25f, 0f);

            // Right arm (throwing arm) extended straight back horizontally
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(85f, -40f, 0f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(10f, 0f, 0f);

            // Left arm pointing forward along throw line
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-75f, 25f, 0f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-45f, 0f, 0f);

            // Cross-stride legs
            if (thighL) thighL.localEulerAngles = new Vector3(40f, 10f, 0f);
            if (shinL) shinL.localEulerAngles = new Vector3(-35f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(-25f, -15f, 0f);
            if (shinR) shinR.localEulerAngles = new Vector3(-45f, 0f, 0f);
        }

        private void _ApplyJavelinBlockPose()
        {
            // Left block leg braced straight, chest bow tension
            if (torso) torso.localEulerAngles = new Vector3(-15f, -10f, 0f);
            if (head) head.localEulerAngles = new Vector3(5f, 5f, 0f);

            // Right arm flexing into high shoulder launch socket
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(110f, -20f, 0f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(85f, 0f, 0f);

            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-40f, 35f, 0f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-80f, 0f, 0f);

            if (thighL) thighL.localEulerAngles = new Vector3(30f, 0f, 0f);
            if (shinL) shinL.localEulerAngles = new Vector3(-5f, 0f, 0f); // stiff block
            if (thighR) thighR.localEulerAngles = new Vector3(-30f, 0f, 0f);
            if (shinR) shinR.localEulerAngles = new Vector3(-60f, 0f, 0f);
        }

        private void _ApplyJavelinDeliveryPose()
        {
            // Explosive overhead whip & spear release
            if (torso) torso.localEulerAngles = new Vector3(25f, 15f, 0f);
            if (head) head.localEulerAngles = new Vector3(-15f, -10f, 0f);

            // Right arm fully whipped forward overhead (high release angle)
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-135f, 15f, 0f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(-20f, 0f, 0f);

            if (upperArmL) upperArmL.localEulerAngles = new Vector3(60f, -25f, 0f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-40f, 0f, 0f);

            if (thighL) thighL.localEulerAngles = new Vector3(-10f, 0f, 0f);
            if (shinL) shinL.localEulerAngles = new Vector3(-15f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(65f, 0f, 0f);
            if (shinR) shinR.localEulerAngles = new Vector3(-45f, 0f, 0f);
        }

        private void _ApplyJavelinFollowThroughPose()
        {
            // Follow-through recovery step
            if (torso) torso.localEulerAngles = new Vector3(15f, 0f, 0f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-40f, 20f, 0f);
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(20f, -10f, 0f);
            if (thighL) thighL.localEulerAngles = new Vector3(-25f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(25f, 0f, 0f);
        }

        private void _ApplyShotPutSpinPose()
        {
            // Low rotational crouching glide across ring center
            if (hip) hip.localPosition = new Vector3(0f, -0.15f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(18f, -65f, -10f);
            if (head) head.localEulerAngles = new Vector3(-10f, 40f, 0f);

            // Right hand tucked tight against neck below jaw
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(50f, -30f, 35f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(115f, 0f, 0f);

            // Left arm sweeping outward for angular momentum
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-35f, 75f, 0f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-25f, 0f, 0f);

            if (thighL) thighL.localEulerAngles = new Vector3(45f, -20f, 0f);
            if (shinL) shinL.localEulerAngles = new Vector3(-75f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(-20f, 30f, 0f);
            if (shinR) shinR.localEulerAngles = new Vector3(-60f, 0f, 0f);
        }

        private void _ApplyShotPutPowerPose()
        {
            // Power position coil before explosion
            if (hip) hip.localPosition = new Vector3(0f, -0.18f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(-15f, -80f, 15f);
            if (head) head.localEulerAngles = new Vector3(15f, 60f, 0f);

            if (upperArmR) upperArmR.localEulerAngles = new Vector3(65f, -25f, 40f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(120f, 0f, 0f);

            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-80f, 45f, 0f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-30f, 0f, 0f);

            if (thighL) thighL.localEulerAngles = new Vector3(35f, 0f, 0f);
            if (shinL) shinL.localEulerAngles = new Vector3(-20f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(-40f, 0f, 0f);
            if (shinR) shinR.localEulerAngles = new Vector3(-85f, 0f, 0f);
        }

        private void _ApplyShotPutPunchPose()
        {
            // Explosive arm punch off neck at 38°
            if (hip) hip.localPosition = new Vector3(0f, 0.08f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(-12f, 20f, 0f);
            if (head) head.localEulerAngles = new Vector3(25f, -15f, 0f);

            // Right arm punching forward-upward
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-115f, 15f, -10f);
            if (foreArmR) foreArmR.localEulerAngles = new Vector3(-10f, 0f, 0f);

            if (upperArmL) upperArmL.localEulerAngles = new Vector3(45f, -50f, 0f);
            if (foreArmL) foreArmL.localEulerAngles = new Vector3(-60f, 0f, 0f);

            if (thighL) thighL.localEulerAngles = new Vector3(-15f, 0f, 0f);
            if (shinL) shinL.localEulerAngles = new Vector3(-5f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(60f, 0f, 0f);
            if (shinR) shinR.localEulerAngles = new Vector3(-35f, 0f, 0f);
        }

        private void _ApplyShotPutReversePose()
        {
            // Reverse foot switch to stay legal inside circle
            if (hip) hip.localPosition = new Vector3(0f, -0.05f, 0f);
            if (torso) torso.localEulerAngles = new Vector3(10f, 0f, 0f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(-30f, 10f, 0f);
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(20f, -20f, 0f);
            if (thighL) thighL.localEulerAngles = new Vector3(-30f, 0f, 0f);
            if (thighR) thighR.localEulerAngles = new Vector3(30f, 0f, 0f);
        }

        private void _ApplyFalseStartPose()
        {
            if (torso)     torso.localEulerAngles     = new Vector3(-28f, 0, 0);
            if (thighL)    thighL.localEulerAngles    = new Vector3(52f, 0, 0);
            if (thighR)    thighR.localEulerAngles    = new Vector3(-14f, 0, 0);
            if (shinL)     shinL.localEulerAngles     = new Vector3(-82f, 0, 0);
            if (shinR)     shinR.localEulerAngles     = new Vector3(-22f, 0, 0);
            if (upperArmL) upperArmL.localEulerAngles = new Vector3(-42f, 0, 14f);
            if (upperArmR) upperArmR.localEulerAngles = new Vector3(28f, 0, -14f);
        }

        // ── Ground contact IK ─────────────────────────────────────────────────────
        private void _GroundContactIK(ref float footAngle, ref float shinAngle, ref float thighAngle, float legPhase)
        {
            float p = legPhase % (Mathf.PI * 2f);
            // Stance phase is roughly from phase PI to 1.95 * PI
            bool isStance = p > Mathf.PI && p < Mathf.PI * 1.95f;
            
            // Stance transition check (detecting footstrike)
            bool isLeftLeg = Mathf.Abs((legPhase % (Mathf.PI * 2f)) - (_phase % (Mathf.PI * 2f))) < 0.05f;
            if (isStance)
            {
                if (isLeftLeg)
                {
                    if (!_wasStanceL)
                    {
                        _wasStanceL = true;
                        OnFootstrike(true);
                    }
                }
                else
                {
                    if (!_wasStanceR)
                    {
                        _wasStanceR = true;
                        OnFootstrike(false);
                    }
                }

                float t = Mathf.InverseLerp(Mathf.PI, Mathf.PI * 1.95f, p);
                
                // In mid-stance, ankle flexes to absorb impact (dorsiflexion up to 12 degrees)
                // At toe-off, ankle plantarflexes to drive off (up to -28 degrees push-off extension)
                float targetFootAngle = t < 0.6f ? Mathf.Lerp(12f, 4f, t / 0.6f) : Mathf.Lerp(4f, -28f, (t - 0.6f) / 0.4f);
                footAngle = targetFootAngle;
                
                // Adjust knee extension (shin) for ground-holding
                if (t < 0.3f)
                {
                    // Yield phase: knee bending slightly to absorb impact
                    shinAngle = Mathf.Lerp(shinAngle, shinAngle - 8f, t / 0.3f);
                }
                else if (t > 0.6f)
                {
                    // Drive phase: knee extends forcefully to push body forward
                    shinAngle = Mathf.Lerp(shinAngle, shinAngle * 0.6f, (t - 0.6f) / 0.4f);
                }
            }
            else
            {
                if (isLeftLeg) _wasStanceL = false;
                else _wasStanceR = false;
            }
        }

        private void OnFootstrike(bool isLeft)
        {
            Transform foot = isLeft ? footL : footR;
            if (foot == null) return;

            Vector3 footPos = foot.position;
            float currentSpeed = speed;

            // Emit tartan spike damage particles via TrackDamageController
            if (RunCyra.Stadium.TrackDamageController.Instance != null)
            {
                RunCyra.Stadium.TrackDamageController.Instance.EmitSpikeDamage(footPos, currentSpeed);

                // If rain / wet weather is active, emit muddy water splash particles
                if (DynamicWeatherMaterialController.Instance != null && DynamicWeatherMaterialController.Instance.CurrentWet > 0.1f)
                {
                    float wetScale = DynamicWeatherMaterialController.Instance.CurrentWet;
                    RunCyra.Stadium.TrackDamageController.Instance.EmitWaterSplash(footPos, currentSpeed * wetScale);
                }
            }

            // Custom themed footstep sound effects
            var trailCtrl = GetComponent<AthleteVisualTrailController>();
            if (trailCtrl == null) trailCtrl = GetComponentInParent<AthleteVisualTrailController>();
            if (trailCtrl != null)
            {
                trailCtrl.PlayFootstepSound(footPos, isLeft);
            }

            // Tactile haptic pulse generation for footstrike impact
            var pattern = isLeft ? RunCyra.Audio.AdvancedTactileHapticPulseEngine.HapticEventPattern.LeftFootstrikeImpact : RunCyra.Audio.AdvancedTactileHapticPulseEngine.HapticEventPattern.RightFootstrikeImpact;
            RunCyra.Audio.AdvancedTactileHapticPulseEngine.GenerateHapticPulse(pattern, 140f + effort * 40f);
        }

        private void _AnimateFaceAndEyes(float dt)
        {
            // 1. Jaw (mouth open) based on effort and exhaustion gasping
            if (jaw != null && _restRot.ContainsKey(jaw))
            {
                // Gasping frequency modulated by effort
                float gaspingFreq = Mathf.Lerp(2.0f, 6.0f, effort);
                float gaspOffset = effort > 0.4f ? Mathf.PingPong(Time.time * gaspingFreq, 1.0f) * Mathf.Lerp(2f, 12f, effort) : 0f;
                float openAngle = Mathf.Lerp(0f, 15f, effort) + gaspOffset;
                jaw.localRotation = _restRot[jaw] * Quaternion.Euler(openAngle, 0f, 0f);
            }

            // 2. Blinking (periodically eyes close for 0.12 seconds)
            _blinkTimer -= dt;
            if (_blinkTimer <= 0f)
            {
                _blinkTimer = Random.Range(2.0f, 4.5f);
                _blinkDuration = 0.12f;
            }

            bool isBlinking = false;
            if (_blinkDuration > 0f)
            {
                _blinkDuration -= dt;
                isBlinking = true;
            }

            if (eyeL != null) eyeL.localScale = isBlinking ? Vector3.Scale(_eyeRestScaleL, new Vector3(1f, 0.05f, 1f)) : _eyeRestScaleL;
            if (eyeR != null) eyeR.localScale = isBlinking ? Vector3.Scale(_eyeRestScaleR, new Vector3(1f, 0.05f, 1f)) : _eyeRestScaleR;

            // 3. Saccadic Eye Tracking (shift gaze every 0.18 - 0.38 seconds with tiny jitter)
            _saccadeTimer -= dt;
            if (_saccadeTimer <= 0f)
            {
                _saccadeTimer = Random.Range(0.18f, 0.38f);
                _saccadeOffset = Random.insideUnitSphere * 3.5f; // small visual saccade angle in degrees
            }

            // Gaze targeting (focus target or ahead)
            if (_gazeTarget == null)
            {
                if (RunCyra.Stadium.BroadcastDirectorAI.Instance != null && RunCyra.Stadium.BroadcastDirectorAI.Instance.focusTarget != null)
                {
                    _gazeTarget = RunCyra.Stadium.BroadcastDirectorAI.Instance.focusTarget;
                }
            }

            if (!isBlinking && eyeL != null && eyeR != null && _restRot.ContainsKey(eyeL) && _restRot.ContainsKey(eyeR))
            {
                Vector3 lookPos = transform.position + transform.forward * 10f + transform.up * 1.6f; // Default look ahead
                if (_gazeTarget != null && _gazeTarget != head)
                {
                    lookPos = _gazeTarget.position;
                }

                // Smooth look rotation with saccadic jitter
                Vector3 directionL = (lookPos - eyeL.position).normalized;
                Vector3 directionR = (lookPos - eyeR.position).normalized;

                Quaternion lookRotL = Quaternion.LookRotation(directionL, transform.up) * Quaternion.Euler(_saccadeOffset);
                Quaternion lookRotR = Quaternion.LookRotation(directionR, transform.up) * Quaternion.Euler(_saccadeOffset);

                // Damp target to head coordinate system
                eyeL.rotation = Quaternion.Slerp(eyeL.rotation, lookRotL, dt * 10f);
                eyeR.rotation = Quaternion.Slerp(eyeR.rotation, lookRotR, dt * 10f);
            }
        }

        private void _AnimateDynamicClothAndFabricFlutter(float dt, float currentSpeed)
        {
            // 1. Dynamic chest/ribcage expansion & fabric tension from breathing
            if (chest != null)
            {
                float breathFreq = Mathf.Lerp(2.2f, 5.8f, effort);
                float breathAmp = Mathf.Lerp(0.012f, 0.038f, effort);
                float breath = Mathf.Sin(Time.time * breathFreq) * breathAmp;
                chest.localScale = new Vector3(1f + breath * 0.4f, 1f, 1f + breath);
            }

            // 2. Dynamic cloth flutter and wind shimmer across textile normal map
            if (currentSpeed > 0.4f)
            {
                float windSpeed = currentSpeed * 3.2f;
                Vector2 flutterOffset = new Vector2(
                    Mathf.Sin(Time.time * (16f + windSpeed)) * 0.003f,
                    (Time.time * 0.08f * (currentSpeed / 10f)) % 1.0f
                );

                var smrs = GetComponentsInChildren<SkinnedMeshRenderer>(true);
                for (int i = 0; i < smrs.Length; i++)
                {
                    var mat = smrs[i].sharedMaterial;
                    if (mat != null && mat.HasProperty("_BumpMap"))
                    {
                        mat.SetTextureOffset("_BumpMap", flutterOffset);
                    }
                }
            }
        }

        private static float _AsymSwing(float v) => v > 0f ? v : v * 0.65f;

        // ── Gait interpolation ────────────────────────────────────────────────────
        private (float spd, float sps, float thigh, float knee, float arm,
                 float lean, float hipYaw, float pelvisTilt) _SampleGait(float spd)
        {
            for (int i = 0; i < _gait.Length - 1; i++)
            {
                if (spd <= _gait[i + 1].spd)
                {
                    float t = Mathf.InverseLerp(_gait[i].spd, _gait[i+1].spd, spd);
                    return (spd,
                        Mathf.Lerp(_gait[i].sps,        _gait[i+1].sps,        t),
                        Mathf.Lerp(_gait[i].thigh,      _gait[i+1].thigh,      t),
                        Mathf.Lerp(_gait[i].knee,       _gait[i+1].knee,       t),
                        Mathf.Lerp(_gait[i].arm,        _gait[i+1].arm,        t),
                        Mathf.Lerp(_gait[i].lean,       _gait[i+1].lean,       t),
                        Mathf.Lerp(_gait[i].hipYaw,     _gait[i+1].hipYaw,     t),
                        Mathf.Lerp(_gait[i].pelvisTilt, _gait[i+1].pelvisTilt, t));
                }
            }
            var last = _gait[^1];
            return (spd, last.sps, last.thigh, last.knee, last.arm,
                    last.lean, last.hipYaw, last.pelvisTilt);
        }

        // ── Utilities ──────────────────────────────────────────────────────────────
        private static void _SetLocalX(Transform t, float deg)
        {
            if (t == null) return;
            var e = t.localEulerAngles; e.x = deg; t.localEulerAngles = e;
        }

        private void _CaptureRestPose()
        {
            void Cap(Transform t) { if (t) { _restRot[t] = t.localRotation; _restPos[t] = t.localPosition; } }
            Cap(root); Cap(hip); Cap(pelvis); Cap(torso); Cap(chest); Cap(neck); Cap(head);
            Cap(shoulderL); Cap(shoulderR); Cap(upperArmL); Cap(upperArmR);
            Cap(foreArmL);  Cap(foreArmR);  Cap(handL);     Cap(handR);
            Cap(thighL); Cap(thighR); Cap(shinL); Cap(shinR); Cap(footL); Cap(footR);
            Cap(toeL);   Cap(toeR);
            Cap(ponytailBone); Cap(hairLeft); Cap(hairRight);
            Cap(eyeL); Cap(eyeR); Cap(jaw);
        }

        private static Transform FindDeepChild(Transform parent, string name)
        {
            if (parent.name == name) return parent;
            foreach (Transform child in parent)
            {
                var found = FindDeepChild(child, name);
                if (found != null) return found;
            }
            return null;
        }
    }
}
