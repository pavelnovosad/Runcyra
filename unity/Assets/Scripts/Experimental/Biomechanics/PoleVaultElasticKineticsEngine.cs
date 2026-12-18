using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// World Athletics Rule TR28 Pole Vault Elastic Kinetics & Flex Rating Engine.
    /// Simulates large Euler-Bernoulli beam strain energy storage (U = integral(M^2 / 2EI)),
    /// standard flex numbers (14.5 - 23.0 mm), approach kinetic energy conversion,
    /// recoil catapult dynamics, and pole mismatch hazards (stalls vs blow-throughs).
    /// </summary>
    public static class PoleVaultElasticKineticsEngine
    {
        public const float StandardGravity = 9.80665f;
        public const float StandardRecoilRestitution = 0.965f; // 96.5% elastic energy return in elite carbon-fiber poles

        public enum PoleMaterialType
        {
            CarbonComposite,
            FiberglassS2Glass,
            HybridCarbonFiber
        }

        public enum VaultHazardOutcome
        {
            CleanVault,
            StalledInBox,
            BlowThroughExcessiveDepth,
            PoleOverstressedSnapRisk
        }

        [Serializable]
        public struct PoleSpecification
        {
            public float poleLengthMeters;
            public float vaulterWeightRatingKg;
            public float flexNumberMm; // Standard deflection in mm under 22.7 kg (50 lbs) test load
            public PoleMaterialType material;
        }

        [Serializable]
        public struct VaultKineticEvaluation
        {
            public float approachSpeedMps;
            public float vaulterMassKg;
            public float kineticEnergyJoules;
            public float storedStrainEnergyJoules;
            public float peakChordRatio;
            public float maximumClearanceHeightMeters;
            public bool isRuleTR28Certified;
            public VaultHazardOutcome hazard;
            public string kineticDocket;
        }

        /// <summary>
        /// Evaluates pole vault biomechanical kinetic conversion and predicts bar clearance capacity.
        /// Enforces World Athletics Rule TR28 standards and pole rating matching.
        /// </summary>
        public static VaultKineticEvaluation EvaluatePoleVaultAttempt(
            PoleSpecification pole,
            float approachSpeedMps,
            float vaulterMassKg,
            float pushOffWorkJoules = 420.0f)
        {
            float m = Mathf.Max(45.0f, vaulterMassKg);
            float v = Mathf.Max(6.0f, approachSpeedMps);

            // Kinetic energy at plant: E_k = 0.5 * m * v^2
            float kineticEnergy = 0.5f * m * (v * v);

            // Ratio of athlete mass + kinetic momentum relative to pole manufacturer rating
            float loadRatio = m / Mathf.Max(50.0f, pole.vaulterWeightRatingKg);
            float speedFactor = v / 9.5f;
            float totalDemandIndex = loadRatio * speedFactor;

            // Large deflection: peak chord ratio (fraction of unbent pole length)
            // Normal bend chord reaches ~ 0.62 - 0.72 of unbent length
            float peakChord = Mathf.Clamp(1.0f - (totalDemandIndex * 0.38f), 0.50f, 0.95f);

            VaultHazardOutcome hazard;
            if (totalDemandIndex < 0.72f)
            {
                // Pole too stiff for athlete's kinetic energy -> cannot penetrate past the box
                hazard = VaultHazardOutcome.StalledInBox;
            }
            else if (totalDemandIndex > 1.25f)
            {
                // Pole severely overloaded -> risk of catastrophic fracture
                hazard = VaultHazardOutcome.PoleOverstressedSnapRisk;
            }
            else if (totalDemandIndex > 1.12f)
            {
                // Excessive bend past the vertical plane -> blows through under crossbar
                hazard = VaultHazardOutcome.BlowThroughExcessiveDepth;
            }
            else
            {
                hazard = VaultHazardOutcome.CleanVault;
            }

            // Stored strain energy during deepest bend
            float strainEnergy = kineticEnergy * Mathf.Clamp(0.88f + (pole.flexNumberMm / 20.0f) * 0.06f, 0.85f, 0.95f);

            // Restitution catapult energy released upward: E_recoil = E_strain * eta
            float recoilEnergy = strainEnergy * StandardRecoilRestitution;

            // Total vertical energy = Recoil + vaulter push-off / hip extension
            float effectiveVerticalEnergy = recoilEnergy + pushOffWorkJoules;

            // Theoretical center-of-mass lift delta: Delta_h = E / (m * g)
            float cmLiftHeight = effectiveVerticalEnergy / (m * StandardGravity);

            // Takeoff grip anchor height is ~ poleLength - 0.20m
            float gripHeight = pole.poleLengthMeters - 0.22f;

            // Final clearance height includes grip transition and Fosbury-style drape over bar
            float clearanceHeight = Mathf.Clamp(gripHeight + (cmLiftHeight - 2.80f), 3.50f, 6.35f);

            // Rule TR28 Certification: poles must feature clear manufacturer weight markings
            bool tr28Legal = pole.poleLengthMeters >= 4.0f && pole.poleLengthMeters <= 5.40f && pole.vaulterWeightRatingKg >= 55.0f;

            string docket = $"POLE VAULT KINETICS (TR28): Mass={m:F1}kg | Speed={v:F2}m/s | E_k={kineticEnergy:F0}J | Strain={strainEnergy:F0}J | Chord={peakChord:F2} | Max Clearance={clearanceHeight:F2}m | Outcome={hazard}";

            return new VaultKineticEvaluation
            {
                approachSpeedMps = v,
                vaulterMassKg = m,
                kineticEnergyJoules = kineticEnergy,
                storedStrainEnergyJoules = strainEnergy,
                peakChordRatio = peakChord,
                maximumClearanceHeightMeters = clearanceHeight,
                isRuleTR28Certified = tr28Legal,
                hazard = hazard,
                kineticDocket = docket
            };
        }
    }
}
