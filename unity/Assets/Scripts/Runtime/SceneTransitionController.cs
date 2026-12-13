using System;
using System.Collections;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.UI;
using TMPro;

namespace RunCyra.Core
{
    /// <summary>
    /// Scene transition controller with loading screen.
    ///
    /// Transition types:
    ///   Fade       — simple black fade-out / fade-in
    ///   Iris       — circular iris wipe (radial mask)
    ///   SlideLeft  — scene slides out left, new one slides in right
    ///   Flash      — white flash cut (finish-line feel)
    ///   LogoStinger— brand logo appears mid-transition (long loads)
    ///
    /// Loading screen:
    ///   Shows progress bar, tip text (rotated), and brand mark.
    ///   Minimum display time (1s) prevents flash-of-content.
    ///   Async load with allowSceneActivation gated on min time.
    ///
    /// Usage:
    ///   SceneTransitionController.Instance.LoadScene("RaceScene", TransitionType.Iris);
    ///   SceneTransitionController.Instance.LoadScene("MenuScene", tip: "Eat well, train hard.");
    /// </summary>
    public class SceneTransitionController : MonoBehaviour
    {
        public static SceneTransitionController Instance { get; private set; }

        public enum TransitionType { Fade, Iris, SlideLeft, Flash, LogoStinger }

        [Header("UI Panels")]
        public CanvasGroup  fadeOverlay;        // full-screen black Image
        public CanvasGroup  loadingScreen;      // loading screen root
        public Image        progressBar;        // fill image (horizontal)
        public TextMeshProUGUI tipText;
        public TextMeshProUGUI loadingLabel;
        public Image        logoImage;          // brand logo

        [Header("Iris Mask")]
        public Image        irisMask;           // circular mask Image (scale trick)

        [Header("Settings")]
        public float        fadeDuration      = 0.4f;
        public float        irisDuration      = 0.55f;
        public float        flashDuration     = 0.15f;
        public float        minLoadScreenTime = 1.0f;
        public float        tipRotateInterval = 4f;

        private bool        _isTransitioning;
        private int         _tipIndex;

        private static readonly string[] DefaultTips = new[]
        {
            "Reaction time under 0.1s is a false start — stay disciplined.",
            "Carbon-plate spikes reduce ground contact time, improving running economy by 1–3%.",
            "Elite sprinters spend 0.08–0.10s in contact with the track per step.",
            "The world record 100m is 9.58s — set by Usain Bolt in 2009.",
            "Daily challenges refresh at midnight UTC. Don't miss your rewards.",
            "High prestige unlocks Championship-tier equipment.",
            "Consistent rhythm beats explosive but irregular tapping every time.",
            "Weather affects grip — wet tracks slow your times by ~0.5%.",
            "Fans grow faster when you win at higher-tier meets.",
            "Injury recovery speeds up with Physio — worth the coin investment.",
        };

        // ── Lifecycle ─────────────────────────────────────────────────────────────
        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            DontDestroyOnLoad(gameObject);

            SetAlpha(fadeOverlay,   0f);
            SetAlpha(loadingScreen, 0f);
            if (loadingScreen) loadingScreen.gameObject.SetActive(false);
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void LoadScene(string sceneName,
                              TransitionType transition = TransitionType.Fade,
                              string tip = null,
                              Action onActivated = null)
        {
            if (_isTransitioning) return;
            StartCoroutine(TransitionRoutine(sceneName, transition, tip, onActivated));
        }

        public void ReloadCurrent(TransitionType transition = TransitionType.Fade)
            => LoadScene(SceneManager.GetActiveScene().name, transition);

