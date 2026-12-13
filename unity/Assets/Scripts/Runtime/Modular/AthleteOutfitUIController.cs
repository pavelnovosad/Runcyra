using UnityEngine;
using UnityEngine.UI;

namespace RunCyra.Modular
{
    /// <summary>
    /// Master Specification item 53: Runtime and Editor UI Controller for modular outfits.
    /// Provides controls for selecting jerseys, shorts, socks, and footwear, plus random and reset buttons.
    /// </summary>
    public class AthleteOutfitUIController : MonoBehaviour
    {
        [Header("Target Manager")]
        public AthleteOutfitManager outfitManager;

        [Header("UI Elements (Optional Bindings)")]
        public Text jerseyLabel;
        public Text shortsLabel;
        public Text socksLabel;
        public Text footwearLabel;

        private void Start()
        {
            if (outfitManager == null)
            {
                outfitManager = FindAnyObjectByType<AthleteOutfitManager>();
            }
            UpdateLabels();
        }

        private void Update()
        {
            if (outfitManager == null) return;

            // 1-6: Jerseys
            if (UnityEngine.Input.GetKeyDown(KeyCode.Alpha1)) { outfitManager.SetJersey(0); UpdateLabels(); }
            else if (UnityEngine.Input.GetKeyDown(KeyCode.Alpha2)) { outfitManager.SetJersey(1); UpdateLabels(); }
            else if (UnityEngine.Input.GetKeyDown(KeyCode.Alpha3)) { outfitManager.SetJersey(2); UpdateLabels(); }
            else if (UnityEngine.Input.GetKeyDown(KeyCode.Alpha4)) { outfitManager.SetJersey(3); UpdateLabels(); }
            else if (UnityEngine.Input.GetKeyDown(KeyCode.Alpha5)) { outfitManager.SetJersey(4); UpdateLabels(); }
            else if (UnityEngine.Input.GetKeyDown(KeyCode.Alpha6)) { outfitManager.SetJersey(5); UpdateLabels(); }

            // 7-0: Shorts
            if (UnityEngine.Input.GetKeyDown(KeyCode.Alpha7)) { outfitManager.SetShorts(0); UpdateLabels(); }
            else if (UnityEngine.Input.GetKeyDown(KeyCode.Alpha8)) { outfitManager.SetShorts(1); UpdateLabels(); }
            else if (UnityEngine.Input.GetKeyDown(KeyCode.Alpha9)) { outfitManager.SetShorts(2); UpdateLabels(); }
            else if (UnityEngine.Input.GetKeyDown(KeyCode.Alpha0)) { outfitManager.SetShorts(3); UpdateLabels(); }

            // R: Random Outfit, T: Reset Outfit
            if (UnityEngine.Input.GetKeyDown(KeyCode.R)) { OnRandomOutfitClicked(); }
            if (UnityEngine.Input.GetKeyDown(KeyCode.T)) { OnResetOutfitClicked(); }
        }

        public void OnNextJerseyClicked()
        {
            outfitManager?.NextJersey();
            UpdateLabels();
        }

        public void OnPrevJerseyClicked()
        {
            outfitManager?.PreviousJersey();
            UpdateLabels();
        }

        public void OnNextShortsClicked()
        {
            outfitManager?.NextShorts();
            UpdateLabels();
        }

        public void OnPrevShortsClicked()
        {
            outfitManager?.PreviousShorts();
            UpdateLabels();
        }

        public void OnNextSocksClicked()
        {
            outfitManager?.NextSocks();
            UpdateLabels();
        }

        public void OnPrevSocksClicked()
        {
            outfitManager?.PreviousSocks();
            UpdateLabels();
        }

        public void OnNextFootwearClicked()
        {
            outfitManager?.NextFootwear();
            UpdateLabels();
        }

        public void OnPrevFootwearClicked()
        {
            outfitManager?.PreviousFootwear();
            UpdateLabels();
        }

        public void OnRandomOutfitClicked()
        {
            outfitManager?.RandomOutfit();
            UpdateLabels();
        }

        public void OnResetOutfitClicked()
        {
            outfitManager?.ResetOutfit();
            UpdateLabels();
        }

        public void UpdateLabels()
        {
            if (outfitManager == null) return;

            if (jerseyLabel != null)
                jerseyLabel.text = AthleteOutfitManager.JerseyAssetNames[outfitManager.jerseyIndex].Replace("CHR_Athlete_Jersey_", "");
            if (shortsLabel != null)
                shortsLabel.text = AthleteOutfitManager.ShortsAssetNames[outfitManager.shortsIndex].Replace("CHR_Athlete_Shorts_", "");
            if (socksLabel != null)
                socksLabel.text = AthleteOutfitManager.SocksAssetNames[outfitManager.socksIndex].Replace("CHR_Athlete_Socks_", "");
            if (footwearLabel != null)
                footwearLabel.text = AthleteOutfitManager.FootwearAssetNames[outfitManager.footwearIndex].Replace("CHR_Athlete_", "");
        }
    }
}
