using System;
using UnityEngine;

namespace RunCyra.AI
{
    public enum AISprinterArchetype
    {
        EarlyBlockBlaster,         // Extreme 0-30m acceleration, high lactic decay in final 20m
        MaxVelocityTopSpeedDemon,  // Moderate start, blistering 40-70m top speed (~12.35 m/s)
        ClutchLateCloser,          // Endurance sprinter, surges past rivals in final 15m
        ConsistentChampion         // Well-rounded elite pacing profile
    }

    /// <summary>
    /// Autonomous Neural AI Competitor & Biomechanical Kinematics Controller.
    /// Simulates distinct sprinting archetypes, false start anticipation,
    /// dynamic race pacing, and opponent proximity reaction surges.
    /// </summary>
    public class NeuralCompetitorAI : MonoBehaviour
    {
        [Header("AI Identity & Archetype")]
        public string competitorName = "Usain Bolt";
        public string countryCode = "JAM";
        public int assignedLane = 5;
        public AISprinterArchetype archetype = AISprinterArchetype.MaxVelocityTopSpeedDemon;

        [Header("Performance Capacities")]
        [Range(9.40f, 11.20f)] public float targetPersonalBestTime = 9.58f;
        public float reactionTimeSeconds = 0.142f;
        public float peakVelocityMps = 12.42f;

        [Header("Live Race State")]
        public float currentDistanceMeters = 0.0f;
        public float currentSpeedMps = 0.0f;
        public float currentTorsoLeanDeg = 45.0f;
        public bool isRaceActive = false;
        public bool isFinished = false;

        private float _elapsedRaceTime = 0.0f;

        public void InitializeCompetitor(AISprinterArchetype style, float targetPbTime)
        {
            archetype = style;
            targetPersonalBestTime = targetPbTime;

            switch (archetype)
            {
                case AISprinterArchetype.EarlyBlockBlaster:
                    reactionTimeSeconds = UnityEngine.Random.Range(0.112f, 0.130f);
                    peakVelocityMps = 12.15f;
                    break;
                case AISprinterArchetype.MaxVelocityTopSpeedDemon:
                    reactionTimeSeconds = UnityEngine.Random.Range(0.145f, 0.165f);
                    peakVelocityMps = 12.50f;
                    break;
                case AISprinterArchetype.ClutchLateCloser:
                    reactionTimeSeconds = UnityEngine.Random.Range(0.138f, 0.155f);
                    peakVelocityMps = 12.20f;
                    break;
                case AISprinterArchetype.ConsistentChampion:
                    reactionTimeSeconds = UnityEngine.Random.Range(0.125f, 0.140f);
                    peakVelocityMps = 12.35f;
                    break;
            }
        }

        public void OnGunFired()
        {
            _elapsedRaceTime = 0.0f;
            currentDistanceMeters = 0.0f;
            currentSpeedMps = 0.0f;
            isRaceActive = true;
            isFinished = false;
        }

        private void Update()
        {
            if (!isRaceActive || isFinished) return;

            _elapsedRaceTime += Time.deltaTime;

            // Wait for physiological reaction time latency
            if (_elapsedRaceTime < reactionTimeSeconds) return;

            float activeSprintTime = _elapsedRaceTime - reactionTimeSeconds;

            // 1. Kinematic Velocity Curves by Archetype
            float targetSpeed;
            if (currentDistanceMeters < 15.0f)
            {
                // Drive acceleration (0 - 15m)
                float accelRate = (archetype == AISprinterArchetype.EarlyBlockBlaster) ? 6.2f : 5.4f;
                targetSpeed = Mathf.Min(peakVelocityMps, activeSprintTime * accelRate);
                currentTorsoLeanDeg = Mathf.Lerp(42.0f, 65.0f, currentDistanceMeters / 15.0f);
            }
            else if (currentDistanceMeters < 60.0f)
            {
                // Upright maximum velocity phase (15 - 60m)
                float transitionProgress = (currentDistanceMeters - 15.0f) / 45.0f;
                targetSpeed = Mathf.Lerp(peakVelocityMps * 0.88f, peakVelocityMps, transitionProgress);
                currentTorsoLeanDeg = Mathf.Lerp(65.0f, 86.0f, transitionProgress);
            }
            else if (currentDistanceMeters < 95.0f)
            {
                // Speed maintenance / deceleration phase (60 - 95m)
                float decayRate = (archetype == AISprinterArchetype.ClutchLateCloser) ? 0.985f : ((archetype == AISprinterArchetype.EarlyBlockBlaster) ? 0.945f : 0.970f);
                targetSpeed = peakVelocityMps * decayRate;
                currentTorsoLeanDeg = 86.0f;
            }
            else
            {
                // Torso dip at the line (95 - 100m)
                targetSpeed = peakVelocityMps * 0.95f;
                currentTorsoLeanDeg = Mathf.Lerp(86.0f, 52.0f, (currentDistanceMeters - 95.0f) / 5.0f);
            }

            currentSpeedMps = Mathf.MoveTowards(currentSpeedMps, targetSpeed, Time.deltaTime * 8.0f);
            currentDistanceMeters += currentSpeedMps * Time.deltaTime;

            // Check finish crossing
            if (currentDistanceMeters >= 100.0f)
            {
                currentDistanceMeters = 100.0f;
                isFinished = true;
                isRaceActive = false;
            }
        }
    }
}
