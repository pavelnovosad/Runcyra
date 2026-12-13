using System;
using UnityEngine;
using RunCyra.UI;

namespace RunCyra.World
{
    /// <summary>
    /// Interactive 3D Campus Building Component.
    /// Enables click detection, glow highlight outlines, and triggers
    /// the bottom selection panel in MainCampNavigationHUD.
    /// </summary>
    public class InteractiveCampusBuilding : MonoBehaviour
    {
        [Header("Building Metadata")]
        public string buildingId = "stadium"; // "stadium", "laboratory", "shop"
        public string displayName = "Olympic Mega Stadium";
        [TextArea]
        public string description = "92,000-seat Olympic Arena. Enter here to select disciplines, race 100m sprint, hurdles, jumps, and throws.";

        [Header("Visual Highlighting")]
        public Renderer buildingRenderer;
        public Material defaultMaterial;
        public Material highlightGlowMaterial;
        public Color highlightGlowColor = new Color(0.2f, 0.85f, 1.0f, 1.0f);

        private bool _isSelected = false;
        public bool IsSelected => _isSelected;

        private void Start()
        {
            if (buildingRenderer == null) buildingRenderer = GetComponent<Renderer>();
            if (buildingRenderer != null && defaultMaterial == null)
            {
                defaultMaterial = buildingRenderer.sharedMaterial;
            }
        }

        private void OnMouseDown()
        {
            SelectBuilding();
        }

        public void SelectBuilding()
        {
            _isSelected = true;

            // Notify UI
            if (MainCampNavigationHUD.Instance != null)
            {
                MainCampNavigationHUD.Instance.OnBuildingClickedIn3DWorld(buildingId, displayName, description);
            }

            // Visual Highlight Pulse
            if (buildingRenderer != null)
            {
                if (highlightGlowMaterial != null)
                {
                    buildingRenderer.material = highlightGlowMaterial;
                }
                else if (buildingRenderer.material.HasProperty("_EmissionColor"))
                {
                    buildingRenderer.material.EnableKeyword("_EMISSION");
                    buildingRenderer.material.SetColor("_EmissionColor", highlightGlowColor * 1.5f);
                }
            }
        }

        public void DeselectBuilding()
        {
            _isSelected = false;
            if (buildingRenderer != null && defaultMaterial != null)
            {
                buildingRenderer.material = defaultMaterial;
            }
        }
    }
}