        // ── Transition coroutine ──────────────────────────────────────────────────
        private IEnumerator TransitionRoutine(string sceneName, TransitionType type,
                                              string overrideTip, Action onActivated)
        {
            _isTransitioning = true;

            // ── Phase 1: Exit animation ───────────────────────────────────────────
            switch (type)
            {
                case TransitionType.Fade:
                    yield return FadeGroup(fadeOverlay, 0f, 1f, fadeDuration);
                    break;

                case TransitionType.Flash:
                    if (fadeOverlay)
                    {
                        var img = fadeOverlay.GetComponent<Image>();
                        if (img) img.color = Color.white;
                    }
                    yield return FadeGroup(fadeOverlay, 0f, 1f, flashDuration);
                    break;

                case TransitionType.Iris:
                    yield return IrisClose();
                    break;

                case TransitionType.SlideLeft:
                    // Placeholder: just fade for now (slide needs RawImage capture)
                    yield return FadeGroup(fadeOverlay, 0f, 1f, fadeDuration);
                    break;

                case TransitionType.LogoStinger:
                    yield return FadeGroup(fadeOverlay, 0f, 1f, fadeDuration * 0.5f);
                    ShowLogo(true);
                    yield return new WaitForSeconds(0.8f);
                    ShowLogo(false);
                    break;
            }

            // ── Phase 2: Show loading screen & start async load ───────────────────
            ShowLoadingScreen(overrideTip);
            float startTime = Time.unscaledTime;

            AsyncOperation op = SceneManager.LoadSceneAsync(sceneName);
            op.allowSceneActivation = false;

            StartCoroutine(RotateTips());

            while (op.progress < 0.9f)
            {
                if (progressBar) progressBar.fillAmount = op.progress / 0.9f * 0.9f;
                yield return null;
            }

            // Wait for minimum display time
            float elapsed = Time.unscaledTime - startTime;
            if (elapsed < minLoadScreenTime)
                yield return new WaitForSecondsRealtime(minLoadScreenTime - elapsed);

            if (progressBar) progressBar.fillAmount = 1f;
            yield return new WaitForSecondsRealtime(0.1f);

            // ── Phase 3: Activate scene ───────────────────────────────────────────
            op.allowSceneActivation = true;
            yield return new WaitUntil(() => op.isDone);
            onActivated?.Invoke();

            // ── Phase 4: Enter animation ──────────────────────────────────────────
            HideLoadingScreen();

            switch (type)
            {
                case TransitionType.Flash:
                    if (fadeOverlay)
                    {
                        var img = fadeOverlay.GetComponent<Image>();
                        if (img) img.color = Color.white;
                    }
                    yield return FadeGroup(fadeOverlay, 1f, 0f, flashDuration * 2f);
                    if (fadeOverlay)
                    {
                        var img = fadeOverlay.GetComponent<Image>();
                        if (img) img.color = Color.black;
                    }
                    break;

                case TransitionType.Iris:
                    yield return IrisOpen();
                    break;

                default:
                    yield return FadeGroup(fadeOverlay, 1f, 0f, fadeDuration);
                    break;
            }

            _isTransitioning = false;
        }

        // ── Loading screen helpers ────────────────────────────────────────────────
        private void ShowLoadingScreen(string overrideTip)
        {
            if (loadingScreen == null) return;
            loadingScreen.gameObject.SetActive(true);
            SetAlpha(loadingScreen, 1f);
            if (progressBar) progressBar.fillAmount = 0f;
            _tipIndex = UnityEngine.Random.Range(0, DefaultTips.Length);
            UpdateTip(overrideTip);
            if (loadingLabel) loadingLabel.text = L.Get("ui.loading");
        }

        private void HideLoadingScreen()
        {
            StopCoroutine("RotateTips");
            if (loadingScreen) loadingScreen.gameObject.SetActive(false);
        }

        private void UpdateTip(string overrideTip)
        {
            if (tipText == null) return;
            tipText.text = string.IsNullOrEmpty(overrideTip)
                ? DefaultTips[_tipIndex % DefaultTips.Length]
                : overrideTip;
        }

        private IEnumerator RotateTips()
        {
            while (true)
            {
                yield return new WaitForSecondsRealtime(tipRotateInterval);
                _tipIndex++;
                UpdateTip(null);
            }
        }

        private void ShowLogo(bool show)
        {
            if (logoImage) logoImage.gameObject.SetActive(show);
        }

        // ── Iris helpers ──────────────────────────────────────────────────────────
        private IEnumerator IrisClose()
        {
            if (irisMask == null) { yield return FadeGroup(fadeOverlay, 0f, 1f, irisDuration); yield break; }
            irisMask.gameObject.SetActive(true);
            float t = 0f;
            while (t < irisDuration)
            {
                t += Time.unscaledDeltaTime;
                float scale = Mathf.Lerp(3f, 0f, t / irisDuration);
                irisMask.rectTransform.localScale = Vector3.one * scale;
                yield return null;
            }
            irisMask.gameObject.SetActive(false);
            SetAlpha(fadeOverlay, 1f);
        }

        private IEnumerator IrisOpen()
        {
            if (irisMask == null) { yield return FadeGroup(fadeOverlay, 1f, 0f, irisDuration); yield break; }
            SetAlpha(fadeOverlay, 1f);
            irisMask.gameObject.SetActive(true);
            irisMask.rectTransform.localScale = Vector3.zero;
            float t = 0f;
            while (t < irisDuration)
            {
                t += Time.unscaledDeltaTime;
                float scale = Mathf.Lerp(0f, 3f, t / irisDuration);
                irisMask.rectTransform.localScale = Vector3.one * scale;
                yield return null;
            }
            irisMask.gameObject.SetActive(false);
            SetAlpha(fadeOverlay, 0f);
        }

        // ── Utilities ─────────────────────────────────────────────────────────────
        private static IEnumerator FadeGroup(CanvasGroup cg, float from, float to, float dur)
        {
            if (cg == null) yield break;
            cg.gameObject.SetActive(true);
            float t = 0f;
            cg.alpha = from;
            while (t < dur)
            {
                t += Time.unscaledDeltaTime;
                cg.alpha = Mathf.Lerp(from, to, t / dur);
                yield return null;
            }
            cg.alpha = to;
            if (to <= 0f) cg.gameObject.SetActive(false);
        }

        private static void SetAlpha(CanvasGroup cg, float a)
        {
            if (cg == null) return;
            cg.alpha = a;
            if (a <= 0f) cg.gameObject.SetActive(false);
            else         cg.gameObject.SetActive(true);
        }
    }
}
