using System;
using UnityEngine;

namespace RunCyra.Environment
{
    /// <summary>
    /// Master Infield 3D Turf & Grass Detail Renderer.
    /// Manages wind rustle animations, turf density, and micro-blade details
    /// around the inner track kerb and field apparatus.
    /// </summary>
    public class InfieldTurfDetailRenderer : MonoBehaviour
    {
        [Header("Wind & Rustle Dynamics")]
        [Range(0.1f, 5.0f)]
        public float windGustSpeed = 1.4f;
        [Range(0.01f, 0.5f)]
        public float windBendAmount = 0.08f;

        [Header("Turf Shaders & Materials")]
        public Material turfMaterial;

        private void Update()
        {
            if (turfMaterial != null)
            {
                float windPhase = Time.time * windGustSpeed;
                turfMaterial.SetFloat("_WindPhase", windPhase);
                turfMaterial.SetFloat("_WindBend", windBendAmount);
            }
        }
    }
}
