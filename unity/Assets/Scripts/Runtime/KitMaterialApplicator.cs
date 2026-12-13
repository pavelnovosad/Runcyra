using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>Snapshot of athlete visual appearance for kit application.</summary>
    public struct AppearanceSnapshot
    {
        public Color  primaryColor;
        public Color  secondaryColor;
        public Color  accentColor;
        public Color  hairColor;
        public float  stripeWidthU;
        public string bodyType;         // "Sprinter", "MiddleDistance", "Hurdler"
        public float  shoulderScale;
        public float  hipScale;
        public float  legScale;
    }

    /// <summary>
    /// Applies WorldGameState athlete appearance to the actual SkinnedMeshRenderer
    /// materials at runtime using MaterialPropertyBlock (zero allocation after init).
    ///
    /// Connects:
    ///   AthleteAppearanceService.AppearanceSnapshot → AthleteKit.shader properties
    ///
    /// Properties driven:
    ///   _PrimaryColor    ← kit.primaryColor
    ///   _SecondaryColor  ← kit.secondaryColor
    ///   _BibColor        ← white (bib always white, number printed by LEDScoreboardAnimator)
    ///   _SweatFactor     ← increases over race progress (0→1 over full race)
    ///   _EmissiveColor   ← sponsor accent / championship glow
    ///
    /// Body scale applied to athlete root Transform:
    ///   Sprinter      : shoulder 1.10, hip 0.94, leg 1.04
    ///   MiddleDistance: shoulder 1.04, hip 0.97, leg 1.02
    ///   Hurdler       : shoulder 1.06, hip 0.95, leg 1.06
    /// </summary>
    public class KitMaterialApplicator : MonoBehaviour
    {
        [Header("Renderers")]
        public SkinnedMeshRenderer bodyRenderer;
        public SkinnedMeshRenderer accessoryRenderer;   // shoes, bib
        public Renderer            hairRenderer;

        [Header("Body Part Transforms (for scale)")]
        public Transform shoulderL, shoulderR;
        public Transform hipL, hipR;
        public Transform legL, legR;

        [Header("Race State")]
        [Range(0,1)] public float sweatFactor;          // driven by StadiumRaceController

        // ── Private ───────────────────────────────────────────────────────────────
        private MaterialPropertyBlock _bodyMPB;
        private MaterialPropertyBlock _accMPB;
        private AppearanceSnapshot    _lastSnap;
        private bool                  _hasSnap;

        // Shader property IDs (cached for performance)
        private static readonly int PrimaryColorId   = Shader.PropertyToID("_PrimaryColor");
        private static readonly int SecondaryColorId = Shader.PropertyToID("_SecondaryColor");
        private static readonly int BibColorId       = Shader.PropertyToID("_BibColor");
        private static readonly int SweatFactorId    = Shader.PropertyToID("_SweatFactor");
        private static readonly int SweatAmountId    = Shader.PropertyToID("_SweatAmount");
        private static readonly int EmissiveColorId  = Shader.PropertyToID("_EmissiveColor");
        private static readonly int StripeWidthId    = Shader.PropertyToID("_StripeWidthU");
        private static readonly int HeartPulseId     = Shader.PropertyToID("_HeartPulse");
        private static readonly int VascularFlowId   = Shader.PropertyToID("_VascularFlow");
        private static readonly int MudAmountId      = Shader.PropertyToID("_MudAmount");

        void Awake()
        {
            _bodyMPB = new MaterialPropertyBlock();
            _accMPB  = new MaterialPropertyBlock();
        }

        // ── Public API ────────────────────────────────────────────────────────────
        /// <summary>Apply full appearance snapshot (call once at race start or kit change).</summary>
        public void ApplySnapshot(AppearanceSnapshot snap)
        {
            _lastSnap = snap;
            _hasSnap  = true;

            // Body shader properties
            _bodyMPB.SetColor(PrimaryColorId,   snap.primaryColor);
            _bodyMPB.SetColor(SecondaryColorId, snap.secondaryColor);
            _bodyMPB.SetColor(BibColorId,       Color.white);
            _bodyMPB.SetColor(EmissiveColorId,  snap.accentColor * 0.4f);
            _bodyMPB.SetFloat(StripeWidthId,    snap.stripeWidthU);
            _bodyMPB.SetFloat(SweatFactorId,    sweatFactor);
            _bodyMPB.SetFloat(SweatAmountId,    sweatFactor);
            _bodyMPB.SetFloat(HeartPulseId,     0f);
            _bodyMPB.SetFloat(VascularFlowId,   0f);
            _bodyMPB.SetFloat(MudAmountId,      0f);
 
             if (bodyRenderer != null)
                 bodyRenderer.SetPropertyBlock(_bodyMPB);
 
             // Accessory (shoes match secondary)
             _accMPB.SetColor(PrimaryColorId, snap.secondaryColor);
             _accMPB.SetFloat(MudAmountId,       0f);
            if (accessoryRenderer != null)
                accessoryRenderer.SetPropertyBlock(_accMPB);

            // Hair
            if (hairRenderer != null)
            {
                var hairMPB = new MaterialPropertyBlock();
                hairMPB.SetColor(PrimaryColorId, snap.hairColor);
                hairRenderer.SetPropertyBlock(hairMPB);
            }

            // Body scale
            ApplyBodyScale(snap.bodyType, snap.shoulderScale, snap.hipScale, snap.legScale);
        }

        /// <summary>Update sweat factor during race without full snapshot rebuild.</summary>
        public void SetSweatFactor(float t)
        {
            sweatFactor = t;
            if (bodyRenderer == null) return;
            _bodyMPB.SetFloat(SweatFactorId, t);
            _bodyMPB.SetFloat(SweatAmountId, t);
            bodyRenderer.SetPropertyBlock(_bodyMPB);
        }

        /// <summary>Update heart pulse and vascular flow during race.</summary>
        public void SetHeartBiometrics(float heartPulse01, float vascularFlow01)
        {
            if (bodyRenderer == null) return;
            _bodyMPB.SetFloat(HeartPulseId, heartPulse01);
            _bodyMPB.SetFloat(VascularFlowId, vascularFlow01);
            bodyRenderer.SetPropertyBlock(_bodyMPB);
        }
 
        /// <summary>Update mud splatter factor during race.</summary>
        public void SetMudAmount(float amount)
        {
            if (bodyRenderer != null)
            {
                bodyRenderer.GetPropertyBlock(_bodyMPB);
                _bodyMPB.SetFloat(MudAmountId, amount);
                bodyRenderer.SetPropertyBlock(_bodyMPB);
            }
            if (accessoryRenderer != null)
            {
                accessoryRenderer.GetPropertyBlock(_accMPB);
                // Shoes and bib get 20% more mud accumulation dynamically
                _accMPB.SetFloat(MudAmountId, Mathf.Clamp01(amount * 1.2f));
                accessoryRenderer.SetPropertyBlock(_accMPB);
            }
        }

        /// <summary>Flash emissive for PB/WR celebrations.</summary>
        public void FlashEmissive(Color color, float duration)
        {
            StartCoroutine(EmissiveFlashCoroutine(color, duration));
        }

        // ── Body scale ────────────────────────────────────────────────────────────
        private void ApplyBodyScale(string bodyType, float shoulderScale, float hipScale, float legScale)
        {
            void ScaleAxis(Transform t, float s)
            {
                if (t == null) return;
                var ls = t.localScale;
                ls.x  = s; ls.z = s;
                t.localScale = ls;
            }

            ScaleAxis(shoulderL, shoulderScale);
            ScaleAxis(shoulderR, shoulderScale);
            ScaleAxis(hipL,      hipScale);
            ScaleAxis(hipR,      hipScale);

            void ScaleY(Transform t, float s)
            {
                if (t == null) return;
                var ls = t.localScale;
                ls.y  = s;
                t.localScale = ls;
            }

            ScaleY(legL, legScale);
            ScaleY(legR, legScale);
        }

        // ── Coroutines ────────────────────────────────────────────────────────────
        private System.Collections.IEnumerator EmissiveFlashCoroutine(Color target, float dur)
        {
            float t = 0f;
            Color original = _hasSnap ? _lastSnap.accentColor * 0.4f : Color.black;
            while (t < dur)
            {
                t += Time.deltaTime;
                float alpha = Mathf.Sin(t / dur * Mathf.PI);
                _bodyMPB.SetColor(EmissiveColorId, Color.Lerp(original, target, alpha));
                if (bodyRenderer != null) bodyRenderer.SetPropertyBlock(_bodyMPB);
                yield return null;
            }
            _bodyMPB.SetColor(EmissiveColorId, original);
            if (bodyRenderer != null) bodyRenderer.SetPropertyBlock(_bodyMPB);
        }
    }
}
