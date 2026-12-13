using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using RunCyra.Track;

namespace RunCyra.Editor
{
    /// <summary>
    /// Renders and measures the stadium interior so changes to it can be checked
    /// rather than assumed. Run headlessly with:
    ///
    ///   Unity -batchmode -projectPath unity \
    ///         -executeMethod RunCyra.Editor.TrackVisualProbe.Capture
    ///
    /// (no -nographics: the render requests need a graphics device).
    ///
    /// It writes both pictures and numbers. The numbers are the part that can
    /// fail honestly — a screenshot of a track with the lanes 4 cm out looks fine.
    /// </summary>
    public static class TrackVisualProbe
    {
        private const string OutputDir = "Assets/Screenshots/Track";
        private const int Width = 1280;
        private const int Height = 720;

        [MenuItem("RunCyra/Probe Track Interior")]
        public static void Capture()
        {
            Directory.CreateDirectory(OutputDir);
            // This probe mutates whatever it opens, but never saves: batchmode
            // discards an unsaved scene rather than writing it back. Checked by
            // grepping StadiumScene.unity for the runtime objects it builds — none
            // of them are in the asset.
            EditorSceneManager.OpenScene("Assets/Scenes/StadiumScene.unity", OpenSceneMode.Single);

            var rootGo = GameObject.Find("StadiumRoot");
            if (rootGo == null)
            {
                Debug.LogError("[TrackProbe] StadiumRoot not found — the scene is not bootstrapped.");
                return;
            }
            var root = rootGo.transform;
            WorldRuntimeEnhancer.EnhanceStadium(root, "100m");

            // Use the runner exactly as the scene ships it — including its Y, which
            // is the number under test. Only slide it down the straight so it is in
            // frame.
            // The wardrobe is chosen before the rig is built; ApplyAthleteAppearance
            // afterwards only recolours what is already attached.
            var athleteState = new WorldGameState
            {
                runnerGender = "male",
                runnerBodyType = "sprinter",
                runnerHairStyle = "short",
                runnerSkinToneIndex = 2,
                runnerKitColorValue = unchecked((int)0xFF0EB8D8),
                runnerBibNumber = 4,
                runnerHeightScale = 1f,
            };
            RunCyra.Athlete.AthleteRigBuilder.ApplyStateAppearance(athleteState);
            // Reuse the scene's own Runner. EnsureRunner(root, null) always builds
            // a NEW one, so asking for it here left a second athlete standing in
            // the blocks next to the one being posed — a probe artefact that looks
            // exactly like a stray decoration figure.
            var existing = RunCyra.Athlete.AthleteRigBuilder.FindDeep(root, "Runner");
            var runner = WorldRuntimeEnhancer.EnsureRunner(root, existing);
            // Bind the skinned body to the driver rig while the athlete is still at
            // rest. A rig that was saved into the scene deserialises unbound, and
            // Bind captures rest offsets from whatever pose it finds — so this has
            // to happen before anything poses the athlete.
            foreach (var r in runner.GetComponentsInChildren<RunCyra.Athlete.SkinnedBodyRetargeter>(true))
            {
                if (!r.EnsureBound())
                {
                    Debug.LogWarning($"[TrackProbe] retargeter on '{r.name}' could not bind");
                }
            }
            WorldRuntimeEnhancer.ApplyAthleteAppearance(runner, athleteState);
            RunCyra.Athlete.AthleteRigBuilder.SeatOnGround(runner, 0.072f);
            var authoredY = runner.localPosition.y;
            var standAt = TrackGeometry.Position(4, -40f, true);
            runner.localPosition = new Vector3(standAt.x, authoredY, standAt.z);
            SettleGait(runner);

            SpawnCrowd(root);
            ListFiguresNearTheStart(root, runner);
            foreach (var name in new[] { "BaselineMaleAthlete", "BaselineFemaleAthlete" })
            {
                var display = RunCyra.Athlete.AthleteRigBuilder.FindDeep(root, name);
                Debug.Log(display == null
                    ? $"[TrackProbe] DISPLAY {name}: absent"
                    : $"[TrackProbe] DISPLAY {name} at ({display.position.x:0.0},{display.position.z:0.0}), " +
                      $"{TrackGeometry.DistanceFromSpine(display.position):0.0} m from the spine " +
                      $"(kerb {TrackGeometry.KerbRadius:0.0})");
            }
            MeasureTrack(root);
            MeasureAthleteGround(runner);
            MeasureBodyLean(runner);
            MeasureArmCarriage(runner, 11.2f);
            MeasureArmCarriage(runner, 6.0f);
            MeasureGroundContactAndBounce(runner);
            MeasureCounterRotation(runner, 11.2f);
            MeasureCounterRotation(runner, 5.0f);
            MeasureBowl(root);
            MeasureCrowd();
            MeasureImportedStadium(root);
            ListLargeRenderers();
            ListTrackMaterials(root);

            var centre = new Vector3(TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ);

            // Straight down over the whole oval: the one shot where a wrong track
            // shape is impossible to hide.
            Shot("track_aerial", centre + Vector3.up * 210f, centre, 60f);

            // Trackside at the finish, looking back down the home straight.
            TrackGeometry.SampleRunningLine(4, 0f, true, out var finish, out var finishFwd);
            Shot("track_finish", finish - finishFwd * 26f + Vector3.up * 4.5f
                                       - Vector3.Cross(Vector3.up, finishFwd) * 9f,
                 finish + Vector3.up * 1.0f, 42f);

            // Behind the blocks on the 100 m start, down the lanes.
            TrackGeometry.SampleRunningLine(4, -100f, true, out var start, out var startFwd);
            Shot("track_start_100m", start - startFwd * 12f + Vector3.up * 3.2f,
                 start + startFwd * 40f + Vector3.up * 1.0f, 46f);

            // Apex of the first bend: proves the curve, kerb and stands wrap.
            TrackGeometry.SampleOval(4, TrackGeometry.BendArc(4) * 0.5f, out var bend, out var bendFwd);
            Shot("track_bend", bend - bendFwd * 30f + Vector3.up * 9f,
                 bend + Vector3.up * 1.0f, 48f);

            // Spectator's eye from the back of the home stand.
            var standEye = new Vector3(centre.x + 74f, 26f, centre.z + 12f);
            Shot("track_from_stand", standEye, centre + Vector3.up * 2f, 50f);

            // The athlete at sprint, from trackside — the view that shows whether
            // the shoes meet the track and the stride reads as running.
            var athleteAt = runner.position;
            // Shoot from the infield side. The outfield side of lane 8 is where the
            // LED hoardings stand, and a camera 6.5 m out there ends up inside one —
            // which put a black slab across the athlete in every shot and looked
            // convincingly like a broken garment.
            var infieldSide = -Vector3.Cross(Vector3.up, Vector3.forward);
            Shot("athlete_trackside", athleteAt + infieldSide * 7f + Vector3.up * 1.35f,
                 athleteAt + Vector3.up * 1.0f, 36f);
            Shot("athlete_feet", athleteAt + infieldSide * 3.4f + Vector3.up * 0.45f
                                           - Vector3.forward * 1.2f,
                 athleteAt + Vector3.up * 0.20f, 28f);

            // Hurdle flights, at the certified spacings, standing square to the
            // running direction. The 400 m hurdles are the ones worth looking at:
            // they run round the bend, where a barrier placed along world +Z
            // instead of along the lane would be visibly skewed.
            var hurdles110 = PreviewHurdles(root, "110m Hurdles");
            TrackGeometry.SampleRunningLine(4, -96f, true, out var h1, out var h1f);
            Shot("hurdles_110_straight", h1 - h1f * 14f + Vector3.up * 2.6f
                                            - Vector3.Cross(Vector3.up, h1f) * 5f,
                 h1 + h1f * 25f + Vector3.up * 0.9f, 40f);
            Object.DestroyImmediate(hurdles110);

            var hurdles400 = PreviewHurdles(root, "400m Hurdles");
            TrackGeometry.SampleOval(4, TrackGeometry.BendArc(4) * 0.45f, out var h4, out var h4f);
            Shot("hurdles_400_bend", h4 - h4f * 22f + Vector3.up * 5.5f,
                 h4 + h4f * 18f + Vector3.up * 0.9f, 44f);
            Object.DestroyImmediate(hurdles400);

            // The 4×100 m take-over zones, on the bend where the first exchange is.
            var relay = PreviewRelayZones(root);
            TrackGeometry.SampleOval(4, TrackGeometry.LapLength(4) - 300f, out var r1, out var r1f);
            Shot("relay_exchange_zone", r1 - r1f * 24f + Vector3.up * 6f,
                 r1 + r1f * 16f + Vector3.up * 0.6f, 44f);
            Object.DestroyImmediate(relay);

            RenderAnimationSheet(root, runner);

            // Kerb close-up: lane 1's inside edge, where paint errors show first.
            TrackGeometry.SampleOval(1, TrackGeometry.BendArc(1) * 0.25f, out var kerbAt, out var kerbFwd);
            Shot("track_kerb_detail", kerbAt - kerbFwd * 6f + Vector3.up * 2.0f
                                            - Vector3.Cross(Vector3.up, kerbFwd) * 2.5f,
                 kerbAt + Vector3.up * 0.1f, 34f);

            AssetDatabase.Refresh();
            Debug.Log($"[TrackProbe] wrote shots to {OutputDir}");
        }

