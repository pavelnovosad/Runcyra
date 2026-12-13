using System;
using UnityEngine;

namespace RunCyra.Audio
{
    /// <summary>
    /// AAA Advanced Tactile Haptic Pulse Engine for Mobile Devices.
    /// Synthesizes multi-channel tactile vibration patterns for iOS CoreHaptics & Android VibrationEffect:
    /// Pre-race heartbeat thumping syncing with athlete BPM, explosive starter pistol recoil kick,
    /// alternating left/right footstrike cadence pulses, and crossbar tickle vibrations.
    /// </summary>
    public class AdvancedTactileHapticPulseEngine : MonoBehaviour
    {
        public enum HapticEventPattern
        {
            PreRaceHeartbeat,
            StarterPistolGunshotKick,
            LeftFootstrikeImpact,
            RightFootstrikeImpact,
            CrossbarLightBrushBuzz,
            WorldRecordVictoryConfettiPulse
        }

        [System.Serializable]
        public struct HapticCommandPayload
        {
            public HapticEventPattern pattern;
            public float vibrationIntensity01;  // 0.0 to 1.0
            public float pulseDurationMs;       // 15ms to 250ms
            public float frequencyHz;           // Sharp tick (220Hz) vs Low rumble (60Hz)
            public string deviceApiPayloadJson; // Ready to dispatch to Flutter bridge
        }

        /// <summary>
        /// Pure static generator of tactile haptic command payloads.
        /// </summary>
        public static HapticCommandPayload GenerateHapticPulse(
            HapticEventPattern pattern,
            float athleteHeartRateBpm = 140f)
        {
            float intensity;
            float duration;
            float freq;

            switch (pattern)
            {
                case HapticEventPattern.StarterPistolGunshotKick:
                    intensity = 1.0f;
                    duration = 38f;
                    freq = 240f; // High sharp transient snap
                    break;

                case HapticEventPattern.PreRaceHeartbeat:
                    float bpmInterval = (60f / Mathf.Max(60f, athleteHeartRateBpm)) * 1000f;
                    intensity = 0.65f;
                    duration = 45f;
                    freq = 75f; // Low visceral chest thump
                    break;

                case HapticEventPattern.LeftFootstrikeImpact:
                case HapticEventPattern.RightFootstrikeImpact:
                    intensity = 0.45f;
                    duration = 22f;
                    freq = 160f;
                    break;

                case HapticEventPattern.CrossbarLightBrushBuzz:
                    intensity = 0.35f;
                    duration = 120f;
                    freq = 190f; // Rapid flutter buzz
                    break;

                case HapticEventPattern.WorldRecordVictoryConfettiPulse:
                default:
                    intensity = 0.85f;
                    duration = 200f;
                    freq = 120f;
                    break;
            }

            string json = $"{{\"pattern\":\"{pattern}\",\"intensity\":{intensity:F2},\"durationMs\":{duration:F0},\"freqHz\":{freq:F0}}}";

            return new HapticCommandPayload
            {
                pattern = pattern,
                vibrationIntensity01 = intensity,
                pulseDurationMs = duration,
                frequencyHz = freq,
                deviceApiPayloadJson = json
            };
        }
    }
}
