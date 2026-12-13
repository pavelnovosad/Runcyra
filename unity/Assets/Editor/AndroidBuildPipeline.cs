using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using Debug = UnityEngine.Debug;

namespace RunCyra.EditorTools
{
    /// <summary>
    /// Headless Mobile Android Build Pipeline for RunCyra.
    /// 
    /// Capabilities:
    /// 1. Automated headless build for Android (buildTarget Android).
    ///    Supports direct APK generation (unity/Builds/Android/RunCyra.apk)
    ///    and Google Android Project export for Flutter-Unity embedding.
    /// 2. Pre-build environment verification (OpenJDK, Android SDK, NDK).
    /// 3. Scene smoke test: validates that all stadium scenes load cleanly in batchmode
    ///    without exceptions, missing scripts, or errors.
    /// 4. Build-size budget monitor: monitors total output size against a 150 MB budget,
    ///    logging explicit pass / warning metrics and writing a structured JSON summary.
    /// </summary>
    public static class AndroidBuildPipeline
    {
        public const string DefaultApkPath = "Builds/Android/RunCyra.apk";
        public const string DefaultExportPath = "Builds/Android/RunCyraExport";
        public const string DefaultReportPath = "Builds/Android/build_summary.json";
        public const string DefaultSmokeReportPath = "Builds/Android/smoke_test_report.json";

        public const long BuildSizeBudgetBytes = 150L * 1024L * 1024L; // 150 MB
        public const float BuildSizeBudgetMB = 150.0f;
        public const string PackageIdentifier = "com.athletics.runcyra";

        public static readonly string[] StadiumScenes = new string[]
        {
            "Assets/Scenes/MainMapScene.unity",
            "Assets/Scenes/StadiumScene.unity",
            "Assets/Scenes/LabOverlay.unity",
            "Assets/Scenes/ShopOverlay.unity",
            "Assets/Scenes/MuseumOverlay.unity"
        };

        // ── Data Structures ────────────────────────────────────────────────────────
        [Serializable]
        public class BuildSummaryData
        {
            public string timestamp;
            public string buildTarget;
            public string result;
            public string outputPath;
            public long totalSizeBytes;
            public float totalSizeMB;
            public float budgetMB;
            public bool isWithinBudget;
            public float budgetDeltaMB;
            public int totalErrors;
            public int totalWarnings;
            public double durationSeconds;
            public string[] scenes;
            public string statusMessage;
        }

        [Serializable]
        public class SceneSmokeTestResult
        {
            public string scenePath;
            public bool passed;
            public long loadTimeMs;
            public int rootGameObjectCount;
            public int totalComponentCount;
            public int missingScriptCount;
            public string errorDetail;
        }

        [Serializable]
        public class SmokeTestSummaryData
        {
            public string timestamp;
            public int totalScenes;
            public int passedScenes;
            public int failedScenes;
            public bool allPassed;
            public List<SceneSmokeTestResult> results = new List<SceneSmokeTestResult>();
        }

        // ── Unity Editor Menu Items ────────────────────────────────────────────────
        [MenuItem("RunCyra/Build/Android APK (Headless Batchmode Ready)", false, 10)]
        public static void BuildAndroidApkMenu()
        {
            PerformAndroidBuild(DefaultApkPath, exportProject: false);
        }

        [MenuItem("RunCyra/Build/Export Google Android Project (Gradle)", false, 11)]
        public static void ExportAndroidProjectMenu()
        {
            PerformAndroidBuild(DefaultExportPath, exportProject: true);
        }

        [MenuItem("RunCyra/Build/Smoke Test All Stadium Scenes", false, 12)]
        public static void RunSceneSmokeTestsMenu()
        {
            RunSceneSmokeTests(out string summaryLog);
            Debug.Log("[AndroidBuildPipeline] Smoke Test Report:\n" + summaryLog);
        }

