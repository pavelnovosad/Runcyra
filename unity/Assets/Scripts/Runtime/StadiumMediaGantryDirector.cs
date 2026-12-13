using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Trackside Media Gantry & Photographer Pit Director.
    /// Manages trackside sports photographers with telephoto lenses on monopods,
    /// TV camera crane operators, and accredited media access points.
    /// </summary>
    public class StadiumMediaGantryDirector : MonoBehaviour
    {
        [Header("Trackside Photographers")]
        public GameObject[] sportsPhotographers;
        public GameObject[] telephotoMonopods;

        [Header("Heavy TV Camera Cranes")]
        public Transform finishLineJibCrane;
        public float jibPanSpeed = 1.4f;

        private void Update()
        {
            if (finishLineJibCrane != null)
            {
                float panAngle = Mathf.Sin(Time.time * jibPanSpeed) * 18.0f;
                finishLineJibCrane.localRotation = Quaternion.Euler(0f, panAngle, 0f);
            }
        }
    }
}
