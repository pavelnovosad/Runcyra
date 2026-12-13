using System;
using UnityEngine;

namespace RunCyra.World
{
    /// <summary>
    /// Master Campus Life & Warmup Athletics Simulation Director.
    /// Controls animated athletic trainers with stopwatches, sprinters doing warmup drills,
    /// and robotic groundskeeping lawnmowers grooming the turf.
    /// </summary>
    public class CampusLifeSimulationDirector : MonoBehaviour
    {
        [Header("Warmup Sprinters & Coaches")]
        public GameObject[] warmupAthletes;
        public GameObject[] athleticCoaches;

        [Header("Robotic Lawnmowers")]
        public Transform[] roboticMowers;
        public float mowerSpeed = 1.2f;

        private float _mowerTimer = 0f;

        private void Update()
        {
            _mowerTimer += Time.deltaTime * 0.5f;

            if (roboticMowers != null)
            {
                foreach (var mower in roboticMowers)
                {
                    if (mower == null) continue;
                    float x = Mathf.Sin(_mowerTimer) * 6.0f;
                    mower.localPosition = new Vector3(x, 0.05f, mower.localPosition.z);
                }
            }
        }
    }
}
