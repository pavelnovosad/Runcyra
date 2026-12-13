using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    public enum OlympicDisciplineType
    {
        Sprint100m,
        Sprint200m,
        Hurdles110m,
        LongJump,
        HighJump,
        PoleVault,
        JavelinThrow,
        DiscusThrow,
        ShotPut,
        HammerThrow
    }

    [Serializable]
    public class DisciplineAttemptRecord
    {
        public int roundNumber;
        public float achievedMark; // in seconds (sprints) or meters (field)
        public float legalWindMps; // e.g. +1.4 m/s
        public bool isFoulOrMiss;
        public string note;
    }

    /// <summary>
    /// Master Multi-Discipline Olympic Athletics Tournament Engine.
    /// Manages official competition heats, rounds, attempts, legal wind readings (-2.0 to +2.0 m/s),
    /// and leaderboards across all 9 track & field disciplines.
    /// </summary>
    public class OlympicDisciplineTournamentEngine : MonoBehaviour
    {
        public static OlympicDisciplineTournamentEngine Instance { get; private set; }

        [Header("Current Active Discipline")]
        public OlympicDisciplineType currentDiscipline = OlympicDisciplineType.Sprint100m;
        public int currentRound = 1; // 1 to 6 for field events, Heats/Semis/Finals for sprints
        public float ambientWindMps = 0.8f; // World Athletics legal limit is +2.0 m/s

        [Header("Athlete Performance History")]
        public List<DisciplineAttemptRecord> attemptHistory = new List<DisciplineAttemptRecord>();
        public float personalBestMark = 0.0f;
        public float seasonBestMark = 0.0f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void StartTournamentEvent(OlympicDisciplineType discipline)
        {
            currentDiscipline = discipline;
            currentRound = 1;
            attemptHistory.Clear();
            ambientWindMps = UnityEngine.Random.Range(-1.2f, 1.8f);
            Debug.Log($"[Tournament] 🏆 Zahájena olympijská soutěž: {discipline} | Vítr: {ambientWindMps:+0.0;-0.0} m/s");
        }

        public DisciplineAttemptRecord RecordAttempt(float mark, bool isFoul = false)
        {
            var record = new DisciplineAttemptRecord {
                roundNumber = currentRound,
                achievedMark = mark,
                legalWindMps = ambientWindMps,
                isFoulOrMiss = isFoul,
                note = isFoul ? "❌ PŘEŠLAP / NEPLATNÝ POKUS" : $"✓ Platný výkon: {mark:F2} {(currentDiscipline == OlympicDisciplineType.Sprint100m || currentDiscipline == OlympicDisciplineType.Sprint200m || currentDiscipline == OlympicDisciplineType.Hurdles110m ? "s" : "m")}"
            };

            attemptHistory.Add(record);
            currentRound++;

            if (!isFoul)
            {
                if (personalBestMark == 0.0f || (IsSprint(currentDiscipline) ? mark < personalBestMark : mark > personalBestMark))
                {
                    personalBestMark = mark;
                    Debug.Log($"[Tournament] 🌟 NOVÝ OSOBNÍ REKORD (PB): {mark:F2}!");
                }
            }

            return record;
        }

        private bool IsSprint(OlympicDisciplineType disc)
        {
            return disc == OlympicDisciplineType.Sprint100m || disc == OlympicDisciplineType.Sprint200m || disc == OlympicDisciplineType.Hurdles110m;
        }
    }
}
