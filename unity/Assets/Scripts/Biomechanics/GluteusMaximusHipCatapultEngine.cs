using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class GlutMaxCatapultDynamics
    {
        public float gluteusMaximusThrustN = 6450.0f; // Primary human sprint power generator
        public float hipRetroversionTorqueNm = 420.0f; // Explosive hip extension torque
        public float groundPawBackVelocityMs = 9.85f; // Pre-touchdown backward foot claw
        public float forwardSprintCatapultGainPercent = 22.5f; // Pure propulsion acceleration
    }

    /// <summary>
    /// Master Gluteus Maximus Explosive Hip Extension & Pelvic Retropulsion Catapult Engine.
    /// Simulates maximal hip extensor power output by m. gluteus maximus, accelerating the thigh
    /// backward prior to and during ground impact to convert vertical braking shock into forward catapult drive.
    /// </summary>
    public class GluteusMaximusHipCatapultEngine : MonoBehaviour
    {
        public static GluteusMaximusHipCatapultEngine Instance { get; private set; }

        [Header("Gluteus Maximus Telemetry")]
        public GlutMaxCatapultDynamics activeGlutMax = new GlutMaxCatapultDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public GlutMaxCatapultDynamics CalculateHipCatapult(float glutMaxActivation01, float currentSprintVelocityMs)
        {
            activeGlutMax.gluteusMaximusThrustN = Mathf.Lerp(2100.0f, 7200.0f, glutMaxActivation01);
            activeGlutMax.hipRetroversionTorqueNm = Mathf.Lerp(140.0f, 480.0f, glutMaxActivation01);

            // Active backward pawing ground strike:
            activeGlutMax.groundPawBackVelocityMs = Mathf.Lerp(5.5f, 11.2f, glutMaxActivation01);
            activeGlutMax.forwardSprintCatapultGainPercent = Mathf.Lerp(6.0f, 26.5f, glutMaxActivation01);

            Debug.Log($"[Gluteus Maximus Catapult] 🦵 VELKÝ SVAL HÝŽĎOVÝ (M. GLUTEUS MAXIMUS & EXPLOZIVNÍ KATAPULT): Tah svalu: {activeGlutMax.gluteusMaximusThrustN:F0} N | Extenzní moment v kyčli: {activeGlutMax.hipRetroversionTorqueNm:F1} Nm | Rychlost záhrabu nohy: {activeGlutMax.groundPawBackVelocityMs:F2} m/s (Zisk zrychlení sprintu: +{activeGlutMax.forwardSprintCatapultGainPercent:F1}%)!");
            return activeGlutMax;
        }
    }
}
