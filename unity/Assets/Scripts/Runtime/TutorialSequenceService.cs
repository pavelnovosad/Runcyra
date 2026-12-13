using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using TMPro;
using UnityEngine.UI;

namespace RunCyra.Core
{
    /// <summary>
    /// First-run tutorial sequence for RunCyra.
    ///
    /// Steps:
    ///   1. Welcome         — brand intro, skip option
    ///   2. AthleteCreate   — name + gender selection
    ///   3. TrackIntro      — camera pan around empty stadium
    ///   4. InputBasics     — tap tutorial (react to rhythm cue)
    ///   5. FirstRace       — guided 100m, highlights reaction + rhythm
    ///   6. PostRaceDebrief — explains splits, PB display
    ///   7. CareerIntro     — unlocks career map, fan counter
    ///   8. EquipIntro      — shows spikes slot, equips starter kit
    ///   9. DailyChallenges — points to challenge panel
    ///  10. Done            — saves progress, removes tutorial flag
    ///
    /// Overlays are injected into an existing Canvas via code.
    /// Steps can be skipped individually; the whole sequence can be
    /// skipped from step 1. Progress is saved to PlayerPrefs.
    /// </summary>
    public class TutorialSequenceService : MonoBehaviour
    {
        public static TutorialSequenceService Instance { get; private set; }

        private const string PrefKey = "runcyra_tutorial_done";

        public static bool IsComplete => PlayerPrefs.GetInt(PrefKey, 0) == 1;

        public event Action OnTutorialComplete;

        // ── Step definitions ──────────────────────────────────────────────────────
        public enum TutorialStep
        {
            Welcome = 0,
            AthleteCreate,
            TrackIntro,
            InputBasics,
            FirstRace,
            PostRaceDebrief,
            CareerIntro,
            EquipIntro,
            DailyChallenges,
            // Field event tutorial (shown when player first selects LJ / TJ as focus event)
            FieldEventIntro,       // intro to approach run + board hit mechanic
            FieldEventPhases,      // hop / step / jump phase explanation (TJ only)
            FieldEventLanding,     // landing tap and sand pit mechanics
            Done
        }

        private const string FieldTutorialPrefKey = "runcyra_field_tutorial_done";

        [Serializable]
        public class StepConfig
        {
            public TutorialStep step;
            public string       titleKey;       // L10n key
            public string       bodyKey;
            public string       highlightTag;   // GameObject tag to highlight
            public bool         requireInput;   // must tap to advance
            public float        autoDuration;   // if > 0, auto-advance after seconds
            public bool         skippable = true;
        }

        [Header("UI References")]
        public Canvas       tutorialCanvas;
        public GameObject   overlayPanel;
        public TextMeshProUGUI titleText;
        public TextMeshProUGUI bodyText;
        public Button       nextButton;
        public Button       skipButton;
        public Image        spotlightMask;      // full-screen with hole for highlight

        [Header("Config")]
        public List<StepConfig> steps = new();
        public float            fadeTime = 0.35f;

        private TutorialStep    _currentStep;
        private Coroutine       _stepCoroutine;
        private CanvasGroup     _overlayGroup;

        // ── Lifecycle ─────────────────────────────────────────────────────────────
        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;

            if (overlayPanel != null)
                _overlayGroup = overlayPanel.GetComponent<CanvasGroup>()
                             ?? overlayPanel.AddComponent<CanvasGroup>();

            BuildDefaultSteps();
        }