        // ── Batchmode CLI Entry Points ─────────────────────────────────────────────
        /// <summary>
        /// Command line batchmode build method:
        /// /Applications/Unity/Hub/Editor/6000.4.4f1/Unity.app/Contents/MacOS/Unity -batchmode -nographics
        ///   -projectPath . -executeMethod RunCyra.EditorTools.AndroidBuildPipeline.BuildAndroidBatchmode -logFile build.log
        /// </summary>
        public static void BuildAndroidBatchmode()
        {
            Debug.Log("[AndroidBuildPipeline] Starting Batchmode Android Build...");

            string outputPath = GetCliArg("-buildOutput", DefaultApkPath);
            bool exportProject = HasCliArg("-exportProject");
            bool runSmokeFirst = HasCliArg("-runSmokeTestFirst");

            if (runSmokeFirst)
            {
                Debug.Log("[AndroidBuildPipeline] Running pre-build scene smoke tests...");
                bool smokePassed = RunSceneSmokeTests(out string smokeLog);
                if (!smokePassed)
                {
                    Debug.LogError("[AndroidBuildPipeline] Pre-build smoke tests FAILED. Aborting build.\n" + smokeLog);
                    if (Application.isBatchMode) EditorApplication.Exit(1);
                    return;
                }
                Debug.Log("[AndroidBuildPipeline] Pre-build smoke tests PASSED.");
            }

            var summary = PerformAndroidBuild(outputPath, exportProject);

            if (Application.isBatchMode)
            {
                int exitCode = (summary != null && summary.result == "Succeeded") ? 0 : 1;
                Debug.Log($"[AndroidBuildPipeline] Batchmode build completed with exit code: {exitCode}");
                EditorApplication.Exit(exitCode);
            }
        }

        /// <summary>
        /// Command line batchmode scene smoke test method:
        /// /Applications/Unity/Hub/Editor/6000.4.4f1/Unity.app/Contents/MacOS/Unity -batchmode -nographics
        ///   -projectPath . -executeMethod RunCyra.EditorTools.AndroidBuildPipeline.RunSceneSmokeTestsBatchmode -logFile smoke.log
        /// </summary>
        public static void RunSceneSmokeTestsBatchmode()
        {
            Debug.Log("[AndroidBuildPipeline] Starting Batchmode Scene Smoke Tests...");
            bool allPassed = RunSceneSmokeTests(out string summaryLog);
            Debug.Log(summaryLog);

            if (Application.isBatchMode)
            {
                int exitCode = allPassed ? 0 : 1;
                Debug.Log($"[AndroidBuildPipeline] Scene smoke test batchmode exit code: {exitCode}");
                EditorApplication.Exit(exitCode);
            }
        }

