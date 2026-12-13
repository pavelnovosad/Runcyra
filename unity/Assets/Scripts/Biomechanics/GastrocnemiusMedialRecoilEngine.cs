using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class MedialGastroRecoilDynamics
    {
        public float medialGastroFascicleVelocityMs = 0.38f; // High-velocity fast-twitch recoil
        public float explosivePlantarflexionForceN = 3400.0f; // Rapid plant-flexion thrust
        public float instantaneousMechanicalPowerWatts = 1250.0f; // Achilles catapult power
        public float verticalTakeoffVelocityMs = 4.25f; // Vertical jump launch speed
    }

    /// <summary>
    /// Master Gastrocnemius Medial Head Explosive Recoil & Fascicle Shortening Velocity Engine.
    /// Simulates rapid recoil of m. gastrocnemius caput mediale muscle-tendon units during takeoff,
    /// delivering massive instantaneous mechanical power to the Achilles tendon catapult system.
    /// </summary>
    public class GastrocnemiusMedialRecoilEngine : MonoBehaviour
    {
        public static GastrocnemiusMedialRecoilEngine Instance { get; private set; }

        [Header("Gastrocnemius Medialis Telemetry")]
        public MedialGastroRecoilDynamics activeRecoil = new MedialGastroRecoilDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public MedialGastroRecoilDynamics CalculateMedialGastroRecoil(float gastroActivation01, float groundReactionForceN)
        {
            activeRecoil.medialGastroFascicleVelocityMs = Mathf.Lerp(0.12f, 0.46f, gastroActivation01);
            activeRecoil.explosivePlantarflexionForceN = Mathf.Lerp(1200.0f, 3850.0f, gastroActivation01);

            // Explosive power delivery into Achilles tendon:
            activeRecoil.instantaneousMechanicalPowerWatts = Mathf.Lerp(350.0f, 1480.0f, gastroActivation01);
            activeRecoil.verticalTakeoffVelocityMs = Mathf.Lerp(2.8f, 4.65f, gastroActivation01);

            Debug.Log($"[Gastro Medialis Recoil] 🦵 VNITŘNÍ HLAVA DVOJHLAVÉHO SVALU LÝTKOVÉHO (GASTROCNEMIUS MEDIALIS): Rychlost svalových snopců: {activeRecoil.medialGastroFascicleVelocityMs:F2} m/s | Explozivní tah: {activeRecoil.explosivePlantarflexionForceN:F0} N | Okamžitý výkon: {activeRecoil.instantaneousMechanicalPowerWatts:F0} W (Rychlost odrazu: {activeRecoil.verticalTakeoffVelocityMs:F2} m/s)!");
            return activeRecoil;
        }
    }
}
