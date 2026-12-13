using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Infield Micro-Detail & IAAF Official Apparatus Director.
    /// Spawns 10m/50m/100m distance marker prisms, ultrasonic wind gauge tripod with spinning cups,
    /// trackside judge chairs, finish line photo-slit cameras, and optical timing channels.
    /// </summary>
    public class InfieldMicroDetailDirector : MonoBehaviour
    {
        [Header("Distance Marker Prisms")]
        public GameObject[] distancePrisms; // 10m, 20m, 50m, 80m, 100m

        [Header("Wind Gauge Tripod & Anemometer")]
        public GameObject windGaugeTripod;
        public Transform anemometerSpinningCups;
        public float anemometerSpinSpeed = 360f; // degrees/sec

        [Header("Judge & Technical Apparatus")]
        public GameObject[] judgeShelters;
        public GameObject[] photoFinishCameraPosts;

        private void Update()
        {
            if (anemometerSpinningCups != null)
            {
                anemometerSpinningCups.Rotate(Vector3.up, anemometerSpinSpeed * Time.deltaTime, Space.Self);
            }
        }
    }
}
