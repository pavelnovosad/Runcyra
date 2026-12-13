using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace RunCyra.EditorTools
{
    /// <summary>
    /// Captures genuine in-engine frames from the active Unity scene cameras
    /// and saves them directly to the artifact directory.
    /// </summary>
    public static class LiveViewportCaptureTool
    {
        private const string ArtifactDir = "/Users/pavelnovosad/.gemini/antigravity/brain/d7ffab66-e2eb-4312-9258-c14813952f64";

        [MenuItem("RunCyra/📸 Capture Live Viewport (Stadium & Campus)", false, -50)]
        public static void CaptureAllLiveScenes()
        {
            Directory.CreateDirectory(ArtifactDir);

            // 1. Capture Stadium Scene
            CaptureScene("Assets/Scenes/StadiumScene.unity", "live_stadium_viewport.png");

            // 2. Capture Campus Main Map Scene
            CaptureScene("Assets/Scenes/MainMapScene.unity", "live_campus_viewport.png");

            Debug.Log("[LiveViewportCaptureTool] 📸 Captured live engine viewports to artifact folder!");
            EditorUtility.DisplayDialog("📸 Live Engine Viewport Captured", 
                "Skutečný záběr z běžícího Unity renderu byl zachycen a uložen!", "OK");
        }

        private static void CaptureScene(string scenePath, string fileName)
        {
            if (!File.Exists(scenePath)) return;

            var scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);
            var cam = UnityEngine.Camera.main;
            if (cam == null)
            {
                var camGo = GameObject.Find("Main Camera") ?? GameObject.FindWithTag("MainCamera");
                if (camGo != null) cam = camGo.GetComponent<UnityEngine.Camera>();
            }

            if (cam == null)
            {
                Debug.LogWarning($"[LiveViewportCaptureTool] No camera found in {scenePath}");
                return;
            }

            int width = 1920;
            int height = 1080;
            var rt = new RenderTexture(width, height, 24, RenderTextureFormat.ARGB32)
            {
                antiAliasing = 4
            };

            var prevTarget = cam.targetTexture;
            cam.targetTexture = rt;
            cam.Render();

            RenderTexture.active = rt;
            var tex = new Texture2D(width, height, TextureFormat.RGB24, false);
            tex.ReadPixels(new Rect(0, 0, width, height), 0, 0);
            tex.Apply();

            cam.targetTexture = prevTarget;
            RenderTexture.active = null;
            Object.DestroyImmediate(rt);

            byte[] bytes = tex.EncodeToPNG();
            Object.DestroyImmediate(tex);

            string outPath = Path.Combine(ArtifactDir, fileName);
            File.WriteAllBytes(outPath, bytes);
            Debug.Log($"[LiveViewportCaptureTool] Saved live capture to {outPath}");
        }
    }
}
