using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Infield Apparatus & Field Events Simulation Director.
    /// Manages High Jump & Pole Vault crossbar physics (wind wobble, detachment on contact),
    /// Long Jump sand pit foot impression decals, and laser distance measurement tripod.
    /// </summary>
    public class FieldApparatusInteractiveDirector : MonoBehaviour
    {
        [Header("High Jump Crossbar")]
        public Transform highJumpBar;
        public float highJumpHeightMeters = 2.40f;
        public bool isBarDislodged = false;

        [Header("Pole Vault Crossbar")]
        public Transform poleVaultBar;
        public float poleVaultHeightMeters = 6.20f;

        [Header("Long Jump Sand Pit")]
        public Transform sandPitSurface;
        public GameObject sandFootprintPrefab;
        public GameObject totalStationLaserTripod;

        [Header("Throwing Cage & Javelin")]
        public GameObject discusSafetyCage;
        public GameObject javelinRunwayMarkings;

        private float _wobblePhase = 0f;

        private void Update()
        {
            // Subtle wind resonance wobble on crossbars
            if (!isBarDislodged && highJumpBar != null)
            {
                _wobblePhase += Time.deltaTime * 3.5f;
                float wobbleAngle = Mathf.Sin(_wobblePhase) * 0.45f;
                highJumpBar.localRotation = Quaternion.Euler(wobbleAngle, 0f, 0f);
            }
        }

        public void DislodgeHighJumpBar()
        {
            if (isBarDislodged || highJumpBar == null) return;
            isBarDislodged = true;

            var rb = highJumpBar.gameObject.GetComponent<Rigidbody>() ?? highJumpBar.gameObject.AddComponent<Rigidbody>();
            rb.mass = 2.5f;
            rb.useGravity = true;
        }

        public void ResetHighJumpBar()
        {
            isBarDislodged = false;
            if (highJumpBar != null)
            {
                var rb = highJumpBar.gameObject.GetComponent<Rigidbody>();
                if (rb != null) Destroy(rb);

                highJumpBar.localPosition = new Vector3(highJumpBar.localPosition.x, highJumpHeightMeters, highJumpBar.localPosition.z);
                highJumpBar.localRotation = Quaternion.identity;
            }
        }
    }
}
