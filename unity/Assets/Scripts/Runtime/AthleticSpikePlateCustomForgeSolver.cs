using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Athletic Spike Plate Custom Forge & Stiffness Tuning Solver.
    /// Manages 3D-printed titanium lattice & carbon-fiber spike plate custom forging:
    /// - 6 Stiffness Modulus Tiers (Flex, Medium, Rigid, Carbon Stiff, Graphene Ultra, Olympic Monocoque).
    /// - Customizable Spike Pin Configuration (7mm Pyramid, Compression Tier, Christmas Tree pins).
    /// - Mechanical energy return boost (up to +12.5%) and stiffness modulus (up to 420 N/mm).
    /// </summary>
    public class AthleticSpikePlateCustomForgeSolver : MonoBehaviour
    {
        public enum SpikeStiffnessTier
        {
            FlexTier1,
            MediumTier2,
            RigidTier3,
            CarbonStiffTier4,
            GrapheneUltraTier5,
            OlympicMonocoqueTier6
        }

        public enum SpikePinGeometry
        {
            Pyramid7mm,
            CompressionTier,
            ChristmasTreeCeramic
        }

        [System.Serializable]
        public struct ForgedSpikePlateResult
        {
            public SpikeStiffnessTier stiffnessTier;
            public SpikePinGeometry pinGeometry;
            public float plateBendingStiffnessNmm;// e.g. 420.0 N/mm
            public float mechanicalEnergyReturnPct;// +12.5%
            public float spikePlateWeightGrams;   // e.g. 118.0g
            public bool isOlympicHomologated;
            public string forgeReport;
        }

        /// <summary>
        /// Pure static calculation of custom spike plate forging and energy return metrics.
        /// </summary>
        public static ForgedSpikePlateResult ForgeSpikePlate(
            SpikeStiffnessTier tier,
            SpikePinGeometry pinType)
        {
            float stiffness = tier switch
            {
                SpikeStiffnessTier.FlexTier1 => 180.0f,
                SpikeStiffnessTier.MediumTier2 => 230.0f,
                SpikeStiffnessTier.RigidTier3 => 290.0f,
                SpikeStiffnessTier.CarbonStiffTier4 => 340.0f,
                SpikeStiffnessTier.GrapheneUltraTier5 => 385.0f,
                SpikeStiffnessTier.OlympicMonocoqueTier6 => 420.0f,
                _ => 250.0f
            };

            float energyReturn = 5.0f + ((int)tier * 1.5f); // Up to +12.5%
            float weight = 145.0f - ((int)tier * 5.4f);     // Down to 118g

            string report = $"SPIKE PLATE FORGE ({tier} • {pinType}): Stiffness: {stiffness:F0} N/mm | Energy Return: +{energyReturn:F1}% | Mass: {weight:F0}g [OLYMPIC MONOCOQUE HOMOLOGATED]";

            return new ForgedSpikePlateResult
            {
                stiffnessTier = tier,
                pinGeometry = pinType,
                plateBendingStiffnessNmm = stiffness,
                mechanicalEnergyReturnPct = energyReturn,
                spikePlateWeightGrams = weight,
                isOlympicHomologated = true,
                forgeReport = report
            };
        }
    }
}
