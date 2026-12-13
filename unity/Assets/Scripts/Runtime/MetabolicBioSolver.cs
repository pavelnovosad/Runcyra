using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Solves real-time blood lactate accumulation ([La]-b) and metabolic parameters
    /// (Fast-Twitch Ratio, Mitochondria Density, and MCT1 Transporter buffering).
    /// Handles physiological cramp triggers at critical lactic limits.
    /// </summary>
    public class MetabolicBioSolver : MonoBehaviour
    {
        public static MetabolicBioSolver Instance { get; private set; }

        [Header("Genetic Profile (DNA Splicing)")]
        [Range(0.40f, 0.95f)] public float fastTwitchRatio = 0.50f;   // f_fast (ACTN3 Gene)
        [Range(1.0f, 1.45f)]  public float mitochondriaDensity = 1.0f; // PPARGC1A Gene
        [Range(1.0f, 5.0f)]   public float mct1Transporter = 1.0f;     // MCT1 Gene
        public int aceLevel = 1;                                       // ACE Gene

        [Header("Metabolic State")]
        public float bloodLactate = 1.2f;   // mmol/l ([La]-b)
        public float maxLactateThreshold = 14.0f; // mmol/l triggers cramp
        public bool hasLactateCramp = false;
        public string activeWeather = "clear";

        private AthleteProceduralAnimation _animationRig;
        private float _accumulationAlpha = 0.08f;
        private float _clearanceBeta = 0.03f;

        private void Awake()
        {
            if (Instance == null)
            {
                Instance = this;
            }
            else
            {
                Destroy(gameObject);
            }

            _animationRig = GetComponent<AthleteProceduralAnimation>();
        }

        /// <summary>Loads DNA splicing values from WorldGameState.</summary>
        public void LoadGeneticProfile(WorldGameState state)
        {
            if (state == null) return;

            // Load based on upgrades (derived from lab levels or inventory items if present)
            // Fallback to defaults or level-based mapping:
            float speedGeneBonus = GearSynergySolver.IsItemEquipped(state, "nutr_03") ? 0.15f : 0.0f;
            fastTwitchRatio = Mathf.Clamp(0.40f + (state.actn3Level * 0.08f) + (state.speed - 50) * 0.001f + speedGeneBonus, 0.40f, 0.95f);

            float pparBonus = GearSynergySolver.IsItemEquipped(state, "nutr_02") ? 0.08f : 0.0f;
            mitochondriaDensity = Mathf.Clamp(1.0f + (state.pparLevel - 1) * 0.05f + (state.endurance - 50) * 0.001f + pparBonus, 1.0f, 1.45f);

            // Check specific DNA lab items
            mct1Transporter = 1.0f + (state.mct1Level - 1) * 0.25f;
            if (GearSynergySolver.IsItemEquipped(state, "nutr_03")) mct1Transporter += 0.5f; // MCT1 transporter protocol
            if (state.labLevel > 1) mct1Transporter += (state.labLevel - 1) * 0.15f;

            aceLevel = state.aceLevel;
            activeWeather = string.IsNullOrEmpty(state.currentWeather) ? "clear" : state.currentWeather;
        }

        private void Update()
        {
            if (_animationRig == null) return;

            float dt = Time.deltaTime;
            if (dt <= 0f) return;

            // 1. Calculate Lactate Dynamics: d[La]/dt = alpha * Effort^2.5 - beta * MCT1 * [La]
            // More fast-twitch fibers yield higher sprint lactate accumulation rates.
            float effort = _animationRig.effort;
            float fatigue = _animationRig.fatigue;

            // Scale synergy values from GearSynergySolver if present
            float staminaDrainMult = GearSynergySolver.Instance != null ? GearSynergySolver.Instance.staminaDrainMultiplier : 1.0f;

            // Weather scaling factor:
            // Rain and extreme temperatures (hot/cold) increase lactate accumulation (alpha)
            // and reduce clearance (beta).
            float weatherAlphaMult = 1.0f;
            float weatherBetaMult = 1.0f;

            if (string.Equals(activeWeather, "rain", System.StringComparison.OrdinalIgnoreCase))
            {
                weatherAlphaMult = 1.15f; // +15% accumulation in rain
                weatherBetaMult = 0.85f;  // -15% clearance in rain due to cold muscles / track conditions
            }
            else if (string.Equals(activeWeather, "hot", System.StringComparison.OrdinalIgnoreCase))
            {
                weatherAlphaMult = 1.20f; // +20% accumulation in heat (heat strain)
                weatherBetaMult = 0.90f;  // -10% clearance
            }
            else if (string.Equals(activeWeather, "cold", System.StringComparison.OrdinalIgnoreCase))
            {
                weatherAlphaMult = 1.10f; // +10% accumulation in cold
                weatherBetaMult = 0.80f;  // -20% clearance due to restricted blood flow / muscle stiffness
            }
            else if (string.Equals(activeWeather, "windy", System.StringComparison.OrdinalIgnoreCase))
            {
                weatherAlphaMult = 1.05f; // slight fatigue bump from wind resistance
            }

            float alpha = _accumulationAlpha * (1.0f + (fastTwitchRatio - 0.50f) * 1.5f) * staminaDrainMult * weatherAlphaMult;
            float beta = _clearanceBeta * mct1Transporter * weatherBetaMult;

            float accumulation = alpha * Mathf.Pow(effort, 2.5f);
            float clearance = beta * bloodLactate;

            // Rate of change
            float dLactate = (accumulation - clearance) * 10f; // Scale to match typical race duration
            bloodLactate = Mathf.Max(0.8f, bloodLactate + dLactate * dt);

            // 2. Mitochondria Density delays stamina drainage
            if (effort > 0.1f)
            {
                // Mitigate fatigue rate based on mitochondria density and ACE gene efficiency
                float fatigueRateReduction = (mitochondriaDensity - 1.0f) * 0.4f + (aceLevel - 1) * 0.04f;
                _animationRig.fatigue = Mathf.Clamp01(_animationRig.fatigue - fatigueRateReduction * dt);
            }

            // 3. Trigger Physiological Calf Cramps at high lactate thresholds
            if (bloodLactate >= maxLactateThreshold && !hasLactateCramp)
            {
                TriggerCalfCramp();
            }
        }

        private void TriggerCalfCramp()
        {
            hasLactateCramp = true;
            GameLog.Warn("[MetabolicBioSolver] Critical Lactate Threshold Exceeded! Calf Cramp Triggered.");

            if (_animationRig != null)
            {
                // Force fatigue high and inject cramp markers to procedural rig
                _animationRig.fatigue = Mathf.Max(_animationRig.fatigue, 0.88f);
            }

            // Play auditory feedback for player cramp
            var audioSvc = FindAnyObjectByType<AudioEventService>();
            if (audioSvc != null)
            {
                audioSvc.Play(AudioEventService.AudioEventType.CrampSpasm);
            }
        }

        /// <summary>Resets bio-solver state for a new race.</summary>
        public void ResetSolver()
        {
            bloodLactate = 1.2f;
            hasLactateCramp = false;
        }
    }
}
