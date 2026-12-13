using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Plays <see cref="AthleteActionPoseLibrary"/> actions on an athlete rig as a layer above the
    /// procedural locomotion: it runs in <c>LateUpdate</c>, after <see cref="AthleteProceduralAnimation"/>
    /// has written its pose, and cross-fades the bones it claims toward the action pose. Upper-body-only
    /// actions leave hip and legs to the locomotion layer, so an athlete can wave mid-jog; full-body
    /// actions take the whole rig. Stopping fades the layer weight back to zero, at which point the
    /// locomotion layer is untouched again — this component never needs to restore anything itself.
    /// </summary>
    [DefaultExecutionOrder(-50)] // before SkinnedBodyRetargeter.LateUpdate, so the skinned body sees the layered pose
    public class AthleteActionAnimator : MonoBehaviour
    {
        [Header("Rig bones (auto-bound from the AthleteRigBuilder skeleton when left empty)")]
        public Transform hip, torso, chest, head;
        public Transform thighL, thighR, shinL, shinR, footL, footR;
        public Transform upperArmL, upperArmR, foreArmL, foreArmR;

        [Header("Blending")]
        [Range(0.05f, 2f)] public float fadeSeconds = 0.35f;

        private AthleteAction _action = AthleteAction.None;
        private bool _loop;
        private float _duration;
        private float _elapsed;
        private float _delayRemaining;
        private float _weight;
        private bool _fadingOut;
        private Action _onComplete;

        public AthleteAction CurrentAction => _action;
        public bool IsPlaying => _action != AthleteAction.None;
        public float Weight => _weight;

        private void Awake()
        {
            if (hip == null)
            {
                AutoBind();
            }
        }

        /// <summary>Copies bone references from an already-bound locomotion component.</summary>
        public void BindFrom(AthleteProceduralAnimation source)
        {
            if (source == null)
            {
                return;
            }
            hip = source.hip; torso = source.torso; chest = source.chest; head = source.head;
            thighL = source.thighL; thighR = source.thighR;
            shinL = source.shinL; shinR = source.shinR;
            footL = source.footL; footR = source.footR;
            upperArmL = source.upperArmL; upperArmR = source.upperArmR;
            foreArmL = source.foreArmL; foreArmR = source.foreArmR;
        }

        /// <summary>Finds the rig bones by their builder names under this transform.</summary>
        public void AutoBind()
        {
            var apa = GetComponent<AthleteProceduralAnimation>();
            if (apa != null && apa.hip != null)
            {
                BindFrom(apa);
                return;
            }
            hip = AthleteRigBuilder.FindDeep(transform, "Rig_Hip");
            torso = AthleteRigBuilder.FindDeep(transform, "Rig_Torso");
            chest = AthleteRigBuilder.FindDeep(transform, "Rig_Chest");
            head = AthleteRigBuilder.FindDeep(transform, "Rig_Head");
            thighL = AthleteRigBuilder.FindDeep(transform, "Rig_ThighL");
            thighR = AthleteRigBuilder.FindDeep(transform, "Rig_ThighR");
            shinL = AthleteRigBuilder.FindDeep(transform, "Rig_ShinL");
            shinR = AthleteRigBuilder.FindDeep(transform, "Rig_ShinR");
            footL = AthleteRigBuilder.FindDeep(transform, "Rig_FootL");
            footR = AthleteRigBuilder.FindDeep(transform, "Rig_FootR");
            upperArmL = AthleteRigBuilder.FindDeep(transform, "Rig_UpperArmL");
            upperArmR = AthleteRigBuilder.FindDeep(transform, "Rig_UpperArmR");
            foreArmL = AthleteRigBuilder.FindDeep(transform, "Rig_ForeArmL");
            foreArmR = AthleteRigBuilder.FindDeep(transform, "Rig_ForeArmR");
        }

        /// <summary>
        /// Starts an action. Looping defaults to the library's natural behaviour; a custom
        /// <paramref name="durationSeconds"/> overrides the cycle length, and
        /// <paramref name="delaySeconds"/> holds the layer silent before fading in.
        /// <paramref name="onComplete"/> fires once for one-shot actions after the fade-out.
        /// </summary>
        public void Play(AthleteAction action, bool? loop = null, float? durationSeconds = null,
                         float delaySeconds = 0f, Action onComplete = null)
        {
            if (action == AthleteAction.None)
            {
                Stop();
                return;
            }
            _action = action;
            _loop = loop ?? AthleteActionPoseLibrary.IsLoopable(action);
            _duration = Mathf.Max(0.05f, durationSeconds ?? AthleteActionPoseLibrary.Duration(action));
            _elapsed = 0f;
            _delayRemaining = Mathf.Max(0f, delaySeconds);
            _fadingOut = false;
            _onComplete = onComplete;
        }

        /// <summary>Fades the layer out; the locomotion layer takes back over as weight reaches zero.</summary>
        public void Stop()
        {
            if (_action != AthleteAction.None)
            {
                _fadingOut = true;
            }
        }

        private void LateUpdate()
        {
            float dt = Time.deltaTime;
#if UNITY_EDITOR
            // Edit-mode pose tests and captures tick with deltaTime == 0.
            if (!Application.isPlaying && dt <= 0f)
            {
                dt = 1f / 50f;
            }
#endif
            Step(dt);
        }

        private void Step(float dt)
        {
            if (_action == AthleteAction.None && _weight <= 0f)
            {
                return;
            }

            if (_delayRemaining > 0f)
            {
                _delayRemaining -= dt;
                if (_delayRemaining > 0f)
                {
                    return;
                }
            }

            float fadeStep = dt / Mathf.Max(0.05f, fadeSeconds);

            if (_action != AthleteAction.None)
            {
                _elapsed += dt;
                if (!_loop && _elapsed >= _duration)
                {
                    _fadingOut = true; // one-shot finished; onComplete fires when the fade reaches zero
                }
            }

            _weight = Mathf.Clamp01(_weight + (_fadingOut ? -fadeStep : fadeStep));

            if (_weight <= 0f)
            {
                var completed = _onComplete;
                _action = AthleteAction.None;
                _fadingOut = false;
                _onComplete = null;
                completed?.Invoke();
                return;
            }

            float phase = _loop
                ? Mathf.Repeat(_elapsed / _duration, 1f)
                : Mathf.Clamp01(_elapsed / _duration);
            var pose = AthleteActionPoseLibrary.Evaluate(_action, phase);
            bool upperOnly = AthleteActionPoseLibrary.IsUpperBodyOnly(_action);

            if (!upperOnly)
            {
                if (hip != null)
                {
                    hip.localPosition = Vector3.Lerp(hip.localPosition, pose.hipOffset, _weight);
                    BlendBone(hip, pose.hipEuler);
                }
                BlendBone(thighL, pose.thighL);
                BlendBone(thighR, pose.thighR);
                BlendBone(shinL, pose.shinL);
                BlendBone(shinR, pose.shinR);
                BlendBone(footL, pose.footL);
                BlendBone(footR, pose.footR);
            }

            BlendBone(torso, pose.torsoEuler);
            BlendBone(chest, pose.chestEuler);
            BlendBone(head, pose.headEuler);
            BlendBone(upperArmL, pose.upperArmL);
            BlendBone(upperArmR, pose.upperArmR);
            BlendBone(foreArmL, pose.foreArmL);
            BlendBone(foreArmR, pose.foreArmR);
        }

        private void BlendBone(Transform bone, Vector3 targetEuler)
        {
            if (bone == null)
            {
                return;
            }
            bone.localRotation = Quaternion.Slerp(bone.localRotation, Quaternion.Euler(targetEuler), _weight);
        }
    }
}
