using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Keeps an athlete's feet on the ground.
    ///
    /// <see cref="AthleteProceduralAnimation"/> poses the legs by rotating the
    /// thigh, shin and ankle to a gait table. That produces a convincing stride
    /// shape, but nothing in it ties the stance foot to the track: at sprint
    /// cadence the knee bend lifts the whole body about 23 cm off the surface, and
    /// on a slow gait the opposite happens and the shoes sink through it. Neither
    /// reads as running — the athlete skates over the tartan.
    ///
    /// This runs after the gait each frame and does the two things a foot IK is
    /// for:
    ///
    ///   1. <b>Pelvis drop.</b> Shift the hip vertically so the lower foot's sole
    ///      touches the ground plane. This alone removes float and sink, and it is
    ///      what gives a stride its weight — the body dips onto the stance leg.
    ///   2. <b>Two-bone solve.</b> Re-aim the thigh and knee so the stance foot
    ///      lands exactly on the plane rather than approximately, and hold it
    ///      there through the contact phase.
    ///
    /// Placed on the same GameObject as the gait, running in LateUpdate before the
    /// skinned-body retargeter copies the pose onto the visible mesh.
    /// </summary>
    [DefaultExecutionOrder(-40)]
    public sealed class AthleteFootPlantIK : MonoBehaviour
    {
        [Tooltip("World height of the surface the athlete is running on.")]
        public float groundY = 0.072f;

        [Tooltip("Damping on the pelvis correction, in 1/seconds. Zero applies the " +
                 "exact correction every frame, which is what a flat track wants.")]
        public float pelvisFollowSpeed = 0f;

        [Tooltip("Largest correction the pelvis is allowed to make, in metres. " +
                 "Beyond this the pose is wrong for a different reason and forcing " +
                 "it would only produce a crouching athlete.")]
        public float maxPelvisCorrection = 0.45f;

        [Tooltip("Disable to leave the gait untouched (for A/B checks).")]
        public bool enableSolve = true;

        [Tooltip("How fast the pelvis is allowed to settle downward, in metres per " +
                 "second. Rises are instant — a foot must never be pushed through " +
                 "the track — while falls are paced so one folded step cannot drop " +
                 "the hips into a crouch.")]
        //
        // 0.15 m/s is slow enough that a single stride only lets the hips settle a
        // couple of centimetres — the athlete bounces like a runner rather than
        // sawtoothing by 20 cm a step — and still re-levels within a second when
        // the athlete moves onto a different surface.
        public float baseReleaseRate = 0.15f;

        [Tooltip("Largest stride bounce the pelvis carries, in metres. A sprinter's " +
                 "centre of mass rises and falls by well under 10 cm per step.")]
        public float strideBounce = 0.045f;

        [Tooltip("How much of the gait's own vertical swing reaches the pelvis. " +
                 "The rest is absorbed by the legs, as it is on a real athlete.")]
        [Range(0f, 1f)] public float strideBounceGain = 0.2f;

        private AthleteProceduralAnimation _gait;
        private float _hipRestY;
        private bool  _hasRest;
        private float _appliedCorrection;
        private float _baseCorrection;
        private bool  _hasBase;
        private bool  _airborne;

        /// <summary>True while both feet are off the ground.</summary>
        public bool IsAirborne => _airborne;

        /// <summary>Vertical correction the solver is currently applying, in
        /// metres. Negative means the pelvis was lowered. Exposed for tests and
        /// for the capture probe.</summary>
        public float AppliedCorrection => _appliedCorrection;

        /// <summary>
        /// World height of the lower shoe's sole right now, using the offsets this
        /// rig was calibrated with. Tests and probes must read the same number the
        /// solver drives, or they measure a different foot than the one being
        /// planted.
        /// </summary>
        public float LowerSoleHeight
        {
            get
            {
                if (_gait == null) _gait = GetComponent<AthleteProceduralAnimation>();
                if (_gait == null || _gait.footL == null || _gait.footR == null) return float.NaN;
                return Mathf.Min(SoleHeight(_gait.footL, _gait.toeL),
                                 SoleHeight(_gait.footR, _gait.toeR));
            }
        }

        /// <summary>Vertical separation of the two soles — how far the swing leg
        /// is off the ground.</summary>
        public float SoleSeparation
        {
            get
            {
                if (_gait == null) _gait = GetComponent<AthleteProceduralAnimation>();
                if (_gait == null || _gait.footL == null || _gait.footR == null) return float.NaN;
                return Mathf.Abs(SoleHeight(_gait.footL, _gait.toeL)
                               - SoleHeight(_gait.footR, _gait.toeR));
            }
        }

        private void Awake()
        {
            _gait = GetComponent<AthleteProceduralAnimation>();
        }

        private void LateUpdate()
        {
            Solve(Time.deltaTime);
        }

        /// <summary>
        /// One solver step. Exposed so EditMode tests and the capture tool can
        /// drive it deterministically instead of waiting for a frame.
        /// </summary>
        public void Solve(float deltaTime)
        {
            if (!enableSolve) return;
            if (_gait == null) _gait = GetComponent<AthleteProceduralAnimation>();
            if (_gait == null || _gait.hip == null) return;
            if (_gait.footL == null || _gait.footR == null) return;

            if (!_hasRest)
            {
                _hipRestY = _gait.hip.localPosition.y;
                _hasRest = true;
            }

            // Two poses the solver must keep its hands off.
            //
            // Over a hurdle the athlete is deliberately airborne and the race
            // controller lifts them; reaching a foot down through a clearance
            // would drag a leg through the barrier.
            //
            // In the blocks the gait deliberately drops the hips into a crouch
            // with the hands on the track. The solver's rule — put the pelvis
            // where the stance leg can reach furthest — is exactly wrong there: it
            // hauls the athlete up out of the set position and stands them almost
            // upright on the start line.
            float clearance = _gait.isClearingHurdle
                ? Mathf.Clamp01(1f - Mathf.Abs(_gait.hurdleClearancePhase - 0.5f) * 2.4f)
                : 0f;
            bool inBlocks = _gait.inBlocks || _gait.falseStartPose;
            float authority = 1f - clearance;

            // How far the body would have to move for the lower shoe to touch.
            float lowest = Mathf.Min(SoleHeight(_gait.footL, _gait.toeL),
                                     SoleHeight(_gait.footR, _gait.toeR));
            float wanted = Mathf.Clamp(groundY - lowest, -maxPelvisCorrection, maxPelvisCorrection);

            if (inBlocks)
            {
                // The crouch is authored deliberately, so the solver must not pull
                // the athlete up out of it — but it still may not let the shoes
                // through the track, which the crouch on its own does by 19 cm.
                //
                // The correction goes into the LEGS, not the pelvis. Moving the hip
                // alone does not survive: the skinned-body retargeter re-derives the
                // armature root from the driver hip afterwards and the lift is lost.
                // Bone rotations do survive, because those are what it copies. In
                // the running case this was hidden — the foot IK was already moving
                // the legs, so the pose stuck and the pelvis half was quietly doing
                // nothing.
                //
                // PlantFoot corrects a foot that is below the surface at full weight
                // whatever the stance weight says, and leaves one above it alone, so
                // passing zero here gives exactly "lift only".
                PlantFoot(_gait.thighL, _gait.shinL, _gait.footL, _gait.toeL,
                          SoleHeight(_gait.footL, _gait.toeL), 0f);
                PlantFoot(_gait.thighR, _gait.shinR, _gait.footR, _gait.toeR,
                          SoleHeight(_gait.footR, _gait.toeR), 0f);
                _appliedCorrection = Mathf.Max(0f, wanted);
                _hasBase = false;
                _airborne = false;
                return;
            }

            if (authority <= 0.01f)
            {
                // Mid-clearance over a hurdle: let the correction bleed away rather
                // than snapping, so landing does not jolt the body.
                ApplyPelvisCorrection(Mathf.MoveTowards(_appliedCorrection, 0f,
                    Mathf.Max(0.001f, deltaTime) * 2f));
                _hasBase = false;
                _airborne = true;
                return;
            }

            // The gait rewrites hip.localPosition every frame for sway and bob, so
            // the correction is recomputed from the pose it just wrote rather than
            // accumulated across frames.

            // Split the correction the way a real body does.
            //
            // Following `wanted` exactly welds a foot to the track, and the gait's
            // support leg changes its effective length by about 40 cm over a
            // cycle, so the athlete ends up bounding half a metre up and down. But
            // a runner's hips do not do that: the centre of mass oscillates by
            // under 10 cm while the LEGS absorb the rest.
            //
            // So the pelvis takes only the slow component — the systematic offset
            // between where the gait puts the body and where the ground is — plus
            // a small stride bounce. The fast component is left to the two-bone
            // solve below, which reaches the stance foot down to the track by
            // changing the leg's angles instead of the body's height.
            // The pelvis tracks the HIGHEST offset the cycle demands, not the
            // average of it. `wanted` peaks at mid-stance, when the support leg is
            // straightest and reaches furthest down; setting the body there keeps
            // the hips at running height and lets the foot touch at exactly that
            // moment. Averaging instead drops the athlete into a permanent crouch,
            // because the folded swing leg drags the mean down.
            if (!_hasBase)
            {
                _baseCorrection = wanted;
                _hasBase = true;
            }
            else if (wanted > _baseCorrection)
            {
                _baseCorrection = wanted;                       // rise at once
            }
            else if (deltaTime > 0f)
            {
                // Fall slowly, so a single folded step does not drop the hips, but
                // moving onto a lower surface still settles within a stride or two.
                _baseCorrection -= baseReleaseRate * deltaTime;
                _baseCorrection = Mathf.Max(_baseCorrection, wanted);
            }

            float bounce = Mathf.Clamp(
                (wanted - _baseCorrection) * strideBounceGain,
                -strideBounce, strideBounce);
            _appliedCorrection = Mathf.Clamp(
                _baseCorrection + bounce, -maxPelvisCorrection, maxPelvisCorrection) * authority;

            ApplyPelvisCorrection(_appliedCorrection);

            // Re-read after the pelvis moved: the two-bone solve needs the heights
            // the feet are actually at now, not the ones they were at before. Only
            // the lower foot is planted — the other one is mid-swing and reaching
            // it down to the track would drag a straight leg through the air.
            // Which leg is in stance, and how strongly, comes from the gait cycle
            // rather than from how close a shoe happens to be to the track. That is
            // what fixes the duty factor: pulling down whichever foot is nearest
            // leaves a sprinter airborne 85 % of the time, because this gait only
            // brings a foot near the ground around each crossover. Driving it from
            // the phase gives each leg a proper stance — during which the solver
            // flexes the knee to hold the foot down, which is the shape a stance
            // leg actually has — and a real flight phase between them.
            float phase = _gait.GaitPhase;
            float stance = StanceFraction(_gait.speed);
            float weightL = StanceWeight(phase, stance) * authority;
            float weightR = StanceWeight(phase + Mathf.PI, stance) * authority;

            if (weightL > 0f)
            {
                PlantFoot(_gait.thighL, _gait.shinL, _gait.footL, _gait.toeL,
                          SoleHeight(_gait.footL, _gait.toeL), weightL);
            }
            if (weightR > 0f)
            {
                PlantFoot(_gait.thighR, _gait.shinR, _gait.footR, _gait.toeR,
                          SoleHeight(_gait.footR, _gait.toeR), weightR);
            }

            // Airborne is simply "the solve could not get a shoe down": the leg
            // ran out of reach, which is what a flight phase physically is.
            _airborne = LowerSoleHeight - groundY > 0.012f;
        }

        /// <summary>Shifts the hip vertically by a world-space amount, converting
        /// into the hip's own local space.</summary>
        private void ApplyPelvisCorrection(float correction)
        {
            _appliedCorrection = correction;
            var hipLocal = _gait.hip.localPosition;
            float localPerWorld = 1f;
            var parent = _gait.hip.parent;
            if (parent != null && Mathf.Abs(parent.lossyScale.y) > 1e-5f)
            {
                localPerWorld = 1f / parent.lossyScale.y;
            }
            _gait.hip.localPosition = new Vector3(
                hipLocal.x, hipLocal.y + correction * localPerWorld, hipLocal.z);
        }

        /// <summary>
        /// Fraction of the gait cycle each foot spends on the ground.
        ///
        /// Walking has a long stance with both feet down at the changeover; the
        /// faster the athlete goes the shorter it gets, until a sprinter's shoe is
        /// on the track for about 0.09 s of a 0.21 s step — roughly a fifth of the
        /// full cycle, which is what leaves them airborne over half the time.
        /// </summary>
        private static float StanceFraction(float speedMs)
            => Mathf.Lerp(0.52f, 0.22f, Mathf.InverseLerp(1.5f, 10.5f, speedMs));

        /// <summary>
        /// How strongly this leg is planted at <paramref name="legPhase"/>. The
        /// left leg passes lowest at 3π/2, so the stance window is centred there
        /// and eased in and out so the foot is never snatched to the track.
        /// </summary>
        private static float StanceWeight(float legPhase, float stanceFraction)
        {
            float t = Mathf.Repeat(legPhase, Mathf.PI * 2f) / (Mathf.PI * 2f);
            // Distance around the cycle from the low point, in cycles.
            float d = Mathf.Abs(Mathf.Repeat(t - 0.75f + 0.5f, 1f) - 0.5f);
            float half = stanceFraction * 0.5f;
            if (d >= half) return 0f;
            // Full strength through the middle, easing over the outer third.
            return Mathf.SmoothStep(1f, 0f, Mathf.InverseLerp(half * 0.66f, half, d));
        }

        /// <summary>
        /// World height of the underside of the shoe. The ankle bone sits above the
        /// sole, and when the foot is rolled onto the toe the toe bone is the
        /// lowest point, so take whichever is lower.
        ///
        /// The two offsets are measured in the bind pose, with the foot flat, and
        /// are then applied as constants. That is right for running, where the shoe
        /// is close to flat through the part of the stride this solver acts on, but
        /// it under-reads a steeply angled foot — a shoe pointing down into a
        /// starting block reports a sole a good 10 cm below where the shoe actually
        /// is. Blocks are excluded from the solve for other reasons anyway, so this
        /// costs nothing there; it would need a real sole plane to fix properly.
        /// </summary>
        private float SoleHeight(Transform foot, Transform toe)
            => SoleHeightOf(foot, toe, ankleToSole, toeToSole);

        /// <summary>
        /// World height of the underside of a shoe, from the ankle and toe joints.
        /// Public so a probe can measure a pose it is sweeping without keeping its
        /// own copy of the shoe's offsets.
        /// </summary>
        public static float SoleHeightOf(Transform foot, Transform toe,
                                         float ankleOffset = 0.075f,
                                         float toeOffset = 0.053f)
        {
            if (foot == null) return float.NaN;
            float y = foot.position.y - ankleOffset;
            if (toe != null) y = Mathf.Min(y, toe.position.y - toeOffset);
            return y;
        }

        /// <summary>Ankle joint height above the underside of the shoe.</summary>
        [SerializeField] private float ankleToSole = 0.075f;
        /// <summary>Toe joint height above the underside of the shoe.</summary>
        [SerializeField] private float toeToSole = 0.053f;

        /// <summary>
        /// Measures how far the sole sits below the ankle and toe on THIS rig,
        /// while it is still in the bind pose with both feet level. Shoe meshes,
        /// stature scaling and the wardrobe all move that distance, and guessing
        /// it leaves the athlete a couple of centimetres into the tartan — small
        /// enough to look like a rendering artefact and large enough to see.
        /// </summary>
        public void CalibrateFromBindPose(Transform body)
        {
            if (body == null || _gait == null) _gait = GetComponent<AthleteProceduralAnimation>();
            if (body == null || _gait == null || _gait.footL == null) return;

            float lowest = float.MaxValue;
            foreach (var r in body.GetComponentsInChildren<Renderer>(true))
            {
                if (!r.enabled) continue;
                lowest = Mathf.Min(lowest, r.bounds.min.y);
            }
            if (lowest == float.MaxValue) return;

            ankleToSole = Mathf.Max(0.01f, _gait.footL.position.y - lowest);
            if (_gait.toeL != null) toeToSole = Mathf.Max(0.005f, _gait.toeL.position.y - lowest);
        }

        /// <summary>
        /// Two-bone IK for one leg. Only engages while the foot is at or below the
        /// ground — a swinging leg must be left alone, or the athlete drags a
        /// straight leg through the air.
        /// </summary>
        private void PlantFoot(Transform thigh, Transform shin, Transform foot, Transform toe,
                               float soleY, float stanceWeight)
        {
            if (thigh == null || shin == null || foot == null) return;

            float error = groundY - soleY;
            if (Mathf.Abs(error) < 0.002f) return;        // already planted

            // A foot below the surface is always corrected in full — nothing may
            // pass through the track, stance or not. Above it, the stance weight
            // decides, so a swinging leg is never dragged down.
            float weight = error > 0f ? 1f : stanceWeight;
            if (weight <= 0.001f) return;

            // Where the ankle has to be for the sole to meet the track.
            var target = foot.position + Vector3.up * (error * weight);

            float upperLen = Vector3.Distance(thigh.position, shin.position);
            float lowerLen = Vector3.Distance(shin.position, foot.position);
            if (upperLen < 1e-4f || lowerLen < 1e-4f) return;

            var hipPos = thigh.position;
            var toTarget = target - hipPos;
            float reach = toTarget.magnitude;
            // Never straighten past the leg's length; a locked knee snaps. When the
            // target is out of reach the leg simply extends toward it and the foot
            // stays short of the ground, which is exactly a flight phase.
            float maxReach = (upperLen + lowerLen) * 0.995f;
            reach = Mathf.Min(reach, maxReach);
            if (reach < 1e-4f) return;
            var aim = toTarget.normalized;
            target = hipPos + aim * reach;

            // Bend plane: keep the knee pointing the way the gait already has it,
            // so the solve never flips the joint backwards.
            var bendAxis = Vector3.Cross(
                (shin.position - thigh.position).normalized,
                (foot.position - shin.position).normalized);
            if (bendAxis.sqrMagnitude < 1e-6f)
            {
                bendAxis = Vector3.Cross(aim, thigh.right);
            }
            if (bendAxis.sqrMagnitude < 1e-6f) return;
            bendAxis = bendAxis.normalized;

            // Angle between the thigh and the straight hip-to-target line.
            float cosHip = Mathf.Clamp(
                (upperLen * upperLen + reach * reach - lowerLen * lowerLen) / (2f * upperLen * reach),
                -1f, 1f);
            float hipAngle = Mathf.Acos(cosHip) * Mathf.Rad2Deg;

            // Aim the thigh, then aim the shin straight at the target. Rotating each
            // bone onto a direction we computed — rather than by a signed delta —
            // means there is no sign convention left to get wrong, and the second
            // step corrects whatever the first one left over.
            var desiredThighDir = Quaternion.AngleAxis(-hipAngle, bendAxis) * aim;
            AimBone(thigh, shin.position - thigh.position, desiredThighDir);
            AimBone(shin, foot.position - shin.position, target - shin.position);

            // Keep the sole flat rather than following the thigh through the plant.
            var footForward = Vector3.ProjectOnPlane(foot.forward, Vector3.up);
            if (footForward.sqrMagnitude > 1e-6f)
            {
                foot.rotation = Quaternion.Slerp(
                    foot.rotation,
                    Quaternion.LookRotation(footForward.normalized, Vector3.up),
                    0.5f);
            }
        }

        /// <summary>Rotates a bone so <paramref name="currentDir"/> points along
        /// <paramref name="desiredDir"/>, leaving its twist about that axis alone.</summary>
        private static void AimBone(Transform bone, Vector3 currentDir, Vector3 desiredDir)
        {
            if (currentDir.sqrMagnitude < 1e-8f || desiredDir.sqrMagnitude < 1e-8f) return;
            bone.rotation = Quaternion.FromToRotation(currentDir.normalized, desiredDir.normalized)
                          * bone.rotation;
        }
    }
}
