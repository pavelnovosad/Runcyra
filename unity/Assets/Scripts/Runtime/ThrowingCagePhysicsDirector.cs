using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Hammer & Discus Throwing Safety Cage Simulation Director.
    /// Manages 10m high protective net cage, 34.92° sector angle,
    /// pivoting dual front gates (3.2m width), and 2.135m / 2.50m concrete circle rims.
    /// </summary>
    public class ThrowingCagePhysicsDirector : MonoBehaviour
    {
        [Header("Cage Structure & Gates")]
        public GameObject safetyCageRoot;
        public Transform leftPivotGate;
        public Transform rightPivotGate;
        public GameObject throwingCircleRim;

        [Header("Gate Angles (Degrees)")]
        public float leftGateAngle = 0f;
        public float rightGateAngle = 0f;

        public void ConfigureForRightHandedThrower()
        {
            if (leftPivotGate != null) leftPivotGate.localRotation = Quaternion.Euler(0f, 32f, 0f);
            if (rightPivotGate != null) rightPivotGate.localRotation = Quaternion.Euler(0f, 0f, 0f);
        }

        public void ConfigureForLeftHandedThrower()
        {
            if (leftPivotGate != null) leftPivotGate.localRotation = Quaternion.Euler(0f, 0f, 0f);
            if (rightPivotGate != null) rightPivotGate.localRotation = Quaternion.Euler(0f, -32f, 0f);
        }
    }
}
