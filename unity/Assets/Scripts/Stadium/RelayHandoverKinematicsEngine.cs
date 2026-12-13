using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class RelayHandoverResult
    {
        public float handoverPositionOnTrackMeters = 100.0f; // Handover box 80m - 110m
        public float speedDeltaMps = 0.35f; // |v_incoming - v_outgoing|
        public float handoverDurationSeconds = 0.42f; // Fast push pass
        public bool isLegalWithinZone = true;
        public string resultMessage = "PERFECT HANDOVER";
    }

    /// <summary>
    /// Master 4x100m Relay Optical Handover Zone Kinematics Engine.
    /// Simulates World Athletics Rule TR24.3: 30-meter changeover box (20m zone + 10m accel),
    /// incoming vs outgoing runner velocity matching, push-pass handover duration, and legal verification.
    /// </summary>
    public class RelayHandoverKinematicsEngine : MonoBehaviour
    {
        public static RelayHandoverKinematicsEngine Instance { get; private set; }

        [Header("Relay Handover Zone Telemetry")]
        public float zoneStartTrackMeters = 80.0f;
        public float zoneEndTrackMeters = 110.0f; // 30m legal window
        public RelayHandoverResult latestHandover = new RelayHandoverResult();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public RelayHandoverResult ExecuteBatonHandover(float handoverTrackPos, float incomingSpeedMps, float outgoingSpeedMps)
        {
            latestHandover.handoverPositionOnTrackMeters = handoverTrackPos;
            latestHandover.speedDeltaMps = Mathf.Abs(incomingSpeedMps - outgoingSpeedMps);
            latestHandover.handoverDurationSeconds = Mathf.Clamp(0.35f + (latestHandover.speedDeltaMps * 0.1f), 0.30f, 0.85f);

            // Rule TR24.3 verification
            latestHandover.isLegalWithinZone = (handoverTrackPos >= zoneStartTrackMeters && handoverTrackPos <= zoneEndTrackMeters);

            if (latestHandover.isLegalWithinZone)
            {
                latestHandover.resultMessage = (latestHandover.speedDeltaMps < 0.5f) ? "🟢 DOKONALÁ PŘEDÁVKA V PLNÉ RYCHLOSTI!" : "🟡 ÚSPĚŠNÁ PŘEDÁVKA";
                Debug.Log($"[RelayHandover] ✓ {latestHandover.resultMessage} Pozice: {handoverTrackPos:F1}m | Delta rychlostí: {latestHandover.speedDeltaMps:F2} m/s | Čas předávky: {latestHandover.handoverDurationSeconds * 1000f:F0} ms");
            }
            else
            {
                latestHandover.resultMessage = "🔴 DISKVALIFIKACE (PŘEDÁVKA MIMO ÚZEMÍ TR24.3)!";
                Debug.Log($"[RelayHandover] ❌ {latestHandover.resultMessage} Pozice {handoverTrackPos:F1}m mimo 30m zónu ({zoneStartTrackMeters}-{zoneEndTrackMeters}m)!");
            }

            return latestHandover;
        }
    }
}
