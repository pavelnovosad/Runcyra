using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Track Surface Decals & Certified Stencil Director.
    /// Spawns IAAF certified lane numbers (1 to 8), finish line photo-finish checkered line,
    /// 9.58s World Record mark, and rubber spike scuff marks in the drive acceleration zone.
    /// </summary>
    public class TrackSurfaceDecalsDirector : MonoBehaviour
    {
        [Header("Lane Numbers (1 to 8)")]
        public GameObject[] laneNumberDecals;

        [Header("Milestone & Finish Markings")]
        public GameObject finishLineMarker;
        public GameObject worldRecord958Marker;
        public GameObject[] intervalSplitLines; // 10m, 20m, 30m... 90m

        [Header("Spike Wear Markings")]
        public GameObject[] spikeScuffDecals;

        public void HighlightWorldRecordLine(bool highlight)
        {
            if (worldRecord958Marker != null)
            {
                var rend = worldRecord958Marker.GetComponent<Renderer>();
                if (rend != null && rend.material != null)
                {
                    rend.material.color = highlight ? new Color(1f, 0.84f, 0f, 0.9f) : new Color(1f, 1f, 1f, 0.5f);
                }
            }
        }
    }
}
