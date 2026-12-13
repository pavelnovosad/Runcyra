using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Resolves which skeleton a cosmetic should hang off, and measures the athlete
    /// in metres so everything built on top fits the body the player actually sees.
    ///
    /// This matters because the athlete is two skeletons at once: the procedural
    /// driver rig (<see cref="AthleteRigBuilder"/>) that the gait engine animates, and
    /// the skinned body whose own armature <see cref="SkinnedBodyRetargeter"/> drives
    /// from it. The two do not share a space — the body sits at its own scale and
    /// offset — so armour parented to driver bones floats behind the runner. When a
    /// skinned body is present we bind to its bones instead, exactly like the wardrobe
    /// garments do.
    /// </summary>
    public sealed class DarkAngelSkeleton
    {
        public Transform hip, torso, chest, neck, head;
        public Transform shoulderL, shoulderR, upperArmL, upperArmR;
        public Transform foreArmL, foreArmR, handL, handR;
        public Transform thighL, thighR, shinL, shinR, footL, footR;

        /// <summary>True when the skin is bound to a skinned body's own armature.</summary>
        public bool boundToSkinnedBody;

        // ── character frame, world space, captured at build time ─────────────────
        public Vector3 up = Vector3.up;
        public Vector3 forward = Vector3.forward;
        public Vector3 right = Vector3.right;

        /// <summary>Sole-to-crown stature in metres — every dimension scales off it.</summary>
        public float height = 1.86f;
        /// <summary>Shoulder joint separation in metres.</summary>
        public float shoulderSpan = 0.42f;

        public bool IsValid => chest != null && head != null && hip != null;

        /// <summary>Head centre, a head-radius above the skull-base bone.</summary>
        public Vector3 HeadCentre => head.position + up * (height * 0.048f);
        public float HeadRadius => height * 0.047f;

        public static DarkAngelSkeleton Resolve(AthleteProceduralAnimation anim)
        {
            if (anim == null)
            {
                return null;
            }

            var s = new DarkAngelSkeleton();
            var retargeter = anim.GetComponentInParent<SkinnedBodyRetargeter>()
                          ?? anim.GetComponentInChildren<SkinnedBodyRetargeter>(true);

            if (retargeter != null && retargeter.BoundPairCount >= 10)
            {
                s.boundToSkinnedBody = true;
                s.hip = retargeter.BoundBone("Hips");
                s.torso = retargeter.BoundBone("Spine");
                s.chest = retargeter.BoundBone("Chest");
                s.neck = retargeter.BoundBone("Neck");
                s.head = retargeter.BoundBone("Head");
                s.shoulderL = retargeter.BoundBone("LShoulder");
                s.shoulderR = retargeter.BoundBone("RShoulder");
                s.upperArmL = retargeter.BoundBone("LUpperArm");
                s.upperArmR = retargeter.BoundBone("RUpperArm");
                s.foreArmL = retargeter.BoundBone("LForearm");
                s.foreArmR = retargeter.BoundBone("RForearm");
                s.handL = retargeter.BoundBone("LHand");
                s.handR = retargeter.BoundBone("RHand");
                s.thighL = retargeter.BoundBone("LThigh");
                s.thighR = retargeter.BoundBone("RThigh");
                s.shinL = retargeter.BoundBone("LShin");
                s.shinR = retargeter.BoundBone("RShin");
                s.footL = retargeter.BoundBone("LFoot");
                s.footR = retargeter.BoundBone("RFoot");
            }

            // Either there is no skinned body, or its rig was missing joints — fall
            // back to the driver rig, which always has the full set.
            if (!s.IsValid || s.upperArmL == null || s.thighL == null)
            {
                s.boundToSkinnedBody = false;
                s.hip = anim.hip; s.torso = anim.torso; s.chest = anim.chest;
                s.neck = anim.neck; s.head = anim.head;
                s.shoulderL = anim.shoulderL; s.shoulderR = anim.shoulderR;
                s.upperArmL = anim.upperArmL; s.upperArmR = anim.upperArmR;
                s.foreArmL = anim.foreArmL; s.foreArmR = anim.foreArmR;
                s.handL = anim.handL; s.handR = anim.handR;
                s.thighL = anim.thighL; s.thighR = anim.thighR;
                s.shinL = anim.shinL; s.shinR = anim.shinR;
                s.footL = anim.footL; s.footR = anim.footR;
            }

            if (!s.IsValid)
            {
                return null;
            }

            s.Measure(anim);
            return s;
        }

        /// <summary>
        /// Builds the world-space character frame and takes the two measurements every
        /// dimension derives from: stature and shoulder span.
        /// </summary>
        private void Measure(AthleteProceduralAnimation anim)
        {
            up = (chest.position - hip.position);
            up = up.sqrMagnitude > 1e-6f ? up.normalized : Vector3.up;

            forward = ResolveFacing(anim, out facingSource);
            right = Vector3.Cross(up, forward).normalized;

            if (upperArmL != null && upperArmR != null)
            {
                shoulderSpan = Vector3.Distance(upperArmL.position, upperArmR.position);
            }
            else if (shoulderL != null && shoulderR != null)
            {
                shoulderSpan = Vector3.Distance(shoulderL.position, shoulderR.position) * 1.6f;
            }

            // Stature: measure the rendered mesh when there is one, otherwise infer it
            // from the skeleton (crown ≈ head bone + a head, sole ≈ ankle − a foot).
            float measured = 0f;
            var body = anim.GetComponentInParent<Transform>();
            if (body != null)
            {
                foreach (var renderer in body.GetComponentsInChildren<SkinnedMeshRenderer>(true))
                {
                    measured = Mathf.Max(measured, renderer.bounds.size.y);
                }
            }
            if (measured < 0.5f)
            {
                float ankle = footL != null ? footL.position.y : hip.position.y - 0.9f;
                measured = (head.position.y - ankle) * 1.32f;
            }
            height = Mathf.Clamp(measured, 1.2f, 2.6f);

            // A believable span is ~23 % of stature; clamp so a broken rig can't
            // produce a pin-headed or barn-door wide angel.
            shoulderSpan = Mathf.Clamp(shoulderSpan, height * 0.16f, height * 0.30f);
        }

        /// <summary>Which cue the facing was taken from — logged by the capture tool.</summary>
        public string facingSource = "";

        /// <summary>
        /// Which way the athlete looks. Transform forward is not trustworthy here: the
        /// driver rig is authored facing local −Z and then flipped, and an imported body
        /// carries whatever orientation it was exported with. Toes, however, always
        /// point forwards — so the visible mesh's own toe bone is the ground truth, with
        /// the driver's toe and finally the rig root as fallbacks.
        /// </summary>
        private Vector3 ResolveFacing(AthleteProceduralAnimation anim, out string source)
        {
            Transform scope = anim.root != null ? anim.root : anim.transform;

            Transform bodyFoot = null, bodyToe = null;
            foreach (var smr in scope.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                var bones = smr.bones;
                if (bones == null)
                {
                    continue;
                }
                foreach (var bone in bones)
                {
                    if (bone == null)
                    {
                        continue;
                    }
                    string n = bone.name.ToLowerInvariant();
                    bool leftish = n.Contains("_l") || n.Contains(".l") || n.Contains("left");
                    if (!leftish)
                    {
                        continue;
                    }
                    if (bodyToe == null && (n.Contains("ball") || n.Contains("toe")))
                    {
                        bodyToe = bone;
                    }
                    else if (bodyFoot == null && n.Contains("foot"))
                    {
                        bodyFoot = bone;
                    }
                }
            }

            Vector3 dir;
            if (bodyFoot != null && bodyToe != null)
            {
                source = $"skinnedToe({bodyToe.name})";
                dir = bodyToe.position - bodyFoot.position;
            }
            else if (anim.toeL != null && anim.footL != null)
            {
                source = "driverToe";
                dir = anim.toeL.position - anim.footL.position;
            }
            else
            {
                source = "rigRoot";
                dir = anim.transform.forward;
            }

            dir = Vector3.ProjectOnPlane(dir, up);
            if (dir.sqrMagnitude < 1e-6f)
            {
                source += "+fallback";
                dir = Vector3.ProjectOnPlane(anim.transform.forward, up);
            }
            if (dir.sqrMagnitude < 1e-6f)
            {
                dir = Vector3.forward;
            }
            return dir.normalized;
        }

        /// <summary>World point offset from <paramref name="origin"/> in character axes.</summary>
        public Vector3 Point(Vector3 origin, float rightward, float upward, float backward) =>
            origin + right * rightward + up * upward - forward * backward;

        /// <summary>Rotation whose +Z points along <paramref name="dir"/>, rolled upright.</summary>
        public Quaternion Aim(Vector3 dir)
        {
            if (dir.sqrMagnitude < 1e-8f)
            {
                return Quaternion.LookRotation(forward, up);
            }
            Vector3 reference = Mathf.Abs(Vector3.Dot(dir.normalized, up)) > 0.94f ? forward : up;
            return Quaternion.LookRotation(dir.normalized, reference);
        }
    }
}
