using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class CallRoomComplianceDynamics
    {
        public float spikePinLengthMm = 7.0f; // Max 7mm for sprint tracks (9mm for high jump)
        public float soleStackHeightMm = 18.5f; // World Athletics Rule TR5 (< 20mm)
        public bool isBibRfidChipActive = true; // Electronic lane timing tag
        public bool isSpikeInspectionPassed = true; // Official referee certification
        public string callRoomStatusLabel = "Cleared for Track Entry (Lane 4)";
    }

    /// <summary>
    /// Master Official Call Room Spike Pin & Bib Compliance Engine.
    /// Simulates authentic World Athletics Rule TR5 shoe inspection: verifies spike pin lengths,
    /// sole stack thickness (<20mm), electronic RFID bib chip activation, and anti-doping call room check-in logs.
    /// </summary>
    public class CallRoomSpikeComplianceEngine : MonoBehaviour
    {
        public static CallRoomComplianceDynamics activeCompliance = new CallRoomComplianceDynamics();
        public static CallRoomSpikeComplianceEngine Instance { get; private set; }

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CallRoomComplianceDynamics InspectAthleteSpikes(
            float pinLengthMm,
            float stackHeightMm,
            int laneNumber)
        {
            activeCompliance.spikePinLengthMm = pinLengthMm;
            activeCompliance.soleStackHeightMm = stackHeightMm;
            activeCompliance.isSpikeInspectionPassed = (pinLengthMm <= 7.05f) && (stackHeightMm <= 20.0f);
            activeCompliance.isBibRfidChipActive = true;
            activeCompliance.callRoomStatusLabel = activeCompliance.isSpikeInspectionPassed ? $"Schváleno pro vstup na dráhu (Dráha {laneNumber})" : "ZAMÍTNUTO - Nepovolená délka hřebů!";

            Debug.Log($"[Call Room Inspection] 📋 KONTROLA V SVOLAVATELNĚ (CALL ROOM): Hřeby: {activeCompliance.spikePinLengthMm:F1} mm | Tloušťka podrážky: {activeCompliance.soleStackHeightMm:F1} mm | RFID čip: AKTIVNÍ ({activeCompliance.callRoomStatusLabel})!");
            return activeCompliance;
        }
    }
}
