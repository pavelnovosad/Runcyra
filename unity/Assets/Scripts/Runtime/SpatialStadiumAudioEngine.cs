using System;
using UnityEngine;

namespace RunCyra.Audio
{
    /// <summary>
    /// AAA Spatial 3D Stadium Audio & Dynamic Announcer Engine.
    /// Simulates acoustic reverberation matching stadium spectator tiers (5k to 90k),
    /// 3D opponent footstep spatial panning and distance attenuation,
    /// acoustic Doppler pitch shifts, and procedural stadium announcer broadcast calls.
    /// </summary>
    public class SpatialStadiumAudioEngine : MonoBehaviour
    {
        [System.Serializable]
        public struct SpatialAcousticProfile
        {
            public float reverbDecayTimeSec;    // 0.8s (open field) to 3.2s (enclosed arena)
            public float echoDelayMs;           // Sound reflection from far stands (80ms to 240ms)
            public float lowPassCutoffHz;       // Crowd atmospheric frequency filter
            public float stereoPanLeftRight;    // -1.0 (hard left) to +1.0 (hard right)
            public float footstepVolumeGain;    // Attenuated volume of trailing opponent
            public float dopplerPitchShift;     // Doppler pitch multiplier (0.92x to 1.08x)
            public string announcerCalloutText; // e.g. "RECORD PACE ON LANE 4!"
        }

        // ── Physical Speed of Sound ───────────────────────────────────────────
        public const float SpeedOfSoundMps = 343.0f; // at 20 deg Celsius

        /// <summary>
        /// Pure static calculation of 3D spatial audio parameters and announcer callouts.
        /// </summary>
        public static SpatialAcousticProfile CalculateSpatialAudio(
            Vector3 listenerCameraPos,
            Vector3 listenerForward,
            Vector3 soundSourcePos,
            Vector3 sourceVelocity,
            int stadiumCapacityTier,
            bool isRecordPace = false,
            string eventName = "100m")
        {
            // Relative position vector
            Vector3 relPos = soundSourcePos - listenerCameraPos;
            float dist = Mathf.Max(0.5f, relPos.magnitude);

            // Calculate stereo panning: Dot product with camera Right vector
            Vector3 camRight = Vector3.Cross(Vector3.up, listenerForward.normalized);
            float pan = Mathf.Clamp(Vector3.Dot(relPos.normalized, camRight), -1.0f, 1.0f);

            // Inverse square law distance attenuation (with minimum floor)
            float attenuation = Mathf.Clamp01(1.0f / (1.0f + (dist * 0.15f)));

            // Doppler shift calculation
            Vector3 relVel = sourceVelocity;
            float radialSpeed = Vector3.Dot(relVel, relPos.normalized);
            float doppler = Mathf.Clamp((SpeedOfSoundMps) / (SpeedOfSoundMps + radialSpeed), 0.90f, 1.10f);

            // Stadium acoustic reverb scaling by capacity
            float reverbDecay = 0.8f + (stadiumCapacityTier * 0.6f);
            float echoDelay = 60f + (stadiumCapacityTier * 45f);

            string announcer;
            if (isRecordPace)
            {
                announcer = $"THE STADIUM IS ON ITS FEET! RECORD PACE IN THE {eventName.ToUpperInvariant()}!";
            }
            else
            {
                announcer = $"COMING OFF THE BEND INTO THE HOME STRAIGHT!";
            }

            return new SpatialAcousticProfile
            {
                reverbDecayTimeSec = reverbDecay,
                echoDelayMs = echoDelay,
                lowPassCutoffHz = 14000f - (dist * 120f),
                stereoPanLeftRight = pan,
                footstepVolumeGain = attenuation,
                dopplerPitchShift = doppler,
                announcerCalloutText = announcer
            };
        }
    }
}
