using System;
using UnityEngine;

namespace RunCyra.Equipment
{
    /// <summary>
    /// AAA Custom Spikes Engineering & Shoe Lab Forge System.
    /// Simulates custom carbon plate stiffness, spike element layouts, energy return ratios,
    /// dynamic friction curves on wet/dry tartan, and custom visual colorways.
    /// </summary>
    public class ShoeLabCarbonForgeService : MonoBehaviour
    {
        public enum SpikePinType
        {
            CeramicPyramid6mm,   // Standard dry sprint (lightweight, rapid release)
            SteelNeedle9mm,      // Wet track penetration & maximum grip
            TitaniumOmniShark7mm,// High rebound & curve stability
            CrossCountryTrek12mm // All-terrain muddy grip
        }

        [System.Serializable]
        public struct CustomShoeSpecs
        {
            public string shoeName;
            public float carbonPlateRigidity01; // 0.0 (flexible) to 1.0 (extreme stiff lever)
            public SpikePinType pinType;
            public float shoeWeightGrams;       // 110g to 180g
            public Color primaryColor;
            public Color secondaryAccentColor;
            public Color swooshLogoColor;
            public float energyReturnMultiplier;// e.g. 1.04x to 1.10x
            public float achillesFatigueRate;    // Higher stiffness increases calf fatigue
            public float wetTractionBonus;      // Grip enhancement in rain
            public float accelerationBonus;     // Out of blocks push multiplier
        }

        /// <summary>
        /// Pure static calculation of shoe performance metrics based on engineering inputs.
        /// </summary>
        public static CustomShoeSpecs BuildCustomShoe(
            string name,
            float carbonRigidity01,
            SpikePinType pinType,
            Color primary,
            Color accent,
            Color logo)
        {
            float rigidity = Mathf.Clamp01(carbonRigidity01);

            // Energy return: up to +8.5% with full carbon plate
            float energyReturn = 1.02f + (rigidity * 0.065f);

            // Achilles tendon load: stiffer plate increases fatigue rate (+20% at 1.0 rigidity)
            float fatigueRate = 1.0f + (rigidity * 0.20f);

            // Acceleration out of blocks
            float accelBonus = 1.0f + (rigidity * 0.05f);

            // Base weight: 120g base + plate weight + pins
            float weight = 120f + (rigidity * 15f);
            float wetGrip = 0f;

            switch (pinType)
            {
                case SpikePinType.CeramicPyramid6mm:
                    weight += 8f;
                    wetGrip = 0.02f;
                    break;
                case SpikePinType.SteelNeedle9mm:
                    weight += 16f;
                    wetGrip = 0.12f; // Superior wet traction
                    break;
                case SpikePinType.TitaniumOmniShark7mm:
                    weight += 11f;
                    energyReturn += 0.015f; // Extra titanium spring
                    wetGrip = 0.06f;
                    break;
                case SpikePinType.CrossCountryTrek12mm:
                    weight += 22f;
                    wetGrip = 0.18f;
                    break;
            }

            return new CustomShoeSpecs
            {
                shoeName = string.IsNullOrEmpty(name) ? "Custom Carbon Prototype" : name,
                carbonPlateRigidity01 = rigidity,
                pinType = pinType,
                shoeWeightGrams = weight,
                primaryColor = primary,
                secondaryAccentColor = accent,
                swooshLogoColor = logo,
                energyReturnMultiplier = energyReturn,
                achillesFatigueRate = fatigueRate,
                wetTractionBonus = wetGrip,
                accelerationBonus = accelBonus
            };
        }
    }
}
