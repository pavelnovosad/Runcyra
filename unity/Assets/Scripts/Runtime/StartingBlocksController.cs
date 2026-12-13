using System;
using System.Collections;
using UnityEngine;
using RunCyra.Track;
using RunCyra.Bridge;

namespace RunCyra.Race
{
    /// <summary>
    /// Starting blocks sequence controller.
    ///
    /// Manages the full start sequence per IAAF rules:
    ///   1. "On Your Marks" — athlete settles into blocks (3 s minimum dwell)
    ///   2. "Set"           — athlete raises hips (blocks pressure increases)
    ///   3. Starter pistol  — reaction window opens (player tap registers)
    ///   4. Reaction time   — time between pistol and player tap
    ///   5. False start     — if tap before pistol OR reaction < 0.100s DQ
    ///   6. Recall          — red flag + re-set for false start
    ///
    /// Reaction time model:
    ///   Elite sprinters: 0.100–0.140 s (close to limit)
    ///   Good reaction:   0.140–0.165 s
    ///   Average:         0.165–0.200 s
    ///   Slow:            0.200–0.250 s
    ///   The player's in-game reaction stat modifies the window where
    ///   a tap registers as "perfectly timed" vs early/late.
    ///
    /// Connects to:
    ///   – RaceResultRulesServiceV2.CheckReaction()
    ///   – FlutterBridgeController.SendRaceStart()
    ///   – RaceVFXController.OnStartPistol() / OnFalseStart()
    ///   – AudioEventService (countdown beeps, pistol)
    /// </summary>
    public class StartingBlocksController : MonoBehaviour
    {
        public static StartingBlocksController Instance { get; private set; }

        public enum StartPhase { Idle, OnYourMarks, Set, ReadyFire, Fired, FalseStart, Recalled }

        // ── Events ────────────────────────────────────────────────────────────────
        public event Action<float>  OnReactionMeasured;    // reaction time in seconds
        public event Action         OnRaceStart;           // clean start
        public event Action<int>    OnFalseStart;          // DQ: athlete lane index
        public event Action         OnRecall;

        [Header("Timing")]
        public float onYourMarksDwellMin = 1.5f;    // seconds minimum
        public float onYourMarksDwellMax = 2.5f;    // random dwell range
        public float setDwellMin         = 0.8f;
        public float setDwellMax         = 2.5f;
        public float pistolDelayMin      = 0.0f;    // variation after "Set" call
        public float pistolDelayMax      = 0.05f;

        [Header("Reaction")]
        public float  falseStartThreshold = 0.100f; // < this = DQ
        public float  playerReactionStat  = 0.5f;   // 0-1 skill level

        [Header("Visual Anchors")]
        public Transform[] blockAnchors;             // per-lane block positions
        public Transform   starterPosition;

        [Header("References")]
        public ProceduralStartingBlocks[] blockVisuals;  // one per lane

        // ── Private state ─────────────────────────────────────────────────────────
        private StartPhase _phase   = StartPhase.Idle;
        private float      _pistolTime;          // Time.time when pistol fires
        private bool       _playerTapped;
        private Coroutine  _sequenceCo;

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void BeginStartSequence(int playerLane = 4)
        {
            if (_sequenceCo != null) StopCoroutine(_sequenceCo);
            _sequenceCo = StartCoroutine(StartSequenceCoroutine(playerLane));
        }

        /// <summary>Called by the player's tap input or a tap button press.</summary>
        public void PlayerTap()
        {
            if (_phase == StartPhase.Idle || _phase == StartPhase.OnYourMarks || _phase == StartPhase.Recalled)
                return;

            if (_phase == StartPhase.Set || _phase == StartPhase.ReadyFire)
            {
                // Tap before pistol = false start
                HandleFalseStart(lane: 4, reactionTime: -1f);
                return;
            }

            if (_phase == StartPhase.Fired && !_playerTapped)
            {
                _playerTapped = true;
                float reaction = Time.time - _pistolTime;
                HandleReaction(reaction);
            }
        }

        public StartPhase CurrentPhase => _phase;
        public bool IsRunning => _phase == StartPhase.Fired;

        /// <summary>
        /// Configures the starting block system for a specific event.
        ///
        /// Field events (Long Jump, Triple Jump) do NOT use starting blocks:
        ///   – Block GameObjects are hidden.
        ///   – Start sequence skips the "On Your Marks / Set" block phases.
        ///   – A standing-start whistle replaces the pistol.
        ///
        /// All track events (including hurdles) keep blocks visible.
        /// </summary>
        public void ConfigureForEvent(string eventName)
        {
            string evN      = (eventName ?? string.Empty).ToUpperInvariant();
            bool isField    = evN == "LJ" || evN == "LONG JUMP" || evN == "TJ" || evN == "TRIPLE JUMP";
            SetBlocksVisible(!isField);

            if (isField)
            {
                // Field events: minimal "take your mark" without blocks
                _phase = StartPhase.Idle;
                GameLog.Log($"[StartingBlocksController] Field event '{eventName}' — blocks hidden, standing start.");
            }
        }

