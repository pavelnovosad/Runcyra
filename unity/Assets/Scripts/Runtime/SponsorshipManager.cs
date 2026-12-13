using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Networking;
using RunCyra;

/// <summary>
/// B2B 3D Sponsor Hub Manager for RunCyra.
/// Fetches active sponsorship challenges and real brand billboard textures from cloud S3/CDN.
/// Dynamically updates billboard textures in the Unity stadium and registers special rewards.
/// </summary>
public class SponsorshipManager : MonoBehaviour
{
    public static SponsorshipManager Instance { get; private set; }

    [Header("Sponsorship Settings")]
    [SerializeField] private string cdnBaseUrl = "https://cdn.runcyra.com/sponsors";
    [SerializeField] private List<Texture2D> fallbackBrandTextures = new List<Texture2D>();

    // Current active challenges cached from cloud
    public List<SponsorChallenge> ActiveChallenges { get; private set; } = new List<SponsorChallenge>();
    private Dictionary<string, Texture2D> downloadedBrandTextures = new Dictionary<string, Texture2D>();
    private bool isInitialized = false;

    [System.Serializable]
    public class SponsorChallenge
    {
        public string id;
        public string brandName;
        public string challengeTitle;
        public string description;
        public float requiredDistanceKm;
        public string rewardOutfitId;
        public int rewardXpBonus;
        public float speedMultiplierBonus;
        public bool isCompleted;
    }

    private void Awake()
    {
        if (Instance == null)
        {
            Instance = this;
            DontDestroyOnLoad(gameObject);
        }
        else
        {
            Destroy(gameObject);
        }
    }

    private void Start()
    {
        InitializeSponsorHub();
    }

    [Header("Offline Standalone Mode")]
    public bool isOfflineOnly = true;

    /// <summary>
    /// Initializes sponsorship data and begins downloading visual assets.
    /// </summary>
    public void InitializeSponsorHub()
    {
        if (isInitialized) return;
        
        StartCoroutine(FetchSponsorDataCoroutine());
        isInitialized = true;
    }

    private IEnumerator FetchSponsorDataCoroutine()
    {
        LoadSandboxChallenges();

        if (isOfflineOnly || Application.internetReachability == NetworkReachability.NotReachable)
        {
            // Pure offline standalone generation: instantaneous procedural brand billboards
            foreach (var challenge in ActiveChallenges)
            {
                downloadedBrandTextures[challenge.brandName] = CreateProceduralBrandBillboard(challenge.brandName);
            }
        }
        else
        {
            // 2. Download corresponding high-res brand textures in parallel
            foreach (var challenge in ActiveChallenges)
            {
                string textureUrl = $"{cdnBaseUrl}/textures/{(challenge.brandName ?? "").ToLowerInvariant()}_billboard.png";
                StartCoroutine(DownloadBillboardTexture(challenge.brandName, textureUrl));
            }
            yield return new WaitForSeconds(0.5f);
        }

        // 3. Apply textures to any visible stadium billboards
        ApplySponsorTexturesToStadium();
    }

    private void LoadSandboxChallenges()
    {
        ActiveChallenges = new List<SponsorChallenge>()
        {
            new SponsorChallenge()
            {
                id = "nike_pegasus_2026",
                brandName = "Nike",
                challengeTitle = "Nike Pegasus Neon Speed",
                description = "Uběhni v reálném světě 20 km za tento týden a odemkni neonově zářící Nike outfit a +6% speed bonus na stadionu!",
                requiredDistanceKm = 20.0f,
                rewardOutfitId = "outfit_nike_neon",
                rewardXpBonus = 500,
                speedMultiplierBonus = 1.06f,
                isCompleted = false
            },
            new SponsorChallenge()
            {
                id = "garmin_enduro_3",
                brandName = "Garmin",
                challengeTitle = "Garmin Enduro Peak Ultra",
                description = "Uběhni ultra-maratonských 50 km a získej speciální Garmin dres a bonusovou výdrž.",
                requiredDistanceKm = 50.0f,
                rewardOutfitId = "outfit_garmin_pro",
                rewardXpBonus = 1200,
                speedMultiplierBonus = 1.03f,
                isCompleted = false
            },
            new SponsorChallenge()
            {
                id = "puma_velocity_nitro",
                brandName = "Puma",
                challengeTitle = "Puma Nitro Fuel Boost",
                description = "Zaznamenej trénink s tempem pod 4:15 min/km a odemkni limitovanou Nitro edici bot.",
                requiredDistanceKm = 10.0f,
                rewardOutfitId = "shoes_puma_nitro",
                rewardXpBonus = 400,
                speedMultiplierBonus = 1.04f,
                isCompleted = false
            }
        };
        
        GameLog.Log("[SponsorshipManager] Loaded active brand challenges into 3D Campus Hub.");
    }

