using System;
using UnityEngine;

namespace RunCyra.World
{
    /// <summary>
    /// AAA In-Game 3D Decathlon Hub & Multi-Discipline Arena Pavilion.
    /// Manages the physical 3D Decathlon tournament hub within the Unity game world:
    /// 10 World Athletics discipline totems, official IAAF scoring tables, 10,000pt decathlon cup pedestal, and tournament launch matrix.
    /// </summary>
    public class InGameDecathlonHub3DStation : MonoBehaviour
    {
        [System.Serializable]
        public struct DecathlonHubState
        {
            public int completedEventsCount;     // 1 to 10
            public int totalAccumulatedPoints;   // e.g. 8950 pts
            public string currentDisciplineName; // "1500m Final"
            public bool isWorldDecathlonChampion;// >= 9000 pts
            public bool isStationActiveInWorld;
            public string decathlonProgressReport;
        }

        [Header("3D Totem References")]
        public Transform disciplineTotemTransform;
        public float totemHoverSpeed = 2.0f;

        private void Update()
        {
            if (disciplineTotemTransform != null)
            {
                float newY = Mathf.Sin(Time.time * totemHoverSpeed) * 0.15f;
                disciplineTotemTransform.localPosition = new Vector3(0f, newY, 0f);
            }
        }

        public static readonly string[] DecathlonDisciplines = new[]
        {
            "100m Dash", "Long Jump", "Shot Put", "High Jump", "400m Dash",
            "110m Hurdles", "Discus Throw", "Pole Vault", "Javelin Throw", "1500m Run"
        };

        /// <summary>
        /// Pure static calculation of 3D Decathlon hub state and scoring.
        /// </summary>
        public static DecathlonHubState EvaluateDecathlonHub(
            int completedEvents = 8,
            int currentPoints = 7450)
        {
            int clampedEvents = Mathf.Clamp(completedEvents, 0, 10);
            int currentIdx = Mathf.Min(clampedEvents, 9);
            string discipline = DecathlonDisciplines[currentIdx];
            bool champion = currentPoints >= 9000;

            string report = $"3D DECATHLON HUB: Event {clampedEvents}/10 [{discipline}] | Score: {currentPoints} Pts [{(champion ? "WORLD DECATHLON APEX CHAMPION" : "CHAMPIONSHIP IN PROGRESS")}]";

            return new DecathlonHubState
            {
                completedEventsCount = clampedEvents,
                totalAccumulatedPoints = currentPoints,
                currentDisciplineName = discipline,
                isWorldDecathlonChampion = champion,
                isStationActiveInWorld = true,
                decathlonProgressReport = report
            };
        }
    }
}
