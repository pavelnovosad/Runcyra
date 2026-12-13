using System.IO;
using UnityEditor;
using UnityEngine;

public static class SetupVisualMaterials
{
    private const string MaterialRoot = "Assets/GeneratedWorldMaterials";
    private const string TextureRoot = "Assets/GeneratedWorldMaterials/Textures";

    [MenuItem("RunCyra/Setup Visual Materials")]
    public static void Execute()
    {
        Directory.CreateDirectory(MaterialRoot);
        Directory.CreateDirectory(TextureRoot);

        CreateMaterial("Track_Tartan_Pro", new Color(0.52f, 0.045f, 0.035f), 0.02f, 0.58f, CreateSpeckledTexture("TrackTartan", new Color(0.48f, 0.04f, 0.035f), new Color(0.82f, 0.14f, 0.10f), 0.18f));
        CreateMaterial("Grass_Detail_Pro", new Color(0.08f, 0.36f, 0.12f), 0.0f, 0.34f, CreateStripedTexture("GrassDetail", new Color(0.06f, 0.28f, 0.10f), new Color(0.18f, 0.48f, 0.16f), 11));
        CreateMaterial("Concrete_Stadium_Pro", new Color(0.55f, 0.57f, 0.59f), 0.0f, 0.42f, CreateSpeckledTexture("ConcreteDetail", new Color(0.42f, 0.43f, 0.45f), new Color(0.74f, 0.75f, 0.76f), 0.10f));
        CreateMaterial("Metal_Brushed_Pro", new Color(0.58f, 0.62f, 0.66f), 0.55f, 0.72f, CreateStripedTexture("BrushedMetal", new Color(0.42f, 0.45f, 0.48f), new Color(0.80f, 0.82f, 0.84f), 19));
        CreateMaterial("Glass_Stadium_Pro", new Color(0.42f, 0.80f, 0.96f, 0.58f), 0.0f, 0.92f, CreateStripedTexture("GlassPanel", new Color(0.18f, 0.42f, 0.56f), new Color(0.74f, 0.94f, 1f), 7));
        CreateMaterial("Kit_Bib_Pro", new Color(0.95f, 0.96f, 0.98f), 0.0f, 0.48f, CreateBibTexture());

        AssetDatabase.SaveAssets();
        AssetDatabase.Refresh();
        Debug.Log("RunCyra visual materials setup complete");
    }

    private static void CreateMaterial(string name, Color color, float metallic, float smoothness, Texture2D mainTexture)
    {
        var path = $"{MaterialRoot}/{name}.mat";
        var material = AssetDatabase.LoadAssetAtPath<Material>(path);
        if (material == null)
        {
            material = new Material(Shader.Find("Standard"));
            AssetDatabase.CreateAsset(material, path);
        }

        material.name = name;
        material.color = color;
        material.mainTexture = mainTexture;
        material.SetFloat("_Metallic", metallic);
        material.SetFloat("_Glossiness", smoothness);
        if (name.Contains("Glass"))
        {
            material.SetFloat("_Mode", 3f);
            material.SetInt("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.SrcAlpha);
            material.SetInt("_DstBlend", (int)UnityEngine.Rendering.BlendMode.OneMinusSrcAlpha);
            material.SetInt("_ZWrite", 0);
            material.DisableKeyword("_ALPHATEST_ON");
            material.EnableKeyword("_ALPHABLEND_ON");
            material.renderQueue = 3000;
        }
        EditorUtility.SetDirty(material);
    }

    private static Texture2D CreateSpeckledTexture(string name, Color baseColor, Color fleckColor, float fleckChance)
    {
        return CreateTexture(name, (x, y) =>
        {
            var n = Mathf.PerlinNoise(x * 0.19f, y * 0.23f);
            return n > 1f - fleckChance ? Color.Lerp(baseColor, fleckColor, 0.72f) : Color.Lerp(baseColor, fleckColor, n * 0.22f);
        });
    }

    private static Texture2D CreateStripedTexture(string name, Color a, Color b, int stripe)
    {
        return CreateTexture(name, (x, y) =>
        {
            var band = ((x + y / 3) / Mathf.Max(1, stripe)) % 2 == 0;
            var noise = Mathf.PerlinNoise(x * 0.11f, y * 0.11f) * 0.15f;
            return Color.Lerp(band ? a : b, band ? b : a, noise);
        });
    }

    private static Texture2D CreateBibTexture()
    {
        return CreateTexture("BibNumberPanel", (x, y) =>
        {
            var border = x < 10 || x > 117 || y < 10 || y > 117;
            var numeral = (x > 42 && x < 52 && y > 30 && y < 98) || (x > 70 && x < 80 && y > 30 && y < 98) || (y > 86 && y < 96 && x > 42 && x < 80);
            if (border) return new Color(0.08f, 0.10f, 0.12f);
            if (numeral) return new Color(0.04f, 0.06f, 0.08f);
            return new Color(0.94f, 0.95f, 0.96f);
        });
    }

    private static Texture2D CreateTexture(string name, System.Func<int, int, Color> pixel)
    {
        var assetPath = $"{TextureRoot}/{name}.asset";
        var existing = AssetDatabase.LoadAssetAtPath<Texture2D>(assetPath);
        if (existing != null)
        {
            return existing;
        }

        var texture = new Texture2D(128, 128, TextureFormat.RGBA32, true)
        {
            name = name,
            wrapMode = TextureWrapMode.Repeat,
            filterMode = FilterMode.Trilinear,
        };
        for (var y = 0; y < texture.height; y++)
        {
            for (var x = 0; x < texture.width; x++)
            {
                texture.SetPixel(x, y, pixel(x, y));
            }
        }
        texture.Apply(true, false);
        AssetDatabase.CreateAsset(texture, assetPath);
        return texture;
    }
}
