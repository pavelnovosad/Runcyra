using System;
using UnityEngine;

namespace RunCyra.Equipment
{
    /// <summary>
    /// Custom Spike Matrix & Upper Carbon-Weave Synthesizer.
    /// Simulates bespoke athlete footwear customization in the Campus Shop / Shoe Lab:
    /// 1. World Athletics Rule TR5 Compliance (Pin count <= 11, stack height <= 20mm track / 25mm distance / 40mm road).
    /// 2. Carbon-fiber plate topology & 3D Voronoi shank stiffener geometry.
    /// 3. Interchangeable pin profiles (7mm Pyramid, 9mm Titanium Compression, 6mm Ceramic, Blanking Plugs).
    /// 4. Upper Kevlar yarn tension matrix for centripetal curve stability on bend sprints.
    /// 5. Dynamic shoe mass (120g - 185g) and energy return optimization.
    /// </summary>
    public static class CustomSpikeMatrixSynthesizer
    {
        public enum PinProfileType
        {
            Pyramid7mm,               // Mondo synthetic track dry grip
            TitaniumCompression9mm,   // Wet/rainy surface penetration (Rule TR5.2 compliant)
            CeramicNeedle6mm,         // Ultra-lightweight dry straight
            BlankingPlug              // Unpinned threaded socket
        }

        public enum CarbonWeaveArchitecture
        {
            UnidirectionalLongitudinal, // Explosive forefoot stiffness for straight line 60m/100m
            BiaxialCrossPly,            // Balanced flex for 200m/400m curve running
            VoronoiLatticeShank         // 3D printed weight-optimized torsional stiffness
        }

        public struct BespokeSpikeSpecification
        {
            public string modelIdentifier;
            public CarbonWeaveArchitecture carbonArchitecture;
            public PinProfileType pinProfile;
            public int activePinCount;             // Strictly <= 11 per Rule TR5.2
            public float forefootStackMm;
            public float heelStackMm;
            public float carbonPlateStiffnessNm2;
            public float upperKevlarTensionNewtons;
            public float netShoeWeightGrams;
            public float corneringShearGripCoeff;
            public bool isWorldAthleticsLegalRuleTR5;
            public string technicalDocket;
        }

        /// <summary>
        /// Synthesizes a bespoke track spike shoe and verifies compliance with World Athletics Rule TR5.
        /// </summary>
        public static BespokeSpikeSpecification SynthesizeSpikeShoe(
            string modelName,
            CarbonWeaveArchitecture weave,
            PinProfileType pinType,
            int pinCount,
            float forefootStackMm,
            float heelStackMm,
            float upperTensionScale = 1.0f)
        {
            // Rule TR5.2 constraints:
            // 1. Pin count <= 11
            // 2. Track sprint stack height <= 20.0mm
            bool pinsLegal = pinCount <= 11 && pinCount >= 0;
            bool stackLegal = forefootStackMm <= 20.05f && heelStackMm <= 20.05f;
            bool isLegal = pinsLegal && stackLegal;

            // Compute mechanical characteristics
            float baseStiffness = weave switch
            {
                CarbonWeaveArchitecture.UnidirectionalLongitudinal => 58.0f,
                CarbonWeaveArchitecture.BiaxialCrossPly => 46.5f,
                CarbonWeaveArchitecture.VoronoiLatticeShank => 52.0f,
                _ => 45.0f
            };

            // Pin penetration and shear grip
            float gripCoeff = pinType switch
            {
                PinProfileType.Pyramid7mm => 0.94f,
                PinProfileType.TitaniumCompression9mm => 0.98f, // Exceptional wet grip
                PinProfileType.CeramicNeedle6mm => 0.91f,
                PinProfileType.BlankingPlug => 0.72f,
                _ => 0.85f
            };

            // Base shoe mass ~ 125g + carbon plate + pins + upper
            float pinMassGrams = pinType switch
            {
                PinProfileType.TitaniumCompression9mm => pinCount * 0.85f,
                PinProfileType.Pyramid7mm => pinCount * 1.10f,
                PinProfileType.CeramicNeedle6mm => pinCount * 0.65f,
                _ => pinCount * 0.40f
            };

            float plateMass = weave == CarbonWeaveArchitecture.VoronoiLatticeShank ? 26.0f : 32.0f;
            float totalMassGrams = 118.0f + pinMassGrams + plateMass + (forefootStackMm * 0.8f);

            float kevlarTensionN = Mathf.Clamp(upperTensionScale * 145.0f, 80.0f, 220.0f);

            string docket = isLegal
                ? $"WA RULE TR5 CERTIFIED: '{modelName}' (Weight: {totalMassGrams:F1}g, Stack: {heelStackMm:F1}mm, Pins: {pinCount}x {pinType}). Approved for Olympic track competition."
                : $"WA RULE TR5 DISQUALIFIED: ";
            if (!pinsLegal) docket += $"Illegal pin count ({pinCount} > 11). ";
            if (!stackLegal) docket += $"Illegal stack height ({Mathf.Max(forefootStackMm, heelStackMm):F1}mm > 20.0mm). ";

            return new BespokeSpikeSpecification
            {
                modelIdentifier = modelName,
                carbonArchitecture = weave,
                pinProfile = pinType,
                activePinCount = pinCount,
                forefootStackMm = forefootStackMm,
                heelStackMm = heelStackMm,
                carbonPlateStiffnessNm2 = baseStiffness,
                upperKevlarTensionNewtons = kevlarTensionN,
                netShoeWeightGrams = totalMassGrams,
                corneringShearGripCoeff = gripCoeff,
                isWorldAthleticsLegalRuleTR5 = isLegal,
                technicalDocket = docket
            };
        }
    }
}
