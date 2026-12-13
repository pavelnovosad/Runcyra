using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class FieldScoreboardDynamics
    {
        public string activeAthleteName = "Czech Republic - Athlete";
        public string activeDiscipline = "High Jump Final";
        public float currentBarHeightOrDistanceM = 2.38f;
        public string attemptHistoryPattern = "O | O | XO | XXX"; // Jump attempt symbols
        public bool isNewLeadingMark = true; // Gold medal position
        public float ledLuminanceNits = 6200.0f; // High-brightness matrix
    }

    /// <summary>
    /// Master Infield Real-Time Dynamic LED Scoreboard Telemetry Engine.
    /// Simulates mobile field sector scoreboard pylons at high jump, pole vault, and throwing sectors:
    /// dynamically renders athlete names, country flags, attempt progress (O/X/-), and distance marks.
    /// </summary>
    public class InfieldFieldEventScoreboardEngine : MonoBehaviour
    {
        public static InfieldFieldEventScoreboardEngine Instance { get; private set; }

        [Header("Scoreboard Telemetry")]
        public FieldScoreboardDynamics activeScoreboard = new FieldScoreboardDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FieldScoreboardDynamics UpdateSectorScoreboard(
            string athlete,
            string discipline,
            float markM,
            string attemptPattern,
            bool isLeader)
        {
            activeScoreboard.activeAthleteName = athlete;
            activeScoreboard.activeDiscipline = discipline;
            activeScoreboard.currentBarHeightOrDistanceM = markM;
            activeScoreboard.attemptHistoryPattern = attemptPattern;
            activeScoreboard.isNewLeadingMark = isLeader;

            Debug.Log($"[Infield Scoreboard Realism] 📊 SEKTOROVÝ LED VÝSLEDKOVÝ PYLON: Atlet: {athlete} ({discipline}) | Pokus: {markM:F2} m [{attemptPattern}] | Vedoucí pozice: {(isLeader ? "ANO (1. MÍSTO)" : "NE")}!");
            return activeScoreboard;
        }
    }
}
