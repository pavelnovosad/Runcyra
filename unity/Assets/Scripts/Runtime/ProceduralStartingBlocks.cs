using UnityEngine;
using UnityEngine.Rendering;

namespace RunCyra.Track
{
    /// <summary>
    /// Procedural starting blocks mesh generator.
    /// Creates the full starting blocks assembly at runtime (no FBX needed).
    ///
    /// Components:
    ///   Frame (two aluminium rails, ~580mm apart)
    ///   Front block pad (40° angle, 330×250mm)
    ///   Rear block pad  (70° angle, 280×220mm)
    ///   Cross-bar (foot-stop between pads)
    ///   Spikes (8 × 6mm pins per pad, for track grip)
    ///   Position indicator strip (white line on front face)
    ///
    /// Colors driven by RunCyraDesignSystem:
    ///   Frame   : brushed aluminium silver
    ///   Pads    : team primary color (MaterialPropertyBlock)
    ///   Spikes  : gunmetal
    ///
    /// Phase poses (called by StartingBlocksController):
    ///   OnYourMarks : low/flat block angle
    ///   Set          : elevated rear, high pressure pose
    ///   FalseStart   : explode-out (block tilts forward instantly)
    /// </summary>
    public class ProceduralStartingBlocks : MonoBehaviour
    {
        [Header("Materials")]
        public Material frameMaterial;
        public Material padMaterial;     // AthleteKit-compatible or Lit

        [Header("Dimensions (IAAF spec)")]
        public float railLength         = 0.580f;    // between rails
        public float frontPadAngleDeg   = 40f;
        public float rearPadAngleDeg    = 70f;
        public float padWidth           = 0.250f;
        public float frontPadLength     = 0.330f;
        public float rearPadLength      = 0.280f;

        [Header("Team Color")]
        public Color padColor           = new Color(0.05f, 0.38f, 0.92f);

        // ── State ─────────────────────────────────────────────────────────────────
        private Transform _frontPad;
        private Transform _rearPad;
        private float     _targetFrontAngle;
        private float     _targetRearAngle;
        private bool      _animating;

