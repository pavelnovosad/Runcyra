using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master IAAF Certified Chalk Markings & Track Ticks Director.
    /// Spawns exact hurdle mark ticks (100m W / 110m M / 400m H),
    /// relay exchange zone hooks (4x100m / 4x400m), breakline cones, and javelin foul arcs.
    /// </summary>
    public class AthleticsChalkMarkingsMaster : MonoBehaviour
    {
        [Header("Hurdle Markings")]
        public GameObject[] hurdle110mMenTicks;
        public GameObject[] hurdle100mWomenTicks;
        public GameObject[] hurdle400mTicks;

        [Header("Relay Exchange Zones")]
        public GameObject[] relay4x100mZoneHooks;
        public GameObject[] relay4x400mZoneHooks;

        [Header("Breakline & Sector Apparatus")]
        public GameObject breaklineArc;
        public GameObject[] breaklineCones;
        public GameObject javelinFoulArc;
        public GameObject throwingSectorLines;

        public void HighlightRelayZones(bool highlight)
        {
            if (relay4x100mZoneHooks != null)
            {
                foreach (var hook in relay4x100mZoneHooks)
                {
                    if (hook != null) hook.SetActive(highlight);
                }
            }
        }
    }
}
