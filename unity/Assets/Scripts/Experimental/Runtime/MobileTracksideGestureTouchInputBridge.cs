using System;
using UnityEngine;

namespace RunCyra.Bridge
{
    /// <summary>
    /// AAA Mobile Trackside Multi-Touch Gesture Input & Precision Rhythm Bridge.
    /// Processes mobile touch screen gestures: Swipe velocity (px/sec), angular launch flicks (0° to 90°),
    /// multi-finger block pressure hold, and rhythm tap millisecond accuracy (-50ms to +50ms Sweet Spot).
    /// </summary>
    public class MobileTracksideGestureTouchInputBridge : MonoBehaviour
    {
        public enum TouchGestureActionType
        {
            BlockPushHoldRelease,
            SprintRhythmCadenceTap,
            ThrowReleaseAngularFlick,
            PoleVaultPlantFlick
        }

        [System.Serializable]
        public struct ProcessedTouchGestureResult
        {
            public TouchGestureActionType actionType;
            public float normalizedPower01;         // 0.0 to 1.0
            public float gestureAngleDegrees;       // 0° to 90° for throws
            public float timingAccuracyDeltaMs;     // e.g. -4.2ms (ahead) or +8.1ms (late)
            public bool isPerfectSweetSpotHit;      // True if |deltaMs| <= 15ms
            public string gestureDiagnostic;
        }

        /// <summary>
        /// Pure static calculation of touch gesture swipe velocity, angular flick, and rhythm timing.
        /// </summary>
        public static ProcessedTouchGestureResult ProcessGesture(
            TouchGestureActionType action,
            float rawSwipeVelocityPixelsPerSec,
            Vector2 swipeStartPos,
            Vector2 swipeEndPos,
            float rhythmTapDeltaMs = 0f)
        {
            float power01 = Mathf.Clamp01(rawSwipeVelocityPixelsPerSec / 2500f);

            Vector2 delta = swipeEndPos - swipeStartPos;
            float angleDeg = Mathf.Abs(Mathf.Atan2(delta.y, delta.x) * Mathf.Rad2Deg);
            angleDeg = Mathf.Clamp(angleDeg, 0f, 90f);

            bool sweetSpot = Mathf.Abs(rhythmTapDeltaMs) <= 15.0f;

            string diag = sweetSpot
                ? $"PERFECT GESTURE: Power {power01 * 100:F0}% @ {angleDeg:F1}° | Timing: {rhythmTapDeltaMs:+0.0;-0.0}ms (SWEET SPOT)"
                : $"Gesture Processed: Power {power01 * 100:F0}% @ {angleDeg:F1}° | Timing: {rhythmTapDeltaMs:+0.0;-0.0}ms";

            return new ProcessedTouchGestureResult
            {
                actionType = action,
                normalizedPower01 = power01,
                gestureAngleDegrees = angleDeg,
                timingAccuracyDeltaMs = rhythmTapDeltaMs,
                isPerfectSweetSpotHit = sweetSpot,
                gestureDiagnostic = diag
            };
        }
    }
}
