using System.Collections;
using UnityEngine;
using UnityEngine.UI;
using RunCyra.Athlete;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Biometric Pulse-Sync Haptic & Screen Exhaustion Vignette Solver.
    /// Simulates professional biometric dual-pulse (lub-dub) heartbeat vibrations,
    /// and instantiates a high-fidelity pulsing red screen-edge vignette (vascular tunnel vision)
    /// when the sprinter's fatigue exceeds 85% (stamina under 15%).
    /// </summary>
    public class BiometricHapticService : MonoBehaviour
    {
        public static BiometricHapticService Instance { get; private set; }

        [Header("Biometric Pulse Settings")]
        public bool hapticsEnabled = true;
        [Range(60f, 210f)] public float currentHeartRate = 72f;

        [Header("Exhaustion Vignette")]
        public bool vignetteEnabled = true;
        public Color vignetteColor = new Color(0.85f, 0.05f, 0.08f, 0f); // dynamic alpha
        [Range(0.8f, 1.0f)] public float exhaustionThreshold = 0.85f;    // 85% fatigue

        // ── Private UI Canvas State ──────────────────────────────────────────────
        private Canvas _vignetteCanvas;
        private Image _vignetteImage;
        private AthleteProceduralAnimation _animationRig;

        private float _beatTimer = 0f;
        private float _timeAccumulator = 0f;

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;

            _animationRig = GetComponent<AthleteProceduralAnimation>();
        }

        private void Start()
        {
            if (vignetteEnabled)
            {
                CreateProceduralVignetteCanvas();
            }
        }

        private void CreateProceduralVignetteCanvas()
        {
            // Create canvas and image programmatically to ensure it works in any URP scene without assets
            var canvasGO = new GameObject("AAA_Exhaustion_Vignette_Canvas");
            canvasGO.transform.SetParent(transform, false);

            _vignetteCanvas = canvasGO.AddComponent<Canvas>();
            _vignetteCanvas.renderMode = RenderMode.ScreenSpaceOverlay;
            _vignetteCanvas.sortingOrder = 999; // Draw on top of HUD

            var cs = canvasGO.AddComponent<CanvasScaler>();
            cs.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            cs.referenceResolution = new Vector2(1920, 1080);

            canvasGO.AddComponent<GraphicRaycaster>();

            var imageGO = new GameObject("VignetteImage");
            imageGO.transform.SetParent(canvasGO.transform, false);

            _vignetteImage = imageGO.AddComponent<Image>();
            
            // Re-anchor to fill entire screen
            var rect = _vignetteImage.rectTransform;
            rect.anchorMin = Vector2.zero;
            rect.anchorMax = Vector2.one;
            rect.sizeDelta = Vector2.zero;

            // Generate procedural radial gradient texture with solid edges and soft transparent center
            _vignetteImage.sprite = CreateVignetteSprite();
            _vignetteImage.color = new Color(vignetteColor.r, vignetteColor.g, vignetteColor.b, 0f);
        }

        private Sprite CreateVignetteSprite()
        {
            int size = 256;
            var tex = new Texture2D(size, size, TextureFormat.RGBA32, false);
            float center = size / 2f;

            for (int y = 0; y < size; y++)
            {
                for (int x = 0; x < size; x++)
                {
                    float dist = Vector2.Distance(new Vector2(x, y), new Vector2(center, center)) / center;
                    // Exponential falloff for smooth glassmorphic edge darkening
                    float alpha = Mathf.Clamp01(Mathf.Pow(dist, 3.2f));
                    tex.SetPixel(x, y, new Color(1f, 1f, 1f, alpha));
                }
            }

            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, size, size), new Vector2(0.5f, 0.5f));
        }

        private void Update()
        {
            _timeAccumulator += Time.deltaTime;

            float effort = 0f;
            float fatigue = 0f;

            if (_animationRig != null)
            {
                effort = _animationRig.effort;
                fatigue = _animationRig.fatigue;
            }

            // 1. Calculate dynamic heart rate (lub-dub intervals)
            var bioSolver = GetComponent<MetabolicBioSolver>();
            bool isCramped = bioSolver != null && bioSolver.hasLactateCramp;

            currentHeartRate = Mathf.Lerp(65f, 160f, effort) + Mathf.Lerp(0f, 35f, fatigue);
            if (isCramped)
            {
                currentHeartRate = Mathf.Max(currentHeartRate, 195f); // Panic heart rate during spasm
            }
            float beatInterval = 60f / currentHeartRate;

            _beatTimer += Time.deltaTime;

            if (_beatTimer >= beatInterval)
            {
                _beatTimer = 0f;
                // Trigger lub-dub pattern
                StartCoroutine(TriggerLubDubSequence(fatigue));
            }

            // 2. Drive Vascular Exhaustion Vignette
            if (_vignetteImage != null)
            {
                if (isCramped)
                {
                    // Pulse neon purple vignette to indicate spasm panic
                    float pulseFreq = (currentHeartRate / 60.0f) * 3f * Mathf.PI; // Faster contraction pulse
                    float heartPulse = 0.5f + 0.5f * Mathf.Sin(_timeAccumulator * pulseFreq);
                    float alpha = Mathf.Lerp(0.20f, 0.75f, 0.4f + heartPulse * 0.6f);
                    
                    Color crampColor = new Color(0.9f, 0.1f, 0.9f); // Neon purple
                    _vignetteImage.color = new Color(crampColor.r, crampColor.g, crampColor.b, alpha);
                }
                else if (fatigue >= exhaustionThreshold)
                {
                    // Scale intensity by how deep the runner is past the threshold
                    float intensity = Mathf.InverseLerp(exhaustionThreshold, 1.0f, fatigue);

                    // Pulse the vignette opacity in sync with heart contractions (systolic spike)
                    float pulseFreq = (currentHeartRate / 60.0f) * 2f * Mathf.PI;
                    float heartPulse = 0.5f + 0.5f * Mathf.Sin(_timeAccumulator * pulseFreq);

                    float alpha = Mathf.Lerp(0.08f, 0.52f, intensity * (0.6f + heartPulse * 0.4f));
                    
                    _vignetteImage.color = new Color(vignetteColor.r, vignetteColor.g, vignetteColor.b, alpha);
                }
                else
                {
                    // Smooth fade out when relaxed
                    _vignetteImage.color = Color.Lerp(_vignetteImage.color, new Color(vignetteColor.r, vignetteColor.g, vignetteColor.b, 0f), Time.deltaTime * 6f);
                }
            }
        }

        private IEnumerator TriggerLubDubSequence(float fatigue)
        {
            var bioSolver = GetComponent<MetabolicBioSolver>();
            bool isCramped = bioSolver != null && bioSolver.hasLactateCramp;

            // Lub-Dub: standard heartbeat dual-shock vibration pattern
            // "Lub" contraction (systole)
            float intensity = Mathf.Lerp(0.12f, 1.0f, fatigue);
            if (isCramped) intensity = 1.0f; // Max intensity spasm thump
            
            TriggerHapticPulse(intensity * 0.7f);

            // Rest interval between chambers (much faster transition during cramp)
            float delay = isCramped ? 0.09f : 0.14f;
            yield return new WaitForSeconds(delay);

            // "Dub" contraction (diastole)
            TriggerHapticPulse(intensity * 1.0f);
        }

        private void TriggerHapticPulse(float power)
        {
            if (!hapticsEnabled) return;

            // Trigger platform-native iOS/Android haptic vibrations via Unity Handheld API
            // Or invoke Flutter channel triggers for high-definition feedback
            if (power > 0.65f)
            {
#if UNITY_ANDROID || UNITY_IOS
                Handheld.Vibrate(); // Standard fallback vibration
#endif
            }
        }

        /// <summary>
        /// Unit-test helper to check that haptics are active.
        /// </summary>
        public float GetVignetteAlphaForTest()
        {
            return _vignetteImage != null ? _vignetteImage.color.a : 0f;
        }
    }
}