        void Start()
        {
            Build();
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void Build()
        {
            // Clear previous
            for (int i = transform.childCount - 1; i >= 0; i--)
                Destroy(transform.GetChild(i).gameObject);

            BuildFrame();
            _frontPad = BuildPad("FrontPad", 0f, frontPadAngleDeg, frontPadLength, padWidth);
            _rearPad  = BuildPad("RearPad",  frontPadLength + 0.08f, rearPadAngleDeg, rearPadLength, padWidth);
            BuildSpikes(_frontPad, frontPadLength, padWidth);
            BuildSpikes(_rearPad,  rearPadLength,  padWidth);
        }

        public void SetPhase(string phase)
        {
            switch (phase)
            {
                case "OnYourMarks":
                    AnimatePads(frontPadAngleDeg, rearPadAngleDeg, 0.5f);
                    break;
                case "Set":
                    // Athlete presses forward, front block takes more load → slight rearward tilt
                    AnimatePads(frontPadAngleDeg - 5f, rearPadAngleDeg + 5f, 0.3f);
                    break;
                case "FalseStart":
                    AnimatePads(frontPadAngleDeg + 15f, rearPadAngleDeg + 10f, 0.08f);
                    break;
                case "Fired":
                    AnimatePads(frontPadAngleDeg + 8f, rearPadAngleDeg + 6f, 0.12f);
                    break;
            }
        }

        public void SetColor(Color color)
        {
            padColor = color;
            ApplyPadColor(_frontPad, color);
            ApplyPadColor(_rearPad,  color);
        }

        // ── Builders ──────────────────────────────────────────────────────────────
        private void BuildFrame()
        {
            // Two rails (thin aluminium bars running along the track)
            float railH = 0.02f, railW = 0.02f, railLen = frontPadLength + rearPadLength + 0.12f;
            for (int side = 0; side < 2; side++)
            {
                float zOff = (side == 0 ? -1f : 1f) * (railLength * 0.5f + railW * 0.5f);
                var rail   = CreateBox($"Rail_{side}", new Vector3(railLen, railH, railW),
                                       new Vector3(railLen * 0.5f - 0.02f, 0, zOff), frameMaterial);
                rail.transform.SetParent(transform, false);
            }
        }

        private Transform BuildPad(string name, float xOff, float angleDeg, float length, float width)
        {
            var padRoot = new GameObject(name);
            padRoot.transform.SetParent(transform, false);
            padRoot.transform.localPosition = new Vector3(xOff, 0, 0);
            padRoot.transform.localEulerAngles = new Vector3(-angleDeg, 0, 0);

            // Pad surface (box)
            float thickness = 0.018f;
            var box = CreateBox($"{name}_Surface", new Vector3(length, thickness, width),
                                 new Vector3(length * 0.5f, 0, 0), padMaterial);
            box.transform.SetParent(padRoot.transform, false);
            ApplyPadColor(box.transform, padColor);

            // Grip ridges (thin strips across width)
            int ridges = 4;
            for (int r = 0; r < ridges; r++)
            {
                float rx = (r + 0.5f) * length / ridges;
                var ridge = CreateBox($"Ridge_{r}", new Vector3(0.008f, thickness * 0.5f + 0.003f, width),
                                       new Vector3(rx, thickness * 0.5f, 0), frameMaterial);
                ridge.transform.SetParent(padRoot.transform, false);
            }

            return padRoot.transform;
        }

        private void BuildSpikes(Transform pad, float padLen, float padW)
        {
            int cols = 4, rows = 2;
            for (int c = 0; c < cols; c++)
            for (int r = 0; r < rows; r++)
            {
                float x = (c + 0.5f) * padLen / cols;
                float z = (r + 0.5f) * padW / rows - padW * 0.5f;
                var spike = CreateBox($"Spike_{c}_{r}", new Vector3(0.004f, 0.012f, 0.004f),
                                       new Vector3(x, -0.018f, z), frameMaterial);
                spike.transform.SetParent(pad, false);
            }
        }

        // ── Animation ─────────────────────────────────────────────────────────────
        private void AnimatePads(float frontAngle, float rearAngle, float speed)
        {
            _targetFrontAngle = -frontAngle;
            _targetRearAngle  = -rearAngle;
            _animating        = true;
            _animSpeed        = speed * 10f;
        }

        private float _animSpeed = 5f;
        void Update()
        {
            if (!_animating) return;
            if (_frontPad)
            {
                var e = _frontPad.localEulerAngles;
                e.x   = Mathf.LerpAngle(e.x, _targetFrontAngle, Time.deltaTime * _animSpeed);
                _frontPad.localEulerAngles = e;
            }
            if (_rearPad)
            {
                var e = _rearPad.localEulerAngles;
                e.x   = Mathf.LerpAngle(e.x, _targetRearAngle, Time.deltaTime * _animSpeed);
                _rearPad.localEulerAngles = e;
            }
        }

        // ── Helpers ───────────────────────────────────────────────────────────────
        private GameObject CreateBox(string name, Vector3 size, Vector3 localPos, Material mat)
        {
            var go  = GameObject.CreatePrimitive(PrimitiveType.Cube);
            go.name = name;
            go.transform.localScale    = size;
            go.transform.localPosition = localPos;
            if (mat) go.GetComponent<MeshRenderer>().sharedMaterial = mat;
            return go;
        }

        private static void ApplyPadColor(Transform t, Color col)
        {
            if (t == null) return;
            var mr = t.GetComponentInChildren<MeshRenderer>();
            if (mr == null) return;
            var mpb = new MaterialPropertyBlock();
            mr.GetPropertyBlock(mpb);
            mpb.SetColor("_BaseColor", col);
            mr.SetPropertyBlock(mpb);
        }
    }
}
