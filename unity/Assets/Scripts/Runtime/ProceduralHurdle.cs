using UnityEngine;

namespace RunCyra.Track
{
    /// <summary>
    /// Procedural hurdle mesh generator.
    /// Builds a full IAAF-spec hurdle at runtime (no FBX needed).
    ///
    /// WA Rule 168 dimensions (World Athletics, effective 2023):
    ///   110m Hurdles (men)  : height 1.067 m, base 0.70 m (L-shaped counterweight)
    ///   100m Hurdles (women): height 0.838 m, base 0.70 m
    ///   400m Hurdles (men)  : height 0.914 m, base 0.70 m
    ///   400m Hurdles (women): height 0.762 m, base 0.70 m
    ///   Width: 1.18 m minimum (spans 1 lane + margins)
    ///
    /// Components:
    ///   CrossBar    — flat horizontal bar (1.18m × 0.07m × 0.007m, white/yellow)
    ///   Uprights×2  — vertical supports (35mm square section, painted)
    ///   L-base×2    — L-shaped counterweight feet
    ///
    /// Physics:
    ///   CrossBar has a Rigidbody with hinge-like constraints
    ///   so it can tip over on contact (realistic hurdle knock physics).
    /// </summary>
    public class ProceduralHurdle : MonoBehaviour
    {
        public enum HurdleType
        {
            Sprint110m,      // men's 110m hurdles  — 1.067 m
            Sprint100mF,     // women's 100m hurdles — 0.838 m
            Hurdle400m,      // men's 400m hurdles   — 0.914 m
            Hurdle400mF,     // women's 400m hurdles — 0.762 m
        }

        [Header("Type")]
        public HurdleType type = HurdleType.Sprint110m;

        [Header("Materials")]
        public Material barMaterial;     // white/yellow cross-bar
        public Material frameMaterial;   // painted uprights and base

        [Header("Colours")]
        public Color barColor   = Color.white;
        public Color frameColor = new Color(1f, 0.84f, 0f);   // gold/yellow

        [Header("Physics")]
        public bool   enableKnockover  = true;
        public float  knockoverTorque  = 15f;

        // ── Dimension lookup ──────────────────────────────────────────────────────
        private float BarHeight => type switch
        {
            HurdleType.Sprint110m  => 1.067f,   // men   110mH
            HurdleType.Sprint100mF => 0.838f,   // women 100mH
            HurdleType.Hurdle400m  => 0.914f,   // men   400mH
            HurdleType.Hurdle400mF => 0.762f,   // women 400mH
            _                      => 1.067f,
        };
        private const float BarWidth    = 1.18f;
        private const float BarThick    = 0.007f;
        private const float BarDepth    = 0.070f;
        private const float UprightSide = 0.035f;
        private const float BaseLength  = 0.700f;
        private const float BaseHeight  = 0.035f;

        private Rigidbody _barRb;

        void Start()
        {
            Build();
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void Build()
        {
            for (int i = transform.childCount - 1; i >= 0; i--)
                Destroy(transform.GetChild(i).gameObject);

            float h = BarHeight;

            // Uprights
            var uprightL = BuildUpright("UprightL", -BarWidth * 0.5f + UprightSide * 0.5f, h);
            var uprightR = BuildUpright("UprightR",  BarWidth * 0.5f - UprightSide * 0.5f, h);
            uprightL.transform.SetParent(transform, false);
            uprightR.transform.SetParent(transform, false);

            // Base feet (L-shape)
            var baseL = BuildBase("BaseL", -BarWidth * 0.5f + UprightSide * 0.5f);
            var baseR = BuildBase("BaseR",  BarWidth * 0.5f - UprightSide * 0.5f);
            baseL.transform.SetParent(transform, false);
            baseR.transform.SetParent(transform, false);

            // Cross bar
            var bar = BuildCrossBar(h);
            bar.transform.SetParent(transform, false);

            if (enableKnockover)
                SetupKnockoverPhysics(bar);
        }

        /// <summary>
        /// Resolve the correct HurdleType from an event name and athlete gender.
        /// Handles "110m Hurdles", "100m Hurdles", "400m Hurdles", and abbreviated forms.
        /// </summary>
        public static HurdleType ResolveType(string eventName, bool isFemale)
        {
            if (string.IsNullOrEmpty(eventName)) return HurdleType.Sprint110m;
            var ev = eventName.ToLowerInvariant().Trim();
            bool is400h = ev.Contains("400");
            if (is400h)
                return isFemale ? HurdleType.Hurdle400mF : HurdleType.Hurdle400m;
            // Sprint (110mH / 100mH)
            return isFemale ? HurdleType.Sprint100mF : HurdleType.Sprint110m;
        }

        public void ResetPosition()
        {
            if (_barRb == null) return;
            _barRb.linearVelocity        = Vector3.zero;
            _barRb.angularVelocity = Vector3.zero;
            _barRb.transform.localPosition = new Vector3(0, BarHeight, 0);
            _barRb.transform.localRotation = Quaternion.identity;
        }

        // ── Builders ──────────────────────────────────────────────────────────────
        private GameObject BuildUpright(string name, float xOff, float height)
        {
            var go  = CreateBox(name, new Vector3(UprightSide, height, UprightSide),
                                new Vector3(xOff, height * 0.5f, 0), frameMaterial, frameColor);
            return go;
        }

        private GameObject BuildBase(string name, float xOff)
        {
            var root = new GameObject(name);

            // Vertical stub at bottom of upright
            CreateBox("BaseStub", new Vector3(UprightSide, BaseHeight, UprightSide),
                      new Vector3(xOff, BaseHeight * 0.5f, 0), frameMaterial, frameColor)
                .transform.SetParent(root.transform, false);

            // Horizontal counterweight arm (L part)
            float armLen = BaseLength;
            CreateBox("BaseArm", new Vector3(UprightSide, BaseHeight, armLen),
                      new Vector3(xOff, BaseHeight * 0.5f, armLen * 0.5f - UprightSide * 0.5f),
                      frameMaterial, frameColor)
                .transform.SetParent(root.transform, false);

            return root;
        }

        private GameObject BuildCrossBar(float height)
        {
            return CreateBox("CrossBar",
                new Vector3(BarWidth, BarThick, BarDepth),
                new Vector3(0, height, 0), barMaterial, barColor);
        }

        private void SetupKnockoverPhysics(GameObject bar)
        {
            // Add collider to bar
            var col = bar.GetComponent<BoxCollider>();
            if (col == null) col = bar.AddComponent<BoxCollider>();
            col.isTrigger = false;

            // Rigidbody: free to rotate about Z axis (topple over)
            _barRb = bar.AddComponent<Rigidbody>();
            _barRb.mass            = 0.8f;    // IAAF hurdle ~0.8 kg
            _barRb.linearDamping         = 0.5f;
            _barRb.angularDamping  = 0.8f;
            _barRb.constraints     = RigidbodyConstraints.FreezePositionZ
                                   | RigidbodyConstraints.FreezeRotationX
                                   | RigidbodyConstraints.FreezeRotationY;
        }

        private static GameObject CreateBox(string name, Vector3 size, Vector3 pos,
                                             Material mat, Color color)
        {
            var go  = GameObject.CreatePrimitive(PrimitiveType.Cube);
            go.name = name;
            go.transform.localScale    = size;
            go.transform.localPosition = pos;
            var mr = go.GetComponent<MeshRenderer>();
            if (mat) mr.sharedMaterial = mat;
            var mpb = new MaterialPropertyBlock();
            mpb.SetColor("_BaseColor", color);
            mr.SetPropertyBlock(mpb);
            return go;
        }
    }
}
