using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

public static class SetupUrpPipeline
{
    [MenuItem("RunCyra/Setup URP Pipeline")]
    public static void Execute()
    {
        System.IO.Directory.CreateDirectory("Assets/URP");

        var assetPath = "Assets/URP/UniversalRenderPipelineAsset.asset";
        var asset = AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(assetPath);
        if (asset == null)
        {
            asset = ScriptableObject.CreateInstance<UniversalRenderPipelineAsset>();
            asset.name = "UniversalRenderPipelineAsset";
            asset.supportsHDR = false;
            AssetDatabase.CreateAsset(asset, assetPath);
            Debug.Log("Created URP asset");
        }

        EnsureRenderer(asset);
        CreateMobileQualityAssets();

        AssignPipeline(asset);

        AssetDatabase.SaveAssets();
        AssetDatabase.Refresh();
        Debug.Log("URP setup complete");
    }

    private static void EnsureRenderer(UniversalRenderPipelineAsset asset)
    {
        var renderer = AssetDatabase.LoadAssetAtPath<ScriptableRendererData>("Assets/UniversalRenderer.asset");
        if (renderer == null)
        {
            renderer = asset.LoadBuiltinRendererData(RendererType.UniversalRenderer);
        }

        var so = new SerializedObject(asset);
        var rendererList = so.FindProperty("m_RendererDataList");
        if (rendererList.arraySize == 0)
        {
            rendererList.arraySize = 1;
        }
        rendererList.GetArrayElementAtIndex(0).objectReferenceValue = renderer;
        so.ApplyModifiedProperties();
        EditorUtility.SetDirty(asset);
    }

    private static void AssignPipeline(UniversalRenderPipelineAsset asset)
    {
        var gfxSettings = GraphicsSettings.GetGraphicsSettings();
        var so = new SerializedObject(gfxSettings);
        so.FindProperty("m_CustomRenderPipeline").objectReferenceValue = asset;
        so.ApplyModifiedProperties();

        var qualitySettingsSo = new SerializedObject(AssetDatabase.LoadAllAssetsAtPath("ProjectSettings/QualitySettings.asset")[0]);
        var qualitySettings = qualitySettingsSo.FindProperty("m_QualitySettings");
        for (var i = 0; i < qualitySettings.arraySize; i++)
        {
            var element = qualitySettings.GetArrayElementAtIndex(i);
            element.FindPropertyRelative("customRenderPipeline").objectReferenceValue = asset;
        }
        qualitySettingsSo.ApplyModifiedProperties();

        AssetDatabase.SaveAssets();
        Debug.Log("URP assigned to GraphicsSettings and QualitySettings");
    }

    private static void CreateMobileQualityAssets()
    {
        CreateQualityAsset("Battery", false, 0.70f, 0, false);
        CreateQualityAsset("Balanced", false, 0.86f, 1, true);
        CreateQualityAsset("High", true, 1.00f, 2, true);
    }

    private static void CreateQualityAsset(string name, bool hdr, float renderScale, int msaa, bool shadows)
    {
        var path = $"Assets/URP/URP_Mobile_{name}.asset";
        var asset = AssetDatabase.LoadAssetAtPath<UniversalRenderPipelineAsset>(path);
        if (asset == null)
        {
            asset = ScriptableObject.CreateInstance<UniversalRenderPipelineAsset>();
            asset.name = $"URP_Mobile_{name}";
            AssetDatabase.CreateAsset(asset, path);
        }

        asset.supportsHDR = hdr;
        asset.renderScale = renderScale;
        asset.msaaSampleCount = msaa switch
        {
            2 => 4,
            1 => 2,
            _ => 1,
        };
        var so = new SerializedObject(asset);
        SetBoolIfExists(so, "m_MainLightShadowsSupported", shadows);
        SetBoolIfExists(so, "m_AdditionalLightShadowsSupported", shadows && name == "High");
        so.ApplyModifiedProperties();
        EnsureRenderer(asset);
        EditorUtility.SetDirty(asset);
    }

    private static void SetBoolIfExists(SerializedObject so, string propertyName, bool value)
    {
        var property = so.FindProperty(propertyName);
        if (property != null)
        {
            property.boolValue = value;
        }
    }

}
