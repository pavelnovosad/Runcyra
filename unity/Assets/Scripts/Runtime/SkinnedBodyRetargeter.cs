using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Drives the Blender-skinned athlete body from the procedural primitive rig.
    ///
    /// The biomechanical animator writes absolute local Euler angles and assumes
    /// identity rest rotations — imported FBX armature bones have arbitrary rest
    /// orientations, so the animator cannot drive them directly. Instead the
    /// primitive rig stays as the (invisible) driver and this component copies
    /// world rotations across every frame with per-bone rest-pose compensation:
    ///
    ///     dst.rotation = src.rotation * offset,
    ///     offset = src.rotation⁻¹ · dst.rotation   (captured at bind time)
    ///
    /// The armature root also follows the driver hip's position so bob/sway and
    /// the blocks crouch carry over.
    /// </summary>
    public class SkinnedBodyRetargeter : MonoBehaviour
    {
        private struct Pair
        {
            public Transform src;
            public Transform dst;
            public Quaternion offset;
        }

        private readonly List<Pair> _pairs = new List<Pair>();
        private Transform _srcHip;
        private Transform _dstRoot;
        private Vector3 _rootOffsetLocal;   // armature-root offset from the hip, in hip space at rest

        // What Bind was last given. The bone pairs above are runtime-only — a rig
        // that gets built and then SAVED INTO A SCENE deserialises with an empty
        // pair list, and nothing rebinds it: the driver rig animates and the body
        // the player sees stands perfectly still. Keeping the two ends serialised
        // lets the component put itself back together.
        [SerializeField, HideInInspector] private AthleteProceduralAnimation _boundDriver;
        [SerializeField, HideInInspector] private Transform _boundArmatureRoot;
        [SerializeField, HideInInspector] private bool _boundCalibratePose;

        /// <summary>Number of driver→armature bone pairs bound (test/diagnostic).</summary>
        public int BoundPairCount => _pairs.Count;

        /// <summary>
        /// The body-side bone bound to a logical joint ("Chest", "LForearm", …), or
        /// null when this rig had no match. Lets cosmetics attach to the geometry the
        /// player actually sees instead of to the driver skeleton, which sits in its
        /// own space.
        /// </summary>
        public Transform BoundBone(string logical)
        {
            if (string.IsNullOrEmpty(logical))
            {
                return null;
            }
            return _dstByLogical.TryGetValue(logical, out var bone) ? bone : null;
        }

        // Logical bone → (driver src, armature dst), kept so an external rig can be
        // pose-calibrated (T-pose → driver pose) before offsets are captured.
        private readonly Dictionary<string, Transform> _srcByLogical = new Dictionary<string, Transform>();
        private readonly Dictionary<string, Transform> _dstByLogical = new Dictionary<string, Transform>();

        // Parent → child for bone-direction calibration (root-first order matters).
        private static readonly (string parent, string child)[] CalibrationChain =
        {
            ("Hips","Spine"), ("Spine","Chest"), ("Chest","Neck"), ("Neck","Head"),
            ("LShoulder","LUpperArm"), ("LUpperArm","LForearm"), ("LForearm","LHand"),
            ("RShoulder","RUpperArm"), ("RUpperArm","RForearm"), ("RForearm","RHand"),
            ("LThigh","LShin"), ("LShin","LFoot"),
            ("RThigh","RShin"), ("RShin","RFoot"),
        };

        /// <summary>Binds driver rig bones to same-purpose armature bones.</summary>
        public void Bind(AthleteProceduralAnimation driver, Transform armatureRoot)
        {
            Bind(driver, armatureRoot, false);
        }

        /// <param name="calibratePose">
        /// When true, the armature is rotated to match the driver's bone directions
        /// before rest offsets are captured — required for an external rig authored
        /// in a different rest pose (e.g. a T-pose Rocketbox/Mixamo avatar vs the
        /// driver's arms-down rest); without it the limbs stay frozen in the import
        /// pose. The native AthleteBody already matches the driver, so it binds with
        /// calibration off (a near-no-op anyway).
        /// </param>
        public void Bind(AthleteProceduralAnimation driver, Transform armatureRoot, bool calibratePose)
        {
            _pairs.Clear();
            _srcByLogical.Clear();
            _dstByLogical.Clear();
            _srcHip = driver.hip;
            _dstRoot = armatureRoot;

            // Remember both ends so the binding survives serialisation.
            _boundDriver = driver;
            _boundArmatureRoot = armatureRoot;
            _boundCalibratePose = calibratePose;

            // Match by trying each candidate name in order, so a dropped-in external
            // rig (native AthleteBody, Mixamo, 3ds-Max/Biped Rocketbox, UE) all bind
            // without code changes. First match wins. Records the logical pairing.
            void Map(Transform src, string logical, params string[] dstNames)
            {
                if (src == null) return;
                Transform dst = null;
                foreach (var n in dstNames)
                {
                    dst = AthleteRigBuilder.FindDeep(armatureRoot, n);
                    if (dst != null) break;
                }
                if (dst == null) return;
                _srcByLogical[logical] = src;
                _dstByLogical[logical] = dst;
            }

            Map(driver.pelvis,    "Hips", "Hips", "mixamorig:Hips", "pelvis", "Bip01_Pelvis", "Bip01 Pelvis");
            Map(driver.torso,     "Spine", "Spine", "mixamorig:Spine", "spine_01", "Bip01_Spine", "Bip01 Spine");
            Map(driver.chest,     "Chest", "Chest", "mixamorig:Spine2", "mixamorig:Spine1", "spine_03", "Bip01_Spine2", "Bip01 Spine2", "Bip01 Spine1");
            Map(driver.neck,      "Neck", "Neck", "mixamorig:Neck", "neck_01", "Bip01_Neck", "Bip01 Neck");
            Map(driver.head,      "Head", "Head", "mixamorig:Head", "head", "Bip01_Head", "Bip01 Head");
            Map(driver.shoulderL, "LShoulder", "LShoulder", "mixamorig:LeftShoulder", "clavicle_l", "Bip01_L_Clavicle", "Bip01 L Clavicle");
            Map(driver.shoulderR, "RShoulder", "RShoulder", "mixamorig:RightShoulder", "clavicle_r", "Bip01_R_Clavicle", "Bip01 R Clavicle");
            Map(driver.upperArmL, "LUpperArm", "LUpperArm", "LArm", "mixamorig:LeftArm", "upperarm_l", "Bip01_L_UpperArm", "Bip01 L UpperArm");
            Map(driver.upperArmR, "RUpperArm", "RUpperArm", "RArm", "mixamorig:RightArm", "upperarm_r", "Bip01_R_UpperArm", "Bip01 R UpperArm");
            Map(driver.foreArmL,  "LForearm", "LForearm", "LForeArm", "mixamorig:LeftForeArm", "lowerarm_l", "Bip01_L_Forearm", "Bip01 L Forearm");
            Map(driver.foreArmR,  "RForearm", "RForearm", "RForeArm", "mixamorig:RightForeArm", "lowerarm_r", "Bip01_R_Forearm", "Bip01 R Forearm");
            Map(driver.handL,     "LHand", "LHand", "mixamorig:LeftHand", "hand_l", "Bip01_L_Hand", "Bip01 L Hand");
            Map(driver.handR,     "RHand", "RHand", "mixamorig:RightHand", "hand_r", "Bip01_R_Hand", "Bip01 R Hand");
            Map(driver.thighL,    "LThigh", "LThigh", "mixamorig:LeftUpLeg", "thigh_l", "Bip01_L_Thigh", "Bip01 L Thigh");
            Map(driver.thighR,    "RThigh", "RThigh", "mixamorig:RightUpLeg", "thigh_r", "Bip01_R_Thigh", "Bip01 R Thigh");
            Map(driver.shinL,     "LShin", "LShin", "LLeg", "mixamorig:LeftLeg", "calf_l", "Bip01_L_Calf", "Bip01 L Calf");
            Map(driver.shinR,     "RShin", "RShin", "RLeg", "mixamorig:RightLeg", "calf_r", "Bip01_R_Calf", "Bip01 R Calf");
            Map(driver.footL,     "LFoot", "LFoot", "mixamorig:LeftFoot", "foot_l", "Bip01_L_Foot", "Bip01 L Foot");
            Map(driver.footR,     "RFoot", "RFoot", "mixamorig:RightFoot", "foot_r", "Bip01_R_Foot", "Bip01 R Foot");

            // Always yaw-align the armature with the driver first. Direction
            // calibration cannot see yaw (a vertical spine matches at any yaw), and a
            // body bound 180° off renders every world-space delta mirrored: forward
            // bows become backbends and spread legs render crossed. Data-driven, so a
            // correctly oriented body is a no-op and a flipped one (the Blender base
            // body imports facing the opposite way to the driver) gets fixed here.
            AlignRootYaw();

            if (calibratePose)
            {
                CalibratePose();
            }

            // Capture rest offsets (after any calibration) and build the pair list.
            foreach (var kv in _srcByLogical)
            {
                var src = kv.Value;
                if (!_dstByLogical.TryGetValue(kv.Key, out var dst)) continue;
                _pairs.Add(new Pair
                {
                    src = src,
                    dst = dst,
                    offset = Quaternion.Inverse(src.rotation) * dst.rotation,
                });
            }

            _rootOffsetLocal = _srcHip != null
                ? _srcHip.InverseTransformPoint(_dstRoot.position)
                : Vector3.zero;

            // Vertical self-calibration: land the mesh ankles on the driver's ankle
            // line. Authored instance offsets drifted per body (the Blender base body
            // sat ~0.5–1 m low, burying athletes to the waist in real scenes); the
            // driver rig is the gameplay-calibrated ground truth, so measure the
            // world-Y gap between matching foot bones at rest and fold it into the
            // root-follow offset instead of trusting hand-tuned constants.
            if (_srcHip != null &&
                _srcByLogical.TryGetValue("LFoot", out var srcFootCal) &&
                _dstByLogical.TryGetValue("LFoot", out var dstFootCal))
            {
                float ankleDeltaY = dstFootCal.position.y - srcFootCal.position.y;
                if (Mathf.Abs(ankleDeltaY) > 0.005f)
                {
                    _dstRoot.position -= new Vector3(0f, ankleDeltaY, 0f);
                    _rootOffsetLocal = _srcHip.InverseTransformPoint(_dstRoot.position);
                    GameLog.Log($"[SkinnedBodyRetargeter] ankle-line calibration: moved body {-ankleDeltaY:+0.000;-0.000} m vertically");
                }
            }

            if (_pairs.Count < 10)
            {
                var names = new System.Text.StringBuilder();
                foreach (var child in armatureRoot.GetComponentsInChildren<Transform>(true))
                {
                    names.Append(child.name).Append(' ');
                }
                GameLog.Warn($"[SkinnedBodyRetargeter] only {_pairs.Count} bones bound — armature children: {names}");
            }
            else
            {
                GameLog.Log($"[SkinnedBodyRetargeter] bound {_pairs.Count} bone pairs");
            }
        }

        /// <summary>
        /// Rotates the whole armature about Y so its left→right hip axis matches the
        /// driver's, projected onto the ground plane. Uses thighs (widest, most
        /// reliably named pair); falls back to shoulders when a rig has no thighs.
        /// </summary>
        private void AlignRootYaw()
        {
            if (_dstRoot == null)
            {
                return;
            }
            // Prefer the anatomical forward axis (foot → toe): a rig whose L/R bone
            // names are anatomically mirrored still reports a correct forward, whereas
            // the left→right lateral axis looks aligned while the body is 180° off.
            bool srcOk = TryGetForwardAxis(_srcByLogical, out var srcAxis)
                || TryGetLateralAxis(_srcByLogical, out srcAxis);
            bool dstOk = TryGetForwardAxis(_dstByLogical, out var dstAxis)
                || TryGetLateralAxis(_dstByLogical, out dstAxis);
            if (!srcOk || !dstOk)
            {
                return;
            }
            // SignedAngle about the up axis, NOT FromToRotation: the common broken case
            // is a body bound exactly 180° off, where FromToRotation's axis choice is
            // arbitrary and can flip the model upside down instead of yawing it.
            float yawDegrees = Vector3.SignedAngle(dstAxis, srcAxis, Vector3.up);
            if (Mathf.Abs(yawDegrees) > 1f)
            {
                GameLog.Log($"[SkinnedBodyRetargeter] yaw-aligning '{_dstRoot.name}' by {yawDegrees:0.#}°");
            }
            _dstRoot.rotation = Quaternion.AngleAxis(yawDegrees, Vector3.up) * _dstRoot.rotation;
        }

        /// <summary>
        /// Anatomical forward on the ground plane, averaged over both feet's foot→toe
        /// directions. The toe is found as the foot child with the largest planar
        /// offset (rigs name toes wildly, but the toe is always in front of the ankle).
        /// </summary>
        private static bool TryGetForwardAxis(Dictionary<string, Transform> bones, out Vector3 axis)
        {
            axis = Vector3.zero;
            var sum = Vector3.zero;
            foreach (var footName in new[] { "LFoot", "RFoot" })
            {
                if (!bones.TryGetValue(footName, out var foot))
                {
                    continue;
                }
                Transform toe = null;
                float best = 1e-6f;
                foreach (Transform child in foot)
                {
                    // Foot bones also carry shoe geometry; a child actually named
                    // "toe" always wins over the planar-offset heuristic.
                    bool namedToe = child.name.IndexOf("toe", System.StringComparison.OrdinalIgnoreCase) >= 0;
                    var offset = child.position - foot.position;
                    offset.y = 0f;
                    if (namedToe && offset.sqrMagnitude > 1e-6f)
                    {
                        toe = child;
                        break;
                    }
                    if (offset.sqrMagnitude > best)
                    {
                        best = offset.sqrMagnitude;
                        toe = child;
                    }
                }
                if (toe == null)
                {
                    continue;
                }
                var dir = toe.position - foot.position;
                dir.y = 0f;
                sum += dir.normalized;
            }
            if (sum.sqrMagnitude < 1e-6f)
            {
                return false;
            }
            axis = sum.normalized;
            return true;
        }

        private static bool TryGetLateralAxis(Dictionary<string, Transform> bones, out Vector3 axis)
        {
            axis = Vector3.zero;
            foreach (var (left, right) in new[] { ("LThigh", "RThigh"), ("LShoulder", "RShoulder"), ("LUpperArm", "RUpperArm") })
            {
                if (bones.TryGetValue(left, out var l) && bones.TryGetValue(right, out var r))
                {
                    var lateral = l.position - r.position;
                    lateral.y = 0f;
                    if (lateral.sqrMagnitude > 1e-8f)
                    {
                        axis = lateral.normalized;
                        return true;
                    }
                }
            }
            return false;
        }

        /// <summary>
        /// Rotates the armature so each bone points the same way as the driver's
        /// matching bone (root → leaf), turning an arbitrary import rest pose into
        /// the driver's pose. After this, captured offsets are axis-only and the
        /// per-frame copy reproduces the driver's motion instead of freezing the
        /// import (T-)pose.
        /// </summary>
        private void CalibratePose()
        {
            foreach (var (parent, child) in CalibrationChain)
            {
                if (!_srcByLogical.TryGetValue(parent, out var srcP) ||
                    !_srcByLogical.TryGetValue(child, out var srcC) ||
                    !_dstByLogical.TryGetValue(parent, out var dstP) ||
                    !_dstByLogical.TryGetValue(child, out var dstC))
                {
                    continue;
                }
                Vector3 srcDir = srcC.position - srcP.position;
                Vector3 dstDir = dstC.position - dstP.position;
                if (srcDir.sqrMagnitude < 1e-8f || dstDir.sqrMagnitude < 1e-8f)
                {
                    continue;
                }
                var align = Quaternion.FromToRotation(dstDir.normalized, srcDir.normalized);
                dstP.rotation = align * dstP.rotation;
            }
        }

        private void LateUpdate()
        {
            Apply();
        }

        private void Awake()
        {
            EnsureBound();
        }

        /// <summary>
        /// Rebinds if the runtime pair list is empty — after a domain reload, or
        /// when the rig was serialised into a scene. Returns whether the component
        /// is able to drive the body.
        ///
        /// Must be called with the athlete at rest: Bind captures rest offsets from
        /// the current pose.
        /// </summary>
        public bool EnsureBound()
        {
            if (_pairs.Count > 0) return true;

            var driver = _boundDriver != null ? _boundDriver : GetComponentInParent<AthleteProceduralAnimation>();
            var armature = _boundArmatureRoot != null ? _boundArmatureRoot : FindArmatureRoot();
            if (driver == null || armature == null) return false;

            Bind(driver, armature, _boundCalibratePose);
            return _pairs.Count > 0;
        }

        /// <summary>The skinned body under this rig, when the serialised reference
        /// has been lost as well.</summary>
        private Transform FindArmatureRoot()
        {
            var skinned = GetComponentInChildren<SkinnedMeshRenderer>(true);
            if (skinned == null) return null;
            // The armature root is the instance the body was spawned under, which
            // is the highest ancestor of the renderer still inside this rig.
            var candidate = skinned.transform;
            while (candidate.parent != null && candidate.parent != transform) candidate = candidate.parent;
            return candidate;
        }

        /// <summary>Public so EditMode tooling (visual capture) and Update can pump it.</summary>
        public void Apply()
        {
            // Deliberately does NOT bind on demand. Bind captures each bone's rest
            // offset from the pose it finds, so binding here would bake whatever
            // the athlete happened to be doing at the time as their rest pose — an
            // athlete caught mid-stride would stand in that stride forever, and the
            // failure would look like an animation bug rather than a binding one.
            // Awake covers the real case; editor tooling calls EnsureBound itself,
            // at rest.
            if (_pairs.Count == 0) return;

            if (_dstRoot != null && _srcHip != null)
            {
                _dstRoot.position = _srcHip.TransformPoint(_rootOffsetLocal);
            }

            for (var i = 0; i < _pairs.Count; i++)
            {
                var p = _pairs[i];
                if (p.src == null || p.dst == null)
                {
                    continue;
                }
                p.dst.rotation = p.src.rotation * p.offset;
            }
        }
    }
}
