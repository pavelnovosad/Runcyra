using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class LaserEngravingDynamics
    {
        public string customEngravedMonogram = "PAVEL 9.58s 🇨🇿"; // Personalized vector text
        public float fiberLaserBeamSpotMicrons = 20.0f; // High-precision 1064nm spot
        public float equipmentPrestigeBonusPercent = 25.0f; // Athlete prestige score
        public float athleteMoraleConfidenceBonusPercent = 15.0f; // Psychological boost
        public bool isLaserEngravingPermanent = true; // Permanent carbon burn
    }

    /// <summary>
    /// Master Fiber-Laser Personalization & Monogramming Engine.
    /// Simulates in-store 1064 nm fiber-laser vector engraving onto gold/carbon spike plates,
    /// adding custom athlete signatures, national flags, and boosting equipment prestige (+25%).
    /// </summary>
    public class CampusStoreLaserEngravingEngine : MonoBehaviour
    {
        public static CampusStoreLaserEngravingEngine Instance { get; private set; }

        [Header("Laser Engraving Telemetry")]
        public LaserEngravingDynamics activeLaser = new LaserEngravingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public LaserEngravingDynamics EngraveSpikePlate(string athleteName, string customText, string shoeName)
        {
            activeLaser.customEngravedMonogram = $"{athleteName.ToUpper()} - {customText}";
            activeLaser.equipmentPrestigeBonusPercent = 25.0f;
            activeLaser.athleteMoraleConfidenceBonusPercent = 15.0f;
            activeLaser.isLaserEngravingPermanent = true;

            Debug.Log($"[Campus Pro-Shop Laser Engraver] ⚡ VLÁKNOVÝ LASER (1064 nm): Tretry: {shoeName} | Vypálený nápis na karbonové desce: \"{activeLaser.customEngravedMonogram}\" | Nárůst prestiže vybavení: +{activeLaser.equipmentPrestigeBonusPercent:F0}% | Psychologický boost: +{activeLaser.athleteMoraleConfidenceBonusPercent:F0}% (Personalizace: ZLATÁ EDICE 🟢)!");
            return activeLaser;
        }
    }
}
