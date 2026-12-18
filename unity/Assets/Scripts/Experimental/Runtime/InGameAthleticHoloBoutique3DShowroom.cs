using System;
using UnityEngine;

namespace RunCyra.World
{
    /// <summary>
    /// AAA In-Game 3D Athletic Holo-Boutique & Apparel Showroom.
    /// Manages the physical 3D fashion showroom and athlete mannequin within the Unity game world:
    /// Rotating 3D athlete showcase pedestal, brand collections (APEX, NOVA, VOLT, KINETIK, STRIDE, PULSE), aerodynamic speedsuit shaders, and compression sleeve customizer.
    /// </summary>
    public class InGameAthleticHoloBoutique3DShowroom : MonoBehaviour
    {
        [System.Serializable]
        public struct BoutiqueShowroomState
        {
            public string selectedBrand;         // "APEX"
            public string kitStyleName;          // "VORTEX CARBON-AERO SPEEDSUIT"
            public Color primaryKitColor;        // Cyan/Gold/Neon
            public float aerodynamicDragReductionPct;// e.g. +6.5%
            public bool isShowroomActiveInWorld;
            public string boutiqueShowroomReport;
        }

        [Header("3D Mannequin References")]
        public Transform athleteMannequinTransform;
        public float mannequinRotationSpeed = 35.0f;

        private void Update()
        {
            if (athleteMannequinTransform != null)
            {
                athleteMannequinTransform.Rotate(0f, mannequinRotationSpeed * Time.deltaTime, 0f, Space.Self);
            }
        }

        public static readonly string[] AthleticBrands = new[]
        {
            "APEX", "NOVA", "VOLT", "KINETIK", "STRIDE", "PULSE"
        };

        /// <summary>
        /// Pure static calculation of 3D Boutique showroom state.
        /// </summary>
        public static BoutiqueShowroomState EvaluateBoutiqueShowroom(
            string brand = "APEX",
            string styleName = "VORTEX CARBON-AERO SPEEDSUIT",
            float aeroBenefit = 6.5f)
        {
            Color brandColor = brand.ToUpperInvariant() switch
            {
                "APEX" => new Color(0.0f, 0.85f, 1.0f),    // Cyan
                "NOVA" => new Color(0.95f, 0.2f, 0.4f),   // Neon Pink
                "VOLT" => new Color(1.0f, 0.9f, 0.0f),    // Electric Yellow
                "KINETIK" => new Color(0.2f, 1.0f, 0.4f), // Toxic Green
                "STRIDE" => new Color(0.8f, 0.4f, 1.0f),  // Purple
                _ => new Color(1.0f, 0.5f, 0.0f)          // Orange (PULSE)
            };

            string report = $"3D HOLO-BOUTIQUE [{brand}]: Kit: {styleName} | Aero Drag Reduction: -{aeroBenefit:F1}% | Color: {brandColor} [3D SHOWROOM ACTIVE]";

            return new BoutiqueShowroomState
            {
                selectedBrand = brand,
                kitStyleName = styleName,
                primaryKitColor = brandColor,
                aerodynamicDragReductionPct = aeroBenefit,
                isShowroomActiveInWorld = true,
                boutiqueShowroomReport = report
            };
        }
    }
}
