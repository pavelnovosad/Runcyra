using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athlete Luxury Hypercar Fleet & Lifestyle VIP Garage Service.
    /// Simulates elite champion lifestyle perks: Unlocking bespoke ambassador hypercars
    /// (Porsche 911 GT3 RS, Bugatti Tourbillon, Aston Martin Valkyrie), granting media charisma aura and sponsor bonuses.
    /// </summary>
    public class AthleteLuxuryHypercarFleetService : MonoBehaviour
    {
        public enum LuxuryHypercarModel
        {
            Porsche_911_GT3_RS,
            Aston_Martin_Valkyrie,
            Bugatti_Tourbillon
        }

        [System.Serializable]
        public struct HypercarShowcaseState
        {
            public LuxuryHypercarModel selectedHypercar;
            public string carDisplayName;
            public int topSpeedKmh;               // 296 to 445 km/h
            public float mediaCharismaBonusPct;   // +10% to +25%
            public float sponsorRevenueMultiplier;// 1.10x to 1.25x
            public int clubPrestigePointsAdded;   // +500 to +2000 points
            public string garageShowcaseSummary;
        }

        /// <summary>
        /// Pure static evaluation of hypercar lifestyle perks and garage showcase.
        /// </summary>
        public static HypercarShowcaseState GetHypercarProfile(LuxuryHypercarModel model)
        {
            string name;
            int speed;
            float charisma;
            float revenueMult;
            int prestige;

            switch (model)
            {
                case LuxuryHypercarModel.Bugatti_Tourbillon:
                    name = "Bugatti Tourbillon (V16 Hybrid 1800HP)";
                    speed = 445;
                    charisma = 25.0f;
                    revenueMult = 1.25f;
                    prestige = 2000;
                    break;

                case LuxuryHypercarModel.Aston_Martin_Valkyrie:
                    name = "Aston Martin Valkyrie (Cosworth V12)";
                    speed = 355;
                    charisma = 18.0f;
                    revenueMult = 1.18f;
                    prestige = 1200;
                    break;

                case LuxuryHypercarModel.Porsche_911_GT3_RS:
                default:
                    name = "Porsche 911 GT3 RS (Weissach Package)";
                    speed = 296;
                    charisma = 10.0f;
                    revenueMult = 1.10f;
                    prestige = 600;
                    break;
            }

            string summary = $"VIP GARAGE: {name} (Top Speed: {speed} km/h) | Charisma +{charisma:F0}% | Sponsor Revenue {revenueMult:F2}x";

            return new HypercarShowcaseState
            {
                selectedHypercar = model,
                carDisplayName = name,
                topSpeedKmh = speed,
                mediaCharismaBonusPct = charisma,
                sponsorRevenueMultiplier = revenueMult,
                clubPrestigePointsAdded = prestige,
                garageShowcaseSummary = summary
            };
        }
    }
}
