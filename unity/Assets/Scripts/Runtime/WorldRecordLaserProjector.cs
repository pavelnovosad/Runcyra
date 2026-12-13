using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA World Record Virtual Hologram / Laser Projector.
    /// Calculates the instantaneous position of the World Record / National Record pace along the track,
    /// determines real-time time differential (+/- Delta Seconds) vs WR pace,
    /// and renders a broadcast-quality virtual laser line onto the tartan surface.
    /// </summary>
    public class WorldRecordLaserProjector : MonoBehaviour
    {
        [System.Serializable]
        public struct LaserPaceTelemetry
        {
            public float wrTargetDistanceMeters; // Where the WR ghost runner is at elapsed time t
            public float athleteDistanceMeters;  // Current athlete position
            public float distanceDeltaMeters;    // Athlete dist - WR dist (positive = ahead of WR)
            public float timeDeltaSeconds;       // Estimated time ahead/behind WR pace
            public bool isAheadOfWR;             // True if leading the record pace
            public string badgeText;             // e.g. "WR -0.14s" or "WR +0.28s"
            public Color laserColor;             // Gold/Cyan when ahead, Amber/Red when behind
        }

        [Header("Laser Line Configuration")]
        public float laserLineWidth = 0.18f;
        public Color aheadColor = new Color(1.0f, 0.84f, 0.0f, 0.95f);    // Gold #FFD700
        public Color closeBehindColor = new Color(0.0f, 0.82f, 0.98f, 0.90f); // Broadcast Cyan #00D1FA
        public Color farBehindColor = new Color(0.91f, 0.30f, 0.24f, 0.75f);   // Red

        [Header("Live Status")]
        [SerializeField] private LaserPaceTelemetry _telemetry;
        private LineRenderer _lineRenderer;

        public LaserPaceTelemetry Telemetry => _telemetry;

        private void Awake()
        {
            _lineRenderer = GetComponent<LineRenderer>();
            if (_lineRenderer == null)
            {
                _lineRenderer = gameObject.AddComponent<LineRenderer>();
                _lineRenderer.startWidth = laserLineWidth;
                _lineRenderer.endWidth = laserLineWidth;
                _lineRenderer.useWorldSpace = true;
                _lineRenderer.positionCount = 2;
                _lineRenderer.material = new Material(Shader.Find("Sprites/Default") ?? Shader.Find("Universal Render Pipeline/Unlit"));
            }
        }

        /// <summary>
        /// Pure static calculation of WR pace position and time differential.
        /// </summary>
        public static LaserPaceTelemetry CalculatePace(
            float eventTotalDistanceMeters,
            float worldRecordTimeSeconds,
            float elapsedTimeSeconds,
            float athleteCurrentDistanceMeters,
            float athleteCurrentSpeedMps)
        {
            if (worldRecordTimeSeconds <= 0.01f || eventTotalDistanceMeters <= 0.01f)
            {
                return new LaserPaceTelemetry
                {
                    badgeText = "WR --",
                    laserColor = Color.white
                };
            }

            // Ideal average pace speed for WR
            float wrAvgSpeedMps = eventTotalDistanceMeters / worldRecordTimeSeconds;

            // Non-linear pacing curve approximation for sprint acceleration (first 30m takes ~3.8s in 100m WR)
            float wrProgress01 = Mathf.Clamp01(elapsedTimeSeconds / worldRecordTimeSeconds);
            float wrTargetDist;

            if (eventTotalDistanceMeters <= 100.5f)
            {
                // 100m model: smooth ease-in from blocks, then constant max speed (~12.2 m/s)
                if (elapsedTimeSeconds < 3.5f)
                {
                    float tNorm = elapsedTimeSeconds / 3.5f;
                    wrTargetDist = 30f * Mathf.Pow(tNorm, 1.45f);
                }
                else
                {
                    float remTime = elapsedTimeSeconds - 3.5f;
                    wrTargetDist = 30f + remTime * ((70f) / (worldRecordTimeSeconds - 3.5f));
                }
            }
            else
            {
                // General distance linear-split pacing
                wrTargetDist = wrAvgSpeedMps * elapsedTimeSeconds;
            }

            wrTargetDist = Mathf.Min(wrTargetDist, eventTotalDistanceMeters);

            float distDelta = athleteCurrentDistanceMeters - wrTargetDist;
            bool isAhead = distDelta >= 0f;

            // Time delta = distance delta / current speed (or avg speed if speed is low)
            float effectiveSpeed = Mathf.Max(athleteCurrentSpeedMps, wrAvgSpeedMps * 0.75f);
            float timeDelta = distDelta / effectiveSpeed;

            string badge;
            Color col;

            if (isAhead)
            {
                badge = $"WR -{Mathf.Abs(timeDelta):F2}s";
                col = new Color(1.0f, 0.84f, 0.0f); // Gold
            }
            else
            {
                float absDelta = Mathf.Abs(timeDelta);
                badge = $"WR +{absDelta:F2}s";
                col = absDelta < 0.40f
                    ? new Color(0.0f, 0.82f, 0.98f) // Cyan (close)
                    : new Color(0.91f, 0.30f, 0.24f); // Red (far behind)
            }

            return new LaserPaceTelemetry
            {
                wrTargetDistanceMeters = wrTargetDist,
                athleteDistanceMeters = athleteCurrentDistanceMeters,
                distanceDeltaMeters = distDelta,
                timeDeltaSeconds = timeDelta,
                isAheadOfWR = isAhead,
                badgeText = badge,
                laserColor = col
            };
        }

        /// <summary>
        /// Updates the laser line in world space across the width of the track at WR position.
        /// </summary>
        public void UpdateProjectedLaser(
            Vector3 trackCenterAtWRPos,
            Vector3 trackRightDir,
            float trackTotalWidthMeters,
            float eventTotalDistance,
            float worldRecordTime,
            float elapsedTime,
            float athleteDistance,
            float athleteSpeed)
        {
            _telemetry = CalculatePace(eventTotalDistance, worldRecordTime, elapsedTime, athleteDistance, athleteSpeed);

            if (_lineRenderer != null)
            {
                Vector3 pLeft = trackCenterAtWRPos - trackRightDir * (trackTotalWidthMeters * 0.5f) + Vector3.up * 0.03f;
                Vector3 pRight = trackCenterAtWRPos + trackRightDir * (trackTotalWidthMeters * 0.5f) + Vector3.up * 0.03f;

                _lineRenderer.SetPosition(0, pLeft);
                _lineRenderer.SetPosition(1, pRight);
                _lineRenderer.startColor = _telemetry.laserColor;
                _lineRenderer.endColor = _telemetry.laserColor;
            }
        }
    }
}
