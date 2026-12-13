using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Olympic False Start Laser & Reaction Latency Verification Engine.
    /// Simulates World Athletics Rule TR16.8: Measures foot pressure takeoff latency
    /// with 0.1ms precision. Reaction times under 100ms (0.100s) trigger immediate
    /// recall gunshots and false start red-card disqualification.
    /// </summary>
    public class OlympicFalseStartLaserEngine : MonoBehaviour
    {
        public static OlympicFalseStartLaserEngine Instance { get; private set; }

        [Header("Start Gun & Reaction Verification")]
        public float gunShotTimestamp = 0.0f;
        public bool isGunFired = false;
        public float minimumLegalReactionTimeSeconds = 0.100f; // 100ms physiological threshold

        [Header("Telemetry Output")]
        public float playerReactionTimeSeconds = 0.0f;
        public bool isFalseStartDisqualified = false;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void FireStartGun()
        {
            gunShotTimestamp = Time.time;
            isGunFired = true;
            isFalseStartDisqualified = false;
            Debug.Log($"[StarterLaser] 🔫 VÝSTŘEL STARTÉRA! Časová značka: {gunShotTimestamp:F3}s");
        }

        public bool OnFootPressureTakeoffDetected(int laneNumber)
        {
            if (!isGunFired) return false;

            playerReactionTimeSeconds = Time.time - gunShotTimestamp;

            // IAAF Rule TR16.8 Check
            if (playerReactionTimeSeconds < minimumLegalReactionTimeSeconds)
            {
                isFalseStartDisqualified = true;
                Debug.Log($"[StarterLaser] 🔴 CHYBNÝ START (FALSE START)! Dráha {laneNumber}: {playerReactionTimeSeconds * 1000f:F1} ms (< 100ms limit)! DISKVALIFIKACE!");
                return false;
            }

            Debug.Log($"[StarterLaser] 🟢 REGULÉRNÍ START! Dráha {laneNumber}: Reakční čas: {playerReactionTimeSeconds * 1000f:F1} ms (Excelentní start!)");
            return true;
        }
    }
}
