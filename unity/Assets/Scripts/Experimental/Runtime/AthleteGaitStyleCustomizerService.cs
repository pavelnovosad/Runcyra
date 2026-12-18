using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Athlete Locomotion Gait Style & Biomechanical Customizer.
    /// Manages unique running locomotion archetypes (Power Bounder, Rapid Piston, Smooth Glider),
    /// adjusting stride length, step frequency, ground contact time, and arm carriage geometry.
    /// </summary>
    public class AthleteGaitStyleCustomizerService : MonoBehaviour
    {
        public enum LocomotionGaitArchetype
        {
            PowerBounder, // Bolt Style: Massive 2.55m stride length, high knee lift
            RapidPiston,  // Coleman Style: Rapid 5.2 Hz cadence, violent arm drive
            SmoothGlider  // Lyles Style: Relaxed shoulders, progressive acceleration curve
        }

        [System.Serializable]
        public struct GaitKinematicProfile
        {
            public LocomotionGaitArchetype archetype;
            public float strideLengthMultiplier;    // 0.90x to 1.18x
            public float cadenceFrequencyMultiplier;// 0.88x to 1.15x
            public float groundContactTimeModifierMs;// -12ms to +8ms
            public float armDriveAmplitudeDegrees;  // 65° to 95°
            public string gaitStyleDescription;
        }

        /// <summary>
        /// Pure static calculation of locomotion gait parameters based on chosen archetype.
        /// </summary>
        public static GaitKinematicProfile GetGaitProfile(LocomotionGaitArchetype type)
        {
            float strideMult;
            float cadenceMult;
            float gctDelta;
            float armAmp;
            string desc;

            switch (type)
            {
                case LocomotionGaitArchetype.PowerBounder:
                    strideMult = 1.15f;
                    cadenceMult = 0.92f;
                    gctDelta = 6.0f; // Slightly longer ground contact to exert massive force
                    armAmp = 92.0f;
                    desc = "Power Bounder (Bolt Style): Massive 2.50m+ Stride Length & High Knee Lift";
                    break;

                case LocomotionGaitArchetype.RapidPiston:
                    strideMult = 0.92f;
                    cadenceMult = 1.14f;
                    gctDelta = -10.0f; // Ultra-fast quick pop off the track
                    armAmp = 74.0f;
                    desc = "Rapid Piston (Coleman Style): Explosive 5.0+ Hz Stride Cadence";
                    break;

                case LocomotionGaitArchetype.SmoothGlider:
                default:
                    strideMult = 1.04f;
                    cadenceMult = 1.02f;
                    gctDelta = -2.0f;
                    armAmp = 82.0f;
                    desc = "Smooth Glider (Lyles Style): Harmonic Cadence & Fluid Relaxation";
                    break;
            }

            return new GaitKinematicProfile
            {
                archetype = type,
                strideLengthMultiplier = strideMult,
                cadenceFrequencyMultiplier = cadenceMult,
                groundContactTimeModifierMs = gctDelta,
                armDriveAmplitudeDegrees = armAmp,
                gaitStyleDescription = desc
            };
        }
    }
}
