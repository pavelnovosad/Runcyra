using System;
using UnityEngine;

namespace RunCyra.World
{
    /// <summary>
    /// AAA In-Game 3D Shoe Lab Forge & Aerodynamic Testing Station.
    /// Manages the physical 3D spike shoe forge within the Unity game world:
    /// 3D rotating showcase pedestal, carbon plate stiffness calibration, stack height adjustment, spike pin configuration, and live energy return calculation.
    /// </summary>
    public class InGameShoeLab3DStation : MonoBehaviour
    {
        [System.Serializable]
        public struct ShoeForgeState
        {
            public string shoeModelName;         // "CYRA-HYPERION APEX PRO"
            public int carbonPlateStiffnessLevel;// 1 to 10
            public float stackHeightMm;          // 20.0 to 40.0 mm
            public int spikePinCount;            // 6, 8, or 10 pins
            public float energyReturnBonusPct;   // e.g. +14.5%
            public float aerodynamicDragCoeff;   // e.g. 0.28 Cd
            public bool isStationActiveInWorld;
            public string forgeStatusReport;
        }

        [Header("3D Pedestal References")]
        public Transform shoePedestalTransform;
        public float rotationSpeedDegPerSec = 45.0f;

        private void Update()
        {
            if (shoePedestalTransform != null)
            {
                shoePedestalTransform.Rotate(0f, rotationSpeedDegPerSec * Time.deltaTime, 0f, Space.Self);
            }
        }

        /// <summary>
        /// Pure static calculation of 3D shoe forge parameters.
        /// </summary>
        public static ShoeForgeState EvaluateShoeForge(
            string modelName = "CYRA-HYPERION APEX PRO",
            int stiffness = 8,
            float stackHeight = 25.0f,
            int pinCount = 8)
        {
            int clampedStiffness = Mathf.Clamp(stiffness, 1, 10);
            float clampedStack = Mathf.Clamp(stackHeight, 15.0f, 40.0f);
            int clampedPins = Mathf.Clamp(pinCount, 4, 10);

            float energyReturn = 8.0f + (clampedStiffness * 0.85f) + ((clampedStack - 15f) * 0.15f);
            float aero = Mathf.Max(0.24f, 0.35f - (clampedStiffness * 0.008f));

            string report = $"3D SHOE LAB FORGE [{modelName}]: Stiffness: {clampedStiffness}/10 | Stack: {clampedStack:F1}mm | Pins: {clampedPins} | Energy Return: +{energyReturn:F1}% | Aero Drag: {aero:F3} Cd [IN-GAME 3D APEX]";

            return new ShoeForgeState
            {
                shoeModelName = modelName,
                carbonPlateStiffnessLevel = clampedStiffness,
                stackHeightMm = clampedStack,
                spikePinCount = clampedPins,
                energyReturnBonusPct = energyReturn,
                aerodynamicDragCoeff = aero,
                isStationActiveInWorld = true,
                forgeStatusReport = report
            };
        }
    }
}