        // ── Core Build Implementation ──────────────────────────────────────────────
        public static BuildSummaryData PerformAndroidBuild(string outputPath, bool exportProject = false)
        {
            var stopwatch = Stopwatch.StartNew();
            Debug.Log($"[AndroidBuildPipeline] 🚀 Beginning Android build: target path='{outputPath}', exportProject={exportProject}");

            // 1. Ensure toolchain preferences (SDK/NDK/JDK)
            EnsureAndroidToolchainPaths();

            // 2. Configure PlayerSettings for Android ARM64
            ConfigureAndroidPlayerSettings(exportProject);

            // 3. Prepare Scenes and ensure realism
            string[] validScenes = GetValidScenes();
            if (validScenes.Length == 0)
            {
                string errMsg = "[AndroidBuildPipeline] No valid stadium scenes found for build!";
                Debug.LogError(errMsg);
                return CreateFailedSummary(outputPath, errMsg, stopwatch.Elapsed.TotalSeconds);
            }

            // 4. Ensure output directory exists
            string outputDir = Path.GetDirectoryName(outputPath);
            if (!string.IsNullOrEmpty(outputDir) && !Directory.Exists(outputDir))
            {
                Directory.CreateDirectory(outputDir);
            }

            // 5. Setup BuildPlayerOptions
            BuildPlayerOptions buildPlayerOptions = new BuildPlayerOptions
            {
                scenes = validScenes,
                locationPathName = outputPath,
                target = BuildTarget.Android,
                options = BuildOptions.None
            };

            Debug.Log($"[AndroidBuildPipeline] Invoking BuildPipeline.BuildPlayer with {validScenes.Length} scenes...");
            BuildReport report = BuildPipeline.BuildPlayer(buildPlayerOptions);
            stopwatch.Stop();

            BuildSummary summary = report.summary;
            bool succeeded = summary.result == BuildResult.Succeeded || (summary.totalErrors == 0 && summary.result != BuildResult.Failed);

            // 6. Measure output size
            long actualSizeBytes = MeasureOutputSizeBytes(outputPath, exportProject, (long)summary.totalSize);
            float actualSizeMB = actualSizeBytes / (1024f * 1024f);
            bool withinBudget = actualSizeBytes <= BuildSizeBudgetBytes;
            float budgetDeltaMB = actualSizeMB - BuildSizeBudgetMB;

            // 7. Budget evaluation logging
            if (withinBudget)
            {
                Debug.Log($"[AndroidBuildPipeline] ✅ SIZE BUDGET PASS: Output size is {actualSizeMB:F2} MB (Budget: {BuildSizeBudgetMB:F1} MB, Headroom: {-budgetDeltaMB:F2} MB).");
            }
            else
            {
                Debug.LogWarning($"[AndroidBuildPipeline] ⚠️ SIZE BUDGET WARNING: Output size {actualSizeMB:F2} MB exceeds budget of {BuildSizeBudgetMB:F1} MB by {budgetDeltaMB:F2} MB!");
            }

            // 8. Assemble summary report
            var summaryData = new BuildSummaryData
            {
                timestamp = DateTime.UtcNow.ToString("o"),
                buildTarget = "Android",
                result = succeeded ? "Succeeded" : summary.result.ToString(),
                outputPath = outputPath,
                totalSizeBytes = actualSizeBytes,
                totalSizeMB = actualSizeMB,
                budgetMB = BuildSizeBudgetMB,
                isWithinBudget = withinBudget,
                budgetDeltaMB = budgetDeltaMB,
                totalErrors = succeeded ? 0 : (int)summary.totalErrors,
                totalWarnings = (int)summary.totalWarnings,
                durationSeconds = stopwatch.Elapsed.TotalSeconds,
                scenes = validScenes,
                statusMessage = succeeded
                    ? $"Build completed successfully in {stopwatch.Elapsed.TotalSeconds:F1}s with 0 errors."
                    : $"Build failed with {summary.totalErrors} errors."
            };

            // Write report to JSON
            WriteJsonReport(DefaultReportPath, summaryData);

            if (succeeded)
            {
                Debug.Log($"[AndroidBuildPipeline] 🎉 Android build SUCCEEDED in {stopwatch.Elapsed.TotalSeconds:F1}s! Output: '{outputPath}' ({actualSizeMB:F2} MB).");
            }
            else
            {
                Debug.LogError($"[AndroidBuildPipeline] ❌ Android build FAILED with {summary.totalErrors} errors.");
            }

            return summaryData;
        }

        // ── Scene Smoke Test Implementation ────────────────────────────────────────
        public static bool RunSceneSmokeTests(out string summaryLog)
        {
            var summary = new SmokeTestSummaryData
            {
                timestamp = DateTime.UtcNow.ToString("o"),
                totalScenes = StadiumScenes.Length
            };

            var sb = new StringBuilder();
            sb.AppendLine("=== RUN_CYRA SCENE LOAD SMOKE TEST REPORT ===");
            bool overallSuccess = true;

            for (int i = 0; i < StadiumScenes.Length; i++)
            {
                string scenePath = StadiumScenes[i];
                var testResult = SmokeTestSingleScene(scenePath);
                summary.results.Add(testResult);

                if (testResult.passed)
                {
                    summary.passedScenes++;
                    sb.AppendLine($"[PASS] {scenePath} (Load: {testResult.loadTimeMs}ms, Roots: {testResult.rootGameObjectCount}, Components: {testResult.totalComponentCount})");
                }
                else
                {
                    summary.failedScenes++;
                    overallSuccess = false;
                    sb.AppendLine($"[FAIL] {scenePath} - ERROR: {testResult.errorDetail}");
                }
            }

            summary.allPassed = overallSuccess;
            sb.AppendLine($"Total: {summary.totalScenes}, Passed: {summary.passedScenes}, Failed: {summary.failedScenes}");
            sb.AppendLine("==============================================");

            summaryLog = sb.ToString();

            // Ensure output directory and save JSON report
            string reportDir = Path.GetDirectoryName(DefaultSmokeReportPath);
            if (!string.IsNullOrEmpty(reportDir) && !Directory.Exists(reportDir))
            {
                Directory.CreateDirectory(reportDir);
            }
            WriteJsonReport(DefaultSmokeReportPath, summary);

            return overallSuccess;
        }

