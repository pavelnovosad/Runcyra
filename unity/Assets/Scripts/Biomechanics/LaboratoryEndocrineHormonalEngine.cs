using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class EndocrineHormonalDynamics
    {
        public float freeTestosteroneNmolL = 0.68f; // Salivary free testosterone
        public float serumCortisolNmolL = 385.0f; // Stress hormone concentration
        public float testosteroneCortisolAnabolicRatio = 0.048f; // Anabolic status (> 0.035 = anabolic)
        public float salivaryAlphaAmylaseUPerMl = 112.0f; // Sympathetic activation marker
        public float creatineKinaseDamageIndexUL = 145.0f; // Muscle sarcolemma micro-damage
        public bool isAnabolicRecoveryOptimal = true; // Hormone balance
    }

    /// <summary>
    /// Master Endocrine Anabolic/Catabolic Testosterone-Cortisol Ratio Engine.
    /// Simulates microfluidic chemiluminescence immunoassay (CLIA) profiling of salivary free testosterone,
    /// cortisol, testosterone-to-cortisol ratio (T:C 0.048), and creatine kinase sarcolemma damage.
    /// </summary>
    public class LaboratoryEndocrineHormonalEngine : MonoBehaviour
    {
        public static LaboratoryEndocrineHormonalEngine Instance { get; private set; }

        [Header("Endocrine Telemetry")]
        public EndocrineHormonalDynamics activeEndocrine = new EndocrineHormonalDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public EndocrineHormonalDynamics AnalyzeHormonalStatus(string athleteName, float measuredCortisol)
        {
            activeEndocrine.serumCortisolNmolL = measuredCortisol;
            activeEndocrine.freeTestosteroneNmolL = 0.68f;
            activeEndocrine.testosteroneCortisolAnabolicRatio = (activeEndocrine.freeTestosteroneNmolL * 28.0f) / activeEndocrine.serumCortisolNmolL;
            activeEndocrine.isAnabolicRecoveryOptimal = activeEndocrine.testosteroneCortisolAnabolicRatio >= 0.035f;

            Debug.Log($"[Lab Endocrine Immunoassay] 🧪 HORMONÁLNÍ ANABOLICKÝ PROFIL (CLIA): Atlet: {athleteName} | Volný testosteron: {activeEndocrine.freeTestosteroneNmolL:F2} nmol/L | Kortizol: {activeEndocrine.serumCortisolNmolL:F0} nmol/L | Anabolický poměr (T:C): {activeEndocrine.testosteroneCortisolAnabolicRatio:F4} | Kreatinkináza (CK): {activeEndocrine.creatineKinaseDamageIndexUL:F0} U/L (Stav organismu: {(activeEndocrine.isAnabolicRecoveryOptimal ? "ANABOLICKÝ / REGENERACE 🟢" : "KATABOLICKÝ / PŘETÍŽENÍ")})!");
            return activeEndocrine;
        }
    }
}
