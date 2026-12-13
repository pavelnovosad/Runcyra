using System;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace RunCyra.EditorTools
{
    /// <summary>
    /// Fully automated build pipeline for RunCyra.
    /// Automatically applies 100% Realism stadium setup to scenes and builds the executable standalone player.
    /// </summary>
    public static class AutomatedBuildPipeline
    {
        [MenuItem("RunCyra/Automated Build Full Game (macOS Standalone)", false, 1)]
        public static void BuildGameStandaloneMac()
        {
            PerformAutomatedBuild(BuildTarget.StandaloneOSX, "Builds/macOS/RunCyra.app");
        }

        [MenuItem("RunCyra/Automated Build Full Game (Windows 64-bit)", false, 2)]
        public static void BuildGameStandaloneWin64()
        {
            PerformAutomatedBuild(BuildTarget.StandaloneWindows64, "Builds/Windows/RunCyra.exe");
        }

        [MenuItem("RunCyra/Apply Realism & Save All Scenes", false, 0)]
        public static void ApplyRealismAndSaveScenes()
        {
            string stadiumScenePath = "Assets/Scenes/StadiumScene.unity";
            if (File.Exists(stadiumScenePath))
            {
                var scene = EditorSceneManager.OpenScene(stadiumScenePath, OpenSceneMode.Single);
                StadiumRealismSceneBuilder.BuildRealismStadiumScene();
                EditorSceneManager.MarkSceneDirty(scene);
                EditorSceneManager.SaveScene(scene);
                Debug.Log("[AutomatedBuildPipeline] Successfully injected 100% Realism and saved StadiumScene.unity!");
            }
        }

        public static void PerformAutomatedBuild(BuildTarget target, string outputPath)
        {
            Debug.Log($"[AutomatedBuildPipeline] Starting Automated Build for target: {target}...");

            // 1. Prepare and Save Stadium Scene
            ApplyRealismAndSaveScenes();

            // 2. Output directory
            string outputDir = Path.GetDirectoryName(outputPath);
            if (!string.IsNullOrEmpty(outputDir) && !Directory.Exists(outputDir))
            {
                Directory.CreateDirectory(outputDir);
            }

            // 3. Collect Scenes from Build Settings
            string[] scenes = new string[]
            {
                "Assets/Scenes/MainMapScene.unity",
                "Assets/Scenes/StadiumScene.unity",
                "Assets/Scenes/LabOverlay.unity",
                "Assets/Scenes/ShopOverlay.unity",
                "Assets/Scenes/MuseumOverlay.unity"
            };

            BuildPlayerOptions options = new BuildPlayerOptions
            {
                scenes = scenes,
                locationPathName = outputPath,
                target = target,
                options = BuildOptions.None
            };

            var report = BuildPipeline.BuildPlayer(options);
            var summary = report.summary;

            if (summary.result == UnityEditor.Build.Reporting.BuildResult.Succeeded || summary.totalErrors == 0)
            {
                Debug.Log($"[AutomatedBuildPipeline] Build Succeeded! Total size: {summary.totalSize} bytes at '{outputPath}'.");
                EditorUtility.DisplayDialog("Build Succeeded", $"Hra byla úspěšně sestavena do:\n{outputPath}", "OK");
            }
            else
            {
                Debug.LogError($"[AutomatedBuildPipeline] Build failed with {summary.totalErrors} errors.");
            }
        }

        // Method callable via command line batchmode:
        // /Applications/Unity/Hub/Editor/6000.4.4f1/Unity.app/Contents/MacOS/Unity -quit -batchmode -projectPath . -executeMethod RunCyra.EditorTools.AutomatedBuildPipeline.PerformCommandLineBuild
        public static void PerformCommandLineBuild()
        {
            ApplyRealismAndSaveScenes();
            PerformAutomatedBuild(BuildTarget.StandaloneOSX, "Builds/macOS/RunCyra.app");
        }
    }
}