        /// <summary>
        /// Builds the GPU crowd the way StadiumRaceController does at runtime, so
        /// the shots show whether the spectators are sitting on the terraces.
        /// </summary>
        private static void SpawnCrowd(Transform root)
        {
            var go = new GameObject("CrowdSimulator");
            go.transform.position = new Vector3(
                TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ);
            // Same tier the terraces were built for. Building the crowd for a
            // different one leaves spectators floating above the back of the stand.
            var state = WorldGameStateStore.Load();
            int tier = Mathf.Clamp(state != null ? state.stadiumTier : 3, 1, 5);
            var crowd = go.AddComponent<RunCyra.Stadium.CrowdSimulator>();
            crowd.stadiumTier = tier;
            crowd.bowlSpec = StadiumBowlSpec.ForTier(tier);
            crowd.BuildAndRenderForCapture();
            // OnEnable does not run in edit mode, so hook the camera callback by
            // hand — the same path the game uses at runtime.
            crowd.HookCameraRenderingForCapture();
        }

        /// <summary>
        /// The poses the athlete actually strikes during a race, each shot from
        /// trackside: in the blocks at "set", driving out, at speed on the home
        /// straight, leaning through a bend, clearing a hurdle, and dipping for
        /// the line. Race animation is the one part of this that a number cannot
        /// judge — a foot can be measurably on the ground and the pose still be
        /// wrong.
        /// </summary>
        private static void RenderAnimationSheet(Transform root, Transform runner)
        {
            var apa = runner.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
            if (apa == null) { Debug.LogWarning("[TrackProbe] no gait engine to pose"); return; }
            var plant = apa.GetComponent<RunCyra.Athlete.AthleteFootPlantIK>();

            // In the blocks, at "set": on the sprint start line, in lane 4.
            PoseAt(runner, apa, plant, lane: 4, s: -100f, straight: true, speed: 0f,
                   settle: 30, configure: a => { a.inBlocks = true; a.blockSetBlend = 1f; });
            SweepSetPositionAngles(apa, runner);
            Debug.Log($"[TrackProbe] BLOCKS plant={(plant == null ? "MISSING" : "present")} " +
                      $"correction={(plant == null ? float.NaN : plant.AppliedCorrection):0.000} " +
                      $"inBlocks={apa.inBlocks} setBlend={apa.blockSetBlend:0.00} " +
                      $"enabled={(plant == null ? false : plant.enableSolve)}");
            // Does moving the hip actually move the feet? If it does not, the
            // solver's pelvis half is a no-op and only its foot IK is working.
            if (plant != null && apa.hip != null)
            {
                float before = plant.LowerSoleHeight;
                var h = apa.hip.localPosition;
                apa.hip.localPosition = new Vector3(h.x, h.y + 0.10f, h.z);
                float after = plant.LowerSoleHeight;
                apa.hip.localPosition = h;
                Debug.Log($"[TrackProbe] HIP DRIVES FEET? lifting the hip 0.10 local moved the sole " +
                          $"by {(after - before) * 100f:0.0} cm; sole straight out of PoseAt was " +
                          $"{(before - 0.072f) * 100f:0.0} cm, hip local y {h.y:0.000}, " +
                          $"hip parent scale {apa.hip.parent.lossyScale.y:0.000}");
            }
            MeasureBlockPlacement(root, runner);
            SweepRearBlockLeg(apa, plant);
            MeasureSetPosition(apa, runner);
            ShotAtAthlete("anim_blocks_set", runner, 5.5f, 0.75f, 0.55f, 30f);

            // Driving out of the blocks.
            PoseAt(runner, apa, plant, lane: 4, s: -94f, straight: true, speed: 6.5f,
                   // The drive lean out of the blocks comes from blockClearanceFactor,
                   // not blockSetBlend: below 1 it blends a 42° launch lean back
                   // toward the gait's own. Setting the wrong one gave an ordinary
                   // upright stride and made the pose look broken when it was not.
                   settle: 40, configure: a => { a.inBlocks = false; a.blockClearanceFactor = 0.25f; },
                   forwardLeanDeg: 38f);   // the drive out of the blocks is nearly 40°
            ShotAtAthlete("anim_drive_phase", runner, 5.0f, 1.2f, 1.0f, 36f);

            // At full speed down the home straight.
            PoseAt(runner, apa, plant, lane: 4, s: -45f, straight: true, speed: 11.2f,
                   settle: 60, configure: a => { a.inBlocks = false; a.blockClearanceFactor = 1f; },
                   forwardLeanDeg: 9f);    // upright by max velocity
            ShotAtAthlete("anim_max_speed", runner, 6.0f, 1.3f, 1.0f, 34f);

            // Leaning through the bend — shot from behind, where a bank shows.
            RenderBendLean(runner, apa, plant);

            // Clearing a hurdle.
            PoseAt(runner, apa, plant, lane: 4, s: -96.28f, straight: true, speed: 9.2f,
                   settle: 40, configure: a =>
                   {
                       a.isHurdler = true;
                       a.isClearingHurdle = true;
                       a.hurdleClearancePhase = 0.45f;
                   }, forwardLeanDeg: 14f);
            ShotAtAthlete("anim_hurdle_clearance", runner, 5.0f, 1.3f, 1.1f, 32f);

            // Dipping for the line.
            PoseAt(runner, apa, plant, lane: 4, s: -0.5f, straight: true, speed: 10.8f,
                   settle: 40, configure: a =>
                   {
                       a.isHurdler = false;
                       a.isClearingHurdle = false;
                       a.finishLineDip = true;
                       a.SetFatigue(0.8f);
                   }, forwardLeanDeg: 22f);
            MeasureFinishDip(apa, runner);
            ShotAtAthlete("anim_finish_dip", runner, 5.0f, 1.3f, 1.0f, 34f);

            // Leave the athlete running normally for the remaining shots.
            PoseAt(runner, apa, plant, lane: 4, s: -40f, straight: true, speed: 10.5f,
                   settle: 40, configure: a => { a.finishLineDip = false; a.SetFatigue(0f); });
        }

        /// <summary>
        /// The finish dip, measured along the direction of running: the chest must
        /// be thrown FORWARD of the hips and the hands swept BACK behind them. Both
        /// are signed quantities that a still image reads ambiguously — a dip and a
        /// backward arch look similar from the side if you are not sure which way
        /// the athlete is travelling.
        /// </summary>
        private static void MeasureFinishDip(RunCyra.Athlete.AthleteProceduralAnimation apa, Transform runner)
        {
            var fwd = runner.forward;
            fwd.y = 0f;
            if (fwd.sqrMagnitude < 1e-5f) return;
            fwd.Normalize();

            float Along(Transform t)
            {
                if (t == null || apa.hip == null) return float.NaN;
                return Vector3.Dot(t.position - apa.hip.position, fwd);
            }

            float chest = Along(apa.chest);
            float hands = (Along(apa.handL) + Along(apa.handR)) * 0.5f;
            float head = Along(apa.head);

            Debug.Log($"[TrackProbe] FINISH DIP flag={apa.finishLineDip} speed={apa.speed:0.0} " +
                      $"armLX={(apa.upperArmL != null ? apa.upperArmL.localEulerAngles.x : float.NaN):0.0}");
            Debug.Log($"[TrackProbe] FINISH DIP  chest {chest:+0.00;-0.00} m of the hips, " +
                      $"head {head:+0.00;-0.00}, hands {hands:+0.00;-0.00} " +
                      $"(a dip wants chest and head POSITIVE, hands NEGATIVE)");

            // Does the visible body follow the dip, or only the driver rig?
            var rt = apa.GetComponentInChildren<RunCyra.Athlete.SkinnedBodyRetargeter>();
            if (rt != null && apa.hip != null)
            {
                float AlongBody(string logical)
                {
                    var b = rt.BoundBone(logical);
                    var hips = rt.BoundBone("Hips");
                    if (b == null || hips == null) return float.NaN;
                    return Vector3.Dot(b.position - hips.position, fwd);
                }
                Debug.Log($"[TrackProbe] FINISH DIP body: chest {AlongBody("Chest"):+0.00;-0.00} " +
                          $"head {AlongBody("Head"):+0.00;-0.00} " +
                          $"handL {AlongBody("LHand"):+0.00;-0.00} of its own hips");
            }

            // With the torso folded forward the arm's own frame has rotated with
            // it, so the angle that sweeps the hands behind the hips is not the one
            // that would do it standing up. Sweep rather than reason about signs.
            Debug.Log("[TrackProbe] SWEEP dip arm X → hand offset along the running direction");
            var saveL = apa.upperArmL != null ? apa.upperArmL.localEulerAngles : Vector3.zero;
            var saveR = apa.upperArmR != null ? apa.upperArmR.localEulerAngles : Vector3.zero;
            foreach (float angle in new[] { -140f, -110f, -75f, -40f, 0f, 40f, 75f, 110f, 140f })
            {
                if (apa.upperArmL) apa.upperArmL.localEulerAngles = new Vector3(angle, 0f, 15f);
                if (apa.upperArmR) apa.upperArmR.localEulerAngles = new Vector3(angle, 0f, -15f);
                float h = (Along(apa.handL) + Along(apa.handR)) * 0.5f;
                float lift = apa.handL != null && apa.hip != null
                    ? apa.handL.position.y - apa.hip.position.y : float.NaN;
                Debug.Log($"[TrackProbe]   dipArmX={angle,6:0}  hands {h:+0.00;-0.00} m along, " +
                          $"{lift:+0.00;-0.00} m above the hips");
            }
            if (apa.upperArmL) apa.upperArmL.localEulerAngles = saveL;
            if (apa.upperArmR) apa.upperArmR.localEulerAngles = saveR;
        }

