using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Broadcast Camera Motion, Organic Shake & SpiderCam Dynamics Director.
    /// Simulates starter pistol gunshot shockwaves, massive crowd cheer vibrations,
    /// high-speed SpiderCam cable sway damping, and finish-line photofinish impact punches.
    /// </summary>
    public class CameraMotionShakeDirector : MonoBehaviour
    {
        public enum CameraShakeSource
        {
            None,
            StarterPistolGunshot,
            CrowdRoarVibration,
            SpiderCamHighSpeedSway,
            JavelinImpactThump
        }

        [System.Serializable]
        public struct CameraMotionOffset
        {
            public Vector3 positionOffsetMeters;
            public Vector3 rotationOffsetDegrees;
            public float traumaLevel01;          // Decaying trauma intensity
            public float fovKickDegrees;         // Sudden zoom punch (e.g. -1.5 deg on gunshot)
            public string shakeDescription;
        }

        /// <summary>
        /// Pure static calculation of camera shake offsets given time, frequency and source.
        /// </summary>
        public static CameraMotionOffset CalculateCameraMotion(
            CameraShakeSource source,
            float timeSinceTriggerSec,
            float cameraTrackingSpeedMps)
        {
            if (source == CameraShakeSource.None || timeSinceTriggerSec > 2.5f)
            {
                return new CameraMotionOffset
                {
                    positionOffsetMeters = Vector3.zero,
                    rotationOffsetDegrees = Vector3.zero,
                    traumaLevel01 = 0f,
                    fovKickDegrees = 0f,
                    shakeDescription = "Smooth Steady-Cam"
                };
            }

            float t = Mathf.Max(0f, timeSinceTriggerSec);
            float trauma;
            Vector3 posOffset = Vector3.zero;
            Vector3 rotOffset = Vector3.zero;
            float fovKick = 0f;
            string desc;

            switch (source)
            {
                case CameraShakeSource.StarterPistolGunshot:
                    trauma = Mathf.Exp(-14f * t); // Extremely sharp transient kick
                    posOffset = new Vector3(Mathf.Sin(t * 45f) * 0.04f, -Mathf.Cos(t * 55f) * 0.06f, 0f) * trauma;
                    rotOffset = new Vector3(-1.2f, Mathf.Sin(t * 40f) * 0.8f, 0f) * trauma;
                    fovKick = -1.8f * trauma;
                    desc = "Starter Pistol Shot Shockwave";
                    break;

                case CameraShakeSource.CrowdRoarVibration:
                    trauma = Mathf.Clamp01(1.0f - (t / 2.0f)); // Low-frequency sustained roar
                    posOffset = new Vector3(Mathf.Sin(t * 18f) * 0.025f, Mathf.Cos(t * 22f) * 0.035f, 0f) * trauma;
                    rotOffset = new Vector3(Mathf.Sin(t * 15f) * 0.4f, Mathf.Cos(t * 19f) * 0.4f, 0f) * trauma;
                    desc = "80k Crowd Roar Arena Vibration";
                    break;

                case CameraShakeSource.SpiderCamHighSpeedSway:
                    trauma = Mathf.Clamp01(cameraTrackingSpeedMps / 12f);
                    posOffset = new Vector3(Mathf.Sin(t * 3.5f) * 0.08f, Mathf.Cos(t * 4.2f) * 0.05f, 0f) * trauma;
                    rotOffset = new Vector3(0f, Mathf.Sin(t * 2.8f) * 0.6f, Mathf.Cos(t * 3.1f) * 0.3f) * trauma;
                    desc = "SpiderCam High-Velocity Cable Sway";
                    break;

                case CameraShakeSource.JavelinImpactThump:
                default:
                    trauma = Mathf.Exp(-9f * t);
                    posOffset = new Vector3(0f, -Mathf.Cos(t * 30f) * 0.05f, 0f) * trauma;
                    rotOffset = new Vector3(0.8f, 0f, 0f) * trauma;
                    desc = "Javelin Ground Impalement Thump";
                    break;
            }

            return new CameraMotionOffset
            {
                positionOffsetMeters = posOffset,
                rotationOffsetDegrees = rotOffset,
                traumaLevel01 = trauma,
                fovKickDegrees = fovKick,
                shakeDescription = desc
            };
        }
    }
}
