using System;
using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.iOS.Xcode;
using UnityEngine;
using Application = UnityEngine.Application;

namespace FlutterUnityIntegration.Editor
{
    public static class Build
    {
        private static readonly string ProjectPath = Path.GetFullPath(Path.Combine(Application.dataPath, ".."));
        private static readonly string IOSExportPath = Path.GetFullPath(Path.Combine(ProjectPath, "../ios/UnityLibrary"));

        [MenuItem("Flutter/Export IOS (Debug)")]
        public static void DoBuildIOSDebug()
        {
            BuildIOS(IOSExportPath, false);
        }

        [MenuItem("Flutter/Export IOS (Release)")]
        public static void DoBuildIOSRelease()
        {
            BuildIOS(IOSExportPath, true);
        }

        public static void BuildIOS(string path, bool isReleaseBuild)
        {
            var originalTarget = EditorUserBuildSettings.activeBuildTarget;
            var originalGroup = EditorUserBuildSettings.selectedBuildTargetGroup;

            try
            {
                EditorUserBuildSettings.SwitchActiveBuildTarget(BuildTargetGroup.iOS, BuildTarget.iOS);

                if (Directory.Exists(path))
                {
                    Directory.Delete(path, true);
                }

                var scenes = GetEnabledScenes();
                if (scenes.Length == 0)
                {
                    throw new Exception("No enabled scenes found. Bootstrap the world first.");
                }

                PlayerSettings.SetApplicationIdentifier(UnityEditor.Build.NamedBuildTarget.iOS, "com.athletics.athleticsApp");
                PlayerSettings.iOS.targetDevice = iOSTargetDevice.iPhoneAndiPad;
                PlayerSettings.iOS.sdkVersion = iOSSdkVersion.DeviceSDK;
                PlayerSettings.SetScriptingBackend(UnityEditor.Build.NamedBuildTarget.iOS, ScriptingImplementation.IL2CPP);

                var options = new BuildPlayerOptions
                {
                    scenes = scenes,
                    target = BuildTarget.iOS,
                    locationPathName = path,
                    options = isReleaseBuild ? BuildOptions.None : BuildOptions.Development | BuildOptions.AllowDebugging
                };

                var report = BuildPipeline.BuildPlayer(options);
                if (report.summary.result != BuildResult.Succeeded)
                {
                    throw new Exception("iOS build failed");
                }

                XcodePostBuild.PostBuild(BuildTarget.iOS, path, isReleaseBuild);
                Debug.Log($"-- iOS {(isReleaseBuild ? "Release" : "Debug")} Export: SUCCESSFUL --");
            }
            finally
            {
                if (originalTarget != EditorUserBuildSettings.activeBuildTarget)
                {
                    EditorUserBuildSettings.SwitchActiveBuildTarget(originalGroup, originalTarget);
                }
            }
        }

        private static string[] GetEnabledScenes()
        {
            var scenes = EditorBuildSettings.scenes;
            var enabled = new System.Collections.Generic.List<string>();
            foreach (var scene in scenes)
            {
                if (scene.enabled)
                {
                    enabled.Add(scene.path);
                }
            }

            if (enabled.Count > 0)
            {
                return enabled.ToArray();
            }

            return new[]
            {
                "Assets/Scenes/MainMapScene.unity",
                "Assets/Scenes/StadiumScene.unity",
                "Assets/Scenes/LabOverlay.unity",
                "Assets/Scenes/ShopOverlay.unity",
                "Assets/Scenes/MuseumOverlay.unity",
            };
        }
    }
}
