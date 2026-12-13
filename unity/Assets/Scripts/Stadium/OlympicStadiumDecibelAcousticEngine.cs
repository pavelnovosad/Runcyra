using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class StadiumDecibelTelemetry
    {
        public float currentSplDba = 62.5f;       // Instantaneous sound pressure level in dBA
        public float peakHoldDba = 62.5f;         // Peak hold meter level
        public float acousticPressurePascals = 0.026f; // Physical acoustic pressure (Pa)
        public string splZoneLabel = "Calm Ambient";  // Calm, Electric, Thunder, Olympic Roar
        public Color splLedColor = new Color(0.2f, 0.85f, 0.3f, 1f); // LED bar color
        public bool isPeakOverdrive = false;      // True if exceeding 105 dBA
    }

    /// <summary>
    /// Master Olympic Stadium Decibel Sound Pressure Level (SPL) & Acoustic Atmosphere Engine.
    /// Simulates real-time arena acoustics (55 dBA ambient murmurs, 85 dBA rhythmic cadence clapping,
    /// 102 dBA home-stretch roar, and 120+ dBA Olympic world-record eruption) with physical sound pressure (Pa)
    /// calculations and dynamic LED visualizer feedback on the stadium jumbotron.
    /// </summary>
    public class OlympicStadiumDecibelAcousticEngine : MonoBehaviour
    {
        public static OlympicStadiumDecibelAcousticEngine Instance { get; private set; }

        private const float ReferencePressurePascals = 20e-6f; // 20 µPa auditory threshold

        [Header("Live Sound Pressure Telemetry")]
        public StadiumDecibelTelemetry activeTelemetry = new StadiumDecibelTelemetry();

        private float _peakDecayTimer = 0f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        private void Update()
        {
            // Peak hold decay over time
            if (activeTelemetry.peakHoldDba > activeTelemetry.currentSplDba)
            {
                _peakDecayTimer += Time.deltaTime;
                if (_peakDecayTimer >= 1.5f)
                {
                    activeTelemetry.peakHoldDba = Mathf.MoveTowards(activeTelemetry.peakHoldDba, activeTelemetry.currentSplDba, 12f * Time.deltaTime);
                }
            }
        }

        /// <summary>
        /// Pure static calculation of stadium sound pressure level in dBA and acoustic pressure in Pascals.
        /// </summary>
        public static StadiumDecibelTelemetry CalculateSpl(
            float excitement01,
            float athleteVelocityMps = 0f,
            bool isRhythmicClapping = false,
            bool isRecordOrGold = false,
            int stadiumCapacity = 60000)
        {
            // Base murmur scales from 58 dBA to 72 dBA depending on stadium capacity
            float capacityFactor = Mathf.Clamp01(stadiumCapacity / 80000f);
            float baseMurmur = Mathf.Lerp(55f, 68f, capacityFactor);

            // Excitement curve
            float excitementDba = Mathf.Pow(Mathf.Clamp01(excitement01), 1.35f) * 32f;

            // Velocity boost (cheers as runner accelerates into home straight)
            float speedBoost = Mathf.Clamp(athleteVelocityMps * 0.95f, 0f, 11f);

            // Rhythmic clapping (synchronized clapping pulses generate ~82-88 dBA)
            float clappingBoost = isRhythmicClapping ? 14.5f : 0f;

            // World record or Olympic gold medal roar
            float eruptionBoost = isRecordOrGold ? 22.0f : 0f;

            float totalDba = Mathf.Clamp(baseMurmur + excitementDba + speedBoost + clappingBoost + eruptionBoost, 50f, 124f);

            // Acoustic sound pressure P = P0 * 10^(dBA / 20)
            float pressurePa = ReferencePressurePascals * Mathf.Pow(10f, totalDba / 20f);

            // LED zone classification
            string zone;
            Color ledColor;
            bool overdrive = totalDba >= 105.0f;

            if (totalDba >= 110.0f)
            {
                zone = "OLYMPIC GOLDEN ROAR";
                ledColor = new Color(1.0f, 0.84f, 0.0f, 1f); // Gold
            }
            else if (totalDba >= 95.0f)
            {
                zone = "THUNDER HOME-STRETCH";
                ledColor = new Color(0.95f, 0.22f, 0.15f, 1f); // Red
            }
            else if (totalDba >= 78.0f)
            {
                zone = "ELECTRIC CADENCE";
                ledColor = new Color(0.98f, 0.72f, 0.12f, 1f); // Amber
            }
            else
            {
                zone = "CALM ARENA AMBIENT";
                ledColor = new Color(0.18f, 0.85f, 0.35f, 1f); // Green
            }

            return new StadiumDecibelTelemetry
            {
                currentSplDba = Mathf.Round(totalDba * 10f) / 10f,
                peakHoldDba = Mathf.Round(totalDba * 10f) / 10f,
                acousticPressurePascals = pressurePa,
                splZoneLabel = zone,
                splLedColor = ledColor,
                isPeakOverdrive = overdrive
            };
        }

        /// <summary>
        /// Registers a sound pressure surge and broadcasts it to the stadium Jumbotron.
        /// </summary>
        public StadiumDecibelTelemetry RegisterAcousticSurge(float excitement01, float athleteVelocityMps, bool isRhythmicClapping, bool isRecordOrGold)
        {
            var result = CalculateSpl(excitement01, athleteVelocityMps, isRhythmicClapping, isRecordOrGold);
            activeTelemetry.currentSplDba = result.currentSplDba;
            if (result.currentSplDba > activeTelemetry.peakHoldDba)
            {
                activeTelemetry.peakHoldDba = result.currentSplDba;
                _peakDecayTimer = 0f;
            }
            activeTelemetry.acousticPressurePascals = result.acousticPressurePascals;
            activeTelemetry.splZoneLabel = result.splZoneLabel;
            activeTelemetry.splLedColor = result.splLedColor;
            activeTelemetry.isPeakOverdrive = result.isPeakOverdrive;

            // Broadcast to mega jumbotron
            MegaJumbotronBroadcastEngine.Instance?.TriggerReplaySequence(
                $"Stadium Sound Level: {result.splZoneLabel}",
                result.currentSplDba);

            Debug.Log($"[Stadium SPL] 📢 HLUKOMĚR STADIONU: {result.currentSplDba:F1} dBA ({result.splZoneLabel}) | Akustický tlak: {result.acousticPressurePascals:F3} Pa | Špička: {activeTelemetry.peakHoldDba:F1} dBA");
            return activeTelemetry;
        }

        /// <summary>
        /// Assembles a procedural trackside decibel meter totem pylon with tiered LED indicator lights.
        /// </summary>
        public static GameObject BuildDecibelMeterTotem()
        {
            var totem = new GameObject("DecibelMeterTotem");
            // Base pedestal
            var baseGo = GameObject.CreatePrimitive(PrimitiveType.Cube);
            baseGo.name = "TotemBase";
            baseGo.transform.SetParent(totem.transform, false);
            baseGo.transform.localPosition = new Vector3(0f, 0.2f, 0f);
            baseGo.transform.localScale = new Vector3(0.8f, 0.4f, 0.8f);

            // Vertical column
            var mastGo = GameObject.CreatePrimitive(PrimitiveType.Cube);
            mastGo.name = "TotemColumn";
            mastGo.transform.SetParent(totem.transform, false);
            mastGo.transform.localPosition = new Vector3(0f, 2.0f, 0f);
            mastGo.transform.localScale = new Vector3(0.4f, 3.2f, 0.3f);

            // LED Segment Display Board
            var boardGo = GameObject.CreatePrimitive(PrimitiveType.Cube);
            boardGo.name = "DecibelLedBar";
            boardGo.transform.SetParent(totem.transform, false);
            boardGo.transform.localPosition = new Vector3(0f, 2.2f, 0.18f);
            boardGo.transform.localScale = new Vector3(0.28f, 2.5f, 0.08f);

            return totem;
        }
    }
}
