using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Modular
{
    /// <summary>
    /// Master Specification item 63: Dynamically rebinds a newly spawned 3D clothing
    /// SkinnedMeshRenderer to the master character armature bones.
    /// </summary>
    public static class ClothingRebinder
    {
        public static bool Rebind(SkinnedMeshRenderer clothingSmr, Transform masterSkeletonRoot)
        {
            if (clothingSmr == null)
            {
                Debug.LogError("[ClothingRebinder] Error: Clothing SkinnedMeshRenderer is null!");
                return false;
            }

            if (masterSkeletonRoot == null)
            {
                Debug.LogError("[ClothingRebinder] Error: Master Skeleton Root is null!");
                return false;
            }

            // 1. Map all bone transforms in master skeleton by name
            var boneMap = new Dictionary<string, Transform>();
            PopulateBoneMap(masterSkeletonRoot, boneMap);

            // 2. Re-map clothing bones
            var origBones = clothingSmr.bones;
            var newBones = new Transform[origBones.Length];
            int matchedBones = 0;

            for (int i = 0; i < origBones.Length; i++)
            {
                if (origBones[i] == null) continue;

                string boneName = origBones[i].name;
                if (boneMap.TryGetValue(boneName, out var targetBone))
                {
                    newBones[i] = targetBone;
                    matchedBones++;
                }
                else
                {
                    Debug.LogWarning($"[ClothingRebinder] Bone '{boneName}' not found in master skeleton!");
                    newBones[i] = origBones[i];
                }
            }

            // 3. Assign new bones and rootBone
            clothingSmr.bones = newBones;

            if (clothingSmr.rootBone != null && boneMap.TryGetValue(clothingSmr.rootBone.name, out var newRoot))
            {
                clothingSmr.rootBone = newRoot;
            }
            else if (boneMap.TryGetValue("Hips", out var hips))
            {
                clothingSmr.rootBone = hips;
            }

            return matchedBones > 0;
        }

        private static void PopulateBoneMap(Transform parent, Dictionary<string, Transform> map)
        {
            if (!map.ContainsKey(parent.name))
            {
                map[parent.name] = parent;
            }

            for (int i = 0; i < parent.childCount; i++)
            {
                PopulateBoneMap(parent.GetChild(i), map);
            }
        }
    }
}
