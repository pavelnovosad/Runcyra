using UnityEditor;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// One-shot migration of legacy Standard-shader material assets to URP Lit.
    ///
    /// The project renders with URP, where the built-in Standard shader is
    /// unsupported — every authored material still referencing it (the whole
    /// stadium scene set) draws MAGENTA. This migrates the shader reference
    /// while carrying colour, texture, metallic and smoothness across.
    ///
    /// Run with:
    ///   Unity -batchmode -executeMethod RunCyra.Editor.UrpMaterialMigrator.Migrate -quit
    /// or from the menu: Tools > RunCyra > Migrate Standard Materials To URP.
    /// </summary>
    public static class UrpMaterialMigrator
    {
        [MenuItem("Tools/RunCyra/Migrate Standard Materials To URP")]
        public static void Migrate()
        {
            var urpLit = Shader.Find("Universal Render Pipeline/Lit");
            if (urpLit == null)
            {
                Debug.LogError("[UrpMaterialMigrator] URP Lit shader not found — is URP installed?");
                if (Application.isBatchMode)
                {
                    EditorApplication.Exit(1);
                }
                return;
            }

            var migrated = 0;
            foreach (var guid in AssetDatabase.FindAssets("t:Material", new[] { "Assets" }))
            {
                var path = AssetDatabase.GUIDToAssetPath(guid);
                if (path.Contains("TextMesh Pro"))
                {
                    continue;
                }

                var material = AssetDatabase.LoadAssetAtPath<Material>(path);
                if (material == null || material.shader == null || material.shader.name != "Standard")
                {
                    continue;
                }

                var color = material.HasProperty("_Color") ? material.GetColor("_Color") : Color.white;
                var mainTex = material.HasProperty("_MainTex") ? material.GetTexture("_MainTex") : null;
                var mainScale = material.HasProperty("_MainTex") ? material.GetTextureScale("_MainTex") : Vector2.one;
                var metallic = material.HasProperty("_Metallic") ? material.GetFloat("_Metallic") : 0f;
                var smoothness = material.HasProperty("_Glossiness") ? material.GetFloat("_Glossiness") : 0.5f;
                var bumpMap = material.HasProperty("_BumpMap") ? material.GetTexture("_BumpMap") : null;
                var emissionOn = material.IsKeywordEnabled("_EMISSION");
                var emission = material.HasProperty("_EmissionColor") ? material.GetColor("_EmissionColor") : Color.black;

                material.shader = urpLit;
                material.SetColor("_BaseColor", color);
                material.color = color;
                if (mainTex != null)
                {
                    material.SetTexture("_BaseMap", mainTex);
                    material.SetTextureScale("_BaseMap", mainScale);
                }
                material.SetFloat("_Metallic", metallic);
                material.SetFloat("_Smoothness", smoothness);
                if (bumpMap != null)
                {
                    material.SetTexture("_BumpMap", bumpMap);
                    material.EnableKeyword("_NORMALMAP");
                }
                if (emissionOn && emission.maxColorComponent > 0.001f)
                {
                    material.EnableKeyword("_EMISSION");
                    material.SetColor("_EmissionColor", emission);
                    material.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
                }

                EditorUtility.SetDirty(material);
                migrated++;
                Debug.Log($"[UrpMaterialMigrator] migrated {path}");
            }

            AssetDatabase.SaveAssets();
            Debug.Log($"[UrpMaterialMigrator] DONE — migrated {migrated} material(s) to URP Lit");
            if (Application.isBatchMode)
            {
                EditorApplication.Exit(0);
            }
        }
    }
}