        void Start()
        {
            if (IsComplete) return;
            StartTutorial();
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void StartTutorial()
        {
            _currentStep = TutorialStep.Welcome;
            ShowStep(_currentStep);
        }

        public void SkipAll()
        {
            StopAllCoroutines();
            CompleteTutorial();
        }

        public void AdvanceStep()
        {
            int next = (int)_currentStep + 1;
            if (next >= (int)TutorialStep.Done)
            {
                CompleteTutorial();
                return;
            }
            _currentStep = (TutorialStep)next;
            ShowStep(_currentStep);
        }

        public void JumpToStep(TutorialStep step)
        {
            _currentStep = step;
            ShowStep(step);
        }

        /// <summary>
        /// Starts the field event tutorial overlay if it hasn't been shown before.
        /// Call when the player first selects Long Jump or Triple Jump as their focus event.
        /// <paramref name="isTripleJump"/> adds the FieldEventPhases step for TJ-specific content.
        /// </summary>
        public void TryStartFieldEventTutorial(bool isTripleJump = false)
        {
            if (PlayerPrefs.GetInt(FieldTutorialPrefKey, 0) == 1) return;

            PlayerPrefs.SetInt(FieldTutorialPrefKey, 1);
            PlayerPrefs.Save();

            // Build field tutorial step list (always inject to ensure keys exist)
            InjectFieldTutorialSteps(isTripleJump);
            _currentStep = TutorialStep.FieldEventIntro;
            ShowStep(_currentStep);
        }

        /// <summary>Returns true if the field event tutorial has already been shown.</summary>
        public static bool IsFieldTutorialComplete
            => PlayerPrefs.GetInt("runcyra_field_tutorial_done", 0) == 1;

        // ── Step display ──────────────────────────────────────────────────────────
        private void ShowStep(TutorialStep step)
        {
            if (_stepCoroutine != null) StopCoroutine(_stepCoroutine);
            _stepCoroutine = StartCoroutine(RunStep(step));
        }

        private IEnumerator RunStep(TutorialStep step)
        {
            StepConfig cfg = FindConfig(step);
            if (cfg == null) { CompleteTutorial(); yield break; }

            // Populate text
            if (titleText) titleText.text = L.Get(cfg.titleKey);
            if (bodyText)  bodyText.text  = L.Get(cfg.bodyKey);

            // Show skip button only if skippable
            if (skipButton) skipButton.gameObject.SetActive(cfg.skippable);

            // Spotlight on highlighted object
            SetSpotlight(cfg.highlightTag);

            // Fade in panel
            yield return FadeGroup(_overlayGroup, 0f, 1f, fadeTime);

            if (cfg.autoDuration > 0f && !cfg.requireInput)
            {
                yield return new WaitForSeconds(cfg.autoDuration);
                yield return FadeGroup(_overlayGroup, 1f, 0f, fadeTime);
                AdvanceStep();
            }
            // Otherwise wait for NextButton tap (wired in Awake/Start via event)
        }

        private void SetSpotlight(string tag)
        {
            if (spotlightMask == null || string.IsNullOrEmpty(tag)) return;
            var target = GameObject.FindWithTag(tag);
            if (target == null) { spotlightMask.enabled = false; return; }

            spotlightMask.enabled = true;
            // Position the spotlight hole over the UI element (world→screen)
            var rt = target.GetComponent<RectTransform>();
            if (rt != null)
            {
                // Use rect center as world position in canvas space
                spotlightMask.rectTransform.position = rt.position;
            }
        }

        // ── Step completion ───────────────────────────────────────────────────────
        private void CompleteTutorial()
        {
            if (_overlayGroup != null) _overlayGroup.alpha = 0f;
            if (overlayPanel) overlayPanel.SetActive(false);
            PlayerPrefs.SetInt(PrefKey, 1);
            PlayerPrefs.Save();
            OnTutorialComplete?.Invoke();
        }

        // ── Helpers ───────────────────────────────────────────────────────────────
        private StepConfig FindConfig(TutorialStep step)
        {
            foreach (var s in steps) if (s.step == step) return s;
            return null;
        }

        private static IEnumerator FadeGroup(CanvasGroup cg, float from, float to, float dur)
        {
            if (cg == null) yield break;
            float t = 0f;
            cg.alpha = from;
            while (t < dur)
            {
                t += Time.unscaledDeltaTime;
                cg.alpha = Mathf.Lerp(from, to, t / dur);
                yield return null;
            }
            cg.alpha = to;
        }

        private void BuildDefaultSteps()
        {
            if (steps != null && steps.Count > 0) return;
            steps = new List<StepConfig>
            {
                new StepConfig { step=TutorialStep.Welcome,        titleKey="tut.welcome_title",   bodyKey="tut.welcome_body",   skippable=true, autoDuration=0f },
                new StepConfig { step=TutorialStep.AthleteCreate,  titleKey="tut.athlete_title",   bodyKey="tut.athlete_body",   requireInput=true },
                new StepConfig { step=TutorialStep.TrackIntro,     titleKey="tut.track_title",     bodyKey="tut.track_body",     autoDuration=4f },
                new StepConfig { step=TutorialStep.InputBasics,    titleKey="tut.input_title",     bodyKey="tut.input_body",     requireInput=true, highlightTag="RhythmBar" },
                new StepConfig { step=TutorialStep.FirstRace,      titleKey="tut.race_title",      bodyKey="tut.race_body",      requireInput=true },
                new StepConfig { step=TutorialStep.PostRaceDebrief,titleKey="tut.debrief_title",   bodyKey="tut.debrief_body",   requireInput=true },
                new StepConfig { step=TutorialStep.CareerIntro,    titleKey="tut.career_title",    bodyKey="tut.career_body",    requireInput=true, highlightTag="CareerButton" },
                new StepConfig { step=TutorialStep.EquipIntro,     titleKey="tut.equip_title",     bodyKey="tut.equip_body",     requireInput=true, highlightTag="EquipSlot" },
                new StepConfig { step=TutorialStep.DailyChallenges,titleKey="tut.daily_title",     bodyKey="tut.daily_body",     requireInput=true, highlightTag="ChallengesPanel" },
            };

            // Add EN strings
            L.InjectTable("en", new System.Collections.Generic.Dictionary<string, string>
            {
                ["tut.welcome_title"]  = "Welcome to RunCyra",
                ["tut.welcome_body"]   = "Experience the thrill of professional sprint racing. Tap anywhere to begin.",
                ["tut.athlete_title"]  = "Create Your Athlete",
                ["tut.athlete_body"]   = "Choose your name and build your identity on the track.",
                ["tut.track_title"]    = "Your Stage Awaits",
                ["tut.track_body"]     = "World-class stadiums built for champions. This one could be yours.",
                ["tut.input_title"]    = "Find Your Rhythm",
                ["tut.input_body"]     = "Tap the rhythm bar in sync with the beats. Precision builds speed.",
                ["tut.race_title"]     = "Your First Race",
                ["tut.race_body"]      = "React to the starting pistol, then maintain your stride rhythm to cross the line.",
                ["tut.debrief_title"]  = "Reading Your Results",
                ["tut.debrief_body"]   = "Splits, reaction time, and ranking points — each race tells a story.",
                ["tut.career_title"]   = "Build Your Career",
                ["tut.career_body"]    = "Enter meets, gain fans, attract sponsors. Every race matters.",
                ["tut.equip_title"]    = "Gear Up",
                ["tut.equip_body"]     = "The right spikes shave milliseconds. Equip your first pair now.",
                ["tut.daily_title"]    = "Daily Challenges",
                ["tut.daily_body"]     = "Three challenges reset every midnight. Complete them for XP and coins.",
            });
        }

        /// <summary>
        /// Injects field event tutorial steps and L10n strings.
        /// Called lazily from <see cref="TryStartFieldEventTutorial"/> so the steps
        /// are only added when the player actually selects a field event.
        /// </summary>
        private void InjectFieldTutorialSteps(bool isTripleJump)
        {
            // Remove existing field steps first (idempotent)
            steps.RemoveAll(s => s.step == TutorialStep.FieldEventIntro
                              || s.step == TutorialStep.FieldEventPhases
                              || s.step == TutorialStep.FieldEventLanding);

            steps.Add(new StepConfig
            {
                step         = TutorialStep.FieldEventIntro,
                titleKey     = "tut.field_intro_title",
                bodyKey      = "tut.field_intro_body",
                requireInput = true,
                highlightTag = "ApproachRunBar",
            });

            if (isTripleJump)
            {
                steps.Add(new StepConfig
                {
                    step         = TutorialStep.FieldEventPhases,
                    titleKey     = "tut.field_phases_title",
                    bodyKey      = "tut.field_phases_body",
                    requireInput = true,
                });
            }

            steps.Add(new StepConfig
            {
                step         = TutorialStep.FieldEventLanding,
                titleKey     = "tut.field_landing_title",
                bodyKey      = "tut.field_landing_body",
                requireInput = true,
                highlightTag = "LandingMarker",
            });

            // L10n strings for field tutorial steps
            L.InjectTable("en", new System.Collections.Generic.Dictionary<string, string>
            {
                ["tut.field_intro_title"]   = "Welcome to the Runway",
                ["tut.field_intro_body"]    =
                    "Your approach run is the engine of the jump. " +
                    "Tap in rhythm at 175 BPM to build speed — then hit the board precisely as your foot lands on the white line. " +
                    "A perfect board hit launches you into maximum flight distance.",
                ["tut.field_phases_title"]  = "Three Phases, One Jump",
                ["tut.field_phases_body"]   =
                    "The Triple Jump has three explosive take-offs: Hop (same foot), Step (opposite foot), Jump (pit landing). " +
                    "Each phase has its own tap window — wider in the step, tightest at the board. " +
                    "Elite ratio: Hop 38% · Step 30% · Jump 32% of total distance.",
                ["tut.field_landing_title"] = "Stick the Landing",
                ["tut.field_landing_body"]  =
                    "At the peak of your flight arc a marker appears. " +
                    "Tap within ±110ms to drive your heels forward and maximise the mark. " +
                    "Every centimetre from board to nearest sand imprint counts — keep your hips high!",
            });
        }
    }
}
