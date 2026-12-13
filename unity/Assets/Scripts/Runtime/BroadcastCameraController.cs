using System.Collections;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Camera
{
    /// <summary>
    /// Broadcast-style dynamic camera system for race presentation.
    ///
    /// Camera shots used in real Diamond League broadcasts:
    ///   Pre-race : slow push-in on athlete faces (low angle, rack focus)
    ///   Race     : wide tracking shot from broadcast tower; reaction-cut to leader
    ///   Finish   : ultra-low photo-finish angle; overhead lane graphic
    ///   Replay   : slow-motion tracking, multiple angles in rapid succession
    ///
    /// Shot types:
    ///   TrackingWide         – main broadcast camera follows leaders (60mm equiv, 50m back)
    ///   AthleteClose         – tight face shot, dolly with athlete (135mm, rack focus)
    ///   Overhead             – straight down, lane graphic overlay
    ///   FinishUltraLow       – 20mm angle, ground level at finish line
    ///   TowerShot            – 25m high, looking down-track
    ///   RopelineSwoop        – lateral move tracking leader
    ///   ReplayPan            – free-path smooth pan for replay
    ///
    /// Field-event shot types (Long Jump / Triple Jump):
    ///   RunwayApproachTracking – side-on dolly at waist height tracking approach run
    ///   TakeoffUltraLow        – 15mm extreme low at board, angled 15° up to capture take-off
    ///   FlightArcWide          – 55mm medium-wide from side showing full parabolic arc
    ///   LandingPitClose        – 85mm tight on the pit as athlete lands
    ///   SandboardOverhead      – directly overhead the pit for distance measurement graphic
    ///
    /// Usage:
    ///   BroadcastCameraController.Instance.CutTo(ShotType.FinishUltraLow);
    ///   BroadcastCameraController.Instance.StartAutoDirection(racePhase);
    ///   BroadcastCameraController.Instance.StartFieldEventApproach();
    ///   BroadcastCameraController.Instance.OnFieldAttemptLanded(isFoul, isPB, distance);
    /// </summary>
    public class BroadcastCameraController : MonoBehaviour
    {
        public static BroadcastCameraController Instance { get; private set; }

        public enum ShotType
        {
            // ── Track-event shots ─────────────────────────────────────────────
            TrackingWide,
            AthleteClose,
            Overhead,
            FinishUltraLow,
            TowerShot,
            RopelineSwoop,
            ReplayPan,

            // ── Field-event shots (LJ / TJ) ───────────────────────────────────
            /// <summary>Side-on dolly at waist height tracking the approach run.</summary>
            RunwayApproachTracking,
            /// <summary>Extreme low angle at the takeoff board (15mm, angled 15° up).</summary>
            TakeoffUltraLow,
            /// <summary>Medium-wide from side showing the full parabolic flight arc.</summary>
            FlightArcWide,
            /// <summary>Tight on the sand pit as the athlete lands.</summary>
            LandingPitClose,
            /// <summary>Directly overhead the pit for the distance-measurement graphic.</summary>
            SandboardOverhead,

            // ── Diamond League Field Event Broadcast Shots (HJ / PV / JT / SP) ───
            /// <summary>Side profile at crossbar height tracking vertical jump clearance.</summary>
            HighJumpBarProfile,
            /// <summary>Dramatic low upward angle near the plant box looking up to 5-6m bar.</summary>
            PoleVaultBoxUpward,
            /// <summary>Low ground-level 3/4 angle framing the explosive release / power strike.</summary>
            ThrowReleaseLow,
            /// <summary>Telephoto view into the infield sector capturing mark impact.</summary>
            SectorImpactZone,
        }

        public enum RacePhase { PreRace, StartSequence, Running, Finish, Replay }

        /// <summary>Phase within a single field-event attempt cycle.</summary>
        public enum FieldPhase { Idle, Approach, Airborne, Landing, Result }

        [Header("Camera References")]
        public UnityEngine.Camera mainCamera;
        public UnityEngine.Camera finishCamera;
        public UnityEngine.Camera overheadCamera;

        [Header("Targets")]
        public Transform   trackingTarget;       // lead athlete
        public Transform   finishLineAnchor;
        public Transform[] athleteAnchors;        // per-lane anchors

        [Header("Field Event Anchors")]
        public Transform boardAnchor;            // takeoff board (end of runway)
        public Transform pitCentreAnchor;        // centre of sand pit
        public Transform runwayMidAnchor;        // midpoint of runway for approach tracking
        public Transform apparatusAnchor;        // crossbar (HJ/PV) or circle/arc (JT/SP)
        public Transform sectorAnchor;           // landing mat (HJ/PV) or sector (JT/SP)

        [Header("Shot Durations (auto-direction)")]
        public float trackingWideMinTime  = 3.5f;
        public float closeShotDuration    = 2.0f;
        public float finishShotDuration   = 5.0f;

        [Header("Field Event Shot Durations")]
        public float approachTrackingDuration  = 2.8f;   // how long to show approach run
        public float takeoffFreezeFrameDelay   = 0.05f;  // tiny pause at board for drama
        public float flightArcDuration         = 1.8f;   // airborne arc hold
        public float landingHoldDuration       = 2.5f;   // tight on pit after landing
        public float resultOverheadDuration    = 3.0f;   // overhead measurement graphic

        [Header("Motion")]
        public float smoothSpeed         = 6f;
        public float fovTransitionSpeed  = 4f;

        // ── Private ───────────────────────────────────────────────────────────────
        private ShotType  _currentShot    = ShotType.TrackingWide;
        private RacePhase _currentPhase   = RacePhase.PreRace;
        private Coroutine _autoDirCoroutine;
        private Coroutine _shotCoroutine;

        // Shot parameter structs
        private struct ShotParams
        {
            public Vector3 position;
            public Vector3 lookAt;
            public float   fov;
            public float   dutch;       // roll angle for drama
        }

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            if (mainCamera == null) mainCamera = UnityEngine.Camera.main;
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void CutTo(ShotType shot, float blendDuration = 0f)
        {
            if (_shotCoroutine != null) StopCoroutine(_shotCoroutine);
            _currentShot    = shot;
            _shotCoroutine  = StartCoroutine(
                blendDuration > 0f
                ? BlendToShot(shot, blendDuration)
                : SnapToShot(shot));
        }

        public void StartAutoDirection(RacePhase phase)
        {
            _currentPhase = phase;
            if (_autoDirCoroutine != null) StopCoroutine(_autoDirCoroutine);
            _autoDirCoroutine = StartCoroutine(AutoDirectorCoroutine(phase));
        }

        public void StopAutoDirection()
        {
            if (_autoDirCoroutine != null) StopCoroutine(_autoDirCoroutine);
        }

        public void TriggerSlowMotion(float targetTimeScale = 0.25f, float duration = 3f)
        {
            StartCoroutine(SlowMotionCoroutine(targetTimeScale, duration));
        }

        /// <summary>
        /// Sets the lead runner target so the camera follows the actual leader,
        /// not a fixed anchor. Called every frame by StadiumRaceController.
        /// </summary>
        public void SetLeadRunnerTarget(Transform leader)
        {
            if (leader != null) trackingTarget = leader;
        }

        /// <summary>
        /// Triggers a dramatic rival reaction cut — rapid push-in on rival,
        /// then cut back to player. Used when rival passes the player or vice versa.
        /// </summary>
        public void TriggerRivalMomentCam(Transform rivalTransform, bool playerOvertook)
        {
            if (rivalTransform == null) return;
            StartCoroutine(RivalMomentSequence(rivalTransform, playerOvertook));
        }

        /// <summary>
        /// Cinematic 3-shot sequence for race overtake moments.
        /// Wide → reaction close → back to tracking.
        /// </summary>
        public void TriggerOvertakeDrama(Transform overtaker, Transform overtaken)
        {
            StartCoroutine(OvertakeDramaSequence(overtaker, overtaken));
        }

        /// <summary>
        /// Update called by StadiumRaceController with current race progress.
        /// Allows auto director to respond to the race reaching critical thresholds.
        /// </summary>
        public void NotifyRaceProgress(float progress01)
        {
            _raceProgress = progress01;

            // When race hits final 15%, force focus onto finish line
            if (progress01 > 0.85f && _currentPhase == RacePhase.Running && !_finishingPhaseTriggered)
            {
                _finishingPhaseTriggered = true;
                if (_autoDirCoroutine != null) StopCoroutine(_autoDirCoroutine);
                _autoDirCoroutine = StartCoroutine(FinalStretchSequence());
            }
        }

        // ── Field event public API ────────────────────────────────────────────────

        private string     _activeFieldEvent = string.Empty;

        /// <summary>
        /// Call when the athlete begins their approach run (≈ 82 % progress trigger
        /// in StadiumRaceController, or at the start of the run-up animation).
        /// Starts the FieldEventApproachSequence coroutine which handles
        /// approach → takeoff → flight → landing → result shots automatically.
        /// </summary>
        public void StartFieldEventApproach(string eventName = "")
        {
            _activeFieldEvent = eventName ?? string.Empty;
            _fieldPhase = FieldPhase.Approach;
            _lastAttemptIsPB = false;
            _lastAttemptDist = 0f;

            if (_fieldCoroutine != null) StopCoroutine(_fieldCoroutine);
            StopAutoDirection();    // hand control over to the field director
            _fieldCoroutine = StartCoroutine(FieldEventApproachSequence());
        }

        /// <summary>
        /// Call from OnFieldAttemptCompleted() after a valid or foul landing.
        /// The coroutine is already waiting on _fieldPhase == Landing; this
        /// method sets the result data and advances the state machine.
        /// </summary>
        public void OnFieldAttemptLanded(bool isFoul, bool isPB, float distance)
        {
            _fieldPhase      = FieldPhase.Landing;
            _lastAttemptIsPB = isPB;
            _lastAttemptDist = isFoul ? 0f : distance;
        }

        // ── New event-driven sequences ─────────────────────────────────────────────
        private bool       _finishingPhaseTriggered;
        private float      _raceProgress;

        // ── Field event state ─────────────────────────────────────────────────────
        private FieldPhase _fieldPhase       = FieldPhase.Idle;
        private Coroutine  _fieldCoroutine;
        private bool       _lastAttemptIsPB;
        private float      _lastAttemptDist;

        // ── Auto director ─────────────────────────────────────────────────────────
        private IEnumerator AutoDirectorCoroutine(RacePhase phase)
        {
            switch (phase)
            {
                case RacePhase.PreRace:
                    yield return PreRaceSequence();
                    break;
                case RacePhase.StartSequence:
                    yield return StartSequence();
                    break;
                case RacePhase.Running:
                    yield return RunningSequence();
                    break;
                case RacePhase.Finish:
                    yield return FinishSequence();
                    break;
                case RacePhase.Replay:
                    yield return ReplaySequence();
                    break;
            }
        }

        private IEnumerator PreRaceSequence()
        {
            // Slow push on athletes, rack between faces
            CutTo(ShotType.AthleteClose, 1.5f);
            yield return new WaitForSeconds(closeShotDuration);
            CutTo(ShotType.TowerShot, 2f);
            yield return new WaitForSeconds(4f);
            // Cycle through athlete close shots
            if (athleteAnchors != null)
            {
                for (int i = 0; i < Mathf.Min(4, athleteAnchors.Length); i++)
                {
                    if (athleteAnchors[i]) trackingTarget = athleteAnchors[i];
                    CutTo(ShotType.AthleteClose, 0.8f);
                    yield return new WaitForSeconds(1.8f);
                }
            }
            CutTo(ShotType.TrackingWide, 1.5f);
        }

        private IEnumerator StartSequence()
        {
            CutTo(ShotType.TowerShot, 0.5f);
            yield return new WaitForSeconds(0.3f);
            // Tight on the start line
            if (finishLineAnchor) trackingTarget = finishLineAnchor;
            CutTo(ShotType.FinishUltraLow, 0.2f);
            yield return new WaitForSeconds(1.5f);
            CutTo(ShotType.TrackingWide, 0.4f);
        }

        private IEnumerator RunningSequence()
        {
            float raceTimer = 0f;
            while (true)
            {
                // Alternate between wide tracking and close shots.
                // Capture the full wait time so raceTimer accumulates real elapsed time
                // (not just the minimum component, which caused premature close-shot logic).
                float wideWait = trackingWideMinTime + UnityEngine.Random.Range(0f, 2f);
                CutTo(ShotType.TrackingWide, 0.6f);
                yield return new WaitForSeconds(wideWait);
                raceTimer += wideWait;

                if (raceTimer > 4f)   // after ~4s of race, begin interspersing close shots
                {
                    CutTo(ShotType.RopelineSwoop, 0.8f);
                    float closeWait = closeShotDuration + UnityEngine.Random.Range(0f, 1f);
                    yield return new WaitForSeconds(closeWait);
                    raceTimer += closeWait;
                }

                // Occasional tower cut
                if (UnityEngine.Random.value > 0.7f)
                {
                    CutTo(ShotType.TowerShot, 0.5f);
                    yield return new WaitForSeconds(2f);
                    raceTimer += 2f;
                }
            }
        }

        private IEnumerator FinishSequence()
        {
            CutTo(ShotType.FinishUltraLow, 0.1f);
            yield return new WaitForSeconds(finishShotDuration);
            CutTo(ShotType.Overhead, 0.8f);
            yield return new WaitForSeconds(3f);
            CutTo(ShotType.AthleteClose, 1f);
            yield return new WaitForSeconds(4f);
            CutTo(ShotType.TowerShot, 2f);
        }

        private IEnumerator ReplaySequence()
        {
            TriggerSlowMotion(0.25f, 6f);
            CutTo(ShotType.FinishUltraLow, 0f);
            yield return new WaitForSeconds(2f);
            CutTo(ShotType.RopelineSwoop, 0.5f);
            yield return new WaitForSeconds(2f);
            CutTo(ShotType.Overhead, 0.8f);
            yield return new WaitForSeconds(2f);
        }

        // ── Field event camera sequences ─────────────────────────────────────────

        /// <summary>
        /// Full director sequence for one field-event attempt.
        ///
        /// Timeline:
        ///   0.0 s  — approach run starts → RunwayApproachTracking (dolly alongside athlete)
        ///   ~2.8 s — athlete nears board  → TakeoffUltraLow  (hard cut, no blend)
        ///   tiny   — take-off moment      → FlightArcWide    (0.2 s blend; arc visible)
        ///   ~1.8 s — peak arc hold        → wait for OnFieldAttemptLanded signal
        ///   signal — landing              → LandingPitClose  (0.1 s blend; sand spray)
        ///   ~2.5 s — pit close hold       → SandboardOverhead (0.5 s blend; measure)
        ///   ~3.0 s — result / PB overlay  → AthleteClose or back to TrackingWide
        /// </summary>
        private IEnumerator FieldEventApproachSequence()
        {
            string evN = _activeFieldEvent.ToUpperInvariant();
            bool isHJ  = evN == "HJ" || evN.Contains("HIGH JUMP");
            bool isPV  = evN == "PV" || evN.Contains("POLE VAULT");
            bool isJT  = evN == "JT" || evN.Contains("JAVELIN");
            bool isSP  = evN == "SP" || evN.Contains("SHOT PUT");

            if (isHJ)
            {
                // High Jump: approach curve -> side crossbar profile -> landing on mat
                if (runwayMidAnchor != null) trackingTarget = runwayMidAnchor;
                CutTo(ShotType.RunwayApproachTracking, 0.4f);
                yield return new WaitForSeconds(approachTrackingDuration * 0.75f);

                _fieldPhase = FieldPhase.Airborne;
                if (apparatusAnchor != null) trackingTarget = apparatusAnchor;
                CutTo(ShotType.HighJumpBarProfile, 0.15f);
                yield return new WaitForSeconds(flightArcDuration * 0.85f);

                float waited = 0f;
                while (_fieldPhase != FieldPhase.Landing && waited < 4f)
                {
                    waited += Time.unscaledDeltaTime;
                    yield return null;
                }

                if (sectorAnchor != null) trackingTarget = sectorAnchor;
                CutTo(ShotType.LandingPitClose, 0.2f);
                yield return new WaitForSeconds(landingHoldDuration * 0.7f);
            }
            else if (isPV)
            {
                // Pole Vault: approach -> box upward angle -> crossbar profile -> landing
                if (runwayMidAnchor != null) trackingTarget = runwayMidAnchor;
                CutTo(ShotType.RunwayApproachTracking, 0.4f);
                yield return new WaitForSeconds(approachTrackingDuration * 0.85f);

                _fieldPhase = FieldPhase.Airborne;
                if (apparatusAnchor != null) trackingTarget = apparatusAnchor;
                CutTo(ShotType.PoleVaultBoxUpward, 0.1f);
                yield return new WaitForSeconds(flightArcDuration * 0.6f);

                CutTo(ShotType.HighJumpBarProfile, 0.2f);
                yield return new WaitForSeconds(flightArcDuration * 0.6f);

                float waited = 0f;
                while (_fieldPhase != FieldPhase.Landing && waited < 4f)
                {
                    waited += Time.unscaledDeltaTime;
                    yield return null;
                }

                if (sectorAnchor != null) trackingTarget = sectorAnchor;
                CutTo(ShotType.LandingPitClose, 0.2f);
                yield return new WaitForSeconds(landingHoldDuration * 0.7f);
            }
            else if (isJT || isSP)
            {
                // Throws: approach/glide -> low release strike -> downfield sector impact
                if (runwayMidAnchor != null) trackingTarget = runwayMidAnchor;
                CutTo(ShotType.RunwayApproachTracking, 0.3f);
                yield return new WaitForSeconds(isSP ? 1.4f : 2.0f);

                _fieldPhase = FieldPhase.Airborne;
                CutTo(ShotType.ThrowReleaseLow, 0.1f);
                yield return new WaitForSeconds(0.6f);

                if (sectorAnchor != null) trackingTarget = sectorAnchor;
                CutTo(ShotType.SectorImpactZone, 0.3f);

                float waited = 0f;
                while (_fieldPhase != FieldPhase.Landing && waited < 4f)
                {
                    waited += Time.unscaledDeltaTime;
                    yield return null;
                }

                yield return new WaitForSeconds(landingHoldDuration * 0.7f);
            }
            else
            {
                // Default Long Jump / Triple Jump
                // ── 1. Approach run: side dolly tracks athlete along runway ───────────
                if (runwayMidAnchor != null) trackingTarget = runwayMidAnchor;
                CutTo(ShotType.RunwayApproachTracking, 0.4f);
                yield return new WaitForSeconds(approachTrackingDuration);

                // ── 2. Board hit: extreme low, zero-blend — feels like a hard TV cut ──
                _fieldPhase = FieldPhase.Airborne;
                if (boardAnchor != null) trackingTarget = boardAnchor;
                CutTo(ShotType.TakeoffUltraLow, 0f);
                yield return new WaitForSeconds(takeoffFreezeFrameDelay);

                // ── 3. Flight arc: soft blend, wide to show trajectory ───────────────
                CutTo(ShotType.FlightArcWide, 0.2f);
                yield return new WaitForSeconds(flightArcDuration);

                // ── 4. Wait for landing signal (OnFieldAttemptLanded sets _fieldPhase) ─
                float landingTimeout = 4f;
                float waited         = 0f;
                while (_fieldPhase != FieldPhase.Landing && waited < landingTimeout)
                {
                    waited += Time.unscaledDeltaTime;
                    yield return null;
                }

                // ── 5. Landing: tight pit shot — sand explosion moment ───────────────
                if (pitCentreAnchor != null) trackingTarget = pitCentreAnchor;
                CutTo(ShotType.LandingPitClose, 0.1f);
                yield return new WaitForSeconds(landingHoldDuration);
            }

            // ── 6. Result: overhead for distance graphic (foul → skip to athlete) ─
            bool isFoul = _lastAttemptDist <= 0f;
            if (!isFoul)
            {
                CutTo(ShotType.SandboardOverhead, 0.5f);
                yield return new WaitForSeconds(resultOverheadDuration);
            }

            // ── 7. Athlete reaction ───────────────────────────────────────────────
            _fieldPhase = FieldPhase.Result;
            if (trackingTarget != null)
            {
                CutTo(ShotType.AthleteClose, _lastAttemptIsPB ? 0.3f : 0.7f);
                if (_lastAttemptIsPB)
                {
                    // PB: slow-motion reaction cut, hold longer
                    TriggerSlowMotion(0.35f, 2.5f);
                    yield return new WaitForSeconds(3.0f);
                }
                else if (isFoul)
                {
                    // Foul: brief wide shot showing the red flag
                    yield return new WaitForSeconds(0.9f);
                    CutTo(ShotType.TrackingWide, 0.6f);
                }
                else
                {
                    yield return new WaitForSeconds(2.2f);
                }
            }

            // ── 8. Reset to wide idle shot between attempts ───────────────────────
            _fieldPhase = FieldPhase.Idle;
            CutTo(ShotType.TrackingWide, 1.0f);
        }

        /// <summary>
        /// Slow-motion replay of a field event landing. Call after result is shown.
        /// Shows landing → overhead → athlete reaction in 0.25× slow-mo.
        /// </summary>
        public void TriggerFieldEventReplay(bool isPB)
        {
            StartCoroutine(FieldEventReplaySequence(isPB));
        }

        private IEnumerator FieldEventReplaySequence(bool isPB)
        {
            TriggerSlowMotion(0.25f, isPB ? 5f : 3f);

            if (pitCentreAnchor != null) trackingTarget = pitCentreAnchor;
            CutTo(ShotType.LandingPitClose, 0f);
            yield return new WaitForSecondsRealtime(1.5f);

            CutTo(ShotType.FlightArcWide, 0.3f);
            yield return new WaitForSecondsRealtime(1.2f);

            CutTo(ShotType.SandboardOverhead, 0.5f);
            yield return new WaitForSecondsRealtime(1.5f);

            if (isPB)
            {
                CutTo(ShotType.AthleteClose, 0.4f);
                yield return new WaitForSecondsRealtime(2.0f);
            }

            CutTo(ShotType.TrackingWide, 1.0f);
        }

        // ── Shot execution ────────────────────────────────────────────────────────
        private IEnumerator SnapToShot(ShotType shot)
        {
            var p = BuildShotParams(shot);
            mainCamera.transform.position = p.position;
            mainCamera.transform.LookAt(p.lookAt);
            mainCamera.fieldOfView = p.fov;
            SetDutch(p.dutch);
            _ApplyFocusDistanceForShot(shot, p);
            yield break;
        }

        private IEnumerator BlendToShot(ShotType shot, float duration)
        {
            var target       = BuildShotParams(shot);
            var startPos     = mainCamera.transform.position;
            var startRot     = mainCamera.transform.rotation;
            float startFov   = mainCamera.fieldOfView;
            // Normalise starting dutch from eulerAngles.z (Unity wraps to 0-360)
            float startDutch = mainCamera.transform.eulerAngles.z;
            if (startDutch > 180f) startDutch -= 360f;
            float t          = 0f;

            _ApplyFocusDistanceForShot(shot, target);

            while (t < duration)
            {
                t += Time.unscaledDeltaTime;
                float a = Mathf.SmoothStep(0f, 1f, t / duration);
                mainCamera.transform.position = Vector3.Lerp(startPos, target.position, a);

                // Build look rotation then apply lerped Dutch (Z-roll) on top
                var lookDir = target.lookAt - target.position;
                if (lookDir.sqrMagnitude > 0.001f)
                {
                    var targetLookRot = Quaternion.LookRotation(lookDir);
                    mainCamera.transform.rotation = Quaternion.Slerp(startRot, targetLookRot, a);
                }
                float dutch = Mathf.Lerp(startDutch, target.dutch, a);
                var euler = mainCamera.transform.eulerAngles;
                euler.z = dutch;
                mainCamera.transform.eulerAngles = euler;

                mainCamera.fieldOfView = Mathf.Lerp(startFov, target.fov, a);
                yield return null;
            }
            // Ensure we land exactly on target values
            SetDutch(target.dutch);
        }

        // ── Depth-of-field: update focus distance for each shot type ─────────────
        private void _ApplyFocusDistanceForShot(ShotType shot, ShotParams p)
        {
            // Compute focus distance = distance from camera to subject
            float focusDist = Vector3.Distance(p.position, p.lookAt);

            // For wide shots the background should be in focus (large aperture DOF);
            // for close/isolating shots rack focus tight to the subject.
            // PhotorealisticRenderer.SetFocusDistance() drives Bokeh DoF aperture.
            switch (shot)
            {
                // Very tight subjects — exact focus on the athlete/pit
                case ShotType.AthleteClose:
                case ShotType.FinishUltraLow:
                case ShotType.TakeoffUltraLow:
                case ShotType.LandingPitClose:
                    DynamicWeatherMaterialController.Instance?.SetFocusDistance(focusDist);
                    break;

                // Wide / overhead — everything sharp
                case ShotType.TrackingWide:
                case ShotType.Overhead:
                case ShotType.SandboardOverhead:
                case ShotType.FlightArcWide:
                    DynamicWeatherMaterialController.Instance?.SetFocusDistance(100f);
                    break;

                // Mid-range: clamp to a reasonable window
                default:
                    DynamicWeatherMaterialController.Instance?.SetFocusDistance(Mathf.Clamp(focusDist, 4f, 60f));
                    break;
            }
        }

        void LateUpdate()
        {
            if (_currentShot == ShotType.TrackingWide && trackingTarget != null)
            {
                // Smooth follow
                Vector3 target = BuildShotParams(ShotType.TrackingWide).position;
                mainCamera.transform.position = Vector3.Lerp(
                    mainCamera.transform.position, target, Time.deltaTime * smoothSpeed);
                mainCamera.transform.LookAt(trackingTarget.position + Vector3.up * 1f);
            }
            if (_currentShot == ShotType.RopelineSwoop && trackingTarget != null)
            {
                // Lateral tracking: stay alongside athlete
                Vector3 sidePos = trackingTarget.position + new Vector3(0, 1.2f, -8f);
                mainCamera.transform.position = Vector3.Lerp(
                    mainCamera.transform.position, sidePos, Time.deltaTime * smoothSpeed * 0.8f);
                mainCamera.transform.LookAt(trackingTarget.position + Vector3.up * 1f);
            }

            // ── Field event live tracking ─────────────────────────────────────────
            if (_currentShot == ShotType.RunwayApproachTracking && trackingTarget != null)
            {
                // Dolly alongside athlete at waist height — stays 6 m to the side and slightly behind
                Vector3 desiredPos = trackingTarget.position + new Vector3(6f, 1.1f, -3f);
                mainCamera.transform.position = Vector3.Lerp(
                    mainCamera.transform.position, desiredPos, Time.deltaTime * smoothSpeed);
                mainCamera.transform.LookAt(trackingTarget.position + Vector3.up * 1f);
            }
            if (_currentShot == ShotType.FlightArcWide && trackingTarget != null)
            {
                // Follow the airborne athlete laterally; slight upward gaze to keep arc framed
                Vector3 desiredPos = trackingTarget.position + new Vector3(-18f, 4f, 0f);
                mainCamera.transform.position = Vector3.Lerp(
                    mainCamera.transform.position, desiredPos, Time.deltaTime * smoothSpeed * 0.6f);
                mainCamera.transform.LookAt(trackingTarget.position + Vector3.up * 0.5f);
            }
        }

        // ── Shot parameter builder ────────────────────────────────────────────────
        private ShotParams BuildShotParams(ShotType shot)
        {
            Vector3 targetPos = trackingTarget ? trackingTarget.position : Vector3.zero;
            Vector3 finish    = finishLineAnchor ? finishLineAnchor.position : new Vector3(45f, 0, 0);

            // Field event anchor helpers (fall back to targetPos if anchors not set)
            Vector3 board = boardAnchor      ? boardAnchor.position      : targetPos;
            Vector3 pit   = pitCentreAnchor  ? pitCentreAnchor.position  : (targetPos + new Vector3(9f, 0, 0));

            return shot switch
            {
                // ── Track-event shots ─────────────────────────────────────────────
                ShotType.TrackingWide   => new ShotParams { position = targetPos + new Vector3(0, 18f, -55f),  lookAt = targetPos + Vector3.up,       fov = 45f, dutch = 0   },
                ShotType.AthleteClose   => new ShotParams { position = targetPos + new Vector3(2f, 1.8f, -4f), lookAt = targetPos + Vector3.up * 1.7f, fov = 28f, dutch = 0   },
                ShotType.Overhead       => new ShotParams { position = targetPos + Vector3.up * 70f,            lookAt = targetPos,                     fov = 55f, dutch = 0   },
                ShotType.FinishUltraLow => new ShotParams { position = finish + new Vector3(0, 0.25f, 12f),    lookAt = finish + Vector3.up * 0.8f,    fov = 22f, dutch = 0   },
                ShotType.TowerShot      => new ShotParams { position = new Vector3(-80f, 28f, 0),               lookAt = targetPos,                     fov = 38f, dutch = 0   },
                ShotType.RopelineSwoop  => new ShotParams { position = targetPos + new Vector3(0, 1.2f, -8f),  lookAt = targetPos + Vector3.up,        fov = 35f, dutch = 1.5f},
                ShotType.ReplayPan      => new ShotParams { position = targetPos + new Vector3(8f, 3f, -6f),   lookAt = targetPos + Vector3.up,        fov = 30f, dutch = 0   },

                // ── Field-event shots ─────────────────────────────────────────────
                // Side dolly at waist height, 6 m lateral — initial position;
                // LateUpdate continues to track the athlete during the approach.
                ShotType.RunwayApproachTracking => new ShotParams
                {
                    position = targetPos + new Vector3(6f, 1.1f, -3f),
                    lookAt   = targetPos + Vector3.up * 1.0f,
                    fov      = 42f,
                    dutch    = 0f,
                },

                // Extreme low at the board, 0.18 m above ground, angled 15° up the runway.
                // Camera sits 1.2 m in front of the board so the foot strike fills frame.
                ShotType.TakeoffUltraLow => new ShotParams
                {
                    position = board + new Vector3(0f, 0.18f, 1.2f),
                    lookAt   = board + new Vector3(0f, 0.9f, -5f),   // look up-runway
                    fov      = 18f,
                    dutch    = 0f,
                },

                // Medium-wide from the side, 20 m back, 8 m high — sees the full arc.
                // LateUpdate adjusts position each frame to follow the airborne athlete.
                ShotType.FlightArcWide => new ShotParams
                {
                    position = targetPos + new Vector3(-18f, 4f, 0f),
                    lookAt   = targetPos + Vector3.up * 0.5f,
                    fov      = 52f,
                    dutch    = 0f,
                },

                // Tight on the pit centre, slightly low looking back towards the board.
                // Captures the sand explosion and athlete's feet at landing.
                ShotType.LandingPitClose => new ShotParams
                {
                    position = pit + new Vector3(0f, 1.5f, 4f),
                    lookAt   = pit + new Vector3(0f, 0.3f, -0.5f),
                    fov      = 32f,
                    dutch    = 0f,
                },

                // Straight overhead, 22 m up — for the measurement graphic overlay.
                ShotType.SandboardOverhead => new ShotParams
                {
                    position = pit + Vector3.up * 22f,
                    lookAt   = pit,
                    fov      = 48f,
                    dutch    = 0f,
                },

                // ── Diamond League Field Event Broadcast Shots ─────────────────────
                ShotType.HighJumpBarProfile => new ShotParams
                {
                    position = (apparatusAnchor ? apparatusAnchor.position : targetPos) + new Vector3(4.5f, 2.2f, -1.0f),
                    lookAt   = (apparatusAnchor ? apparatusAnchor.position : targetPos) + new Vector3(0f, 2.1f, 0f),
                    fov      = 30f,
                    dutch    = 0f,
                },

                ShotType.PoleVaultBoxUpward => new ShotParams
                {
                    position = (apparatusAnchor ? apparatusAnchor.position : targetPos) + new Vector3(-2.8f, 0.4f, -4.5f),
                    lookAt   = (apparatusAnchor ? apparatusAnchor.position : targetPos) + new Vector3(0f, 5.2f, 1.2f),
                    fov      = 38f,
                    dutch    = 2.5f,
                },

                ShotType.ThrowReleaseLow => new ShotParams
                {
                    position = targetPos + new Vector3(-3.2f, 0.6f, -3.0f),
                    lookAt   = targetPos + Vector3.up * 1.6f,
                    fov      = 35f,
                    dutch    = -1.5f,
                },

                ShotType.SectorImpactZone => new ShotParams
                {
                    position = (sectorAnchor ? sectorAnchor.position : (targetPos + new Vector3(0f, 1.2f, 35f))) + new Vector3(3.5f, 1.8f, 8f),
                    lookAt   = sectorAnchor ? sectorAnchor.position : (targetPos + new Vector3(0f, 0.5f, 35f)),
                    fov      = 28f,
                    dutch    = 0f,
                },

                _ => new ShotParams { position = Vector3.back * 10f + Vector3.up * 5f, lookAt = Vector3.zero, fov = 45f, dutch = 0 },
            };
        }

        private void SetDutch(float angle)
        {
            var e = mainCamera.transform.eulerAngles;
            e.z = angle;
            mainCamera.transform.eulerAngles = e;
        }

        private IEnumerator SlowMotionCoroutine(float targetTS, float duration)
        {
            Time.timeScale = targetTS;
            yield return new WaitForSecondsRealtime(duration);
            float t = 0f, restoreDur = 0.5f;
            while (t < restoreDur)
            {
                t += Time.unscaledDeltaTime;
                Time.timeScale = Mathf.Lerp(targetTS, 1f, t / restoreDur);
                yield return null;
            }
            Time.timeScale = 1f;
        }

        private IEnumerator RivalMomentSequence(Transform rival, bool playerOvertook)
        {
            // Save original target
            var originalTarget = trackingTarget;

            // Cut to rival face
            trackingTarget = rival;
            CutTo(ShotType.AthleteClose, 0.25f);
            yield return new WaitForSeconds(1.1f);

            // Cut back to player
            trackingTarget = originalTarget;
            ShotType returnShot = playerOvertook ? ShotType.RopelineSwoop : ShotType.TrackingWide;
            CutTo(returnShot, 0.35f);
            yield return new WaitForSeconds(0.8f);

            // If player overtook: celebratory wide to show lead
            if (playerOvertook)
            {
                CutTo(ShotType.TowerShot, 0.5f);
                yield return new WaitForSeconds(1.5f);
                CutTo(ShotType.TrackingWide, 0.6f);
            }
        }

        private IEnumerator OvertakeDramaSequence(Transform overtaker, Transform overtaken)
        {
            var originalTarget = trackingTarget;

            // Wide establishing shot
            trackingTarget = overtaker;
            CutTo(ShotType.TrackingWide, 0.15f);
            yield return new WaitForSeconds(0.6f);

            // Quick push on overtaker face
            CutTo(ShotType.AthleteClose, 0.20f);
            yield return new WaitForSeconds(0.75f);

            // Reaction cut to overtaken athlete
            if (overtaken != null)
            {
                trackingTarget = overtaken;
                CutTo(ShotType.AthleteClose, 0.15f);
                yield return new WaitForSeconds(0.6f);
            }

            // Return to lead tracking
            trackingTarget = overtaker;
            CutTo(ShotType.RopelineSwoop, 0.4f);
            yield return new WaitForSeconds(1.2f);
            CutTo(ShotType.TrackingWide, 0.5f);

            trackingTarget = originalTarget;
        }

        private IEnumerator FinalStretchSequence()
        {
            // Dramatic switch to ultra-low finish cam as race nears end
            CutTo(ShotType.RopelineSwoop, 0.5f);
            yield return new WaitForSeconds(1.8f);

            CutTo(ShotType.FinishUltraLow, 0.3f);
            yield return new WaitForSeconds(finishShotDuration * 0.6f);

            // Tower overview as athletes finish
            CutTo(ShotType.TowerShot, 0.8f);
            yield return new WaitForSeconds(2.5f);

            // Reaction close on leader
            CutTo(ShotType.AthleteClose, 1.0f);
        }
    }
}
