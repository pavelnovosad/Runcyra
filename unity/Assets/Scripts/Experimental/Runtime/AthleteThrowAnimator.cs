using System;
using System.Collections;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Drives a throwing action on an athlete rig by applying <see cref="ThrowAnimationPose"/> to the
    /// throwing arm and torso over a short sequence, and fires <c>onRelease</c> at the release point
    /// so a <c>ThrowTrajectoryAnimator</c> can launch the implement at exactly the right moment.
    ///
    /// <para>Additive and self-contained — it composes onto the assigned bones' rest rotations and
    /// never touches the main procedural-locomotion component, so it can't regress existing motion.
    /// Assign whichever bones exist; unassigned ones are skipped.</para>
    /// </summary>
    public class AthleteThrowAnimator : MonoBehaviour
    {
        [Header("Rig bones (throwing side)")]
        public Transform throwingUpperArm;
        public Transform throwingForeArm;
        public Transform torso;

        [Header("Timing / style")]
        public ThrowAnimationPose.Style style = ThrowAnimationPose.Style.Overarm;
        public float duration = 1.1f;

        private bool _throwing;
        public bool IsThrowing => _throwing;

        /// <summary>
        /// Plays the throw. <paramref name="onRelease"/> fires once as the hand opens (cue the
        /// implement flight); <paramref name="onComplete"/> fires after the follow-through.
        /// </summary>
        public void Throw(Action onRelease = null, Action onComplete = null)
        {
            if (_throwing)
            {
                return;
            }
            _throwing = true;
            if (isActiveAndEnabled)
            {
                StartCoroutine(Play(onRelease, onComplete));
            }
            else
            {
                // No scene to animate in (e.g. edit-time): still honour the callbacks in order.
                onRelease?.Invoke();
                onComplete?.Invoke();
                _throwing = false;
            }
        }

        private IEnumerator Play(Action onRelease, Action onComplete)
        {
            Quaternion baseUpper = throwingUpperArm != null ? throwingUpperArm.localRotation : Quaternion.identity;
            Quaternion baseFore = throwingForeArm != null ? throwingForeArm.localRotation : Quaternion.identity;
            Quaternion baseTorso = torso != null ? torso.localRotation : Quaternion.identity;

            bool releaseFired = false;
            float t = 0f;
            float dur = Mathf.Max(0.1f, duration);

            while (t < dur)
            {
                float phase = t / dur;
                var pose = ThrowAnimationPose.Evaluate(phase, style);
                Apply(pose, baseUpper, baseFore, baseTorso);

                if (!releaseFired && pose.released)
                {
                    releaseFired = true;
                    onRelease?.Invoke();
                }

                t += Time.deltaTime;
                yield return null;
            }

            Apply(ThrowAnimationPose.Evaluate(1f, style), baseUpper, baseFore, baseTorso);
            if (!releaseFired)
            {
                onRelease?.Invoke();
            }
            _throwing = false;
            onComplete?.Invoke();
        }

        private void Apply(ThrowAnimationPose.Pose pose, Quaternion baseUpper, Quaternion baseFore, Quaternion baseTorso)
        {
            // Axis convention: arm pitch about local X, torso twist about local Y, lean about local X.
            if (throwingUpperArm != null)
            {
                throwingUpperArm.localRotation = baseUpper * Quaternion.Euler(pose.shoulderPitchDeg, 0f, 0f);
            }
            if (throwingForeArm != null)
            {
                throwingForeArm.localRotation = baseFore * Quaternion.Euler(pose.elbowFlexDeg, 0f, 0f);
            }
            if (torso != null)
            {
                torso.localRotation = baseTorso * Quaternion.Euler(pose.torsoLeanDeg, pose.torsoTwistDeg, 0f);
            }
        }
    }
}
