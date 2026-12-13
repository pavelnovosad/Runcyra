using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Dynamic 360° LED Ribbon Board & Electronic Sponsor Banner Director.
    /// Animates scrolling sponsor ribbons, live race telemetry, and crowd energy slogans
    /// across upper and lower stadium tiers.
    /// </summary>
    public class StadiumLedRibbonDirector : MonoBehaviour
    {
        [Header("LED Ribbon Renderers")]
        public Renderer[] ribbonRenderers;

        [Header("Animation Dynamics")]
        [Tooltip("Horizontal scroll speed for digital sponsor tickers")]
        public float scrollSpeed = 0.15f;

        [Tooltip("Glow pulse intensity frequency (Hz)")]
        public float pulseFrequency = 1.2f;

        [Tooltip("Base emission color for LED ribbon text")]
        [ColorUsage(true, true)]
        public Color primaryGlowColor = new Color(0.12f, 0.85f, 1.0f, 1.0f) * 2.5f;

        [ColorUsage(true, true)]
        public Color accentGlowColor = new Color(1.0f, 0.78f, 0.15f, 1.0f) * 3.0f;

        private float _currentOffset = 0f;
        private MaterialPropertyBlock _propBlock;

        private void Awake()
        {
            _propBlock = new MaterialPropertyBlock();
        }

        private void Update()
        {
            _currentOffset += Time.deltaTime * scrollSpeed;
            if (_currentOffset > 100f) _currentOffset -= 100f;

            float pulse = 0.85f + 0.15f * Mathf.Sin(Time.time * pulseFrequency * Mathf.PI * 2f);
            Color currentGlow = Color.Lerp(primaryGlowColor, accentGlowColor, Mathf.PingPong(Time.time * 0.25f, 1f)) * pulse;

            if (ribbonRenderers != null)
            {
                foreach (var r in ribbonRenderers)
                {
                    if (r == null) continue;

                    r.GetPropertyBlock(_propBlock);
                    _propBlock.SetVector("_BaseMap_ST", new Vector4(6f, 1f, _currentOffset, 0f));
                    _propBlock.SetVector("_MainTex_ST", new Vector4(6f, 1f, _currentOffset, 0f));
                    _propBlock.SetColor("_EmissionColor", currentGlow);
                    r.SetPropertyBlock(_propBlock);
                }
            }
        }

        /// <summary>
        /// Trigger special high-intensity celebration glow when runner breaks record.
        /// </summary>
        public void TriggerRecordGlow()
        {
            primaryGlowColor = new Color(1.0f, 0.85f, 0.10f, 1.0f) * 5.0f;
            pulseFrequency = 4.0f;
        }
    }
}
