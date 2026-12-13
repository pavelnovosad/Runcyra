using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Modular
{
    /// <summary>
    /// Master Specification item 50: Complete Outfit Manager for 3D modular clothing.
    /// Manages 6 Jerseys, 4 Shorts, 4 Socks, 4 Spikes, and 6 Running Shoes.
    /// Spawns true 3D meshes, rebinds them to the master skeleton, and destroys old garments.
    /// </summary>
    public class AthleteOutfitManager : MonoBehaviour
    {
        [Header("Character Skeleton Root")]
        public Transform characterSkeleton;
        public SkinnedMeshRenderer bodyRenderer;

        [Header("Active Garment Instances")]
        public GameObject currentJerseyGo;
        public GameObject currentShortsGo;
        public GameObject currentSocksGo;
        public GameObject currentFootwearGo;

        [Header("Current Selection Indices")]
        public int jerseyIndex = 0;
        public int shortsIndex = 0;
        public int socksIndex = 0;
        public int footwearIndex = 0;

        // 6 Master Specification Jerseys
        public static readonly string[] JerseyAssetNames = new[]
        {
            "CHR_Athlete_Jersey_ObsidianElite",
            "CHR_Athlete_Jersey_WhiteCrimson",
            "CHR_Athlete_Jersey_ElectricBlue",
            "CHR_Athlete_Jersey_VelocityRed",
            "CHR_Athlete_Jersey_GoldenYellow",
            "CHR_Athlete_Jersey_AeroWhite"
        };

        // 4 Master Specification Shorts
        public static readonly string[] ShortsAssetNames = new[]
        {
            "CHR_Athlete_Shorts_BlackElite",
            "CHR_Athlete_Shorts_BlueRace",
            "CHR_Athlete_Shorts_RedSpeed",
            "CHR_Athlete_Shorts_Graphite"
        };

        // 4 Master Specification Socks
        public static readonly string[] SocksAssetNames = new[]
        {
            "CHR_Athlete_Socks_White",
            "CHR_Athlete_Socks_Black",
            "CHR_Athlete_Socks_WhiteRed",
            "CHR_Athlete_Socks_WhiteBlue"
        };

        // 10 Master Specification Footwear (4 Spikes + 6 Running Shoes)
        public static readonly string[] FootwearAssetNames = new[]
        {
            "CHR_Athlete_Spikes_Red",
            "CHR_Athlete_Spikes_Black",
            "CHR_Athlete_Spikes_White",
            "CHR_Athlete_Spikes_Blue",
            "CHR_Athlete_RunningShoes_Mint",
            "CHR_Athlete_RunningShoes_White",
            "CHR_Athlete_RunningShoes_Yellow",
            "CHR_Athlete_RunningShoes_Black",
            "CHR_Athlete_RunningShoes_Blue",
            "CHR_Athlete_RunningShoes_Red"
        };

        private void Awake()
        {
            if (characterSkeleton == null)
            {
                characterSkeleton = transform.Find("CharacterSkeleton") ?? transform;
            }
            if (bodyRenderer == null)
            {
                bodyRenderer = GetComponentInChildren<SkinnedMeshRenderer>();
            }
        }

        private void Start()
        {
            ApplyCurrentOutfit();
        }

        public void ApplyCurrentOutfit()
        {
            SetJersey(jerseyIndex);
            SetShorts(shortsIndex);
            SetSocks(socksIndex);
            SetFootwear(footwearIndex);
        }

        public void SetJersey(int index)
        {
            jerseyIndex = Mathf.Clamp(index, 0, JerseyAssetNames.Length - 1);
            currentJerseyGo = SpawnAndRebindGarment(JerseyAssetNames[jerseyIndex], currentJerseyGo, "Jerseys");
        }

        public void SetShorts(int index)
        {
            shortsIndex = Mathf.Clamp(index, 0, ShortsAssetNames.Length - 1);
            currentShortsGo = SpawnAndRebindGarment(ShortsAssetNames[shortsIndex], currentShortsGo, "Shorts");
        }

        public void SetSocks(int index)
        {
            socksIndex = Mathf.Clamp(index, 0, SocksAssetNames.Length - 1);
            currentSocksGo = SpawnAndRebindGarment(SocksAssetNames[socksIndex], currentSocksGo, "Socks");
        }

        public void SetFootwear(int index)
        {
            footwearIndex = Mathf.Clamp(index, 0, FootwearAssetNames.Length - 1);
            currentFootwearGo = SpawnAndRebindGarment(FootwearAssetNames[footwearIndex], currentFootwearGo, "Footwear");
        }

        public void NextJersey()     => SetJersey((jerseyIndex + 1) % JerseyAssetNames.Length);
        public void PreviousJersey() => SetJersey((jerseyIndex - 1 + JerseyAssetNames.Length) % JerseyAssetNames.Length);

        public void NextShorts()     => SetShorts((shortsIndex + 1) % ShortsAssetNames.Length);
        public void PreviousShorts() => SetShorts((shortsIndex - 1 + ShortsAssetNames.Length) % ShortsAssetNames.Length);

        public void NextSocks()      => SetSocks((socksIndex + 1) % SocksAssetNames.Length);
        public void PreviousSocks()  => SetSocks((socksIndex - 1 + SocksAssetNames.Length) % SocksAssetNames.Length);

        public void NextFootwear()     => SetFootwear((footwearIndex + 1) % FootwearAssetNames.Length);
        public void PreviousFootwear() => SetFootwear((footwearIndex - 1 + FootwearAssetNames.Length) % FootwearAssetNames.Length);

        public void RandomOutfit()
        {
            jerseyIndex   = Random.Range(0, JerseyAssetNames.Length);
            shortsIndex   = Random.Range(0, ShortsAssetNames.Length);
            socksIndex    = Random.Range(0, SocksAssetNames.Length);
            footwearIndex = Random.Range(0, FootwearAssetNames.Length);
            ApplyCurrentOutfit();
        }

        public void ResetOutfit()
        {
            jerseyIndex   = 0;
            shortsIndex   = 0;
            socksIndex    = 0;
            footwearIndex = 0;
            ApplyCurrentOutfit();
        }

        private GameObject SpawnAndRebindGarment(string assetName, GameObject existingInstance, string parentCategoryName)
        {
            if (existingInstance != null)
            {
                DestroyImmediate(existingInstance);
            }

            var prefab = Resources.Load<GameObject>("Models/Modular/" + assetName);
            if (prefab == null)
            {
                Debug.LogError($"[AthleteOutfitManager] Failed to load 3D FBX asset: Models/Modular/{assetName}");
                return null;
            }

            Transform categoryParent = transform.Find("Clothing/" + parentCategoryName);
            if (categoryParent == null)
            {
                Transform clothingRoot = transform.Find("Clothing");
                if (clothingRoot == null)
                {
                    clothingRoot = new GameObject("Clothing").transform;
                    clothingRoot.SetParent(transform, false);
                }
                categoryParent = new GameObject(parentCategoryName).transform;
                categoryParent.SetParent(clothingRoot, false);
            }

            var newInstance = Instantiate(prefab, categoryParent);
            newInstance.name = assetName;

            var smr = newInstance.GetComponentInChildren<SkinnedMeshRenderer>(true);
            if (smr != null)
            {
                ClothingRebinder.Rebind(smr, characterSkeleton);
                var valResult = AthleteCharacterValidator.ValidateGarment(newInstance, bodyRenderer);
                if (!valResult.isValid)
                {
                    Debug.LogError($"[AthleteOutfitManager] Validation failed for {assetName}: {valResult.errorMessage}");
                }
            }

            return newInstance;
        }
    }
}