        /// <summary>
        /// Sweeps the two joint angles the set position hinges on and reports what
        /// each does in world space.
        ///
        /// The rig's euler conventions are not guessable — the same sign means
        /// opposite things depending on how the parent chain is already rotated —
        /// and reading a joint angle back tells you nothing near a gimbal pole. One
        /// sweep costs a single editor run and settles it; guessing costs several
        /// and can settle on a value that is wrong for a reason you never see.
        /// </summary>
        private static void SweepSetPositionAngles(RunCyra.Athlete.AthleteProceduralAnimation apa,
                                                   Transform runner)
        {
            const float ground = 0.072f;
            var update = typeof(RunCyra.Athlete.AthleteProceduralAnimation)
                .GetMethod("Update", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);

            Debug.Log("[TrackProbe] SWEEP upperArm X → hand height above track");
            foreach (float angle in new[] { -150f, -120f, -90f, -66f, -30f, 0f, 30f, 60f, 90f, 120f, 150f })
            {
                update?.Invoke(apa, null);
                if (apa.upperArmL) apa.upperArmL.localEulerAngles = new Vector3(angle, 0f, 7f);
                if (apa.upperArmR) apa.upperArmR.localEulerAngles = new Vector3(angle, 0f, -7f);
                float hand = apa.handL != null ? apa.handL.position.y - ground : float.NaN;
                float shoulder = apa.chest != null ? apa.chest.position.y - ground : float.NaN;
                Debug.Log($"[TrackProbe]   upperArmX={angle,6:0}  hand={hand:0.00} m  (shoulder {shoulder:0.00})");
            }

            Debug.Log("[TrackProbe] SWEEP torso X → spine pitch above horizontal");
            foreach (float angle in new[] { -140f, -120f, -100f, -90f, -74f, -50f, -20f, 0f })
            {
                update?.Invoke(apa, null);
                if (apa.torso) apa.torso.localEulerAngles = new Vector3(angle, 0f, 0f);
                float pitch = float.NaN;
                if (apa.torso != null && apa.chest != null)
                {
                    var spine = (apa.chest.position - apa.torso.position).normalized;
                    pitch = Mathf.Asin(Mathf.Clamp(spine.y, -1f, 1f)) * Mathf.Rad2Deg;
                }
                float shoulder = apa.chest != null ? apa.chest.position.y - ground : float.NaN;
                Debug.Log($"[TrackProbe]   torsoX={angle,6:0}  spine={pitch,6:0}°  shoulder={shoulder:0.00} m");
            }

            // With the torso where a set position wants it, how low can the arm
            // chain actually put the hand? The first sweep ran against the old
            // torso angle, so its numbers are 0.16 m too high.
            Debug.Log("[TrackProbe] SWEEP arm reach with the torso at -105 (set position)");
            foreach (float armAngle in new[] { 40f, 55f, 70f, 85f, 100f })
            {
                foreach (float elbow in new[] { 0f, -20f })
                {
                    update?.Invoke(apa, null);
                    if (apa.torso) apa.torso.localEulerAngles = new Vector3(-105f, 0f, 0f);
                    if (apa.upperArmL) apa.upperArmL.localEulerAngles = new Vector3(armAngle, 0f, 0f);
                    if (apa.foreArmL) apa.foreArmL.localEulerAngles = new Vector3(elbow, 0f, 0f);
                    float hand = apa.handL != null ? apa.handL.position.y - ground : float.NaN;
                    float shoulder = apa.chest != null ? apa.chest.position.y - ground : float.NaN;
                    Debug.Log($"[TrackProbe]   arm={armAngle,4:0} elbow={elbow,4:0}  " +
                              $"hand={hand:0.00}  shoulder={shoulder:0.00}  drop={shoulder - hand:0.00}");
                }
            }

            update?.Invoke(apa, null);   // restore the authored pose
        }

        /// <summary>
        /// The set position, against the numbers a sprint start actually has:
        /// hands on the track, hips above shoulders, torso close to horizontal,
        /// front knee near a right angle and the rear leg more open.
        ///
        /// Every one of those is a world-space measurement rather than a joint
        /// angle, because joint angles on this rig read back through gimbal poles
        /// and lie about what the body is doing.
        /// </summary>
        /// <summary>
        /// Sweeps the rear leg of the set position and reports where its sole ends
        /// up, because the pose puts it through the track.
        ///
        /// In the blocks both feet are on pedals that stand proud of the tartan —
        /// the rear one about 0.25 m up. Measured, the rear sole sits 16 cm BELOW
        /// the surface, which is the leg hanging straight down instead of folded
        /// back onto its pedal. The knee angle is inside its target band while
        /// this is true, which is why the band alone never caught it.
        /// </summary>
        /// <summary>
        /// Checks each set of starting blocks against the lane it is named for.
        ///
        /// Across the lane, not around the track: the sprint start sits on the
        /// home straight prolonged past the bend tangent, so it is outside the
        /// oval's capsule and DistanceFromSpine there measures a radius through
        /// the bend centre rather than an offset from the kerb. Read that way,
        /// correctly placed lane-1 blocks report as lane 3.76 and lane 8's as
        /// off the track — an athlete standing exactly where they belong,
        /// measured into someone else's lane.
        /// </summary>
        private static void MeasureBlockPlacement(Transform root, Transform runner)
        {
            int found = 0, wrong = 0;
            foreach (var t in root.GetComponentsInChildren<Transform>(true))
            {
                if (!t.name.Contains("StartBlock") && !t.name.Contains("CustomStartBlock")) continue;
                if (t.name.Contains("Left") || t.name.Contains("Right")) continue;
                found++;

                int lane = 0;
                for (int n = 1; n <= TrackGeometry.LaneCount; n++)
                {
                    if (t.name.EndsWith("Lane" + n)) { lane = n; break; }
                }
                if (lane == 0) continue;

                TrackGeometry.SampleRunningLine(lane, -100f, true, out var want, out _);
                float across = t.position.x - want.x;
                if (Mathf.Abs(across) > 0.15f)
                {
                    wrong++;
                    Debug.Log($"[TrackProbe]   block lane {lane} is {across:0.00} m across from " +
                              $"its lane (x {t.position.x:0.00}, lane centre {want.x:0.00})");
                }
            }

            TrackGeometry.SampleRunningLine(4, -100f, true, out var lane4, out _);
            Debug.Log($"[TrackProbe] BLOCK PLACEMENT {found} sets, {wrong} out of their lane; " +
                      $"athlete x {runner.position.x:0.00} against lane 4 at {lane4.x:0.00}, " +
                      $"z {runner.position.z:0.00} against the start line at {lane4.z:0.00}");
        }

