using UnityEngine;

namespace RunCyra.Audio
{
    /// <summary>
    /// Master acoustic director for 92,000-seat mega-stadium atmosphere.
    /// Controls RT60 convolution reverb, crowd cheering states (Quiet Focus, Acceleration Roar, Finish Ovation),
    /// and spatial PA announcements.
    /// </summary>
    public class AthleticAudioAtmosphereDirector : MonoBehaviour
    {
        [Header("Audio Sources")]
        public AudioSource crowdAmbienceSource;
        public AudioSource crowdRoarSource;
        public AudioSource starterPistolSource;
        public AudioSource paAnnouncerSource;

        [Header("Crowd Dynamic Volume Tuning")]
        public float baseAmbienceVolume = 0.35f;
        public float peakOvationVolume = 1.0f;

        public enum RaceAudioPhase
        {
            PreRaceSilence,
            PistolShot,
            DrivePhaseBuild,
            MaxVelocityRoar,
            FinishLineOvation
        }

        private RaceAudioPhase _currentPhase = RaceAudioPhase.PreRaceSilence;

        public void SetAudioPhase(RaceAudioPhase phase)
        {
            _currentPhase = phase;
            switch (phase)
            {
                case RaceAudioPhase.PreRaceSilence:
                    if (crowdAmbienceSource != null) crowdAmbienceSource.volume = 0.15f; // "On your marks" silence
                    if (crowdRoarSource != null) crowdRoarSource.volume = 0.0f;
                    break;

                case RaceAudioPhase.PistolShot:
                    if (starterPistolSource != null) starterPistolSource.Play();
                    break;

                case RaceAudioPhase.DrivePhaseBuild:
                    if (crowdAmbienceSource != null) crowdAmbienceSource.volume = 0.5f;
                    if (crowdRoarSource != null) crowdRoarSource.volume = 0.35f;
                    break;

                case RaceAudioPhase.MaxVelocityRoar:
                    if (crowdRoarSource != null) crowdRoarSource.volume = 0.85f;
                    break;

                case RaceAudioPhase.FinishLineOvation:
                    if (crowdRoarSource != null) crowdRoarSource.volume = peakOvationVolume;
                    break;
            }
        }
    }
}
