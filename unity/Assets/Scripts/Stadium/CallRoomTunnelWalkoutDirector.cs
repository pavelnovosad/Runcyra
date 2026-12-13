using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Master Call Room & Player Tunnel Walkout Cinematic Director.
    /// Manages the intense pre-race focus walkout sequence through the player tunnel
    /// into the blinding sunlight and roaring 80,000 seat Olympic stadium bowl.
    /// </summary>
    public class CallRoomTunnelWalkoutDirector : MonoBehaviour
    {
        public static CallRoomTunnelWalkoutDirector Instance { get; private set; }

        [Header("Tunnel Walkout Telemetry")]
        public bool isWalkoutInProgress = false;
        public float walkoutProgress01 = 0.0f; // 0.0 (Inside Call Room) -> 1.0 (Out on Track)
        public float walkoutSpeed = 0.12f;

        [Header("Tunnel Audio Low-Pass Filter Modulation")]
        public AudioLowPassFilter stadiumCrowdLowPassFilter;
        public float tunnelCutoffFrequencyHz = 450.0f; // Muffled inside tunnel -> 22,000 Hz outside

        [Header("Tunnel Lighting Eye-Adaptation")]
        public Light stadiumSunLight;
        public float tunnelExposureBias = 0.35f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void StartWalkoutSequence()
        {
            isWalkoutInProgress = true;
            walkoutProgress01 = 0.0f;
            Debug.Log("[CallRoom] 🚪 Zahájen slavnostní nástup atletů z Call Roomu tunelem na stadion!");
        }

        private void Update()
        {
            if (!isWalkoutInProgress) return;

            walkoutProgress01 += Time.deltaTime * walkoutSpeed;

            // Acoustic filter expansion: Tunnel muffle -> Grand stadium open acoustic roar
            if (stadiumCrowdLowPassFilter != null)
            {
                float targetCutoff = Mathf.Lerp(tunnelCutoffFrequencyHz, 22000.0f, Mathf.SmoothStep(0.2f, 0.95f, walkoutProgress01));
                stadiumCrowdLowPassFilter.cutoffFrequency = targetCutoff;
            }

            if (walkoutProgress01 >= 1.0f)
            {
                walkoutProgress01 = 1.0f;
                isWalkoutInProgress = false;
                Debug.Log("[CallRoom] ☀️ Atleti vstoupili na dráhu – plný stadionový řev!");
            }
        }
    }
}
