using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace RunCyra.Editor
{
    /// <summary>
    /// Wires a real CC0 HDRI sky (Poly Haven) as the scene skybox + image-based
    /// lighting source — realistic sky, ambient and reflections in one go. The big
    /// "looks real" upgrade over the flat procedural gradient.
    ///
    /// Run: -executeMethod RunCyra.Editor.SkySetupTool.SetupBatch
    /// </summary>
    public static class SkySetupTool
    {
        private const string Hdr = "Assets/Art/Sky/StadiumSky.hdr";
        private const string MatPath = "Assets/Resources/Materials/StadiumSky.mat";

        public static void SetupBatch()
        {
            try { Setup(); EditorApplication.Exit(0); }
            catch (System.Exception e) { Debug.LogError($"[SkySetupTool] {e}"); EditorApplication.Exit(1); }
        }

        [MenuItem("Tools/RunCyra/Setup HDRI Sky")]
        public static void Setup()
        {
            // HDR imports linear (no sRGB); keep 2D for the panoramic skybox shader.
            var ti = (TextureImporter)AssetImporter.GetAtPath(Hdr);
            if (ti != null)
            {
                ti.textureShape = TextureImporterShape.Texture2D;
                ti.sRGBTexture = false;
                ti.maxTextureSize = 2048;
                ti.SaveAndReimport();
            }
            var tex = AssetDatabase.LoadAssetAtPath<Texture>(Hdr);

            var sky = Shader.Find("Skybox/Panoramic");
            var mat = AssetDatabase.LoadAssetAtPath<Material>(MatPath);
            if (mat == null) { mat = new Material(sky); AssetDatabase.CreateAsset(mat, MatPath); }
            else mat.shader = sky;
            mat.SetTexture("_MainTex", tex);
            if (mat.HasFloat("_Mapping")) mat.SetFloat("_Mapping", 1);     // LatLong
            if (mat.HasFloat("_ImageType")) mat.SetFloat("_ImageType", 0); // 360
            if (mat.HasFloat("_Exposure")) mat.SetFloat("_Exposure", 1.05f);
            EditorUtility.SetDirty(mat);
            AssetDatabase.SaveAssets();

            foreach (var scenePath in new[] { "Assets/Scenes/StadiumScene.unity", "Assets/Scenes/MainMapScene.unity" })
            {
                if (!File.Exists(scenePath)) continue;
                var scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);
                RenderSettings.skybox = mat;
                RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Skybox;
                RenderSettings.defaultReflectionMode = UnityEngine.Rendering.DefaultReflectionMode.Skybox;
                RenderSettings.reflectionIntensity = 1f;
                DynamicGI.UpdateEnvironment();
                EditorSceneManager.MarkSceneDirty(scene);
                EditorSceneManager.SaveScene(scene);
                Debug.Log($"[SkySetupTool] {scenePath}: HDRI sky + skybox IBL wired");
            }
            Debug.Log("[SkySetupTool] DONE");
        }
    }
}
