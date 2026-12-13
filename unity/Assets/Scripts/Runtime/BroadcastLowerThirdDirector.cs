using System;
using System.Collections;
using TMPro;
using UnityEngine;
using UnityEngine.UI;

namespace RunCyra.UI
{
    /// <summary>
    /// Master Broadcast TV Lower-Third & Graphics Director.
    /// Displays animated athlete intro cards (PB, SB, World Rank), live 30m/60m/100m split cards,
    /// and official medal ceremony winner banners.
    /// </summary>
    public class BroadcastLowerThirdDirector : MonoBehaviour
    {
        [Header("Athlete Lower-Third Elements")]
        public GameObject lowerThirdRoot;
        public TMP_Text athleteNameText;
        public TMP_Text countryText;
        public TMP_Text personalBestText;
        public TMP_Text seasonBestText;
        public TMP_Text worldRankingText;

        [Header("Split Time Cards")]
        public GameObject splitCardRoot;
        public TMP_Text split30mText;
        public TMP_Text split60mText;
        public TMP_Text finishTimeText;

        public void ShowAthleteIntro(string name, string country, float pb, float sb, int rank)
        {
            if (lowerThirdRoot != null) lowerThirdRoot.SetActive(true);
            if (athleteNameText != null) athleteNameText.text = name.ToUpper();
            if (countryText != null) countryText.text = country.ToUpper();
            if (personalBestText != null) personalBestText.text = $"PB: {pb:F2}s";
            if (seasonBestText != null) seasonBestText.text = $"SB: {sb:F2}s";
            if (worldRankingText != null) worldRankingText.text = $"WORLD RANK: #{rank}";

            StartCoroutine(AutoDismissIntro(6.0f));
        }

        private IEnumerator AutoDismissIntro(float delay)
        {
            yield return new WaitForSeconds(delay);
            if (lowerThirdRoot != null) lowerThirdRoot.SetActive(false);
        }

        public void DisplaySplitTimes(float split30, float split60, float finalTime)
        {
            if (splitCardRoot != null) splitCardRoot.SetActive(true);
            if (split30mText != null) split30mText.text = $"30m: {split30:F2}s";
            if (split60mText != null) split60mText.text = $"60m: {split60:F2}s";
            if (finishTimeText != null) finishTimeText.text = $"FINAL: {finalTime:F2}s";
        }
    }
}