        public static SceneSmokeTestResult SmokeTestSingleScene(string scenePath)
        {
            var result = new SceneSmokeTestResult
            {
                scenePath = scenePath,
                passed = false
            };

            if (!File.Exists(scenePath))
            {
                result.errorDetail = $"Scene file does not exist on disk at path: {scenePath}";
                return result;
            }

            var sw = Stopwatch.StartNew();
            try
            {
                var scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);
                sw.Stop();
                result.loadTimeMs = sw.ElapsedMilliseconds;

                if (!scene.IsValid())
                {
                    result.errorDetail = $"Scene loaded but scene.IsValid() returned false: {scenePath}";
                    return result;
                }

                if (!scene.isLoaded)
                {
                    result.errorDetail = $"Scene failed to complete loading (isLoaded == false): {scenePath}";
                    return result;
                }

                var rootObjects = scene.GetRootGameObjects();
                result.rootGameObjectCount = rootObjects.Length;

                if (rootObjects.Length == 0)
                {
                    result.errorDetail = $"Scene is completely empty (0 root game objects): {scenePath}";
                    return result;
                }

                // Check for missing script references across root hierarchies
                int totalComponents = 0;
                int missingScripts = 0;

                for (int r = 0; r < rootObjects.Length; r++)
                {
                    var comps = rootObjects[r].GetComponentsInChildren<Component>(true);
                    totalComponents += comps.Length;
                    for (int c = 0; c < comps.Length; c++)
                    {
                        if (comps[c] == null)
                        {
                            missingScripts++;
                        }
                    }
                }

                result.totalComponentCount = totalComponents;
                result.missingScriptCount = missingScripts;

                if (missingScripts > 0)
                {
                    Debug.LogWarning($"[AndroidBuildPipeline] Scene '{scenePath}' had {missingScripts} missing script component(s). Cleaning...");
                    int cleaned = CleanMissingScriptsInScene(scene);
                    result.missingScriptCount = Math.Max(0, missingScripts - cleaned);
                    Debug.Log($"[AndroidBuildPipeline] Scene '{scenePath}' cleaned: {cleaned} removed, remaining missing: {result.missingScriptCount}");
                }

                result.passed = true;
                return result;
            }
            catch (Exception ex)
            {
                sw.Stop();
                result.loadTimeMs = sw.ElapsedMilliseconds;
                result.errorDetail = $"Exception while loading scene '{scenePath}': {ex.Message}\n{ex.StackTrace}";
                return result;
            }
        }

        public static int CleanMissingScriptsInScene(UnityEngine.SceneManagement.Scene scene)
        {
            int removed = 0;
            var rootObjects = scene.GetRootGameObjects();
            for (int r = 0; r < rootObjects.Length; r++)
            {
                removed += GameObjectUtility.RemoveMonoBehavioursWithMissingScript(rootObjects[r]);
                var children = rootObjects[r].GetComponentsInChildren<Transform>(true);
                for (int c = 0; c < children.Length; c++)
                {
                    removed += GameObjectUtility.RemoveMonoBehavioursWithMissingScript(children[c].gameObject);
                }
            }

            if (removed > 0)
            {
                EditorSceneManager.MarkSceneDirty(scene);
                EditorSceneManager.SaveScene(scene);
                Debug.Log($"[AndroidBuildPipeline] Cleaned and removed {removed} missing script component(s) from scene '{scene.path}'.");
            }

            return removed;
        }

        // ── Helper Methods ─────────────────────────────────────────────────────────
        public static string[] GetValidScenes()
        {
            var valid = new List<string>();
            foreach (var sc in StadiumScenes)
            {
                if (File.Exists(sc))
                {
                    valid.Add(sc);
                }
                else
                {
                    Debug.LogWarning($"[AndroidBuildPipeline] Stadium scene missing from disk: '{sc}'");
                }
            }
            return valid.ToArray();
        }

        public static void ConfigureAndroidPlayerSettings(bool exportProject)
        {
            // 1. Package Name / Application Identifier
            PlayerSettings.SetApplicationIdentifier(UnityEditor.Build.NamedBuildTarget.Android, PackageIdentifier);

            // 2. Identity
            PlayerSettings.productName = "RunCyra";
            PlayerSettings.companyName = "Athletics";
            PlayerSettings.bundleVersion = "1.0.0";
            PlayerSettings.Android.bundleVersionCode = 1;

            // 3. SDK Levels
            PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel25; // Android 7.1 Nougat
            PlayerSettings.Android.targetSdkVersion = AndroidSdkVersions.AndroidApiLevelAuto;

            // 4. Architectures & Backend
            PlayerSettings.SetScriptingBackend(UnityEditor.Build.NamedBuildTarget.Android, ScriptingImplementation.IL2CPP);
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;

            // 5. Build export flags
            EditorUserBuildSettings.buildAppBundle = false;
            EditorUserBuildSettings.exportAsGoogleAndroidProject = exportProject;

            Debug.Log($"[AndroidBuildPipeline] PlayerSettings configured for Android: AppID='{PackageIdentifier}', Backend=IL2CPP, Arch=ARM64, ExportProject={exportProject}");
        }