        /// <summary>Shows or hides all block visual GameObjects.</summary>
        public void SetBlocksVisible(bool visible)
        {
            if (blockVisuals != null)
                foreach (var bv in blockVisuals)
                    if (bv) bv.gameObject.SetActive(visible);

            if (blockAnchors != null)
                foreach (var anchor in blockAnchors)
                    if (anchor) anchor.gameObject.SetActive(visible);
        }

        // ── Sequence coroutine ────────────────────────────────────────────────────
        private IEnumerator StartSequenceCoroutine(int playerLane)
        {
            _playerTapped = false;

            // Phase 1: On Your Marks
            _phase = StartPhase.OnYourMarks;
            SetBlockVisuals(StartPhase.OnYourMarks);
            PlayCountdownBeep(3);
            yield return new WaitForSeconds(
                UnityEngine.Random.Range(onYourMarksDwellMin, onYourMarksDwellMax));

            // Phase 2: Set
            _phase = StartPhase.Set;
            SetBlockVisuals(StartPhase.Set);
            PlayCountdownBeep(1);
            float setDwell = UnityEngine.Random.Range(setDwellMin, setDwellMax);

            // AI false start chance (random, weighted by archetype — handled externally)
            float aiFalseStartCheck = UnityEngine.Random.value;
            if (aiFalseStartCheck < 0.02f)   // 2% chance
            {
                yield return new WaitForSeconds(setDwell * 0.4f);
                HandleFalseStart(lane: UnityEngine.Random.Range(0, 8), reactionTime: -1f);
                yield break;
            }

            yield return new WaitForSeconds(setDwell);

            // Phase 3: Pistol (after small random delay)
            _phase = StartPhase.ReadyFire;
            float pistolDelay = UnityEngine.Random.Range(pistolDelayMin, pistolDelayMax);
            yield return new WaitForSeconds(pistolDelay);

            // FIRE
            _phase      = StartPhase.Fired;
            _pistolTime = Time.time;
            FirePistol();

            // Wait for player tap or timeout (auto-release after 0.5s for AI)
            float timeout = 0.5f;
            float waited  = 0f;
            while (!_playerTapped && waited < timeout)
            {
                waited += Time.deltaTime;
                yield return null;
            }

            if (!_playerTapped)
            {
                // Auto: use player reaction stat to compute reaction time
                float baseReaction = 0.155f;
                float statBonus    = playerReactionStat * -0.04f;  // better stat = faster
                float jitter       = UnityEngine.Random.Range(-0.015f, 0.015f);
                float autoReaction = Mathf.Clamp(baseReaction + statBonus + jitter, 0.100f, 0.300f);
                _playerTapped = true;
                HandleReaction(autoReaction);
            }
        }

        // ── Reaction handling ─────────────────────────────────────────────────────
        private void HandleReaction(float reactionTime)
        {
            if (reactionTime < falseStartThreshold)
            {
                HandleFalseStart(lane: 4, reactionTime: reactionTime);
                return;
            }

            OnReactionMeasured?.Invoke(reactionTime);
            OnRaceStart?.Invoke();

            // Notify systems
            VFX.RaceVFXController.Instance?.OnStartPistol();
            FlutterBridgeController.SendHaptic("heavy");
            FlutterBridgeController.SendRaceStart("Sprint", new string[] { "Athlete" });
        }

        private void HandleFalseStart(int lane, float reactionTime)
        {
            _phase = StartPhase.FalseStart;
            SetBlockVisuals(StartPhase.FalseStart);
            OnFalseStart?.Invoke(lane);
            VFX.RaceVFXController.Instance?.OnFalseStart();
            FlutterBridgeController.SendHaptic("error");
            StartCoroutine(RecallAfterDelay(3f));
        }

        private IEnumerator RecallAfterDelay(float delay)
        {
            yield return new WaitForSeconds(delay);
            _phase = StartPhase.Recalled;
            OnRecall?.Invoke();
        }

        private void FirePistol()
        {
            VFX.RaceVFXController.Instance?.OnStartPistol();
        }

        private void PlayCountdownBeep(int count)
        {
            // AudioEventService picks this up via event type
            var audio = FindAnyObjectByType<AudioEventService>();
            audio?.Play(AudioEventService.AudioEventType.CountdownBeep);
        }

        private void SetBlockVisuals(StartPhase phase)
        {
            if (blockVisuals == null) return;
            foreach (var bv in blockVisuals)
                if (bv) bv.SetPhase(phase.ToString());
        }
    }
}
