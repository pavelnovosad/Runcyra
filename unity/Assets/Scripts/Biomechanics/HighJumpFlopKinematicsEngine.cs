using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class FosburyFlopJumpRecord
    {
        public float approachCurveVelocityMps = 7.85f; // Horizontal speed into plant
        public float curveInwardLeanDeg = 28.5f; // Centripetal inward lean
        public float verticalTakeoffVelocityMps = 4.75f; // Vertical lift
        public float centerOfMassPeakHeightMeters = 2.41f; // Peak COM height
        public float clearedBarHeightMeters = 2.45f; // Bar cleared ABOVE COM!
        public bool isBarClearedWithoutTouch = true;
    }

    /// <summary>
    /// Master High Jump Curved J-Approach Flop Biomechanics Engine.
    /// Simulates Fosbury Flop curved centripetal acceleration, plantar plant impulse,
    /// and back-arch rotation enabling center of mass clearance underneath the crossbar.
    /// </summary>
    public class HighJumpFlopKinematicsEngine : MonoBehaviour
    {
        public static HighJumpFlopKinematicsEngine Instance { get; private set; }

        [Header("High Jump Attempt Status")]
        public FosburyFlopJumpRecord latestJump = new FosburyFlopJumpRecord();
        public float activeBarTargetHeightMeters = 2.45f; // World Record height benchmark

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FosburyFlopJumpRecord SimulateHighJumpAttempt(float plantSpeedMps, float leanAngleDeg, float archFlexibility01)
        {
            latestJump.approachCurveVelocityMps = plantSpeedMps;
            latestJump.curveInwardLeanDeg = leanAngleDeg;

            // Takeoff vertical conversion: v_z = sqrt(2 * g * h_v)
            latestJump.verticalTakeoffVelocityMps = (plantSpeedMps * 0.62f) * Mathf.Cos(leanAngleDeg * Mathf.Deg2Rad);
            float comLiftHeight = (latestJump.verticalTakeoffVelocityMps * latestJump.verticalTakeoffVelocityMps) / (2f * 9.81f);
            float standingComHeight = 1.15f; // Center of mass standing
            latestJump.centerOfMassPeakHeightMeters = standingComHeight + comLiftHeight;

            // Flop arch advantage: arching allows bar clearance higher than peak COM by 4-8 cm!
            float archAdvantageMeters = Mathf.Lerp(0.02f, 0.08f, archFlexibility01);
            float maxClearableHeight = latestJump.centerOfMassPeakHeightMeters + archAdvantageMeters;

            latestJump.clearedBarHeightMeters = activeBarTargetHeightMeters;
            latestJump.isBarClearedWithoutTouch = maxClearableHeight >= activeBarTargetHeightMeters;

            string clearStatus = latestJump.isBarClearedWithoutTouch ? "🟢 SKOK PLATNÝ (LAŤKA PŘEKONÁNA)!" : "🔴 SHAZUJE (NEPLATNÝ POKUS)";
            Debug.Log($"[HighJumpFlop] 🦘 Výška {activeBarTargetHeightMeters:F2}m: {clearStatus} | COM výška: {latestJump.centerOfMassPeakHeightMeters:F2}m | Zisk prohnutím: +{archAdvantageMeters * 100f:F1} cm!");

            return latestJump;
        }
    }
}
