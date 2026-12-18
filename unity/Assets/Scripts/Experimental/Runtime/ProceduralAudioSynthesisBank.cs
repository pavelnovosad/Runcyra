using System;
using UnityEngine;

namespace RunCyra.Audio
{
    /// <summary>
    /// AAA Procedural Audio Waveform Synthesis Bank.
    /// Synthesizes dynamic sound effect samples (WAV PCM buffers) for athletic impacts:
    /// Javelin turf impalement, Pole Vault fiberglass flex & snap, Relay baton changeover slap,
    /// and victory stadium fireworks.
    /// </summary>
    public static class ProceduralAudioSynthesisBank
    {
        public const int SampleRate = 22050; // High-efficiency mobile audio rate

        /// <summary>
        /// Synthesizes a realistic audio buffer for Javelin ground impalement (thud + metallic vibration).
        /// </summary>
        public static float[] SynthesizeJavelinImpale(float durationSec = 0.45f)
        {
            int totalSamples = Mathf.RoundToInt(SampleRate * durationSec);
            float[] buffer = new float[totalSamples];

            for (int i = 0; i < totalSamples; i++)
            {
                float t = i / (float)SampleRate;
                float envelope = Mathf.Exp(-12f * t);

                // 85Hz low ground impact + 420Hz metal shaft vibration
                float thud = Mathf.Sin(2f * Mathf.PI * 85f * t);
                float shaftRing = Mathf.Sin(2f * Mathf.PI * 420f * t) * Mathf.Exp(-8f * t);

                buffer[i] = (thud * 0.7f + shaftRing * 0.3f) * envelope;
            }

            return buffer;
        }

        /// <summary>
        /// Synthesizes Pole Vault fiberglass flex tension building into a recoil snap.
        /// </summary>
        public static float[] SynthesizePoleVaultFlexSnap(float durationSec = 0.60f)
        {
            int totalSamples = Mathf.RoundToInt(SampleRate * durationSec);
            float[] buffer = new float[totalSamples];

            for (int i = 0; i < totalSamples; i++)
            {
                float t = i / (float)SampleRate;
                
                // Rising frequency tension whine (120Hz to 380Hz) followed by sudden release snap at t=0.45s
                if (t < 0.45f)
                {
                    float pitch = Mathf.Lerp(120f, 380f, t / 0.45f);
                    float flexAmp = (t / 0.45f) * 0.4f;
                    buffer[i] = Mathf.Sin(2f * Mathf.PI * pitch * t) * flexAmp;
                }
                else
                {
                    float snapT = t - 0.45f;
                    float snapEnv = Mathf.Exp(-22f * snapT);
                    float snapWave = Mathf.Sin(2f * Mathf.PI * 650f * snapT);
                    buffer[i] = snapWave * snapEnv * 0.95f;
                }
            }

            return buffer;
        }

        /// <summary>
        /// Synthesizes sharp relay baton handoff impact.
        /// </summary>
        public static float[] SynthesizeRelayBatonSnap(float durationSec = 0.15f)
        {
            int totalSamples = Mathf.RoundToInt(SampleRate * durationSec);
            float[] buffer = new float[totalSamples];

            for (int i = 0; i < totalSamples; i++)
            {
                float t = i / (float)SampleRate;
                float envelope = Mathf.Exp(-35f * t);
                float slap = Mathf.Sin(2f * Mathf.PI * 950f * t);
                buffer[i] = slap * envelope * 0.90f;
            }

            return buffer;
        }

        /// <summary>
        /// Synthesizes stadium celebration fireworks boom.
        /// </summary>
        public static float[] SynthesizeFireworksBoom(float durationSec = 1.20f)
        {
            int totalSamples = Mathf.RoundToInt(SampleRate * durationSec);
            float[] buffer = new float[totalSamples];

            var rng = new System.Random(42);
            for (int i = 0; i < totalSamples; i++)
            {
                float t = i / (float)SampleRate;
                float env = Mathf.Exp(-3.5f * t);
                float noise = (float)(rng.NextDouble() * 2.0 - 1.0);
                float lowBoom = Mathf.Sin(2f * Mathf.PI * 55f * t);
                buffer[i] = (lowBoom * 0.65f + noise * 0.35f) * env;
            }

            return buffer;
        }
    }
}
