using System;
using System.Collections;
using UnityEngine;
using RunCyra.Biomechanics;
using RunCyra.Stadium;
using RunCyra.Cinematics;
using RunCyra.Career;
using RunCyra.AI;
using RunCyra.Networking;
using RunCyra.UI;
using RunCyra.VFX;

namespace RunCyra.Runtime
{
    public enum GameState
    {
        PreRaceIntro,      // Camera orbiting, crowd building, athlete cards showing
        OnYourMarks,       // Runners walking up and entering starting blocks
        SetPosition,       // Hips raised in blocks, intense silence
        SprintRacing,      // Gunshot fired, 100m sprint in progress
        PhotoFinishReplay, // Super slow-mo matrix replay at the line
        VictoryCeremony    // Podium presentation, pyrotechnics, rewards awarded
    }

    /// <summary>
    /// Master Athletics Game Lifecycle & Race Director.
    /// Orchestrates full competition sequence from pre-race athlete introduction,
    /// starting commands, live physics integration, photofinish replay, to podium celebration.
    /// </summary>
    public class MasterAthleticsGameDirector : MonoBehaviour
    {
        [Header("Game State")]
        public GameState currentGameState = GameState.PreRaceIntro;
        public float raceElapsedTimeSeconds = 0.0f;
        public float playerReactionTimeSeconds = 0.138f;
        public float playerDistanceMeters = 0.0f;
        public float playerSpeedMps = 0.0f;

        [Header("Player Athlete Physics & Biomechanics")]
        public AthleteMetabolicSimulator metabolicSimulator = new AthleteMetabolicSimulator();
        public GroundReactionForceSimulator grfSimulator = new GroundReactionForceSimulator();
        public AerodynamicDragSimulator dragSimulator = new AerodynamicDragSimulator();

        [Header("Opponent Competitor AI Roster")]
        public NeuralCompetitorAI[] aiCompetitors;

        [Header("Runtime Subsystems & Directors")]
        public PhotoFinishGateDisplay photoFinishGate;
        public PhotoFinishReplayDirector photoFinishReplay;
        public VictoryCelebrationDirector victoryCelebration;
        public StadiumPyrotechnicsLaserDirector pyrotechnics;
        public AthleticBroadcastHUDDirector broadcastHud;
        public BroadcastLowerThirdDirector lowerThirds;
        public CrowdRealismSimulationDirector crowdDirector;
        public StarterPistolVFX starterPistol;
        public OlympicCareerManager careerManager;
        public GhostTelemetryReplayEngine ghostEngine;

        private void Start()
        {
            metabolicSimulator.Initialize(82.0f);
            StartCoroutine(MasterRaceSequenceRoutine());
        }

        private IEnumerator MasterRaceSequenceRoutine()
        {
            // 1. Pre-Race Introduction
            currentGameState = GameState.PreRaceIntro;
            if (lowerThirds != null)
            {
                lowerThirds.ShowAthleteIntro("Pavel Novosad", "CZE", 9.78f, 9.82f, 1);
            }
            yield return new WaitForSeconds(3.5f);

            // 2. "On Your Marks"
            currentGameState = GameState.OnYourMarks;
            Debug.Log("[MasterDirector] 📢 'On your marks...'");
            yield return new WaitForSeconds(3.0f);

            // 3. "Set"
            currentGameState = GameState.SetPosition;
            Debug.Log("[MasterDirector] 📢 'Set!'");
            yield return new WaitForSeconds(UnityEngine.Random.Range(1.6f, 2.4f));

            // 4. Gunshot!
            currentGameState = GameState.SprintRacing;
            raceElapsedTimeSeconds = 0.0f;
            playerDistanceMeters = 0.0f;
            playerSpeedMps = 0.0f;

            if (starterPistol != null) starterPistol.TriggerGunshot(new Vector3(0f, 0f, -38f));
            if (photoFinishGate != null) photoFinishGate.StartClock();

            // Signal AI opponents
            if (aiCompetitors != null)
            {
                foreach (var ai in aiCompetitors)
                {
                    if (ai != null) ai.OnGunFired();
                }
            }

            // Start Ghost recording
            if (ghostEngine != null)
            {
                ghostEngine.StartRecording("Pavel Novosad", "CZE", "100m Sprint Final");
            }

            // 5. Sprinting Loop (0m to 100m)
            while (playerDistanceMeters < 100.0f)
            {
                raceElapsedTimeSeconds += Time.deltaTime;

                if (raceElapsedTimeSeconds >= playerReactionTimeSeconds)
                {
                    float sprintTime = raceElapsedTimeSeconds - playerReactionTimeSeconds;

                    // User tap cadence simulation or gamepad input
                    float powerDemand = 1450.0f;

                    // Update metabolic kinetics
                    metabolicSimulator.UpdateMetabolicStep(powerDemand, 82.0f, Time.deltaTime);

                    // Update aerodynamic drag
                    float drag = dragSimulator.CalculateDragForce(playerSpeedMps, 0.0f, 85.0f);

                    // Accelerate to top speed
                    float targetSpeed = Mathf.Min(12.35f, sprintTime * 5.8f) * (1.0f - metabolicSimulator.peripheralFatigueIndex * 0.12f);
                    playerSpeedMps = Mathf.MoveTowards(playerSpeedMps, targetSpeed, Time.deltaTime * 6.5f);
                    playerDistanceMeters += playerSpeedMps * Time.deltaTime;

                    // Record ghost frame
                    if (ghostEngine != null)
                    {
                        ghostEngine.RecordFrame(raceElapsedTimeSeconds, playerDistanceMeters, playerSpeedMps, 86.0f, new Vector3(0f, 0.05f, -38f + playerDistanceMeters));
                    }

                    // Update broadcast HUD
                    if (broadcastHud != null)
                    {
                        broadcastHud.UpdateTelemetry(playerSpeedMps, playerDistanceMeters, raceElapsedTimeSeconds, (playerDistanceMeters / 100.0f) * 9.58f);
                    }

                    // Update crowd excitement crescendo
                    if (crowdDirector != null)
                    {
                        crowdDirector.SetRaceProgress(playerDistanceMeters);
                    }
                }

                yield return null;
            }

            // 6. Finish Line Crossing
            playerDistanceMeters = 100.0f;
            float finalTime = raceElapsedTimeSeconds;

            if (photoFinishGate != null) photoFinishGate.StopClock(finalTime);
            if (ghostEngine != null) ghostEngine.StopRecording(finalTime, playerReactionTimeSeconds);

            Debug.Log($"[MasterDirector] 🏁 FINISH! Official Time: {finalTime:F3}s");

            // 7. Slow-Motion Photo-Finish Matrix Replay
            currentGameState = GameState.PhotoFinishReplay;
            if (photoFinishReplay != null)
            {
                photoFinishReplay.TriggerPhotoFinishReplay(new Vector3(0f, 0.05f, 62.0f));
            }
            yield return new WaitForSeconds(4.5f);

            // 8. Victory Celebration & Pyrotechnics
            currentGameState = GameState.VictoryCeremony;
            if (victoryCelebration != null) victoryCelebration.TriggerVictory(new Vector3(0f, 0.05f, 62.0f));
            if (pyrotechnics != null) pyrotechnics.TriggerVictoryPyrotechnics();
            if (crowdDirector != null) crowdDirector.TriggerVictoryCheer();

            // Award Career Points & Coins
            if (careerManager != null)
            {
                careerManager.currentCareerCoins += 25000;
                careerManager.totalCareerTrophies += 1;
                careerManager.attributes.skillPointsAvailable += 3;
            }
        }
    }
}
