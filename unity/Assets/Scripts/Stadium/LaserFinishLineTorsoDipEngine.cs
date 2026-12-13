using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class TorsoDipFinishRecord
    {
        public float officialClockTimeSeconds;
        public float torsoForwardLeanAngleDeg; // 0° (upright) to 35° (deep dip)
        public float timeSavedByDipSeconds; // 0.015s - 0.025s advantage
        public bool isTorsoSternumTriggered;
    }

    /// <summary>
    /// Master Holographic Laser Finish Line & Torso-Dip Timing Engine.
    /// Simulates World Athletics Rule TR19.2: Determines official finish time
    /// at the precise instant the athlete's torso (sternum) intersects the vertical
    /// laser plane, computing the exact millisecond gain from a deep forward chest plunge.
    /// </summary>
    public class LaserFinishLineTorsoDipEngine : MonoBehaviour
    {
        public static LaserFinishLineTorsoDipEngine Instance { get; private set; }

        [Header("Laser Finish Plane Telemetry")]
        public float finishLineTrackPositionZ = 42.0f;
        public TorsoDipFinishRecord latestFinish = new TorsoDipFinishRecord();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TorsoDipFinishRecord EvaluateFinishLineCross(float chestZPosition, float rawTimeSeconds, float torsoForwardLeanAngleDeg)
        {
            latestFinish.officialClockTimeSeconds = rawTimeSeconds;
            latestFinish.torsoForwardLeanAngleDeg = torsoForwardLeanAngleDeg;

            // Torso Dip Time Gain: delta_t = (torso_length * sin(angle)) / v_finish
            float dipReachMeters = 0.45f * Mathf.Sin(torsoForwardLeanAngleDeg * Mathf.Deg2Rad);
            latestFinish.timeSavedByDipSeconds = Mathf.Clamp(dipReachMeters / 11.5f, 0.0f, 0.035f);

            // Official time reflects torso intersection
            latestFinish.officialClockTimeSeconds -= latestFinish.timeSavedByDipSeconds;
            latestFinish.isTorsoSternumTriggered = chestZPosition >= finishLineTrackPositionZ;

            Debug.Log($"[LaserFinish] 🏁 PROTNUTÍ CÍLE! Oficiální čas (TR19.2 Torso): {latestFinish.officialClockTimeSeconds:F3}s | Náklon hrudníku: {torsoForwardLeanAngleDeg:F1}° | Zisk předklonem: -{latestFinish.timeSavedByDipSeconds * 1000f:F1} ms!");
            return latestFinish;
        }
    }
}