        private static void SweepRearBlockLeg(RunCyra.Athlete.AthleteProceduralAnimation apa,
                                              RunCyra.Athlete.AthleteFootPlantIK plant)
        {
            if (apa == null || plant == null || apa.thighR == null || apa.shinR == null) return;

            // Both ends of the blend first: "on your marks" is a different pose
            // with the rear knee on the track, and it has its own feet to keep
            // out of the tartan.
            var applyPose = typeof(RunCyra.Athlete.AthleteProceduralAnimation)
                .GetMethod("_ApplyBlocksPose", System.Reflection.BindingFlags.Instance
                                             | System.Reflection.BindingFlags.NonPublic);
            float blend0 = apa.blockSetBlend;
            foreach (float t in new[] { 0f, 1f })
            {
                apa.blockSetBlend = t;
                applyPose?.Invoke(apa, null);
                float soleL = RunCyra.Athlete.AthleteFootPlantIK.SoleHeightOf(apa.footL, apa.toeL);
                float soleR = RunCyra.Athlete.AthleteFootPlantIK.SoleHeightOf(apa.footR, apa.toeR);
                Debug.Log($"[TrackProbe] BLOCKS at blend {t:0}: front sole " +
                          $"{(soleL - 0.072f) * 100f:0.0} cm, rear sole {(soleR - 0.072f) * 100f:0.0} cm " +
                          $"(pedals stand about 18 and 25 cm proud of the track)");
            }
            apa.blockSetBlend = blend0;
            applyPose?.Invoke(apa, null);

            // Sweep each leg at both ends of the blend. The hip sits lower on the
            // marks than in set, so a thigh angle that puts the foot on its pedal
            // in one pose does not in the other; and on the marks the rear KNEE is
            // what rests on the track, so its height is swept too.
            foreach (float t in new[] { 0f, 1f })
            {
                apa.blockSetBlend = t;
                applyPose?.Invoke(apa, null);
                var keepThighL = apa.thighL.localEulerAngles;
                var keepShinL  = apa.shinL.localEulerAngles;
                var keepThighR = apa.thighR.localEulerAngles;
                var keepShinR  = apa.shinR.localEulerAngles;

                Debug.Log($"[TrackProbe] SWEEP at blend {t:0} — front leg (target sole 18 cm, knee 85-100)");
                foreach (float thighX in new[] { 76f, 86f, 96f, 106f })
                {
                    apa.thighL.localEulerAngles = new Vector3(thighX, 0f, 0f);
                    apa.shinL.localEulerAngles  = keepShinL;
                    float sole = RunCyra.Athlete.AthleteFootPlantIK.SoleHeightOf(apa.footL, apa.toeL);
                    float knee = 180f - Vector3.Angle(apa.shinL.position - apa.thighL.position,
                                                      apa.footL.position - apa.shinL.position);
                    Debug.Log($"[TrackProbe]   blend {t:0} frontL thigh {thighX,4:0} -> " +
                              $"sole {(sole - 0.072f) * 100f,6:0.0} cm, knee {knee,3:0}°, " +
                              $"kneeY {(apa.shinL.position.y - 0.072f) * 100f,5:0.0} cm");
                }
                apa.thighL.localEulerAngles = keepThighL;

                Debug.Log($"[TrackProbe] SWEEP at blend {t:0} — rear leg (target sole 25 cm; on the marks the knee is down)");
                foreach (float thighX in new[] { 26f, 46f, 66f, 76f, 90f, 100f })
                {
                    apa.thighR.localEulerAngles = new Vector3(thighX, 0f, 0f);
                    apa.shinR.localEulerAngles  = keepShinR;
                    float sole = RunCyra.Athlete.AthleteFootPlantIK.SoleHeightOf(apa.footR, apa.toeR);
                    float knee = 180f - Vector3.Angle(apa.shinR.position - apa.thighR.position,
                                                      apa.footR.position - apa.shinR.position);
                    Debug.Log($"[TrackProbe]   blend {t:0} rearR  thigh {thighX,4:0} -> " +
                              $"sole {(sole - 0.072f) * 100f,6:0.0} cm, knee {knee,3:0}°, " +
                              $"kneeY {(apa.shinR.position.y - 0.072f) * 100f,5:0.0} cm");
                }
                apa.thighR.localEulerAngles = keepThighR;
            }
            apa.blockSetBlend = blend0;
            applyPose?.Invoke(apa, null);

            // "On your marks" is a four-point crouch: the rear KNEE rests on the
            // track and the rear foot is up on its pedal. With the hip where the
            // pose puts it the knee cannot reach the track at all — a 0.45 m thigh
            // from a hip at 0.51 m leaves the knee ten centimetres up even hanging
            // straight down — so the hip has to come down with it.
            {
                apa.blockSetBlend = 0f;
                applyPose?.Invoke(apa, null);
                var keepHip = apa.hip.localPosition;
                Debug.Log("[TrackProbe] SWEEP marks crouch — hipY / thighR / shinR -> knee on the track, foot on the pedal");
                foreach (float hipY in new[] { -0.66f, -0.78f, -0.90f })
                {
                    foreach (float thighX in new[] { 20f, 35f, 50f })
                    {
                        foreach (float shinX in new[] { -60f, -90f, -120f })
                        {
                            apa.hip.localPosition = new Vector3(keepHip.x, hipY, keepHip.z);
                            apa.thighR.localEulerAngles = new Vector3(thighX, 0f, 0f);
                            apa.shinR.localEulerAngles  = new Vector3(shinX, 0f, 0f);
                            float sole  = RunCyra.Athlete.AthleteFootPlantIK.SoleHeightOf(apa.footR, apa.toeR);
                            float soleL = RunCyra.Athlete.AthleteFootPlantIK.SoleHeightOf(apa.footL, apa.toeL);
                            float kneeY = apa.shinR.position.y - 0.072f;
                            float knee  = 180f - Vector3.Angle(apa.shinR.position - apa.thighR.position,
                                                               apa.footR.position - apa.shinR.position);
                            Debug.Log($"[TrackProbe]   marks hip {hipY,5:0.00} thigh {thighX,3:0} shin {shinX,5:0}" +
                                      $" -> kneeY {kneeY * 100f,5:0.0} cm, rear sole {(sole - 0.072f) * 100f,6:0.0} cm," +
                                      $" knee {knee,3:0}°, front sole {(soleL - 0.072f) * 100f,6:0.0} cm");
                        }
                    }
                }
                apa.hip.localPosition = keepHip;
                apa.blockSetBlend = blend0;
                applyPose?.Invoke(apa, null);
            }
        }

        private static void MeasureSetPosition(RunCyra.Athlete.AthleteProceduralAnimation apa, Transform runner)
        {
            const float ground = 0.072f;
            float Above(Transform t) => t == null ? float.NaN : t.position.y - ground;

            float torsoPitch = float.NaN;
            if (apa.torso != null && apa.chest != null)
            {
                var spine = (apa.chest.position - apa.torso.position).normalized;
                torsoPitch = Mathf.Asin(Mathf.Clamp(spine.y, -1f, 1f)) * Mathf.Rad2Deg;
            }

            float Knee(Transform thigh, Transform shin, Transform foot)
            {
                if (thigh == null || shin == null || foot == null) return float.NaN;
                return Vector3.Angle(thigh.position - shin.position, foot.position - shin.position);
            }

            // The driver rig and the body the player sees are different skeletons.
            // Measuring only the driver cannot tell "the pose is wrong" from "the
            // pose is right and the body is not following it".
            var retargeter = apa.GetComponentInChildren<RunCyra.Athlete.SkinnedBodyRetargeter>();
            if (retargeter != null)
            {
                float BoundAbove(string logical)
                {
                    var b = retargeter.BoundBone(logical);
                    return b == null ? float.NaN : b.position.y - ground;
                }
                Debug.Log($"[TrackProbe] SET POSITION body: hips={BoundAbove("Hips"):0.00} " +
                          $"chest={BoundAbove("Chest"):0.00} handL={BoundAbove("LHand"):0.00} " +
                          $"footL={BoundAbove("LFoot"):0.00}  (driver values on the next line)");
            }

            Debug.Log($"[TrackProbe] SET FEET  footL={Above(apa.footL):0.00} toeL={Above(apa.toeL):0.00} " +
                      $"footR={Above(apa.footR):0.00} toeR={Above(apa.toeR):0.00} " +
                      $"(which one is through the track?)");
            Debug.Log($"[TrackProbe] SET POSITION" +
                      $"  hips={Above(apa.hip):0.00} m" +
                      $"  shoulders={Above(apa.chest):0.00} m" +
                      $"  handL={Above(apa.handL):0.00} handR={Above(apa.handR):0.00} m" +
                      $"  torso={torsoPitch:0}° above horizontal" +
                      $"  kneeL={Knee(apa.thighL, apa.shinL, apa.footL):0}°" +
                      $"  kneeR={Knee(apa.thighR, apa.shinR, apa.footR):0}°");
            // The spine slopes DOWN from the hips to the shoulders in a set
            // position, so its pitch is negative — the earlier "5-25°" here was my
            // own mis-statement of the target, not a property of the pose.
            Debug.Log("[TrackProbe] SET POSITION target: hips 0.60-0.75, shoulders below hips, " +
                      "hands 0.00-0.20, torso -25 to 0°, front knee 85-100°, rear knee 115-140°");
        }

        /// <summary>
        /// The bend lean, from behind and from the front. A bank is invisible from
        /// the side, which is where every other athlete shot is taken from.
        /// </summary>
        private static void RenderBendLean(Transform runner, RunCyra.Athlete.AthleteProceduralAnimation apa,
                                           RunCyra.Athlete.AthleteFootPlantIK plant)
        {
            int lane = 6;
            float s = TrackGeometry.BendArc(lane) * 0.5f;
            PoseAt(runner, apa, plant, lane, s, straight: false, speed: 10.2f, settle: 60,
                   configure: a => { a.inBlocks = false; });

            TrackGeometry.SampleRunningLine(lane, s, false, out var at, out var fwd);
            float lean = TrackGeometry.BendLeanAt(lane, s, false, 10.2f);
            Debug.Log($"[TrackProbe] BEND LEAN lane {lane} at 10.2 m/s: {lean:0.0}°");

            Shot("anim_bend_lean_behind", at - fwd * 7f + Vector3.up * 1.7f,
                 at + Vector3.up * 1.0f, 30f);
            Shot("anim_bend_lean_ahead", at + fwd * 7f + Vector3.up * 1.7f,
                 at + Vector3.up * 1.0f, 30f);
        }

