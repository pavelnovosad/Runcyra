using System.IO;
using System.Text.RegularExpressions;
using UnityEditor.iOS.Xcode;
using UnityEngine;

namespace FlutterUnityIntegration.Editor
{
    public static class XcodePostBuild
    {
        public static void PostBuild(UnityEditor.BuildTarget target, string pathToBuiltProject, bool isReleaseBuild)
        {
            if (target != UnityEditor.BuildTarget.iOS)
            {
                return;
            }

            var pbx = new PBXProject();
            var pbxPath = Path.Combine(pathToBuiltProject, "Unity-iPhone.xcodeproj/project.pbxproj");
            pbx.ReadFromFile(pbxPath);

            var frameworkTarget = pbx.GetUnityFrameworkTargetGuid();
            pbx.SetBuildProperty(frameworkTarget, "SKIP_INSTALL", "YES");
            pbx.SetBuildProperty(pbx.ProjectGuid(), "ENABLE_BITCODE", "NO");
            pbx.WriteToFile(pbxPath);

            var dataPath = Path.Combine(pathToBuiltProject, "Data");
            if (Directory.Exists(dataPath))
            {
                pbx.AddFolderReference(dataPath, "Data");
                pbx.WriteToFile(pbxPath);
            }

            CreateUnityFrameworkHeaderBundle(pathToBuiltProject, isReleaseBuild);
            EditUnityAppControllerHeader(Path.Combine(pathToBuiltProject, "Classes", "UnityAppController.h"));
            EditUnityAppControllerImplementation(Path.Combine(pathToBuiltProject, "Classes", "UnityAppController.mm"));
        }

        private const string TouchedMarker = "FlutterUnityIntegration";

