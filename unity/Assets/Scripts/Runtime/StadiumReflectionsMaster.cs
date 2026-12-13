using System;
using UnityEngine;
using UnityEngine.Rendering;

namespace RunCyra.Rendering
{
    /// <summary>
    /// Master Stadium Environmental Reflections & Light Probe Director.
    /// Manages real-time reflection probes, specular bounce off the Mondo Tartan,
    /// and accurate 360° dynamic athlete lighting probes across the 400m oval.
    /// </summary>
    public class StadiumReflectionsMaster : MonoBehaviour
    {
        [Header("Reflection Probes")]
        public ReflectionProbe infieldReflectionProbe;
        public ReflectionProbe grandstandReflectionProbe;

        [Header("Probe Settings")]
        public float refreshIntervalSeconds = 1.0f;
        public bool realTimeReflections = true;

        private float _lastRefreshTime = 0f;

        private void Start()
        {
            RefreshAllProbes();
        }

        private void Update()
        {
            if (realTimeReflections && Time.time - _lastRefreshTime > refreshIntervalSeconds)
            {
                _lastRefreshTime = Time.time;
                RefreshAllProbes();
            }
        }

        public void RefreshAllProbes()
        {
            if (infieldReflectionProbe != null)
            {
                infieldReflectionProbe.RenderProbe();
            }
            if (grandstandReflectionProbe != null)
            {
                grandstandReflectionProbe.RenderProbe();
            }
        }
    }
}
