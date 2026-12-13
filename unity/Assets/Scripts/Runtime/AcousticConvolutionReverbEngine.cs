using System;
using UnityEngine;

namespace RunCyra.Audio
{
    /// <summary>
    /// AAA Physical Stadium Acoustic Convolution & Impulse Reverb Engine.
    /// Simulates open-air vs domed stadium reflection delays (t = 2d / 343 m/s),
    /// RT60 reverberation decay times, concrete stand flutter echoes, and atmospheric high-frequency damping.
    /// </summary>
    public class AcousticConvolutionReverbEngine : MonoBehaviour
    {
        public enum StadiumArchitectureAcousticType
        {
            OpenAirClassic,     // Low reverb (RT60 ~ 1.2s)
            TieredBowlColosseum,// Medium reverb (RT60 ~ 2.2s, distinct slapback)
            RetractableRoofDome // High reverb (RT60 ~ 3.6s, thunderous booming)
        }

        [System.Serializable]
        public struct StadiumAcousticProfile
        {
            public StadiumArchitectureAcousticType acousticType;
            public float primaryEchoDelayMs;     // Slapback echo delay (e.g. 260ms)
            public float rt60DecayTimeSeconds;   // 1.2s to 3.8s
            public float highFreqAirDamping01;   // 8kHz+ air absorption
            public float starterGunSlapbackGain; // Loudness of gunshot echo
            public float crowdReverbDiffusion;  // Spaciousness multiplier
            public string acousticDescription;
        }

        /// <summary>
        /// Pure static calculation of stadium acoustic convolution parameters.
        /// </summary>
        public static StadiumAcousticProfile CalculateStadiumAcoustics(
            StadiumArchitectureAcousticType type,
            float trackToStandDistanceMeters = 45f,
            float relativeHumidityPct = 50f)
        {
            float speedOfSound = 343f; // m/s at 20°C
            float echoDelay = (2.0f * trackToStandDistanceMeters / speedOfSound) * 1000f; // in ms

            float rt60;
            float airDamp;
            float slapbackGain;
            float diffusion;
            string desc;

            switch (type)
            {
                case StadiumArchitectureAcousticType.RetractableRoofDome:
                    rt60 = 3.65f;
                    airDamp = 0.45f;
                    slapbackGain = 0.85f;
                    diffusion = 0.95f;
                    desc = "Domed Arena: Thunderous Reverberation (RT60 3.65s, High Diffusion)";
                    break;

                case StadiumArchitectureAcousticType.TieredBowlColosseum:
                    rt60 = 2.20f;
                    airDamp = 0.65f;
                    slapbackGain = 0.65f;
                    diffusion = 0.75f;
                    desc = "Tiered Bowl Stadium: Crisp Slapback Echo (RT60 2.20s)";
                    break;

                case StadiumArchitectureAcousticType.OpenAirClassic:
                default:
                    rt60 = 1.25f;
                    airDamp = 0.80f;
                    slapbackGain = 0.35f;
                    diffusion = 0.45f;
                    desc = "Open-Air Arena: Fast Decay & Natural Atmospheric Dissipation (RT60 1.25s)";
                    break;
            }

            return new StadiumAcousticProfile
            {
                acousticType = type,
                primaryEchoDelayMs = echoDelay,
                rt60DecayTimeSeconds = rt60,
                highFreqAirDamping01 = airDamp,
                starterGunSlapbackGain = slapbackGain,
                crowdReverbDiffusion = diffusion,
                acousticDescription = desc
            };
        }
    }
}
