using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace RunCyra.Stadium
{
    /// <summary>
    /// GPU-instanced crowd simulation with event-reactive bursts, heat-mapped intensity
    /// by proximity to finish line, zone-based chanting, and crowd-favourite recognition.
    ///
    /// Renders up to 80,000 billboard crowd cards using DrawMeshInstanced.
    /// State machine: Idle → Engaged → Cheer → Ovation (+ zone-based chant overlay).
    ///
    /// New features:
    ///   – Overtake burst: sudden cheer surge when player overtakes/is overtaken
    ///   – Finish-line heat map: seats near finish are louder and brighter
    ///   – Zone chant: independent chant wave through a sector of seats
    ///   – Fan favourite recognition: crown/spotlight effect for player's seat section
    ///   – Stadium tier scaling: crowd size 1k–80k based on meet level
    /// </summary>
    public class CrowdSimulator : MonoBehaviour
    {
        public static CrowdSimulator Instance { get; private set; }

        public enum CheerLevel { Idle, Engaged, Cheer, Ovation }

        [Header("Crowd Layout")]
        public int   totalSeats     = 20_000;
        /// <summary>Offset of the first seat row from the track's spine. The outer
        /// edge of lane 8 is at 46.26 m, so 52 m clears the apron and the
        /// photographers' moat.</summary>
        public float innerRadius    = 52f;
        public float outerRadius    = 95f;
        public float bowlHeight     = 22f;
        public int   tiers          = 2;
        [Range(0,1)] public float homeRatio = 0.55f;
        [Range(0,1)] public float awayRatio = 0.25f;

        [Header("Billboard")]
        public Mesh     cardMesh;
        public Material crowdMaterial;
        public int      atlasFrames = 32;

        [Header("Stadium Tier")]
        [Range(0,5)] public int stadiumTier = 0;  // 0=local 5=diamond

        [Header("Animation")]
        public CheerLevel initialCheer = CheerLevel.Idle;

        // ── Private state ──────────────────────────────────────────────────────
        private struct SeatData
        {
            public Vector3 worldPos;
            public float   rowPhase;
            public int     tintIdx;       // 0=home 1=away 2=neutral
            public int     atlasIdx;
            public float   finishProximity; // 0-1: how close to finish line sector
            public float   sectorAngle;     // angle in bowl (0-360)
        }

        private SeatData[]    _seats;
        private Matrix4x4[][] _batches;
        private MaterialPropertyBlock[] _mpbs;

        private CheerLevel    _currentCheer;
        private float         _waveAngle       = -1f;
        private float         _waveSpeed       = 60f;
        private float         _cheerPhase;
        private float         _chantAngle      = -1f;   // zone chant start angle
        private float         _chantWidth      = 45f;   // chant zone width in degrees
        private float         _chantPhase;
        private float         _chantIntensity;

        private float         _overtakeBurstIntensity;
        private float         _overtakeBurstDecay = 2.5f;
        private bool          _playerIsFavourite;
        private float         _favouriteGlowPhase;

        // Heat map: finish line at 0 degrees, surge 90deg each side
        private const float FINISH_LINE_ANGLE = 0f;
        private const float FINISH_HEAT_WIDTH = 110f;  // degrees

        private const int BATCH_SIZE = 1023;
        // Rain dressing is a near-camera visual cue, not a one-GameObject-per-seat
        // simulation.  Keeping it bounded prevents a rainy world-tier meet from
        // allocating 10k+ renderers, colliders and materials on a phone.
        private const int MAX_RAIN_UMBRELLAS = 180;

        /// <summary>Bounded rain dressing count, exposed for deterministic budget tests.</summary>
        public static int GetRainUmbrellaCount(int seatCount)
        {
            return Mathf.Min(Mathf.Max(0, seatCount), MAX_RAIN_UMBRELLAS);
        }

        // ── Stadium tier seat count presets ───────────────────────────────────
        private static readonly int[] TierSeatCounts = { 1_200, 5_000, 15_000, 35_000, 60_000, 80_000 };

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        private bool _built;

        void Start()
        {
            EnsureBuilt();
            SetCheerState(initialCheer);
        }

        /// <summary>Builds the card mesh, seats and instancing batches once (idempotent).</summary>
        private void EnsureBuilt()
        {
            if (_built) return;
            if (cardMesh     == null) cardMesh     = CreateCardMesh();
            if (crowdMaterial == null) crowdMaterial = new Material(Shader.Find("RunCyra/CrowdCard"));
            // DrawMeshInstanced throws unless the material has instancing enabled —
            // a runtime-created material does not get it by default. (This would have
            // crashed in-game the moment the crowd was wired; it was dormant only
            // because CrowdSimulator was never instantiated at runtime before.)
            crowdMaterial.enableInstancing = true;

            // The atlas the shader cuts its silhouettes from. Without it _MainTex
            // falls back to Unity's white texture, the alpha clip never rejects
            // anything, and every spectator is a solid rectangle.
            if (crowdMaterial.GetTexture("_MainTex") == null)
            {
                crowdMaterial.SetTexture("_MainTex", RunCyra.Art.ProceduralTextureLibrary.CrowdPlaceholder);
                crowdMaterial.SetFloat("_AtlasRows", 4f);
                crowdMaterial.SetFloat("_AtlasCols", 8f);
                atlasFrames = 32;

                // Allegiance colours a real stand shows: home and away blocks that
                // lean toward their team without erasing everyone's own clothes.
                crowdMaterial.SetColor("_TintA",       new Color(0.62f, 0.72f, 1.00f, 1f));
                crowdMaterial.SetColor("_TintB",       new Color(1.00f, 0.72f, 0.62f, 1f));
                crowdMaterial.SetColor("_NeutralTint", new Color(0.88f, 0.88f, 0.90f, 1f));
            }

            // Scale seat count to stadium tier
            int tierSeats  = TierSeatCounts[Mathf.Clamp(stadiumTier, 0, TierSeatCounts.Length - 1)];
            totalSeats     = Mathf.Min(tierSeats, totalSeats);

            // Bowl size comes from the same spec the terraces are built from, so a
            // smaller venue has fewer rows rather than a bowl that has shrunk over
            // the running track.
            if (bowlSpec == null) bowlSpec = RunCyra.Track.StadiumBowlSpec.ForTier(stadiumTier);
            innerRadius = bowlSpec.FirstRowRadius;
            outerRadius = bowlSpec.BackRadius;
            bowlHeight  = bowlSpec.TopHeight;
            totalSeats  = Mathf.Min(totalSeats, bowlSpec.SeatCapacity());

            GenerateSeats();
            BuildBatches();
            _built = true;
            ApplyWeatherReactions();
        }

        private void ApplyWeatherReactions()
        {
            string weather = "clear";
            var state = WorldGameStateStore.Load();
            if (state != null && !string.IsNullOrEmpty(state.currentWeather))
            {
                weather = state.currentWeather.ToLowerInvariant();
            }

            if (weather == "rain" || weather == "storm" || weather == "cold")
            {
                if (crowdMaterial != null)
                {
                    crowdMaterial.SetColor("_TintA", new Color(0.95f, 0.85f, 0.05f, 1f)); // Yellow raincoat
                    crowdMaterial.SetColor("_TintB", new Color(0.1f, 0.5f, 0.95f, 1f));  // Translucent blue raincoat
                    crowdMaterial.SetColor("_NeutralTint", new Color(0.15f, 0.65f, 0.25f, 1f)); // Green raincoat
                    crowdMaterial.SetFloat("_SwaySpeed", 1.4f); // slower sway in rain
                }
                SpawnUmbrellas();
            }
            else if (weather == "hot" || weather == "heat")
            {
                if (crowdMaterial != null)
                {
                    crowdMaterial.SetFloat("_SwaySpeed", 3.2f);
                    crowdMaterial.SetFloat("_SwayAmp", 0.09f);
                    crowdMaterial.SetColor("_TintA", new Color(0.98f, 0.92f, 0.85f, 1f)); // light summer wear
                    crowdMaterial.SetColor("_TintB", new Color(0.95f, 0.55f, 0.15f, 1f)); // warm orange
                    crowdMaterial.SetColor("_NeutralTint", new Color(0.96f, 0.82f, 0.24f, 1f)); // sunny yellow
                }
            }
        }

        private void SpawnUmbrellas()
        {
            var existing = transform.Find("RainUmbrellas");
            if (existing != null) Destroy(existing.gameObject);

            if (_seats == null || _seats.Length == 0) return;

            var parentGo = new GameObject("RainUmbrellas");
            parentGo.transform.SetParent(transform, false);

            var rng = new System.Random(88);
            var umbrellaMaterial = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
            umbrellaMaterial.color = new Color(0.12f, 0.14f, 0.16f); // dark grey umbrella

            var colors = new[]
            {
                new Color(0.1f, 0.4f, 0.8f),  // blue
                new Color(0.8f, 0.1f, 0.1f),  // red
                new Color(0.1f, 0.6f, 0.2f),  // green
                new Color(0.9f, 0.7f, 0.05f), // yellow
                new Color(0.15f, 0.15f, 0.15f) // black
            };

            // Reuse five materials; creating one per umbrella used to create a
            // substantial material leak during repeated rainy scene loads.
            var canopyMaterials = new Material[colors.Length];
            for (int i = 0; i < colors.Length; i++)
            {
                canopyMaterials[i] = new Material(umbrellaMaterial) { color = colors[i] };
            }

            int targetCount = GetRainUmbrellaCount(_seats.Length);
            int stride = targetCount == 0 ? 1 : Mathf.Max(1, Mathf.CeilToInt((float)_seats.Length / targetCount));
            int umbrellaCount = 0;
            for (int i = 0; i < _seats.Length && umbrellaCount < targetCount; i += stride)
            {
                var seat = _seats[i];
                var umbrella = new GameObject($"Umbrella_{i}");
                umbrella.transform.SetParent(parentGo.transform, false);
                umbrella.transform.position = seat.worldPos + new Vector3(0f, 1.25f, 0f);

                var canopy = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                canopy.name = "Canopy";
                canopy.transform.SetParent(umbrella.transform, false);
                canopy.transform.localPosition = new Vector3(0f, 0.12f, 0f);
                canopy.transform.localScale = new Vector3(0.92f, 0.04f, 0.92f);

                canopy.GetComponent<Renderer>().sharedMaterial = canopyMaterials[rng.Next(colors.Length)];
                var canopyCollider = canopy.GetComponent<Collider>();
                if (canopyCollider != null) canopyCollider.enabled = false;

                var handle = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                handle.name = "Handle";
                handle.transform.SetParent(umbrella.transform, false);
                handle.transform.localPosition = new Vector3(0f, -0.24f, 0f);
                handle.transform.localScale = new Vector3(0.04f, 0.48f, 0.04f);
                handle.GetComponent<Renderer>().sharedMaterial = umbrellaMaterial;
                var handleCollider = handle.GetComponent<Collider>();
                if (handleCollider != null) handleCollider.enabled = false;
                umbrellaCount++;
            }
        }

        /// <summary>
        /// Editor/headless one-shot: build (if needed) and submit the instanced
        /// draw immediately so a single SubmitRenderRequest capture shows the crowd
        /// (Update/DrawBatches don't run in EditMode). No-op safe in play mode too.
        /// </summary>
        public void BuildAndRenderForCapture()
        {
            if (Instance == null) Instance = this;  // Awake doesn't run in EditMode
            EnsureBuilt();
            UpdateMPBs();
            DrawBatches();
        }

        /// <summary>
        /// Re-issues the instanced draws without rebuilding anything.
        ///
        /// <see cref="Graphics.DrawMeshInstanced"/> is immediate mode: the call
        /// lasts for the frame it was made in and no longer. A capture tool that
        /// builds the crowd once and submits a render request later gets an empty
        /// stand, so it has to call this immediately before each request.
        /// </summary>
        public void IssueDrawsForThisFrame()
        {
            if (!_built) return;
            UpdateMPBs();
            DrawBatches();
        }

        /// <summary>
        /// What the renderer is actually holding: batch count, instance count and
        /// the state of the material it draws with. A crowd that does not appear
        /// has failed at one of these, and they are not distinguishable in a shot.
        /// </summary>
        public string DescribeRenderState()
        {
            int batches = _batches?.Length ?? 0;
            int instances = 0;
            if (_batches != null)
            {
                foreach (var b in _batches) instances += b?.Length ?? 0;
            }
            string mat = crowdMaterial == null ? "NULL MATERIAL"
                : crowdMaterial.shader == null ? "NULL SHADER"
                : $"{crowdMaterial.shader.name}" +
                  (crowdMaterial.shader.isSupported ? "" : " [UNSUPPORTED]") +
                  $" instancing={crowdMaterial.enableInstancing}";
            string mesh = cardMesh == null ? "NULL MESH"
                : $"{cardMesh.vertexCount}v bounds={cardMesh.bounds.size}";
            return $"built={_built} batches={batches} instances={instances} mesh=({mesh}) material=({mat})";
        }

        /// <summary>
        /// Subscribes to URP's camera callback without an enable cycle, for edit
        /// mode where OnEnable does not run.
        /// </summary>
        public void HookCameraRenderingForCapture()
        {
            RenderPipelineManager.beginCameraRendering -= OnBeginCameraRendering;
            RenderPipelineManager.beginCameraRendering += OnBeginCameraRendering;
        }

        /// <summary>
        /// Where the spectators actually are, for tests and probes: the number
        /// placed, and the range of heights and offsets-from-the-spine they cover.
        /// A crowd that has drifted off the terraces shows up here as a radius
        /// band that does not match the bowl's rows.
        /// </summary>
        public bool TryDescribeSeating(out int count, out Vector2 heightRange, out Vector2 radiusRange)
        {
            count = 0;
            heightRange = Vector2.zero;
            radiusRange = Vector2.zero;
            if (_seats == null || _seats.Length == 0) return false;

            float minY = float.MaxValue, maxY = float.MinValue;
            float minR = float.MaxValue, maxR = float.MinValue;
            foreach (var seat in _seats)
            {
                minY = Mathf.Min(minY, seat.worldPos.y);
                maxY = Mathf.Max(maxY, seat.worldPos.y);
                float r = RunCyra.Track.TrackGeometry.DistanceFromSpine(seat.worldPos);
                minR = Mathf.Min(minR, r);
                maxR = Mathf.Max(maxR, r);
            }
            count = _seats.Length;
            heightRange = new Vector2(minY, maxY);
            radiusRange = new Vector2(minR, maxR);
            return true;
        }

        void Update()
        {
            float dt = Time.deltaTime;
            _cheerPhase  += dt * GetCheerFreq(_currentCheer);
            _chantPhase  += dt * 3.5f;
            _favouriteGlowPhase += dt * 2.2f;

            if (_waveAngle >= 0f)
                _waveAngle = (_waveAngle + _waveSpeed * dt) % 360f;

            if (_chantAngle >= 0f)
                _chantIntensity = Mathf.Abs(Mathf.Sin(_chantPhase)) * 0.85f;

            if (_overtakeBurstIntensity > 0f)
                _overtakeBurstIntensity = Mathf.Max(0f, _overtakeBurstIntensity - dt * _overtakeBurstDecay);

            UpdateMPBs();
        }

        // ── Rendering hook ─────────────────────────────────────────────────────
        //
        // Graphics.DrawMeshInstanced is immediate mode: a call made in Update is
        // picked up by the normal render loop and nothing else. Anything that
        // renders a camera outside that loop — a render request from a capture
        // tool, a reflection probe, a second broadcast camera — got an empty
        // stand, which is why the crowd could never be checked in a screenshot.
        //
        // Issuing the draws from URP's per-camera callback instead means the crowd
        // appears in every camera that renders it, and can be verified.

        private void OnEnable()
        {
            RenderPipelineManager.beginCameraRendering += OnBeginCameraRendering;
        }

        private void OnDisable()
        {
            StopRhythmicFieldClap();
            RenderPipelineManager.beginCameraRendering -= OnBeginCameraRendering;
        }

        private void OnBeginCameraRendering(ScriptableRenderContext context, UnityEngine.Camera cam)
        {
            DrawBatches();
        }

        // ── Public API ─────────────────────────────────────────────────────────
        public void SetCheerState(CheerLevel level)
        {
            _currentCheer = level;
            if (crowdMaterial == null) return;
            crowdMaterial.SetFloat("_CheerAmp",   GetCheerAmp(level));
            crowdMaterial.SetFloat("_CheerSpeed", GetCheerFreq(level) * Mathf.PI * 2f);
        }

        public void TriggerMexicanWave(float startAngleDeg = 0f, float speedDegPerSec = 80f)
        {
            _waveAngle = startAngleDeg;
            _waveSpeed = speedDegPerSec;
        }

        public void StopWave() => _waveAngle = -1f;

        public void TriggerRandomWave(float speedDegPerSec = 75f)
        {
            var rng = new System.Random();
            TriggerMexicanWave((float)(rng.NextDouble() * 360.0), speedDegPerSec);
        }

        // ── Event-reactive: overtake burst ────────────────────────────────────
        /// <summary>
        /// Triggers sudden crowd surge when player overtakes or is overtaken.
        /// playerOvertook: true=player moved up a place, false=player was passed.
        /// </summary>
        public void TriggerOvertakeBurst(bool playerOvertook)
        {
            _overtakeBurstIntensity = playerOvertook ? 1.0f : 0.55f;

            if (playerOvertook && _currentCheer < CheerLevel.Cheer)
                SetCheerState(CheerLevel.Cheer);
        }

        // ── Zone chanting (a sector of seats starts a coordinated chant) ──────
        public void StartZoneChant(float angleDeg, float widthDeg = 45f)
        {
            _chantAngle = angleDeg;
            _chantWidth = widthDeg;
            _chantPhase = 0f;
        }

        public void StopZoneChant() => _chantAngle = -1f;

        /// <summary>Trigger a spontaneous home-end chant at a random moment.</summary>
        public void TriggerSpontaneousChant()
        {
            StartZoneChant(new System.Random().Next(0, 360), 60f);
            StartCoroutine(StopChantAfterDelay(8f));
        }

        private IEnumerator StopChantAfterDelay(float seconds)
        {
            yield return new WaitForSeconds(seconds);
            StopZoneChant();
        }

        // ── Field event reactions ─────────────────────────────────────────────
        /// <summary>
        /// Reacts to a field event (Long Jump / Triple Jump) attempt result.
        ///
        /// Called once per attempt by the discipline service:
        ///   isFoul:  crowd groans briefly, cheer level drops to Engaged for 2s.
        ///   valid:   cheer proportional to distance — builds toward Ovation at PB/WR.
        ///   isPB:    sustained Ovation with a Mexican wave.
        ///   isWR:    full Ovation + zone chant (never settles back to Idle).
        ///
        /// <paramref name="distance"/> is in metres. 0 or negative = foul.
        /// <paramref name="sessionBestDistance"/> is the best mark so far this session.
        /// </summary>
        public void TriggerFieldEventAttemptReaction(float distance, bool isFoul,
            bool isPB, bool isWR, float sessionBestDistance = 0f)
        {
            if (isFoul || distance <= 0f)
            {
                TriggerFieldEventFoulReaction();
                return;
            }

            // Valid jump — scale cheer to distance quality
            // World record context: men's WR ~8.95m LJ / ~18.29m TJ; women's ~7.52m LJ / ~15.67m TJ.
            // isWR is already gender-correct (computed by WorldRecordRegistry.CheckAndUpdate).
            // We use sessionBest to scale: near session best = more excited.
            float distanceRatio = sessionBestDistance > 0f ? distance / sessionBestDistance : 0.85f;

            if (isWR)
            {
                SetCheerState(CheerLevel.Ovation);
                TriggerMexicanWave(90f, 120f);
                StartZoneChant(0f, 120f);
                // WR crowd never settles within the session
                return;
            }

            if (isPB)
            {
                SetCheerState(CheerLevel.Ovation);
                _overtakeBurstIntensity = 1.0f;
                StartCoroutine(SettleAfterDelay(CheerLevel.Cheer, 4.0f));
                return;
            }

            if (distanceRatio >= 0.98f)
            {
                // Effectively a season-best or near-equal mark
                SetCheerState(CheerLevel.Cheer);
                TriggerRandomWave(70f);
                StartCoroutine(SettleAfterDelay(CheerLevel.Engaged, 3.0f));
            }
            else if (distanceRatio >= 0.90f)
            {
                SetCheerState(CheerLevel.Cheer);
                StartCoroutine(SettleAfterDelay(CheerLevel.Engaged, 2.5f));
            }
            else
            {
                // Decent jump, mild crowd response
                SetCheerState(CheerLevel.Engaged);
            }
        }

        /// <summary>
        /// Called at the start of a new field event attempt to build anticipatory tension.
        /// Gradually moves crowd from Idle → Engaged as the approach begins.
        /// </summary>
        public void TriggerFieldEventApproachAnticipation()
        {
            if (_currentCheer == CheerLevel.Idle)
                SetCheerState(CheerLevel.Engaged);
        }

        /// <summary>
        /// Called when the athlete is within ~5 m of the board (final strides of approach).
        /// Creates a sharp tension spike — crowd holds its breath / rises slightly.
        /// </summary>
        public void TriggerFieldEventBoardAnticipation()
        {
            // Ramp overtake burst (re-uses the intensity pulse path) for a brief crowd swell
            _overtakeBurstIntensity = Mathf.Max(_overtakeBurstIntensity, 0.45f);
            if (_currentCheer < CheerLevel.Cheer)
                SetCheerState(CheerLevel.Cheer);
        }

        /// <summary>
        /// Distinct foul reaction: crowd groan + swift settle to Idle.
        /// More specific than <see cref="TriggerFieldEventAttemptReaction"/> for the foul case.
        /// </summary>
        public void TriggerFieldEventFoulReaction()
        {
            // Brief Engaged burst (simulates collective "ohh") then settle
            SetCheerState(CheerLevel.Engaged);
            _overtakeBurstIntensity = 0.20f;  // mild disappointed pulse
            StartCoroutine(SettleAfterDelay(CheerLevel.Idle, 1.8f));
        }

        private Coroutine _rhythmicClapCoroutine;

        /// <summary>
        /// Starts rhythmic crowd clapping that accelerates as the field athlete approaches the bar/board.
        /// Clapping interval starts at ~0.70s and tightens down to ~0.20s.
        /// Visual billboard cards pulse with intensity and procedural audio claps fire.
        /// </summary>
        public void StartRhythmicFieldClap(float durationSeconds = 5.0f)
        {
            StopRhythmicFieldClap();
            if (gameObject.activeInHierarchy)
            {
                _rhythmicClapCoroutine = StartCoroutine(RhythmicClapRoutine(Mathf.Max(1.0f, durationSeconds)));
            }
        }

        /// <summary>
        /// Halts any active rhythmic clapping sequence.
        /// </summary>
        public void StopRhythmicFieldClap()
        {
            if (_rhythmicClapCoroutine != null)
            {
                StopCoroutine(_rhythmicClapCoroutine);
                _rhythmicClapCoroutine = null;
            }
        }

        private IEnumerator RhythmicClapRoutine(float duration)
        {
            float elapsed = 0f;
            float startInterval = 0.70f;
            float endInterval = 0.20f;
            AudioEventService audioSvc = null;

            while (elapsed < duration)
            {
                float progress = Mathf.Clamp01(elapsed / duration);
                float interval = Mathf.Lerp(startInterval, endInterval, progress * progress);

                // Pulse crowd burst intensity so visual spectator billboards react in sync
                _overtakeBurstIntensity = Mathf.Max(_overtakeBurstIntensity, Mathf.Lerp(0.35f, 0.75f, progress));

                if (audioSvc == null)
                {
                    audioSvc = FindAnyObjectByType<AudioEventService>();
                }

                if (audioSvc != null)
                {
                    audioSvc.PlayFieldCrowdClap(Mathf.Lerp(0.55f, 0.85f, progress));
                }

                yield return new WaitForSeconds(interval);
                elapsed += interval;
            }
            _rhythmicClapCoroutine = null;
        }

        /// <summary>
        /// Resets crowd to Idle/Engaged between attempts so the next anticipation
        /// ramp starts from a baseline. Call at the start of each new attempt.
        /// </summary>
        public void ResetForNextFieldAttempt()
        {
            StopRhythmicFieldClap();
            StopZoneChant();
            if (_currentCheer > CheerLevel.Engaged)
                StartCoroutine(SettleAfterDelay(CheerLevel.Engaged, 0.5f));
        }

        private IEnumerator SettleAfterDelay(CheerLevel target, float seconds)
        {
            yield return new WaitForSeconds(seconds);
            if (_currentCheer != CheerLevel.Ovation)  // don't downgrade from Ovation
                SetCheerState(target);
        }

        // ── Crowd favourite recognition ────────────────────────────────────────
        /// <summary>
        /// When the player is the crowd favourite (high fans/prestige), a glow
        /// effect sweeps the home section near the finish line.
        /// </summary>
        public void SetPlayerIsFavourite(bool isFavourite) => _playerIsFavourite = isFavourite;

        // ── Capacity scaling ──────────────────────────────────────────────────
        public void SetCapacity(float fraction)
        {
            int visibleCount = Mathf.RoundToInt(totalSeats * Mathf.Clamp01(fraction));
            BuildBatches(visibleCount);
        }

        // ── Race progress integration ──────────────────────────────────────────
        public void UpdateFromRaceProgress(float progress01, bool onPBPace)
        {
            CheerLevel target;
            if (progress01 >= 0.95f)
                target = CheerLevel.Ovation;
            else if (progress01 >= 0.70f || onPBPace)
                target = CheerLevel.Cheer;
            else if (progress01 >= 0.10f)
                target = CheerLevel.Engaged;
            else
                target = CheerLevel.Idle;

            if (target != _currentCheer)
                SetCheerState(target);

            // Spontaneous chant near the back straight (50-70% progress)
            if (progress01 > 0.50f && progress01 < 0.72f && _chantAngle < 0f
                && new System.Random().NextDouble() < 0.002f)
            {
                TriggerSpontaneousChant();
            }
        }

        // ── Seat generation ────────────────────────────────────────────────────

        /// <summary>
        /// The bowl this crowd fills. Set before the first build to keep the
        /// spectators on the same terraces the geometry draws; left null, the
        /// bowl for <see cref="stadiumTier"/> is used.
        /// </summary>
        public RunCyra.Track.StadiumBowlSpec bowlSpec;

        /// <summary>Seat pitch a stadium is laid out at, in metres.</summary>
        public const float SeatPitch = 0.50f;

        /// <summary>
        /// How much a seat is wanted, from where it is in the bowl. The crowd fills
        /// the highest-scoring seats, so this decides what a half-full stadium
        /// looks like: packed opposite the finish, thinning up the rows and round
        /// the far bend, in blocks rather than in an even scatter.
        ///
        /// <paramref name="grain"/> is a per-seat random in [0,1]; the block term
        /// is a low-frequency function of the angle, so neighbours share a fate
        /// and the empty patches have edges instead of dissolving into noise.
        /// </summary>
        public static float SeatDesirability(float rowFraction, float finishProximity,
                                             float degAngle, float grain)
        {
            float height = Mathf.Lerp(1f, 0.35f, Mathf.Clamp01(rowFraction));
            float view   = Mathf.Lerp(0.55f, 1f, Mathf.Clamp01(finishProximity));
            float blocks = 0.80f + 0.20f * Mathf.Sin(degAngle * Mathf.Deg2Rad * 6f);
            return height * view * blocks * Mathf.Lerp(0.85f, 1.15f, Mathf.Clamp01(grain));
        }

        /// <summary>
        /// Places spectators on the actual rows of the seating bowl.
        ///
        /// Two things used to be wrong here. The crowd was laid out on a circle
        /// while the stands follow the track's oval, so down the straights the
        /// spectators sat far behind the stand and round the bends they sat in
        /// front of it. And the tier scaling multiplied the INNER radius, which for
        /// anything below a top-tier venue pulled the front row in to 38 m — inside
        /// the running track. A smaller stadium has fewer rows, not a bowl that
        /// overlaps the lanes.
        /// </summary>
        private void GenerateSeats()
        {
            var spec = bowlSpec ?? RunCyra.Track.StadiumBowlSpec.ForTier(stadiumTier);
            int rows = Mathf.Max(1, spec.TotalRows);
            var rng = new System.Random(42);

            // Longer rows hold more people, so seats are shared out by row length
            // rather than split evenly — otherwise the back of the bowl is packed
            // and the front row is sparse.
            var rowLengths = new float[rows];
            float totalLength = 0f;
            for (int r = 0; r < rows; r++)
            {
                rowLengths[r] = RunCyra.Track.TrackGeometry.OffsetLoopLength(spec.RowRadius(r));
                totalLength += rowLengths[r];
            }

            // Which seats are taken, rather than how far apart to spread everyone.
            //
            // Sharing the crowd evenly over the bowl put a tier-1 meeting's 5 000
            // spectators one every metre and a half, in every row, the whole way
            // round — a third of a stadium's seats filled with nobody next to
            // anybody. Real stands fill from the good seats out: the home straight
            // before the bends, the lower rows before the top, and in blocks
            // rather than in a smooth gradient. So the lattice is the real 0.50 m
            // seat pitch, and the crowd takes the best places on it.
            var candidates = new List<SeatData>(Mathf.Max(totalSeats, 1024));
            var scores = new List<float>(candidates.Capacity);

            for (int r = 0; r < rows; r++)
            {
                float radius = spec.RowRadius(r) + spec.Tread * 0.35f;
                // The card's origin is at its feet, so it sits on the tread.
                float y = spec.RowHeight(r) + 0.02f;
                float loop = RunCyra.Track.TrackGeometry.OffsetLoopLength(radius);
                float rowPhase = (float)rng.NextDouble() * Mathf.PI * 2f;

                int places = Mathf.Max(1, Mathf.FloorToInt(loop / SeatPitch));
                float rowFraction = rows <= 1 ? 0f : r / (float)(rows - 1);

                for (int sIdx = 0; sIdx < places; sIdx++)
                {
                    float along = loop * sIdx / places;
                    RunCyra.Track.TrackGeometry.SampleOffset(radius, along, out var seatPoint, out _);

                    // Angle around the bowl, used for waves and zone chants: taken
                    // from the fraction of the loop travelled so it still sweeps
                    // evenly on an oval.
                    float degAngle = 360f * sIdx / places;
                    float angleDiff = Mathf.DeltaAngle(degAngle, FINISH_LINE_ANGLE);
                    float finishProx = 1f - Mathf.Clamp01(Mathf.Abs(angleDiff) / FINISH_HEAT_WIDTH);

                    float rand = (float)rng.NextDouble();
                    int tintIdx = rand < homeRatio ? 0 : rand < homeRatio + awayRatio ? 1 : 2;

                    candidates.Add(new SeatData
                    {
                        worldPos = new Vector3(
                            seatPoint.x - RunCyra.Track.TrackGeometry.WorldOriginX + transform.position.x,
                            transform.position.y + y,
                            seatPoint.z - RunCyra.Track.TrackGeometry.WorldOriginZ + transform.position.z),
                        rowPhase = rowPhase + Mathf.Deg2Rad * degAngle,
                        tintIdx = tintIdx,
                        atlasIdx = rng.Next(0, atlasFrames),
                        finishProximity = finishProx,
                        sectorAngle = degAngle,
                    });
                    scores.Add(SeatDesirability(rowFraction, finishProx, degAngle,
                                                (float)rng.NextDouble()));
                }
            }

            // Best seats first, then take as many as the crowd has people.
            var order = new int[candidates.Count];
            for (int i = 0; i < order.Length; i++) order[i] = i;
            var byScore = scores;
            System.Array.Sort(order, (a, b) => byScore[b].CompareTo(byScore[a]));

            int taken = Mathf.Min(totalSeats, candidates.Count);
            _seats = new SeatData[Mathf.Max(taken, 1)];
            for (int i = 0; i < taken; i++) _seats[i] = candidates[order[i]];
            totalSeats = _seats.Length;
        }

        // ── Batch building ─────────────────────────────────────────────────────
        private void BuildBatches(int count = -1)
        {
            int n         = count < 0 ? totalSeats : Mathf.Min(count, totalSeats);
            int numBatches= Mathf.CeilToInt((float)n / BATCH_SIZE);

            _batches = new Matrix4x4[numBatches][];
            _mpbs    = new MaterialPropertyBlock[numBatches];

            for (int b = 0; b < numBatches; b++)
            {
                int start = b * BATCH_SIZE;
                int end   = Mathf.Min(start + BATCH_SIZE, n);
                int sz    = end - start;

                _batches[b] = new Matrix4x4[sz];
                _mpbs[b]    = new MaterialPropertyBlock();

                var tintArr        = new float[sz];
                var atlasArr       = new float[sz];
                var phaseArr       = new float[sz];
                var heatArr        = new float[sz];
                var sectorAngleArr = new float[sz];

                for (int i = 0; i < sz; i++)
                {
                    var seat        = _seats[start + i];
                    // A seated spectator is about 1.3 m from the tread to the top
                    // of their head, and roughly half a metre across the shoulders.
                    // 1.8 m is a standing adult, which left every head floating a
                    // row and a half above where the person is sitting.
                    _batches[b][i]  = Matrix4x4.TRS(seat.worldPos, Quaternion.identity, new Vector3(0.52f, 1.32f, 1f));
                    tintArr[i]      = seat.tintIdx;
                    atlasArr[i]     = seat.atlasIdx;
                    phaseArr[i]     = seat.rowPhase;
                    heatArr[i]      = seat.finishProximity;
                    sectorAngleArr[i] = seat.sectorAngle;
                }

                _mpbs[b].SetFloatArray("_TintIndex",    tintArr);
                _mpbs[b].SetFloatArray("_AtlasIndex",   atlasArr);
                _mpbs[b].SetFloatArray("_RowPhase",     phaseArr);
                _mpbs[b].SetFloatArray("_FinishHeat",   heatArr);
                _mpbs[b].SetFloatArray("_SectorAngle",  sectorAngleArr);
            }
        }

        // ── Per-frame MPB / draw ───────────────────────────────────────────────
        private void UpdateMPBs()
        {
            if (_mpbs == null) return;

            // Compute chant zone params for shader
            float chantActive    = _chantAngle >= 0f ? 1f : 0f;
            float favouriteBoost = _playerIsFavourite
                ? Mathf.Abs(Mathf.Sin(_favouriteGlowPhase)) * 0.35f : 0f;

            for (int b = 0; b < _mpbs.Length; b++)
            {
                _mpbs[b].SetFloat("_CheerPhase",        _cheerPhase);
                _mpbs[b].SetFloat("_OvertakeBurst",     _overtakeBurstIntensity);
                _mpbs[b].SetFloat("_FavouriteGlow",     favouriteBoost);
                _mpbs[b].SetFloat("_ChantActive",       chantActive);
                _mpbs[b].SetFloat("_ChantAngle",        _chantAngle >= 0f ? _chantAngle : 0f);
                _mpbs[b].SetFloat("_ChantWidth",        _chantWidth);
                _mpbs[b].SetFloat("_ChantIntensity",    _chantIntensity);
                if (_waveAngle >= 0f)
                    _mpbs[b].SetFloat("_WaveAngle",     _waveAngle);
            }
        }

        private void DrawBatches()
        {
            if (_batches == null || crowdMaterial == null || cardMesh == null) return;
            for (int b = 0; b < _batches.Length; b++)
            {
                if (_batches[b] == null || _batches[b].Length == 0) continue;
                Graphics.DrawMeshInstanced(cardMesh, 0, crowdMaterial, _batches[b],
                    _batches[b].Length, _mpbs[b], ShadowCastingMode.Off, false);
            }
        }

        // ── Helpers ────────────────────────────────────────────────────────────
        private static float GetCheerFreq(CheerLevel lvl) => lvl switch
        {
            CheerLevel.Idle    => 0.6f,
            CheerLevel.Engaged => 1.2f,
            CheerLevel.Cheer   => 2.5f,
            CheerLevel.Ovation => 3.5f,
            _                  => 1f,
        };

        private static float GetCheerAmp(CheerLevel lvl) => lvl switch
        {
            CheerLevel.Idle    => 0.04f,
            CheerLevel.Engaged => 0.10f,
            CheerLevel.Cheer   => 0.25f,
            CheerLevel.Ovation => 0.40f,
            _                  => 0.10f,
        };

        private static Mesh CreateCardMesh()
        {
            var mesh   = new Mesh { name = "CrowdCard" };
            mesh.vertices  = new Vector3[] { new(-0.5f,0,0), new(0.5f,0,0), new(-0.5f,1,0), new(0.5f,1,0) };
            mesh.uv        = new Vector2[] { new(0,0), new(1,0), new(0,1), new(1,1) };
            mesh.triangles = new int[]     { 0,2,1, 1,2,3 };
            mesh.RecalculateNormals();
            mesh.UploadMeshData(true);
            return mesh;
        }
    }
}
