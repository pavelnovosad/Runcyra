using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class GenomicSnpDynamics
    {
        public string actn3Genotype = "RR (Alpha-Actinin-3 Pure Fast-Twitch)"; // R577X explosive genotype
        public string aceGenotype = "DD (High Angiotensin-II Vascular Tone)"; // I/D power genotype
        public float fastTwitchMaxForcePotentialGainPercent = 18.5f; // Genetic twitch advantage
        public float pparGcC1aMitochondrialBiogenesisScore = 92.0f; // Aerobic endurance expression
        public bool isGeneticSprintPhenotypePure = true; // Olympic sprinter genetic profile
    }

    /// <summary>
    /// Master Genomic ACTN3 Fast-Twitch & ACE Endurance Genotype Engine.
    /// Simulates microfluidic micro-PCR genotyping of ACTN3 (R577X fast-twitch alpha-actinin-3),
    /// ACE (I/D vascular tone), and PPARGC1A alleles, providing genetic sprint phenotype validation (+18.5% twitch force).
    /// </summary>
    public class LaboratoryGenomicActn3AceEngine : MonoBehaviour
    {
        public static LaboratoryGenomicActn3AceEngine Instance { get; private set; }

        [Header("Genomic Telemetry")]
        public GenomicSnpDynamics activeGenomic = new GenomicSnpDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public GenomicSnpDynamics SequenceAthleteDna(string athleteName)
        {
            activeGenomic.actn3Genotype = "RR (Alpha-Actinin-3 Pure Fast-Twitch)";
            activeGenomic.aceGenotype = "DD (High Angiotensin-II Power)";
            activeGenomic.fastTwitchMaxForcePotentialGainPercent = 18.5f;
            activeGenomic.isGeneticSprintPhenotypePure = true;

            Debug.Log($"[Lab Genomic Micro-PCR] 🧬 GENOMICKÁ DNA ANALÝZA (Micro-PCR): Atlet: {athleteName} | Genotyp ACTN3: {activeGenomic.actn3Genotype} | Genotyp ACE: {activeGenomic.aceGenotype} | Genetický potenciál explozivní síly: +{activeGenomic.fastTwitchMaxForcePotentialGainPercent:F1}% (Genetický profil: ČISTÝ RYCHLOSTNÍ FENOTYP 🟢)!");
            return activeGenomic;
        }
    }
}
