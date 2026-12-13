using System;
using UnityEngine;

namespace RunCyra.Environment
{
    /// <summary>
    /// Master Olympic Park & Urban Surroundings Director.
    /// Spawns Olympic Flame Cauldron, 32-Nation Flag Plaza, broadcast TV vans with satellite dishes,
    /// distant city skyscraper silhouettes, and surrounding park tree lines.
    /// </summary>
    public class OlympicParkSurroundingsDirector : MonoBehaviour
    {
        [Header("Olympic Flame Cauldron")]
        public GameObject flameCauldron;
        public ParticleSystem flameParticles;
        public Light flameFlickerLight;

        [Header("Flag Plaza (32 Nations)")]
        public Transform flagPlazaRoot;
        public GameObject[] nationFlags;

        [Header("Broadcast compound & Media")]
        public GameObject[] broadcastTrucks;
        public GameObject[] satelliteDishes;

        [Header("Skyline & Distant Horizon")]
        public GameObject distantCitySkyline;

        private void Start()
        {
            if (flameParticles != null) flameParticles.Play();
        }

        private void Update()
        {
            // Subtle flame light flickering
            if (flameFlickerLight != null)
            {
                float noise = Mathf.PerlinNoise(Time.time * 6.5f, 0f);
                flameFlickerLight.intensity = Mathf.Lerp(4.5f, 7.5f, noise);
            }
        }
    }
}
