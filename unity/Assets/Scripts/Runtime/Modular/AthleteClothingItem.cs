using UnityEngine;

namespace RunCyra.Modular
{
    public enum ClothingCategory
    {
        Jersey,
        Shorts,
        Socks,
        Spikes,
        RunningShoes
    }

    [CreateAssetMenu(fileName = "ClothingItem", menuName = "RunCyra/Modular/Clothing Item")]
    public class AthleteClothingItem : ScriptableObject
    {
        [Header("Identity")]
        public string id;
        public string displayName;
        public ClothingCategory category;

        [Header("3D Assets")]
        public GameObject prefab;
        public Mesh mesh;
        public Material material;
        public Texture2D thumbnail;

        [Header("Details")]
        [TextArea]
        public string description;
    }
}