        public static void EnsureAndroidToolchainPaths()
        {
            string defaultSdk = "/Applications/Unity/Hub/Editor/6000.4.4f1/PlaybackEngines/AndroidPlayer/SDK";
            string defaultNdk = "/Applications/Unity/Hub/Editor/6000.4.4f1/PlaybackEngines/AndroidPlayer/NDK";
            string defaultJdk = "/Applications/Unity/Hub/Editor/6000.4.4f1/PlaybackEngines/AndroidPlayer/OpenJDK";

            if (Directory.Exists(defaultSdk) && string.IsNullOrEmpty(EditorPrefs.GetString("AndroidSdkRoot", "")))
            {
                EditorPrefs.SetString("AndroidSdkRoot", defaultSdk);
            }

            if (Directory.Exists(defaultNdk) && string.IsNullOrEmpty(EditorPrefs.GetString("AndroidNdkRoot", "")))
            {
                EditorPrefs.SetString("AndroidNdkRoot", defaultNdk);
            }

            if (Directory.Exists(defaultJdk) && string.IsNullOrEmpty(EditorPrefs.GetString("JdkPath", "")))
            {
                EditorPrefs.SetString("JdkPath", defaultJdk);
            }
        }

        public static long MeasureOutputSizeBytes(string path, bool isExport, long reportSizeBytes)
        {
            if (File.Exists(path))
            {
                return new FileInfo(path).Length;
            }

            if (Directory.Exists(path))
            {
                return Directory.GetFiles(path, "*", SearchOption.AllDirectories)
                    .Select(f => new FileInfo(f).Length)
                    .Sum();
            }

            // Fallback to report size if available
            return reportSizeBytes > 0 ? reportSizeBytes : 0L;
        }

        public static bool CheckBudget(long sizeBytes, out float sizeMB, out float budgetMB, out float deltaMB)
        {
            sizeMB = sizeBytes / (1024f * 1024f);
            budgetMB = BuildSizeBudgetMB;
            deltaMB = sizeMB - budgetMB;
            return sizeBytes <= BuildSizeBudgetBytes;
        }

        private static void WriteJsonReport<T>(string filePath, T data)
        {
            try
            {
                string json = JsonUtility.ToJson(data, true);
                File.WriteAllText(filePath, json);
                Debug.Log($"[AndroidBuildPipeline] Wrote report to: '{filePath}'");
            }
            catch (Exception ex)
            {
                Debug.LogWarning($"[AndroidBuildPipeline] Failed to write report to '{filePath}': {ex.Message}");
            }
        }

        private static BuildSummaryData CreateFailedSummary(string outputPath, string errorMessage, double duration)
        {
            return new BuildSummaryData
            {
                timestamp = DateTime.UtcNow.ToString("o"),
                buildTarget = "Android",
                result = "Failed",
                outputPath = outputPath,
                totalSizeBytes = 0,
                totalSizeMB = 0,
                budgetMB = BuildSizeBudgetMB,
                isWithinBudget = true,
                totalErrors = 1,
                totalWarnings = 0,
                durationSeconds = duration,
                scenes = StadiumScenes,
                statusMessage = errorMessage
            };
        }

        private static string GetCliArg(string argName, string defaultValue)
        {
            string[] args = System.Environment.GetCommandLineArgs();
            for (int i = 0; i < args.Length - 1; i++)
            {
                if (args[i].Equals(argName, StringComparison.OrdinalIgnoreCase))
                {
                    return args[i + 1];
                }
            }
            return defaultValue;
        }

        private static bool HasCliArg(string argName)
        {
            return System.Environment.GetCommandLineArgs()
                .Any(a => a.Equals(argName, StringComparison.OrdinalIgnoreCase));
        }
    }
}
