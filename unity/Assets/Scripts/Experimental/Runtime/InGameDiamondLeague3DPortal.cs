using System;
using UnityEngine;

namespace RunCyra.World
{
    /// <summary>
    /// AAA In-Game 3D Diamond League Portal & World Tour Pavilion.
    /// Manages the physical 3D Diamond League entrance archway and global tour portal within the Unity game world:
    /// 14 Diamond League cities hologram, qualification point standings, Diamond Trophy showcase, and direct race launch into 3D stadium.
    /// </summary>
    public class InGameDiamondLeague3DPortal : MonoBehaviour
    {
        [System.Serializable]
        public struct DiamondPortalState
        {
            public string currentCity;           // "Monaco (Herculis)"
            public int tourMeetIndex;            // 1 to 14
            public int athletePoints;            // e.g. 32 pts
            public int prizeMoneyUsd;            // e.g. $30,000
            public bool isDiamondFinalQualified; // >= 16 pts
            public bool isPortalActiveInWorld;
            public string tourPortalReport;
        }

        [Header("3D Portal References")]
        public Transform diamondTrophyHologram;
        public float trophySpinSpeed = 30.0f;

        private void Update()
        {
            if (diamondTrophyHologram != null)
            {
                diamondTrophyHologram.Rotate(0f, trophySpinSpeed * Time.deltaTime, 0f, Space.World);
            }
        }

        public static readonly string[] DiamondLeagueCities = new[]
        {
            "Doha", "Eugene (Prefontaine)", "Oslo (Bislett)", "Stockholm (Bauhaus)",
            "Paris", "Monaco (Herculis)", "London", "Chorzów (Kamila Skolimowska)",
            "Lausanne (Athletissima)", "Rome (Golden Gala)", "Zurich (Weltklasse)", "Brussels (Van Damme)"
        };

        /// <summary>
        /// Pure static calculation of Diamond League 3D portal state.
        /// </summary>
        public static DiamondPortalState EvaluateDiamondPortal(
            int meetIndex = 6,
            int points = 32,
            int prizeUsd = 30000)
        {
            int idx = Mathf.Clamp(meetIndex, 1, DiamondLeagueCities.Length);
            string city = DiamondLeagueCities[idx - 1];
            bool qualified = points >= 16;

            string report = $"3D DIAMOND LEAGUE PORTAL: City: {city} (Meet #{idx}) | Standings: {points} Pts | Prize Pool: ${prizeUsd:N0} [{(qualified ? "QUALIFIED FOR DIAMOND FINAL" : "QUALIFYING IN PROGRESS")}]";

            return new DiamondPortalState
            {
                currentCity = city,
                tourMeetIndex = idx,
                athletePoints = points,
                prizeMoneyUsd = prizeUsd,
                isDiamondFinalQualified = qualified,
                isPortalActiveInWorld = true,
                tourPortalReport = report
            };
        }
    }
}