    private IEnumerator DownloadBillboardTexture(string brandName, string url)
    {
        using (UnityWebRequest request = UnityWebRequestTexture.GetTexture(url))
        {
            yield return request.SendWebRequest();

            if (request.result == UnityWebRequest.Result.Success)
            {
                Texture2D tex = DownloadHandlerTexture.GetContent(request);
                downloadedBrandTextures[brandName] = tex;
                GameLog.Log($"[SponsorshipManager] Successfully downloaded billboard texture for {brandName}.");
            }
            else
            {
                // Fallback to offline procedural generator
                Texture2D proceduralTex = CreateProceduralBrandBillboard(brandName);
                downloadedBrandTextures[brandName] = proceduralTex;
            }
        }
    }

    /// <summary>
    /// Scans the scene for GameObjects representing stadium billboards and swaps their textures.
    /// </summary>
    public void ApplySponsorTexturesToStadium()
    {
        GameObject[] billboards = GameObject.FindGameObjectsWithTag("SponsorBillboard");
        if (billboards.Length == 0)
        {
            // Fallback: search by name structure
            billboards = Array.FindAll(GameObject.FindObjectsByType<GameObject>(), go => go.name.Contains("Billboard") || go.name.Contains("Scoreboard"));
        }

        int textureIndex = 0;
        var keys = new List<string>(downloadedBrandTextures.Keys);
        if (keys.Count == 0) return;

        foreach (var billboard in billboards)
        {
            Renderer rend = billboard.GetComponent<Renderer>();
            if (rend != null && rend.material != null)
            {
                string assignedBrand = keys[textureIndex % keys.Count];
                rend.material.mainTexture = downloadedBrandTextures[assignedBrand];
                
                // Set emission color for neon glow effect on dark premium stadium
                rend.material.EnableKeyword("_EMISSION");
                rend.material.SetColor("_EmissionColor", GetBrandColor(assignedBrand) * 1.5f);
                
                textureIndex++;
            }
        }
        
        GameLog.Log($"[SponsorshipManager] Injected and applied {downloadedBrandTextures.Count} active brand billboard campaigns onto {billboards.Length} stadium meshes.");
    }

    /// <summary>
    /// Processes completion of a sponsor challenge, unlocking clothing rewards and applying bonuses.
    /// </summary>
    public void CompleteChallenge(string id, WorldGameState state)
    {
        SponsorChallenge challenge = ActiveChallenges.Find(c => c.id == id);
        if (challenge != null && !challenge.isCompleted)
        {
            challenge.isCompleted = true;
            
            // Unlock reward outfit inside the global WorldGameState
            if (!string.IsNullOrEmpty(challenge.rewardOutfitId))
            {
                string ownedKey = "item_owned_" + challenge.rewardOutfitId;
                var entry = state.inventory.Find(e => e.itemId == ownedKey);
                if (entry == null)
                {
                    state.inventory.Add(new WorldInventoryEntry { itemId = ownedKey, quantity = 1 });
                }
                else
                {
                    entry.quantity = 1;
                }
            }

            // Reward XP and trigger celebration effects
            AthleteXPService.ApplyDailyChallengeXP(state, challenge.rewardXpBonus);
            state.prestige += 1;
            
            GameLog.Log($"[SponsorshipManager] Challenge completed: {challenge.challengeTitle}! Unlocked {challenge.rewardOutfitId} and rewarded {challenge.rewardXpBonus} XP.");
        }
    }

    private Color GetBrandColor(string brandName)
    {
        switch ((brandName ?? "").ToLowerInvariant())
        {
            case "nike": return new Color(1.0f, 0.4f, 0.0f); // Bright Neon Orange
            case "garmin": return new Color(0.2f, 0.6f, 1.0f); // Cyan Blue
            case "puma": return new Color(0.13f, 0.98f, 0.13f); // Lime Green
            default: return Color.white;
        }
    }

    private Texture2D CreateProceduralBrandBillboard(string brandName)
    {
        // Creates a beautiful neon billboard texture procedurally as a fallback
        Texture2D texture = new Texture2D(512, 256);
        Color bgColor = new Color(0.08f, 0.08f, 0.12f); // Glassmorphic background
        Color brandColor = GetBrandColor(brandName);

        for (int x = 0; x < texture.width; x++)
        {
            for (int y = 0; y < texture.height; y++)
            {
                // Draw borders and brand indicator patterns
                if (x < 10 || x > texture.width - 10 || y < 10 || y > texture.height - 10)
                {
                    texture.SetPixel(x, y, brandColor);
                }
                else
                {
                    texture.SetPixel(x, y, bgColor);
                }
            }
        }
        texture.Apply();
        return texture;
    }
}
