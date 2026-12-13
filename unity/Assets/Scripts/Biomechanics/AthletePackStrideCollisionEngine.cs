using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class StrideInterferenceStatus
    {
        public float closestOpponentDistanceMeters = 2.5f;
        public float aerodynamicDraftingBonusPercent = 0.0f; // up to 18% drag reduction
        public bool isJostlingContactWarning = false;
        public bool isLaneInfractionDisqualified = false;
    }

    /// <summary>
    /// Master Multi-Athlete Sprint Pack Collision & Stride Phase Interference Engine.
    /// Simulates World Athletics Rule TR17.2: Obstructing, jostling, or lane incursions.
    /// Computes aerodynamic slipstream drafting benefits and proximity alert warnings.
    /// </summary>
    public class AthletePackStrideCollisionEngine : MonoBehaviour
    {
        public static AthletePackStrideCollisionEngine Instance { get; private set; }

        [Header("Pack Proximity Telemetry")]
        public StrideInterferenceStatus interferenceStatus = new StrideInterferenceStatus();
        public float minLegalElbowClearanceMeters = 0.35f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public StrideInterferenceStatus CheckRunnerInterference(Vector3 playerPos, Vector3 opponentPos, float playerLaneX, float trackBoundLaneWidth = 1.22f)
        {
            float distance = Vector3.Distance(playerPos, opponentPos);
            interferenceStatus.closestOpponentDistanceMeters = distance;

            // Slipstream aerodynamic drafting calculation (leading directly in front)
            float dz = opponentPos.z - playerPos.z;
            float dx = Mathf.Abs(opponentPos.x - playerPos.x);

            if (dz > 0.3f && dz < 2.5f && dx < 0.45f)
            {
                float draftFactor = 1.0f - (dz / 2.5f);
                interferenceStatus.aerodynamicDraftingBonusPercent = draftFactor * 18.0f; // Up to 18% drag reduction
            }
            else
            {
                interferenceStatus.aerodynamicDraftingBonusPercent = 0.0f;
            }

            // Elbow clearance & jostling
            interferenceStatus.isJostlingContactWarning = (distance < minLegalElbowClearanceMeters);

            // Lane infraction check
            float lateralDev = Mathf.Abs(playerPos.x - playerLaneX);
            interferenceStatus.isLaneInfractionDisqualified = (lateralDev > (trackBoundLaneWidth * 0.55f));

            if (interferenceStatus.isLaneInfractionDisqualified)
            {
                Debug.LogWarning("[PackCollision] ❌ DISKVALIFIKACE (TR17.2): Vyšlápnutí z dráhy!");
            }

            return interferenceStatus;
        }
    }
}
