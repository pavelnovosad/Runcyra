using System;
using UnityEngine;
using RunCyra.Career;

namespace RunCyra.UI
{
    /// <summary>
    /// Master 3D Holographic Bio-Scanner & 8-Axis Radar Chart Director.
    /// Manages the holographic 3D athlete wireframe preview inside the laboratory,
    /// dynamic muscle/tendon glowing highlights per inspected research node,
    /// and calculates 8-axis octagonal athletic capability scores.
    /// </summary>
    public class LaboratoryHoloScannerDirector : MonoBehaviour
    {
        [Header("3D Hologram Avatar")]
        public GameObject hologramAthleteRig;
        public Renderer[] muscleGroupRenderers;
        public Material defaultHologramMat;
        public Material activeHighlightMat;

        [Header("8-Axis Athletic Radar Scores (0 - 100)")]
        public float scoreAcceleration = 78f;
        public float scoreTopSpeed = 82f;
        public float scoreMetabolism = 70f;
        public float scoreElasticity = 75f;
        public float scorePsychology = 80f;
        public float scoreAerodynamics = 72f;
        public float scoreHurdles = 65f;
        public float scoreThrows = 60f;

        public void HighlightMuscleGroupForNode(string nodeId)
        {
            if (string.IsNullOrEmpty(nodeId)) return;

            string id = nodeId.ToLower();
            Color glowColor = Color.cyan;

            if (id.Contains("accel") || id.Contains("block")) glowColor = new Color(1.0f, 0.85f, 0.2f); // Gold
            else if (id.Contains("speed") || id.Contains("cadence")) glowColor = new Color(0.2f, 0.9f, 1.0f); // Cyan
            else if (id.Contains("meta") || id.Contains("lactate") || id.Contains("pcr")) glowColor = new Color(1.0f, 0.25f, 0.25f); // Crimson
            else if (id.Contains("elast") || id.Contains("ankle") || id.Contains("achilles")) glowColor = new Color(0.25f, 1.0f, 0.5f); // Neon Green
            else if (id.Contains("mind") || id.Contains("calm")) glowColor = new Color(0.85f, 0.35f, 1.0f); // Violet
            else if (id.Contains("aero") || id.Contains("dip")) glowColor = new Color(1.0f, 0.55f, 0.1f); // Orange

            // Apply highlight glow
            if (activeHighlightMat != null)
            {
                activeHighlightMat.SetColor("_EmissionColor", glowColor * 2.5f);
            }

            Debug.Log($"[HoloScanner] 🧬 Hologram highlighting muscle group for node: '{nodeId}' with color: {glowColor}");
        }

        public void Recalculate8AxisScores()
        {
            var engine = BranchingResearchTreeEngine.Instance;
            if (engine == null) return;

            scoreAcceleration = 50f;
            scoreTopSpeed = 50f;
            scoreMetabolism = 50f;
            scoreElasticity = 50f;
            scorePsychology = 50f;
            scoreAerodynamics = 50f;
            scoreHurdles = 50f;
            scoreThrows = 50f;

            foreach (var node in engine.allNodes)
            {
                float bonus = node.currentLevel * node.bonusPerLevel;
                switch (node.branch)
                {
                    case ResearchBranchType.ExplosiveAcceleration: scoreAcceleration += bonus * 1.5f; break;
                    case ResearchBranchType.MaxVelocityCadence: scoreTopSpeed += bonus * 1.5f; break;
                    case ResearchBranchType.CellularMetabolism: scoreMetabolism += bonus * 1.5f; break;
                    case ResearchBranchType.ElasticityTendons: scoreElasticity += bonus * 1.5f; break;
                    case ResearchBranchType.NeuralPsychology: scorePsychology += bonus * 1.5f; break;
                    case ResearchBranchType.AerodynamicsTechnique: scoreAerodynamics += bonus * 1.5f; break;
                    case ResearchBranchType.HurdlesRhythm: scoreHurdles += bonus * 1.5f; break;
                    case ResearchBranchType.ThrowsRotationalTorque: scoreThrows += bonus * 1.5f; break;
                }
            }

            scoreAcceleration = Mathf.Clamp(scoreAcceleration, 0f, 100f);
            scoreTopSpeed = Mathf.Clamp(scoreTopSpeed, 0f, 100f);
            scoreMetabolism = Mathf.Clamp(scoreMetabolism, 0f, 100f);
            scoreElasticity = Mathf.Clamp(scoreElasticity, 0f, 100f);
            scorePsychology = Mathf.Clamp(scorePsychology, 0f, 100f);
            scoreAerodynamics = Mathf.Clamp(scoreAerodynamics, 0f, 100f);
            scoreHurdles = Mathf.Clamp(scoreHurdles, 0f, 100f);
            scoreThrows = Mathf.Clamp(scoreThrows, 0f, 100f);
        }
    }
}
