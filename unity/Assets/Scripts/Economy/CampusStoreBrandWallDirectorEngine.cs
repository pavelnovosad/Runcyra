using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class BrandWallDisplayDynamics
    {
        public string activeCampaignBrand = "RunCyra Olympic Flagship"; // Active brand display
        public string featuredLegendarySpike = "Nike Air Zoom Maxfly 2 (Gold)"; // Featured gear
        public float brandVideoFrameRateFps = 60.0f; // 8K video stream
        public int liveBroadcastSpectatorsInStore = 42; // Shoppers watching video wall
        public bool isFlashSalePromotionActive = true; // Promo banner status
    }

    /// <summary>
    /// Master Dynamic In-Store 8K Brand Video Wall Director Engine.
    /// Manages curved 8K micro-LED video displays, real-time Diamond League streaming,
    /// Olympic record highlight reels, and flash sale event triggers in the campus store.
    /// </summary>
    public class CampusStoreBrandWallDirectorEngine : MonoBehaviour
    {
        public static CampusStoreBrandWallDirectorEngine Instance { get; private set; }

        [Header("Brand Wall Telemetry")]
        public BrandWallDisplayDynamics activeWall = new BrandWallDisplayDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public BrandWallDisplayDynamics TriggerBrandCampaign(string brandName, string featuredGear)
        {
            activeWall.activeCampaignBrand = brandName;
            activeWall.featuredLegendarySpike = featuredGear;
            activeWall.isFlashSalePromotionActive = true;

            Debug.Log($"[Campus Pro-Shop 8K Brand Wall] 📺 ZAKŘIVENÁ 8K LED VIDEO STĚNA: Kampaň: {brandName.ToUpper()} | Vystavené vybavení: {featuredGear} | 8K Stream: 60 FPS (Zákazníků u stěny: {activeWall.liveBroadcastSpectatorsInStore} 🟢)!");
            return activeWall;
        }
    }
}
