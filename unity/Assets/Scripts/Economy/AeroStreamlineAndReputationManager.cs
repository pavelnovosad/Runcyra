using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class GearAuthenticityCertificate
    {
        public string certificateHash;
        public string itemName;
        public string originalCraftDate;
        public bool isAuthenticLicensed;
    }

    /// <summary>
    /// Master Aerodynamic Streamline Visualizer, Gear Authenticity Certificates,
    /// and Youth Academy Equipment Donation Engine.
    /// </summary>
    public class AeroStreamlineAndReputationManager : MonoBehaviour
    {
        public static AeroStreamlineAndReputationManager Instance { get; private set; }

        [Header("3D Wind Tunnel Smoke Streamlines")]
        public ParticleSystem aeroSmokeStreamlineParticles;
        public bool isStreamlineVisualizerActive = false;

        [Header("Global Athlete Reputation")]
        public int athleteReputationScore = 4850; // Unlocks elite sponsor tiers
        public int youthAthletesSponsoredCount = 18;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void ToggleAeroStreamlines(bool enable)
        {
            isStreamlineVisualizerActive = enable;
            if (aeroSmokeStreamlineParticles != null)
            {
                if (enable && !aeroSmokeStreamlineParticles.isPlaying) aeroSmokeStreamlineParticles.Play();
                else if (!enable && aeroSmokeStreamlineParticles.isPlaying) aeroSmokeStreamlineParticles.Stop();
            }
            Debug.Log($"[AeroVisualizer] 💨 Proudnice větru: {(enable ? "AKTIVNÍ" : "VYPNUTO")}");
        }

        public GearAuthenticityCertificate GenerateCertificate(string itemName)
        {
            var cert = new GearAuthenticityCertificate {
                certificateHash = "OLYMPIC-AUTH-SHA256-" + UnityEngine.Random.Range(100000, 999999),
                itemName = itemName,
                originalCraftDate = "2026-WORLD-CHAMPIONSHIPS",
                isAuthenticLicensed = true
            };
            Debug.Log($"[Authenticity] 🛡️ Vygenerován certifikát pravosti: {cert.certificateHash} pro '{itemName}'!");
            return cert;
        }

        public bool DonateGearToYouthAcademy(string gearName)
        {
            athleteReputationScore += 250;
            youthAthletesSponsoredCount++;
            Debug.Log($"[YouthDonation] 🤝 Vybavení '{gearName}' darováno juniorské akademii! Reputace: +250 (Celkem: {athleteReputationScore})!");
            return true;
        }
    }
}
