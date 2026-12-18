using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Start Information System (SIS) 1000 Hz Calibration Matrix & Transducer Auditor.
    /// Simulates official Olympic starting block SIS pressure sensor tare calibration:
    /// 1000 Hz microsecond force curve digitization, stadium sub-bass acoustic rumble suppression,
    /// and World Athletics TR16.8 compliance certification across all 8 competition lanes.
    /// </summary>
    public class StartInformationSystemCalibrationMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct SisCalibrationReport
        {
            public int laneNumber;               // 1 to 8
            public float tareBaselineOffsetNewtons;// e.g. 0.02 N (zero-point drift)
            public float transducerSampleRateHz; // 1000.0 Hz
            public float acousticRumbleRejectionDb;// -42.0 dB
            public bool isWorldAthleticsCertified;
            public string calibrationLogEntry;
        }

        /// <summary>
        /// Pure static calibration calculation for starting block SIS transducer channels.
        /// </summary>
        public static SisCalibrationReport CalibrateLaneChannel(
            int laneIndex,
            float sensorNoiseLevelNewtons = 0.05f)
        {
            int lane = Mathf.Clamp(laneIndex, 1, 8);
            float tare = Mathf.Clamp(sensorNoiseLevelNewtons * 0.2f, 0.001f, 0.05f);
            bool certified = tare < 0.04f;

            string log = certified
                ? $"SIS LANE {lane} CALIBRATED: 1000 Hz Piezo Stream | Tare Drift: {tare:F3} N | Noise Rejection: -42.5 dB [WA TR16.8 PASSED]"
                : $"SIS LANE {lane} FAULT: Baseline drift exceeds 0.040 N threshold! Recalibration required.";

            return new SisCalibrationReport
            {
                laneNumber = lane,
                tareBaselineOffsetNewtons = tare,
                transducerSampleRateHz = 1000.0f,
                acousticRumbleRejectionDb = -42.5f,
                isWorldAthleticsCertified = certified,
                calibrationLogEntry = log
            };
        }
    }
}
