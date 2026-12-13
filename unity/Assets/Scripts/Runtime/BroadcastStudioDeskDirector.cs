using System;
using TMPro;
using UnityEngine;

namespace RunCyra.UI
{
    /// <summary>
    /// Master Broadcast Studio Analyst & Comparison Desk Director.
    /// Manages head-to-head sprinter battle cards, lane assignment grids,
    /// and official championship medal table standings.
    /// </summary>
    public class BroadcastStudioDeskDirector : MonoBehaviour
    {
        [Header("Head-to-Head Comparison Card")]
        public GameObject headToHeadRoot;
        public TMP_Text athlete1NameText;
        public TMP_Text athlete2NameText;
        public TMP_Text athlete1PbText;
        public TMP_Text athlete2PbText;
        public TMP_Text headToHeadRecordText;

        [Header("Medal Standings Table")]
        public GameObject medalTableRoot;
        public TMP_Text goldCountText;
        public TMP_Text silverCountText;
        public TMP_Text bronzeCountText;

        public void ShowHeadToHeadBattle(string name1, string name2, float pb1, float pb2, string h2hScore)
        {
            if (headToHeadRoot != null) headToHeadRoot.SetActive(true);
            if (athlete1NameText != null) athlete1NameText.text = name1.ToUpper();
            if (athlete2NameText != null) athlete2NameText.text = name2.ToUpper();
            if (athlete1PbText != null) athlete1PbText.text = $"PB: {pb1:F2}s";
            if (athlete2PbText != null) athlete2PbText.text = $"PB: {pb2:F2}s";
            if (headToHeadRecordText != null) headToHeadRecordText.text = $"H2H: {h2hScore}";
        }

        public void HideHeadToHead()
        {
            if (headToHeadRoot != null) headToHeadRoot.SetActive(false);
        }
    }
}
