using System;
using System.IO;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;

namespace RunCyra.Editor
{
    /// <summary>
    /// Matches the Unity scene's lighting and atmosphere to the Blender campus.
    ///
    /// The campus reads the way it does largely because of its light: a low
    /// sun kept at roughly 33 degrees for modelling, a specific sky, and a
    /// deliberately thin haze. Rebuilding the geometry under Unity's default
    /// 45-degree white sun throws that away, and the world stops looking like
    /// the place it was authored as.
    ///
    /// blender_unity/u_env.py reads those out of the blend; this applies them.
    ///
    /// Run: -executeMethod RunCyra.Editor.CampusEnvironmentImporter.ImportBatch
    /// </summary>
    public static class CampusEnvironmentImporter
    {
        private const string SkyDir = "Assets/Art/Campus/Sky";
        private const string SkyMat = SkyDir + "/CampusSky.mat";

        [Serializable]
        private class SunSpec
        {
            public string name;
            public float[] direction;
            public float elevationDegrees;
            public float[] color;
            public float blenderEnergy;
            public float unityIntensity = 1f;
            public float angularDiameterDegrees = 0.526f;
        }

        [Serializable]
        private class WorldSpec
        {
            public string hdri;
            public float backgroundStrength = 1f;
            public float[] backgroundColor;
        }

        [Serializable]
        private class FogSpec
        {
            public string mode;
            public float density;
            public float[] color;
        }

        [Serializable]
        private class EnvSpec
        {
            public SunSpec sun;
            public WorldSpec world;
            public FogSpec fog;
        }

        public static void ImportBatch()
        {
            try { Import(); EditorApplication.Exit(0); }
            catch (Exception e) { Debug.LogError($"[CampusEnv] {e}"); EditorApplication.Exit(1); }
        }

        [MenuItem("Tools/RunCyra/Campus/Import Lighting From Blender", priority = 105)]
        public static void Import()
        {
            var dir = CampusTerrainImporter.SourceDir;
            var path = Path.Combine(dir, "environment.json");
            if (!File.Exists(path))
            {
                Debug.LogWarning($"[CampusEnv] no environment.json in {dir} — run u_env.py");
                return;
            }
            var spec = JsonUtility.FromJson<EnvSpec>(File.ReadAllText(path));

            ApplySun(spec.sun);
            ApplySky(spec.world);
            ApplyFog(spec.fog);
            Debug.Log($"[CampusEnv] sun at {spec.sun?.elevationDegrees ?? 0:F1} deg, " +
                      $"fog density {spec.fog?.density ?? 0:F5}");
        }

        private static void ApplySun(SunSpec sun)
        {
            if (sun == null || sun.direction == null || sun.direction.Length < 3) return;

            var go = GameObject.Find("Campus Sun");
            if (go == null)
            {
                // Take over whichever directional light the scene already has,
                // rather than adding a second one that doubles the key light.
                foreach (var l in UnityEngine.Object.FindObjectsByType<Light>())
                {
                    if (l.type != LightType.Directional) continue;
                    go = l.gameObject;
                    break;
                }
            }
            if (go == null) go = new GameObject("Campus Sun");
            go.name = "Campus Sun";

            var light = go.GetComponent<Light>() ?? go.AddComponent<Light>();
            light.type = LightType.Directional;
            var d = new Vector3(sun.direction[0], sun.direction[1], sun.direction[2]);
            if (d.sqrMagnitude > 1e-6f)
                go.transform.rotation = Quaternion.LookRotation(d.normalized);
            if (sun.color != null && sun.color.Length >= 3)
                light.color = new Color(sun.color[0], sun.color[1], sun.color[2]);
            light.intensity = sun.unityIntensity;
            light.shadows = LightShadows.Soft;
            light.shadowStrength = 0.92f;
            // A 1.7 km world needs its shadow cascades pushed out or every
            // building past 150 m loses contact shadow entirely.
            light.shadowNormalBias = 0.2f;
            light.shadowBias = 0.03f;
            light.bounceIntensity = 1f;
            RenderSettings.sun = light;
            light.enabled = true;
            // A prior import may have left the original scene sun alive.
            // Preserve a separately authored moon for the day/night system.
            foreach (var other in UnityEngine.Object.FindObjectsByType<Light>())
            {
                if (other == light || other.type != LightType.Directional ||
                    other.name.IndexOf("moon", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                other.enabled = false;
            }
        }

        private static void ApplySky(WorldSpec world)
        {
            if (world == null) return;
            RenderSettings.ambientMode = AmbientMode.Skybox;
            RenderSettings.defaultReflectionMode = DefaultReflectionMode.Skybox;

            if (string.IsNullOrEmpty(world.hdri) || !File.Exists(world.hdri))
            {
                if (world.backgroundColor != null && world.backgroundColor.Length >= 3)
                {
                    RenderSettings.ambientMode = AmbientMode.Flat;
                    RenderSettings.ambientLight = new Color(
                        world.backgroundColor[0], world.backgroundColor[1],
                        world.backgroundColor[2]);
                }
                return;
            }

            Directory.CreateDirectory(SkyDir);
            var dst = $"{SkyDir}/CampusSky{Path.GetExtension(world.hdri)}";
            if (!File.Exists(dst) ||
                File.GetLastWriteTimeUtc(world.hdri) > File.GetLastWriteTimeUtc(dst))
            {
                File.Copy(world.hdri, dst, true);
                AssetDatabase.ImportAsset(dst, ImportAssetOptions.ForceUpdate);
            }
            var ti = (TextureImporter)AssetImporter.GetAtPath(dst);
            if (ti != null)
            {
                ti.textureShape = TextureImporterShape.Texture2D;
                ti.sRGBTexture = false;          // HDR is already linear
                ti.maxTextureSize = 4096;
                ti.mipmapEnabled = true;
                ti.SaveAndReimport();
            }

            var mat = AssetDatabase.LoadAssetAtPath<Material>(SkyMat);
            if (mat == null)
            {
                mat = new Material(Shader.Find("Skybox/Panoramic"));
                AssetDatabase.CreateAsset(mat, SkyMat);
            }
            mat.SetTexture("_MainTex", AssetDatabase.LoadAssetAtPath<Texture>(dst));
            mat.SetFloat("_Exposure", Mathf.Clamp(world.backgroundStrength, 0.2f, 4f));
            EditorUtility.SetDirty(mat);
            RenderSettings.skybox = mat;
            DynamicGI.UpdateEnvironment();
        }

        private static void ApplyFog(FogSpec fog)
        {
            if (fog == null) return;
            RenderSettings.fog = true;
            RenderSettings.fogMode = fog.mode == "Exponential"
                ? FogMode.Exponential : FogMode.ExponentialSquared;
            RenderSettings.fogDensity = fog.density;
            if (fog.color != null && fog.color.Length >= 3)
                RenderSettings.fogColor = new Color(fog.color[0], fog.color[1], fog.color[2]);
        }
    }
}
