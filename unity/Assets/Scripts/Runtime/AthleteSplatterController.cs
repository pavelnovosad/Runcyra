using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Phase 32: Procedural Mud, Clay & Track Splatter Physics.
    /// Dynamic C# solver that simulates dirt/mud accumulation on the athlete
    /// during races based on running speed and weather wetness.
    /// </summary>
    public class AthleteSplatterController : MonoBehaviour
    {
        public static AthleteSplatterController Instance { get; private set; }

        [Header("Splatter Accumulation Tuning")]
        [Range(0f, 1f)] public float mudAmount = 0f;
        public float accumulationRate = 0.05f;

        private AthleteProceduralAnimation _animationRig;
        private AthleteSkinShaderManager _skinManager;
        private KitMaterialApplicator _kitApplicator;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(this);
                return;
            }
            Instance = this;

            _animationRig = GetComponent<AthleteProceduralAnimation>();
            _skinManager = GetComponent<AthleteSkinShaderManager>();
            _kitApplicator = GetComponent<KitMaterialApplicator>();
        }

        private void Start()
        {
            ResetMud();
        }

        private void Update()
        {
            var controller = StadiumRaceController.Instance;
            if (controller != null && controller.IsRaceActive())
            {
                float speed = _animationRig != null ? _animationRig.speed : 0f;
                float wetness = DynamicWeatherMaterialController.Instance != null 
                    ? DynamicWeatherMaterialController.Instance.CurrentWet 
                    : 0f;

                // Accumulate mud proportionally to speed and surface wetness
                float factor = speed * (0.02f + wetness * 0.15f);
                mudAmount = Mathf.Clamp01(mudAmount + factor * Time.deltaTime * accumulationRate);

                ApplyMud();
            }
        }

        public void ResetMud()
        {
            mudAmount = 0f;
            ApplyMud();
        }

        public float GetMudAmount()
        {
            return mudAmount;
        }

        public void SetMudAmountForTest(float amount)
        {
            mudAmount = amount;
            ApplyMud();
        }

        private void ApplyMud()
        {
            if (_skinManager != null)
            {
                _skinManager.SetMudAmount(mudAmount);
            }
            if (_kitApplicator != null)
            {
                _kitApplicator.SetMudAmount(mudAmount);
            }
        }
    }
}