        /// <summary>Puts the athlete on the track at a point, in a given state, and
        /// runs the gait far enough for the smoothed channels to settle.</summary>
        private static void PoseAt(Transform runner, RunCyra.Athlete.AthleteProceduralAnimation apa,
                                   RunCyra.Athlete.AthleteFootPlantIK plant,
                                   int lane, float s, bool straight, float speed, int settle,
                                   System.Action<RunCyra.Athlete.AthleteProceduralAnimation> configure,
                                   float forwardLeanDeg = 0f)
        {
            TrackGeometry.SampleRunningLine(lane, s, straight, out var p, out var fwd);
            runner.position = new Vector3(p.x, runner.position.y, p.z);
            // The forward body lean lives on the athlete's ROOT and is applied by
            // the race controller, not by the gait. Leaving it at zero here made
            // every running shot look upright and the drive phase look broken when
            // the pose system was doing its job.
            runner.rotation = TrackGeometry.RunningRotation(lane, s, straight, speed, forwardLeanDeg, 0f);

            configure?.Invoke(apa);
            apa.SetSpeed(speed);
            apa.fixedDeltaTimeOverride = 1f / 60f;

            var update = typeof(RunCyra.Athlete.AthleteProceduralAnimation)
                .GetMethod("Update", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
            for (int i = 0; i < settle; i++)
            {
                update?.Invoke(apa, null);
                plant?.Solve(1f / 60f);
            }

            // A sprinter is airborne for more than half of every step, so a frame
            // taken at random shows them in the air — true, but it says nothing
            // about whether the foot meets the track. Advance to the next contact
            // so the shot is of the part worth checking.
            if (plant != null && speed > 1f)
            {
                for (int i = 0; i < 60 && plant.IsAirborne; i++)
                {
                    update?.Invoke(apa, null);
                    plant.Solve(1f / 60f);
                }
            }
            var retargeter = apa.GetComponentInChildren<RunCyra.Athlete.SkinnedBodyRetargeter>();
            if (retargeter == null)
            {
                Debug.LogWarning("[TrackProbe] POSE no retargeter — the skinned body will not follow the rig");
            }
            else
            {
                retargeter.Apply();
                // Outside play mode there is no frame tick, so a SkinnedMeshRenderer
                // can draw the last pose it was skinned in even though its bones
                // have moved. Toggling it forces the skinning to be redone — without
                // this the probe shows the athlete's previous pose and every shot
                // quietly lies about what the animation is doing.
                foreach (var smr in runnerOf(retargeter).GetComponentsInChildren<SkinnedMeshRenderer>(true))
                {
                    if (!smr.enabled) continue;
                    smr.enabled = false;
                    smr.enabled = true;
                }
                if (retargeter.BoundPairCount == 0)
                {
                    Debug.LogWarning("[TrackProbe] POSE retargeter is bound to 0 bones — " +
                                     "the driver rig moves and the visible body does not");
                }
            }
        }

        private static Transform runnerOf(Component c) => c.transform.root;

        /// <summary>
        /// Frames the athlete from the infield side, and records where their shoes
        /// are. A near-level shot foreshortens the track badly enough that a
        /// floating athlete and a planted one look the same; the number does not.
        /// </summary>
        private static void ShotAtAthlete(string name, Transform runner, float side,
                                          float height, float lookHeight, float fov)
        {
            var plantIK = runner.GetComponentInChildren<RunCyra.Athlete.AthleteFootPlantIK>(true);
            if (plantIK != null)
            {
                Debug.Log($"[TrackProbe] {name}: lower sole {(plantIK.LowerSoleHeight - 0.072f) * 100f:0.0} cm " +
                          $"above the track, airborne={plantIK.IsAirborne}");
            }
            var fwd = runner.forward;
            fwd.y = 0f;
            if (fwd.sqrMagnitude < 1e-5f) fwd = Vector3.forward;
            fwd.Normalize();
            var infieldSide = -Vector3.Cross(Vector3.up, fwd);
            var at = runner.position;
            Shot(name, at + infieldSide * side + Vector3.up * height + fwd * 0.6f,
                 at + Vector3.up * lookHeight, fov);
        }

        /// <summary>
        /// Stands the flights of a hurdle race on the track from the certified
        /// layout, so the placement can be looked at rather than trusted. The
        /// race itself builds them from the same numbers.
        /// </summary>
        private static GameObject PreviewHurdles(Transform root, string eventName)
        {
            var group = new GameObject("HurdlePreview_" + eventName);
            group.transform.SetParent(root, false);
            if (!TrackGeometry.TryGetHurdleLayout(eventName, out var layout)) return group;

            bool straight = TrackGeometry.IsStraightEvent(layout.Distance);
            for (int i = 0; i < layout.Count; i++)
            {
                float toFinish = layout.Distance - layout.DistanceToHurdle(i);
                for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
                {
                    TrackGeometry.Sample(lane, -toFinish, straight, out var p, out var f);
                    var rot = Quaternion.LookRotation(f, Vector3.up);
                    var side = Vector3.Cross(Vector3.up, f);

                    Bar(group.transform, p + Vector3.up * layout.Height,
                        new Vector3(TrackGeometry.LaneWidth * 0.92f, 0.07f, 0.05f), rot, Color.white);
                    foreach (int s2 in new[] { -1, 1 })
                    {
                        Bar(group.transform,
                            p + side * (TrackGeometry.LaneWidth * 0.42f * s2) + Vector3.up * (layout.Height * 0.5f),
                            new Vector3(0.04f, layout.Height, 0.04f), rot, new Color(0.15f, 0.16f, 0.18f));
                    }
                }
            }
            return group;
        }

        /// <summary>The three 30 m take-over zones of a 4×100 m relay.</summary>
        private static GameObject PreviewRelayZones(Transform root)
        {
            var group = new GameObject("RelayZonePreview");
            group.transform.SetParent(root, false);
            foreach (float stage in TrackGeometry.Relay4x100Stages)
            {
                float toFinish = 400f - stage;
                foreach (float edge in new[] { toFinish - TrackGeometry.RelayZoneLength * 0.5f,
                                               toFinish + TrackGeometry.RelayZoneLength * 0.5f })
                {
                    for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
                    {
                        TrackGeometry.SampleOval(lane, -edge, out var p, out var f);
                        Bar(group.transform, p + Vector3.up * 0.35f,
                            new Vector3(TrackGeometry.LaneWidth * 0.9f, 0.7f, 0.03f),
                            Quaternion.LookRotation(f, Vector3.up),
                            new Color(0.95f, 0.78f, 0.15f));
                    }
                }
            }
            return group;
        }

        private static void Bar(Transform parent, Vector3 position, Vector3 size,
                                Quaternion rotation, Color colour)
        {
            var go = GameObject.CreatePrimitive(PrimitiveType.Cube);
            go.transform.SetParent(parent, false);
            go.transform.position = position;
            go.transform.rotation = rotation;
            go.transform.localScale = size;
            Object.DestroyImmediate(go.GetComponent<Collider>());
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.SetColor("_BaseColor", colour);
            go.GetComponent<MeshRenderer>().sharedMaterial = mat;
        }

        // ── Measurements ─────────────────────────────────────────────────────

        private static void MeasureTrack(Transform root)
        {
            // Lane boundaries where they cross the home straight, read off the
            // geometry that was actually built.
            var xs = new System.Collections.Generic.List<(string name, float x, float y)>();
            foreach (var mf in root.GetComponentsInChildren<MeshFilter>(true))
            {
                bool laneLine = mf.name.StartsWith("LaneLine_", System.StringComparison.Ordinal);
                if (!laneLine && mf.name != "KerbTop") continue;
                if (mf.sharedMesh == null) continue;

                // Only the home straight: a ring's vertices in this z band also
                // include the back straight 80 m away on the far side, and
                // averaging the two lands every line on the oval's centre.
                float sumX = 0f, sumY = 0f;
                int n = 0;
                foreach (var v in mf.sharedMesh.vertices)
                {
                    var w = mf.transform.TransformPoint(v);
                    if (w.z < 60f || w.z > 88f) continue;
                    if (w.x < -20f) continue;
                    sumX += w.x; sumY += w.y; n++;
                }
                if (n > 0) xs.Add((mf.name, sumX / n, sumY / n));
            }
            xs.Sort((a, b) => a.x.CompareTo(b.x));

            Debug.Log($"[TrackProbe] LANE BOUNDARIES ({xs.Count} found, expect 9)");
            for (int i = 0; i < xs.Count; i++)
            {
                string gap = i > 0 ? $"  gap={(xs[i].x - xs[i - 1].x):0.000} m" : "";
                Debug.Log($"[TrackProbe]   {xs[i].name,-12} x={xs[i].x,8:0.000}  y={xs[i].y:0.000}{gap}");
            }

            Debug.Log($"[TrackProbe] LAPS lane1={TrackGeometry.LapLength(1):0.00} " +
                      $"lane8={TrackGeometry.LapLength(8):0.00} " +
                      $"(official 400.00 / 453.66)");

            var finishRenderer = FindRenderer(root, "FinishLine");
            if (finishRenderer != null)
            {
                var b = finishRenderer.bounds;
                Debug.Log($"[TrackProbe] FINISH LINE centre z={b.center.z:0.000} " +
                          $"width={b.size.x:0.000} m (expect z=92.600 width=9.760)");
            }
            else
            {
                Debug.LogWarning("[TrackProbe] FINISH LINE renderer missing");
            }
        }

        /// <summary>
        /// Runs the gait for a few frames so the athlete is measured mid-stride
        /// rather than in the bind pose, and lets the skinned body retarget — the
        /// bind pose is not what the player ever sees.
        /// </summary>
        /// <summary>
        /// Measures how far forward the athlete is actually leaning, as the angle
        /// of the hip-to-head line from vertical.
        ///
        /// Forward lean is set in two places — the race controller tips the root,
        /// and the gait tips the trunk relative to it — and the two add. This
        /// prints the total, so the question of whether an athlete at maximum
        /// velocity is upright like a sprinter or bent like a cyclist is answered
        /// by a number rather than by eye. Real trunk inclination is 5-10 degrees
        /// at maximum velocity and 40-50 degrees clearing the blocks.
        /// </summary>
        private static void MeasureBodyLean(Transform runner)
        {
            var apa = runner.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
            if (apa == null || apa.hip == null || apa.head == null)
            {
                Debug.Log("[probe] body lean: no rig to measure");
                return;
            }

            var plant = apa.GetComponent<RunCyra.Athlete.AthleteFootPlantIK>();
            var flags = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
            var update = typeof(RunCyra.Athlete.AthleteProceduralAnimation).GetMethod("Update", flags);

            float Trunk()
            {
                var line = apa.head.position - apa.hip.position;
                return line.sqrMagnitude < 1e-6f ? 0f : Vector3.Angle(line, Vector3.up);
            }

            // Acceleration is what the lean is made of, so the phases are named by
            // it: the block push, the drive, and maximum velocity where there is
            // almost nothing left to accelerate with. Real trunk inclination is
            // 40-50 degrees clearing the blocks and 5-10 flat out.
            foreach (var (label, speed, accel, blocks) in new[]
            {
                ("block clearance", 4.0f,   9.0f, true),
                ("drive phase",     8.0f,   3.5f, false),
                ("maximum velocity", 11.2f, 0.1f, false),
                ("the line",        11.0f, -0.2f, false),
            })
            {
                float lean = TrackGeometry.ForwardLeanDegrees(accel);
                float rootLean = lean * (1f - TrackGeometry.TrunkForwardShare);

                // The body's share lives on the root and is applied by the race
                // controller, not by the gait. Leaving it off measures half the
                // athlete — and reads as a sprinter who never leans.
                TrackGeometry.SampleRunningLine(4, -50f, true, out var at, out _);
                runner.position = new Vector3(at.x, runner.position.y, at.z);
                runner.rotation = TrackGeometry.RunningRotation(4, -50f, true, speed, rootLean, 0f);

                apa.inBlocks = false;
                apa.finishLineDip = false;
                apa.curveLean = 0f;
                if (blocks)
                {
                    var field = typeof(RunCyra.Athlete.AthleteProceduralAnimation)
                        .GetField("blockClearanceFactor");
                    field?.SetValue(apa, 0.15f);
                }
                apa.forwardLeanOverrideDeg = lean * TrackGeometry.TrunkForwardShare;
                apa.SetSpeed(speed);
                apa.fixedDeltaTimeOverride = 1f / 60f;
                for (int i = 0; i < 60; i++)
                {
                    update?.Invoke(apa, null);
                    plant?.Solve(1f / 60f);
                }

                float total = Trunk();
                Debug.Log($"[probe] body lean at {label}: hip-to-head {total:0.0}° from " +
                          $"vertical (physics asks {lean:0.0}°: {rootLean:0.0}° at the root, " +
                          $"{lean - rootLean:0.0}° at the trunk)");
                Debug.Log($"[probe]   rig: runner pitch {runner.eulerAngles.x:0.0}°, " +
                          $"hip under runner {apa.hip.IsChildOf(runner)}, " +
                          $"hip {apa.hip.position.y:0.00} m, head {apa.head.position.y:0.00} m, " +
                          $"forward gap {(apa.head.position - apa.hip.position).z:0.000} m, " +
                          $"torso local x {apa.torso.localEulerAngles.x:0.0}°");
            }
        }

        /// <summary>
        /// Measures the arm carriage through a full stride: how far the upper arm
        /// swings in front of and behind the shoulder, how far it is held out from
        /// the body, and how bent the elbow is.
        ///
        /// A sprinter drives the arms in the sagittal plane — roughly 45 degrees
        /// forward to 45 back, elbows near a right angle, and almost no abduction.
        /// Arms held out to the side is what a photograph shows and a single frame
        /// cannot settle, because the cycle is four strides a second.
        /// </summary>
        private static void MeasureArmCarriage(Transform runner, float speed)
        {
            var apa = runner.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
            if (apa == null || apa.upperArmL == null || apa.torso == null) return;

            var flags = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
            var update = typeof(RunCyra.Athlete.AthleteProceduralAnimation).GetMethod("Update", flags);

            apa.inBlocks = false;
            apa.finishLineDip = false;
            apa.forwardLeanOverrideDeg = -1f;
            apa.SetSpeed(speed);
            apa.fixedDeltaTimeOverride = 1f / 60f;
            for (int i = 0; i < 60; i++) update?.Invoke(apa, null);

            float swingMin = 999f, swingMax = -999f, abductMax = 0f, elbowMin = 999f, elbowMax = -999f;
            for (int i = 0; i < 40; i++)
            {
                update?.Invoke(apa, null);

                // The upper arm's own direction, expressed in the torso's frame:
                // forward is +swing, out to the side is abduction.
                var armDir = (apa.foreArmL != null ? apa.foreArmL.position : apa.upperArmL.position)
                           - apa.upperArmL.position;
                if (armDir.sqrMagnitude < 1e-8f) continue;
                var local = apa.torso.InverseTransformDirection(armDir.normalized);

                // Swing is the angle in the sagittal plane; abduction is how far
                // the arm leaves that plane. Measuring abduction as atan2(x, -y)
                // instead reads the swing back as abduction once the arm is far
                // enough forward that -y is small — it reported 23 degrees of
                // splay on an arm that was 5 degrees out of the plane.
                float swing  = Mathf.Atan2(local.z, -local.y) * Mathf.Rad2Deg;
                float abduct = Mathf.Abs(Mathf.Asin(Mathf.Clamp(local.x, -1f, 1f)) * Mathf.Rad2Deg);
                swingMin = Mathf.Min(swingMin, swing);
                swingMax = Mathf.Max(swingMax, swing);
                abductMax = Mathf.Max(abductMax, abduct);

                if (apa.foreArmL != null && apa.handL != null)
                {
                    var upper = apa.foreArmL.position - apa.upperArmL.position;
                    var lower = apa.handL.position - apa.foreArmL.position;
                    if (upper.sqrMagnitude > 1e-8f && lower.sqrMagnitude > 1e-8f)
                    {
                        float elbow = 180f - Vector3.Angle(upper, lower);
                        elbowMin = Mathf.Min(elbowMin, elbow);
                        elbowMax = Mathf.Max(elbowMax, elbow);
                    }
                }
            }

            Debug.Log($"[probe] arm carriage at {speed:0.0} m/s: swings {swingMin:0}° to {swingMax:0}° " +
                      $"(real -45 to +45), held out {abductMax:0}° from the body (real under 15), " +
                      $"elbow {elbowMin:0}°-{elbowMax:0}° (real 90-140)");

            // The legs, the same way. A sprinter's thigh swings from about 30
            // degrees behind the hip to 60 in front; a jogger's from 20 to 35.
            float thighMin = 999f, thighMax = -999f;
            for (int i = 0; i < 40; i++)
            {
                update?.Invoke(apa, null);
                if (apa.thighL == null || apa.shinL == null || apa.hip == null) break;
                var legDir = apa.shinL.position - apa.thighL.position;
                if (legDir.sqrMagnitude < 1e-8f) continue;
                var local = apa.hip.InverseTransformDirection(legDir.normalized);
                // Negated so that forward is positive, the way hip flexion reads.
                float swing = -Mathf.Atan2(local.z, -local.y) * Mathf.Rad2Deg;
                thighMin = Mathf.Min(thighMin, swing);
                thighMax = Mathf.Max(thighMax, swing);
            }
            Debug.Log($"[probe] thigh swing at {speed:0.0} m/s: {thighMin:0}° behind to " +
                      $"{thighMax:0}° in front (a sprinter's is about -30 to +60, " +
                      $"a jogger's -20 to +35)");
        }

        /// <summary>
        /// Measures two things a runner is judged by and neither of which any test
        /// currently constrains: how much of each stride the foot is on the ground,
        /// and how far the body rises and falls over it.
        ///
        /// Duty factor is about 0.60 at a walk, 0.40 at a jog, 0.32 at a steady
        /// run and 0.22 flat out — a sprinter is airborne for more than three
        /// quarters of every step. The centre of mass rises about 9 cm at a jog
        /// and only 5-6 at top speed, because a sprinter puts their work into
        /// going forwards rather than upwards; a model where the bounce grows with
        /// speed has that backwards.
        /// </summary>
        private static void MeasureGroundContactAndBounce(Transform runner)
        {
            var apa = runner.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
            var plant = apa == null ? null : apa.GetComponent<RunCyra.Athlete.AthleteFootPlantIK>();
            if (apa == null || plant == null || apa.hip == null)
            {
                Debug.Log("[TrackProbe] CONTACT no rig to measure");
                return;
            }

            var flags = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
            var update = typeof(RunCyra.Athlete.AthleteProceduralAnimation).GetMethod("Update", flags);

            foreach (float speed in new[] { 3.0f, 5.0f, 7.5f, 11.2f })
            {
                apa.inBlocks = false;
                apa.finishLineDip = false;
                apa.forwardLeanOverrideDeg = -1f;
                apa.SetSpeed(speed);
                apa.fixedDeltaTimeOverride = 1f / 120f;
                for (int i = 0; i < 240; i++) { update?.Invoke(apa, null); plant?.Solve(1f / 120f); }

                // One full cycle at 120 Hz: steps per second gives its length.
                float sps = RunCyra.Athlete.AthleteProceduralAnimation.StepsPerSecondAt(speed);
                int frames = Mathf.Max(8, Mathf.RoundToInt(240f / Mathf.Max(0.5f, sps)));

                int grounded = 0;
                float hipLow = float.MaxValue, hipHigh = float.MinValue;
                for (int i = 0; i < frames; i++)
                {
                    update?.Invoke(apa, null);
                    plant?.Solve(1f / 120f);
                    if (plant.LowerSoleHeight - 0.072f < 0.01f) grounded++;
                    hipLow = Mathf.Min(hipLow, apa.hip.position.y);
                    hipHigh = Mathf.Max(hipHigh, apa.hip.position.y);
                }

                Debug.Log($"[TrackProbe] CONTACT at {speed:0.0} m/s: on the ground " +
                          $"{grounded / (float)frames:P0} of the stride " +
                          $"(real 40 % jogging, 32 % running, 22 % sprinting), " +
                          $"body rises {(hipHigh - hipLow) * 100f:0.0} cm " +
                          $"(real 9 cm jogging, 5-6 sprinting)");
            }
        }

        /// <summary>
        /// Measures the two rotations that make a run read as a run rather than a
        /// puppet on rails: the pelvis and the shoulders turning about the spine,
        /// against each other.
        ///
        /// A runner's pelvis rotates about 8 degrees either way and the shoulders
        /// about 10, and they turn in opposite directions — the counter-rotation
        /// that cancels the angular momentum of the swinging leg (Hinrichs 1987).
        /// In phase instead of out, the whole body twists as one piece and the
        /// athlete reads as a doll being carried along.
        /// </summary>
        private static void MeasureCounterRotation(Transform runner, float speed)
        {
            var apa = runner.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
            if (apa == null || apa.hip == null || apa.chest == null) return;

            var flags = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
            var update = typeof(RunCyra.Athlete.AthleteProceduralAnimation).GetMethod("Update", flags);

            apa.inBlocks = false;
            apa.finishLineDip = false;
            apa.forwardLeanOverrideDeg = -1f;
            apa.SetSpeed(speed);
            apa.fixedDeltaTimeOverride = 1f / 120f;
            for (int i = 0; i < 240; i++) update?.Invoke(apa, null);

            float hipMin = 999f, hipMax = -999f, chestMin = 999f, chestMax = -999f;
            float sameSign = 0f, samples = 0f;
            for (int i = 0; i < 120; i++)
            {
                update?.Invoke(apa, null);
                float hipYaw = Mathf.DeltaAngle(0f, apa.hip.localEulerAngles.y);
                float chestYaw = Mathf.DeltaAngle(0f, apa.chest.localEulerAngles.y);
                hipMin = Mathf.Min(hipMin, hipYaw); hipMax = Mathf.Max(hipMax, hipYaw);
                chestMin = Mathf.Min(chestMin, chestYaw); chestMax = Mathf.Max(chestMax, chestYaw);
                if (Mathf.Abs(hipYaw) > 0.5f && Mathf.Abs(chestYaw) > 0.5f)
                {
                    samples++;
                    if (Mathf.Sign(hipYaw) == Mathf.Sign(chestYaw)) sameSign++;
                }
            }

            float together = samples < 1f ? 0f : sameSign / samples;
            Debug.Log($"[TrackProbe] TWIST at {speed:0.0} m/s: pelvis {hipMin:0.0}° to {hipMax:0.0}° " +
                      $"(real +/-8), shoulders {chestMin:0.0}° to {chestMax:0.0}° (real +/-10), " +
                      $"turning the same way {together:P0} of the time (real near 0)");
        }

        private static void SettleGait(Transform runner)
        {
            var apa = runner.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
            if (apa == null) return;

            var flags = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
            var start = typeof(RunCyra.Athlete.AthleteProceduralAnimation).GetMethod("Start", flags);
            var update = typeof(RunCyra.Athlete.AthleteProceduralAnimation).GetMethod("Update", flags);
            start?.Invoke(apa, null);
            apa.SetSpeed(10.5f);
            for (int i = 0; i < 45; i++) update?.Invoke(apa, null);

            // Run the foot plant the way the game does: after the gait, before the
            // skinned body is retargeted onto the driver rig.
            var plant = apa.GetComponent<RunCyra.Athlete.AthleteFootPlantIK>();
            for (int i = 0; i < 20; i++)
            {
                update?.Invoke(apa, null);
                plant?.Solve(1f / 50f);
            }

            var retargeter = apa.GetComponentInChildren<RunCyra.Athlete.SkinnedBodyRetargeter>();
            retargeter?.Apply();
        }

        private static void MeasureAthleteGround(Transform runner)
        {
            // "Does the athlete stand on the track" has to be measured on what is
            // actually drawn: the enabled renderers. A disabled placeholder limb
            // buried under the surface would otherwise fail the check for no
            // visible reason — and, worse, hide a real one.
            const float surfaceY = 0.072f;
            float lowestVisible = float.MaxValue;
            string lowestName = "(none)";
            float lowestSkinned = float.MaxValue;

            foreach (var r in runner.GetComponentsInChildren<Renderer>(true))
            {
                if (!r.enabled || !r.gameObject.activeInHierarchy) continue;
                if (r.bounds.min.y < lowestVisible)
                {
                    lowestVisible = r.bounds.min.y;
                    lowestName = r.name;
                }
                if (r is SkinnedMeshRenderer) lowestSkinned = Mathf.Min(lowestSkinned, r.bounds.min.y);
            }

            Debug.Log($"[TrackProbe] ATHLETE lowest visible '{lowestName}' y={lowestVisible:0.000} " +
                      $"surface y={surfaceY:0.000} delta={(lowestVisible - surfaceY) * 100f:0.0} cm " +
                      $"(negative = sunk into the track)");
            if (lowestSkinned < float.MaxValue)
            {
                Debug.Log($"[TrackProbe] ATHLETE skinned body lowest y={lowestSkinned:0.000} " +
                          $"delta={(lowestSkinned - surfaceY) * 100f:0.0} cm");
            }
            Debug.Log($"[TrackProbe] ATHLETE root y={runner.position.y:0.000}");

            DiagnoseGarments(runner);

            // Every visible piece of the athlete, largest first: a stray accessory
            // or an unbound garment shows up here as a slab that dwarfs a limb.
            var pieces = new System.Collections.Generic.List<(string name, Vector3 size, Vector3 offset)>();
            foreach (var r in runner.GetComponentsInChildren<Renderer>(true))
            {
                if (!r.enabled || !r.gameObject.activeInHierarchy) continue;
                var path = r.name;
                for (var t = r.transform.parent; t != null && t != runner; t = t.parent) path = t.name + "/" + path;
                pieces.Add((path, r.bounds.size, r.bounds.center - runner.position));
            }
            pieces.Sort((a, b) => (b.size.x * b.size.y * b.size.z).CompareTo(a.size.x * a.size.y * a.size.z));
            Debug.Log($"[TrackProbe] ATHLETE {pieces.Count} visible pieces, largest:");
            for (int i = 0; i < Mathf.Min(8, pieces.Count); i++)
            {
                Debug.Log($"[TrackProbe]   {pieces[i].size.x:0.00} x {pieces[i].size.y:0.00} x {pieces[i].size.z:0.00} m " +
                          $"at ({pieces[i].offset.x:0.00},{pieces[i].offset.y:0.00},{pieces[i].offset.z:0.00})  {pieces[i].name}");
            }

            // Skinned bounds can lag the pose in edit mode; the foot bones cannot.
            var apa = runner.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
            if (apa != null)
            {
                string Fmt(Transform t) => t == null ? "-" : t.position.y.ToString("0.000");
                Debug.Log($"[TrackProbe] ATHLETE bones hip={Fmt(apa.hip)} " +
                          $"footL={Fmt(apa.footL)} footR={Fmt(apa.footR)} " +
                          $"toeL={Fmt(apa.toeL)} toeR={Fmt(apa.toeR)}");
            }
        }

        /// <summary>
        /// Where the imported stadium mesh actually ended up. A bowl that is
        /// centred somewhere other than the track is the single most visible
        /// failure mode of an auto-fitted import.
        /// </summary>
        private static void MeasureImportedStadium(Transform root)
        {
            foreach (var name in new[] { "CustomStadium", "IAAF_OlympicTrack" })
            {
                var found = RunCyra.Athlete.AthleteRigBuilder.FindDeep(root, name);
                if (found == null)
                {
                    Debug.Log($"[TrackProbe] IMPORT {name}: not present");
                    continue;
                }
                var rs = found.GetComponentsInChildren<Renderer>(true);
                if (rs.Length == 0) { Debug.Log($"[TrackProbe] IMPORT {name}: no renderers"); continue; }
                var b = rs[0].bounds;
                foreach (var r in rs) b.Encapsulate(r.bounds);
                Debug.Log($"[TrackProbe] IMPORT {name}: centre=({b.center.x:0.0},{b.center.y:0.0},{b.center.z:0.0}) " +
                          $"size=({b.size.x:0.0},{b.size.y:0.0},{b.size.z:0.0}) " +
                          $"— track centre is ({TrackGeometry.WorldOriginX:0.0},0,{TrackGeometry.WorldOriginZ:0.0})");
            }
        }

        /// <summary>
        /// Bakes each garment in its current pose and reports how far its vertices
        /// stray from the body. A garment with a handful of vertices left unbound
        /// stretches a spike across the athlete — which looks like a slab hanging
        /// off an arm, and is invisible to any check on the renderer's bounds.
        /// </summary>
        private static void DiagnoseGarments(Transform runner)
        {
            var body = FindSkinned(runner, "Athlete_Body");
            if (body == null) { Debug.Log("[TrackProbe] GARMENTS no body to compare against"); return; }
            var bodyBounds = body.bounds;

            foreach (var smr in runner.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                if (!smr.enabled || smr == body) continue;
                var baked = new Mesh();
                smr.BakeMesh(baked, true);
                var verts = baked.vertices;
                if (verts.Length == 0) { Object.DestroyImmediate(baked); continue; }

                // Baked vertices are in the renderer's local space.
                var toWorld = smr.transform.localToWorldMatrix;
                int strays = 0;
                float worst = 0f;
                foreach (var v in verts)
                {
                    var w = toWorld.MultiplyPoint3x4(v);
                    float d = Mathf.Sqrt(bodyBounds.SqrDistance(w));
                    if (d > 0.12f) strays++;
                    worst = Mathf.Max(worst, d);
                }
                if (strays > 0)
                {
                    Debug.LogWarning($"[TrackProbe] GARMENT {smr.name}: {strays}/{verts.Length} vertices " +
                                     $"stray from the body, worst {worst:0.00} m");
                }
                else
                {
                    Debug.Log($"[TrackProbe] GARMENT {smr.name}: {verts.Length} vertices, all on the body " +
                              $"(worst {worst:0.00} m)");
                }
                Object.DestroyImmediate(baked);
            }
        }

        private static SkinnedMeshRenderer FindSkinned(Transform root, string name)
        {
            foreach (var smr in root.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                if (smr.name == name) return smr;
            }
            return null;
        }

        /// <summary>
        /// Anyone standing near the sprint start who is not the athlete about to
        /// run from it. A figure loitering in the blocks is the kind of thing that
        /// only shows up when you frame a shot there.
        /// </summary>
        private static void ListFiguresNearTheStart(Transform root, Transform runner)
        {
            var startAt = TrackGeometry.StartPosition(100f, 4);
            int found = 0;
            foreach (var smr in Object.FindObjectsByType<SkinnedMeshRenderer>(FindObjectsInactive.Exclude))
            {
                var owner = smr.transform;
                while (owner.parent != null && owner.parent != root) owner = owner.parent;
                if (owner == runner || smr.transform.IsChildOf(runner)) continue;

                var p = smr.bounds.center;
                float d = Vector2.Distance(new Vector2(p.x, p.z), new Vector2(startAt.x, startAt.z));
                if (d > 12f) continue;
                found++;
                Debug.LogWarning($"[TrackProbe] START AREA: '{owner.name}/{smr.name}' stands {d:0.0} m " +
                                 $"from the 100 m start at ({p.x:0.0},{p.z:0.0})");
            }
            if (found == 0) Debug.Log("[TrackProbe] START AREA clear apart from the athlete");
        }

        private static void MeasureCrowd()
        {
            var crowd = RunCyra.Stadium.CrowdSimulator.Instance;
            if (crowd == null) { Debug.LogWarning("[TrackProbe] no crowd simulator"); return; }
            if (!crowd.TryDescribeSeating(out int count, out var heights, out var radii))
            {
                Debug.LogWarning("[TrackProbe] crowd built no seats");
                return;
            }
            Debug.Log($"[TrackProbe] CROWD RENDER {crowd.DescribeRenderState()}");
            var spec = crowd.bowlSpec ?? StadiumBowlSpec.ForTier(crowd.stadiumTier);

            float bowlTop = spec.TopHeight;
            if (heights.y > bowlTop + 1.5f)
            {
                Debug.LogWarning($"[TrackProbe] CROWD spills {heights.y - bowlTop:0.0} m above the stand");
            }
            Debug.Log($"[TrackProbe] CROWD {count} spectators, " +
                      $"heights {heights.x:0.00}-{heights.y:0.00} m " +
                      $"(rows sit {spec.RowHeight(0):0.00}-{spec.RowHeight(spec.TotalRows - 1):0.00}), " +
                      $"offset from spine {radii.x:0.0}-{radii.y:0.0} m " +
                      $"(rows span {spec.RowRadius(0):0.0}-{spec.RowRadius(spec.TotalRows - 1):0.0}, " +
                      $"track outer edge {TrackGeometry.OuterEdgeRadius:0.0})");
        }

        private static void MeasureBowl(Transform root)
        {
            var bowl = root.Find("RuntimeStadiumDetails/SeatingBowl");
            if (bowl == null)
            {
                Debug.Log("[TrackProbe] BOWL procedural bowl absent (imported stadium mesh in use)");
                return;
            }
            var bounds = new Bounds(bowl.position, Vector3.zero);
            foreach (var r in bowl.GetComponentsInChildren<Renderer>(true)) bounds.Encapsulate(r.bounds);
            Debug.Log($"[TrackProbe] BOWL extents x={bounds.size.x:0.0} z={bounds.size.z:0.0} " +
                      $"height={bounds.size.y:0.0} m, centre=({bounds.center.x:0.0},{bounds.center.z:0.0})");
        }

        /// <summary>
        /// Every large renderer in the scene, biggest first. When a shot shows
        /// something the code does not account for, this is what names it —
        /// guessing from a picture is how you end up fixing the wrong object.
        /// </summary>
        private static void ListLargeRenderers()
        {
            var rows = new System.Collections.Generic.List<(string path, Bounds b, float area)>();
            foreach (var r in Object.FindObjectsByType<Renderer>(FindObjectsInactive.Exclude))
            {
                if (!r.enabled) continue;
                var b = r.bounds;
                float area = b.size.x * b.size.z;
                if (area < 900f) continue;   // smaller than 30 × 30 m: not what dominates a shot

                var path = r.name;
                for (var t = r.transform.parent; t != null; t = t.parent) path = t.name + "/" + path;
                rows.Add((path, b, area));
            }
            rows.Sort((a, c) => c.area.CompareTo(a.area));

            Debug.Log($"[TrackProbe] LARGE RENDERERS ({rows.Count} over 900 m²)");
            for (int i = 0; i < Mathf.Min(rows.Count, 25); i++)
            {
                var (path, b, _) = rows[i];
                Debug.Log($"[TrackProbe]   {b.size.x,7:0.0} x {b.size.z,7:0.0} m  " +
                          $"y={b.center.y,7:0.00}  centre=({b.center.x,7:0.0},{b.center.z,7:0.0})  {path}");
            }
        }

        /// <summary>
        /// What every piece of the track is actually drawn with. A surface that
        /// looks wrong in a shot is either the wrong material or the wrong shader,
        /// and those are two very different fixes.
        /// </summary>
        private static void ListTrackMaterials(Transform root)
        {
            var surface = RunCyra.Athlete.AthleteRigBuilder.FindDeep(root, "TrackSurface");
            if (surface == null) { Debug.LogWarning("[TrackProbe] TrackSurface missing"); return; }

            Debug.Log("[TrackProbe] TRACK MATERIALS");
            foreach (var r in surface.GetComponentsInChildren<Renderer>(true))
            {
                var m = r.sharedMaterial;
                string shader = m == null ? "(null material)"
                              : m.shader == null ? "(null shader)"
                              : m.shader.name + (m.shader.isSupported ? "" : " [UNSUPPORTED]");
                string colour = m != null && m.HasProperty("_BaseColor")
                    ? m.GetColor("_BaseColor").ToString("F2") : "-";
                var mf = r.GetComponent<MeshFilter>();
                var uv = mf != null && mf.sharedMesh != null && mf.sharedMesh.uv.Length > 0
                    ? mf.sharedMesh.uv : null;
                string uvRange = "-";
                if (uv != null)
                {
                    float ux0 = float.MaxValue, ux1 = float.MinValue, uy0 = float.MaxValue, uy1 = float.MinValue;
                    foreach (var t in uv)
                    {
                        ux0 = Mathf.Min(ux0, t.x); ux1 = Mathf.Max(ux1, t.x);
                        uy0 = Mathf.Min(uy0, t.y); uy1 = Mathf.Max(uy1, t.y);
                    }
                    uvRange = $"u[{ux0:0.0}..{ux1:0.0}] v[{uy0:0.0}..{uy1:0.0}]";
                }
                Debug.Log($"[TrackProbe]   {r.name,-26} mat={(m == null ? "-" : m.name),-26} " +
                          $"shader={shader,-42} base={colour} uv={uvRange}");
            }
        }

        private static Renderer FindRenderer(Transform root, string name)
        {
            foreach (var r in root.GetComponentsInChildren<Renderer>(true))
            {
                if (r.name == name) return r;
            }
            return null;
        }

        // ── Rendering ────────────────────────────────────────────────────────

        private static void Shot(string name, Vector3 from, Vector3 lookAt, float fov)
        {
            // The crowd draws in immediate mode, so its instanced draws have to be
            // re-issued inside the same call as the render request or the stands
            // come out empty.
            RunCyra.Stadium.CrowdSimulator.Instance?.IssueDrawsForThisFrame();

            var camGo = new GameObject("TrackProbeCam");
            var cam = camGo.AddComponent<UnityEngine.Camera>();
            cam.transform.position = from;
            cam.transform.LookAt(lookAt);
            cam.fieldOfView = fov;
            cam.nearClipPlane = 0.1f;
            cam.farClipPlane = 2000f;
            cam.clearFlags = CameraClearFlags.Skybox;

            // No MSAA on the destination: under the Forward+ renderer a multisampled
            // render-request target never resolves in batchmode and every shot comes
            // out pure black.
            var rt = new RenderTexture(Width, Height, 24, RenderTextureFormat.ARGB32) { antiAliasing = 1 };
            try
            {
                var request = new RenderPipeline.StandardRequest { destination = rt };
                if (!RenderPipeline.SupportsRenderRequest(cam, request))
                {
                    Debug.LogWarning($"[TrackProbe] render request unsupported for {name}");
                    return;
                }
                // The first URP frame after a camera is created is washed out;
                // discard it.
                RenderPipeline.SubmitRenderRequest(cam, request);
                RenderPipeline.SubmitRenderRequest(cam, request);

                var previous = RenderTexture.active;
                RenderTexture.active = rt;
                var tex = new Texture2D(Width, Height, TextureFormat.RGB24, false);
                tex.ReadPixels(new Rect(0, 0, Width, Height), 0, 0);
                tex.Apply();
                RenderTexture.active = previous;

                File.WriteAllBytes(Path.Combine(OutputDir, name + ".png"), tex.EncodeToPNG());
                Object.DestroyImmediate(tex);
                Debug.Log($"[TrackProbe] shot {name}");
            }
            finally
            {
                rt.Release();
                Object.DestroyImmediate(rt);
                Object.DestroyImmediate(camGo);
            }
        }
    }
}