        private static void CreateUnityFrameworkHeaderBundle(string pathToBuiltProject, bool isReleaseBuild)
        {
            var frameworkRoot = Path.Combine(pathToBuiltProject, "UnityFramework.framework");
            var configurationFolder = isReleaseBuild ? "Release-iphoneos" : "Debug-iphoneos";
            var builtFrameworkRoot = Path.GetFullPath(Path.Combine(pathToBuiltProject, "../UnityBuildDerived/Build/Products", configurationFolder, "UnityFramework.framework"));
            if (IsBuiltFrameworkFresh(builtFrameworkRoot, pathToBuiltProject))
            {
                CopyDirectory(builtFrameworkRoot, frameworkRoot);
                return;
            }

            if (File.Exists(Path.Combine(builtFrameworkRoot, "UnityFramework")))
            {
                Debug.LogWarning("Skipping stale UnityFramework.framework. Run scripts/build_unity_ios.sh to rebuild the framework after exporting Unity data.");
            }

            var headersRoot = Path.Combine(frameworkRoot, "Headers");
            var modulesRoot = Path.Combine(frameworkRoot, "Modules");

            Directory.CreateDirectory(headersRoot);
            Directory.CreateDirectory(modulesRoot);

            CopyHeader(
                Path.Combine(pathToBuiltProject, "Classes", "UnityAppController.h"),
                Path.Combine(headersRoot, "UnityAppController.h")
            );
            CopyHeader(
                Path.Combine(pathToBuiltProject, "Classes", "PluginBase", "RenderPluginDelegate.h"),
                Path.Combine(headersRoot, "RenderPluginDelegate.h")
            );
            CopyHeader(
                Path.Combine(pathToBuiltProject, "Classes", "PluginBase", "LifeCycleListener.h"),
                Path.Combine(headersRoot, "LifeCycleListener.h")
            );
            CopyHeader(
                Path.Combine(pathToBuiltProject, "UnityFramework", "UnityFramework.h"),
                Path.Combine(headersRoot, "UnityFramework.h")
            );

            File.WriteAllText(Path.Combine(modulesRoot, "module.modulemap"), @"
framework module UnityFramework {
  umbrella header ""UnityFramework.h""
  export *
  module * { export * }
}
");
        }

        private static void CopyHeader(string sourcePath, string destinationPath)
        {
            if (!File.Exists(sourcePath))
            {
                return;
            }

            File.Copy(sourcePath, destinationPath, true);
        }

        private static bool IsBuiltFrameworkFresh(string builtFrameworkRoot, string pathToBuiltProject)
        {
            var builtFrameworkBinary = Path.Combine(builtFrameworkRoot, "UnityFramework");
            if (!File.Exists(builtFrameworkBinary))
            {
                return false;
            }

            var dataMarker = Path.Combine(pathToBuiltProject, "Data", "globalgamemanagers");
            if (!File.Exists(dataMarker))
            {
                return true;
            }

            return File.GetLastWriteTimeUtc(builtFrameworkBinary) >= File.GetLastWriteTimeUtc(dataMarker);
        }

        private static void CopyDirectory(string sourceDir, string destinationDir)
        {
            if (!Directory.Exists(sourceDir))
            {
                return;
            }

            Directory.CreateDirectory(destinationDir);

            foreach (var directory in Directory.GetDirectories(sourceDir))
            {
                var destinationSubDir = Path.Combine(destinationDir, Path.GetFileName(directory));
                CopyDirectory(directory, destinationSubDir);
            }

            foreach (var file in Directory.GetFiles(sourceDir))
            {
                File.Copy(file, Path.Combine(destinationDir, Path.GetFileName(file)), true);
            }
        }

        private static void EditUnityAppControllerHeader(string path)
        {
            if (!File.Exists(path))
            {
                return;
            }

            var contents = File.ReadAllText(path);
            if (contents.Contains("unitySceneLoadedHandler") && contents.Contains("unityMessageHandler"))
            {
                return;
            }

            var marker = "@property (nonatomic, copy)                                 void (^quitHandler)(void);";
            var injection = marker + "\n" +
                            "// Added by " + TouchedMarker + "\n" +
                            "@property (nonatomic, copy)                                 void(^unitySceneLoadedHandler)(const char* name, const int* buildIndex, const bool* isLoaded, const bool* IsValid);\n" +
                            "@property (nonatomic, copy)                                 void(^unityMessageHandler)(const char* message);";

            if (contents.Contains(marker))
            {
                contents = contents.Replace(marker, injection);
                File.WriteAllText(path, contents);
            }
        }

        private static void EditUnityAppControllerImplementation(string path)
        {
            if (!File.Exists(path))
            {
                return;
            }

            var contents = File.ReadAllText(path);
            if (!contents.Contains("kUnityReadyNotificationName"))
            {
                const string appReadyMarker = "bool _unityEngineLoaded = false, _unityEngineInitialized = false, _renderingInited = false, _unityAppReady = false;";
                const string constantsInjection =
                    "bool _unityEngineLoaded = false, _unityEngineInitialized = false, _renderingInited = false, _unityAppReady = false;\n\n" +
                    "static NSString* const kUnityReadyNotificationName = @\"UnityReady\";\n" +
                    "static NSString* const kUnityOnMessageNotificationName = @\"UnityOnMessage\";\n" +
                    "static NSString* const kUnityOnSceneLoadedNotificationName = @\"UnityOnSceneLoaded\";";
                contents = contents.Replace(appReadyMarker, constantsInjection);

                contents = contents.Replace(
                    "[audioSession addObserver: self forKeyPath: @\"outputVolume\" options: 0 context: nil];\n    UnityUpdateMuteState([audioSession outputVolume] < 0.01f ? 1 : 0);",
                    "[audioSession addObserver: self forKeyPath: @\"outputVolume\" options: 0 context: nil];\n    UnityUpdateMuteState([audioSession outputVolume] < 0.01f ? 1 : 0);\n\n    [NSNotificationCenter.defaultCenter postNotificationName: kUnityReadyNotificationName object: self];"
                );

                if (!contents.Contains("extern \"C\" void OnUnityMessage(const char* message)"))
                {
                    contents += "\n\n// Added by " + TouchedMarker + "\n" +
                                "extern \"C\" void OnUnityMessage(const char* message)\n" +
                                "{\n" +
                                "    NSString* payload = message != NULL ? [NSString stringWithUTF8String: message] : @\"\";\n" +
                                "    NSDictionary* userInfo = @{ @\"message\": payload ?: @\"\" };\n" +
                                "    [NSNotificationCenter.defaultCenter postNotificationName: kUnityOnMessageNotificationName object: nil userInfo: userInfo];\n" +
                                "}\n\n" +
                                "extern \"C\" void OnUnitySceneLoaded(const char* name, const int* buildIndex, const bool* isLoaded, const bool* isValid)\n" +
                                "{\n" +
                                "    NSString* sceneName = name != NULL ? [NSString stringWithUTF8String: name] : @\"\";\n" +
                                "    NSDictionary* userInfo = @{\n" +
                                "        @\"name\": sceneName ?: @\"\",\n" +
                                "        @\"buildIndex\": @((buildIndex != NULL) ? *buildIndex : 0),\n" +
                                "        @\"isLoaded\": @((isLoaded != NULL) ? *isLoaded : false),\n" +
                                "        @\"isValid\": @((isValid != NULL) ? *isValid : false),\n" +
                                "    };\n" +
                                "    [NSNotificationCenter.defaultCenter postNotificationName: kUnityOnSceneLoadedNotificationName object: nil userInfo: userInfo];\n" +
                                "}\n";
                }
            }

            File.WriteAllText(path, contents);
        }

    }
}
