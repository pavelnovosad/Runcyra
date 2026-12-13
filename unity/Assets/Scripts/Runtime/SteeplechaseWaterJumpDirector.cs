using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Steeplechase Water Jump & Barrier Director.
    /// Manages 3000m steeplechase water pit depth gradient (0.70m -> 0m),
    /// physical timber hurdle barrier (3.94m length), water splash cascades,
    /// and wet footstep ripples.
    /// </summary>
    public class SteeplechaseWaterJumpDirector : MonoBehaviour
    {
        [Header("Barrier & Pit Objects")]
        public GameObject heavyTimberBarrier;
        public GameObject waterPitSurface;
        public ParticleSystem waterSplashParticles;

        [Header("Water Shader Properties")]
        public Material waterMaterial;
        [ColorUsage(true, true)]
        public Color deepWaterColor = new Color(0.05f, 0.35f, 0.65f, 0.85f);
        public float waveRipplesSpeed = 1.2f;

        private void Update()
        {
            if (waterMaterial != null)
            {
                float waveOffset = Time.time * waveRipplesSpeed;
                waterMaterial.SetVector("_WaveOffset", new Vector4(waveOffset, waveOffset * 0.7f, 0f, 0f));
            }
        }

        public void TriggerWaterSplash(Vector3 footImpactPos)
        {
            if (waterSplashParticles != null)
            {
                waterSplashParticles.transform.position = footImpactPos;
                waterSplashParticles.Emit(25);
            }
        }
    }
}
