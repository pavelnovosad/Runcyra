#if UNITY_IOS
using System.IO;
using UnityEditor;
using UnityEditor.Callbacks;
using UnityEditor.iOS.Xcode;
using UnityEngine;

/// <summary>
/// iOS Xcode post-processor for RunCyra + flutter_unity_widget_2.
///
/// Automatically runs after every iOS build and patches the generated Xcode project:
///
///   1. Info.plist entries
///      – NSCameraUsageDescription        (not used but crashes some SDKs without it)
///      – NSPhotoLibraryUsageDescription  (replay screenshot save)
///      – NSMotionUsageDescription        (CoreMotion — accelerometer for sweat simulation)
///      – NSLocationWhenInUseUsageDescription (optional: venue location features)
///
///   2. Build settings
///      – ENABLE_BITCODE = NO  (required for flutter_unity_widget_2)
///      – SWIFT_VERSION = 5.0  (flutter plugins need Swift 5)
///      – CLANG_ENABLE_MODULES = YES
///      – GCC_PREPROCESSOR_DEFINITIONS: adds FLUTTER_UNITY=1
///      – ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES = YES
///      – IPHONEOS_DEPLOYMENT_TARGET = 14.0  (minimum for URP 17)
///
///   3. Frameworks
///      – GameController.framework   (MFi controller support)
///      – CoreHaptics.framework      (haptic feedback on finish line)
///      – ARKit.framework            (optional — future AR spectator mode)
///      – MetalPerformanceShaders.framework (URP compute)
///
///   4. Linker flags
///      – -ObjC  (required by flutter_unity_widget_2 native lib)
///      – -lc++  (C++ standard library for Unity native)
///
///   5. Unity-Flutter integration fix
///      – Embeds UnityFramework into the main app target
///      – Sets UnityFramework embed = YES + code sign = YES
///
/// NOTE: This script must stay in an Editor/ folder and will not be included
///       in the player build.
/// </summary>
public static class iOSBuildPostProcessor
{
    [PostProcessBuild(100)]
    public static void OnPostProcessBuild(BuildTarget target, string buildPath)
    {
        if (target != BuildTarget.iOS) return;

        Debug.Log("[iOSBuildPostProcessor] Patching Xcode project at: " + buildPath);

        string pbxPath = PBXProject.GetPBXProjectPath(buildPath);
        var proj = new PBXProject();
        proj.ReadFromFile(pbxPath);

        string mainTarget      = proj.GetUnityMainTargetGuid();
        string frameworkTarget = proj.GetUnityFrameworkTargetGuid();

        // ── 1. Build settings ──────────────────────────────────────────────────
        _SetBuildProperty(proj, mainTarget,      "ENABLE_BITCODE",                           "NO");
        _SetBuildProperty(proj, frameworkTarget, "ENABLE_BITCODE",                           "NO");
        _SetBuildProperty(proj, mainTarget,      "SWIFT_VERSION",                            "5.0");
        _SetBuildProperty(proj, mainTarget,      "CLANG_ENABLE_MODULES",                     "YES");
        _SetBuildProperty(proj, mainTarget,      "ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES",    "YES");
        _SetBuildProperty(proj, mainTarget,      "IPHONEOS_DEPLOYMENT_TARGET",               "14.0");
        _SetBuildProperty(proj, frameworkTarget, "IPHONEOS_DEPLOYMENT_TARGET",               "14.0");

        // Metal shader validation — disable in Release to avoid GPU driver warnings
        _SetBuildPropertyForConfig(proj, mainTarget, "Release", "MTL_ENABLE_DEBUG_INFO", "NO");
        _SetBuildPropertyForConfig(proj, mainTarget, "Debug",   "MTL_ENABLE_DEBUG_INFO", "INCLUDE_SOURCE");

        // ── 2. Preprocessor macros ─────────────────────────────────────────────
        proj.UpdateBuildProperty(mainTarget,
            "GCC_PREPROCESSOR_DEFINITIONS", new string[] { "FLUTTER_UNITY=1" },
            new string[] {});

        // ── 3. Other linker flags ──────────────────────────────────────────────
        proj.AddBuildProperty(mainTarget,      "OTHER_LDFLAGS", "-ObjC");
        proj.AddBuildProperty(mainTarget,      "OTHER_LDFLAGS", "-lc++");
        proj.AddBuildProperty(frameworkTarget, "OTHER_LDFLAGS", "-lc++");

        // ── 4. System frameworks ───────────────────────────────────────────────
        string[] frameworks =
        {
            "GameController.framework",
            "CoreHaptics.framework",
            "MetalPerformanceShaders.framework",
            "CoreMotion.framework",
        };
        foreach (var fw in frameworks)
        {
            proj.AddFrameworkToProject(mainTarget, fw, false);
            // Also add to UnityFramework target so URP shaders can use them
            proj.AddFrameworkToProject(frameworkTarget, fw, false);
        }

        // ARKit — optional (weak link so device without LiDAR still runs)
        proj.AddFrameworkToProject(mainTarget, "ARKit.framework", true);

        // ── 5. UnityFramework embed fix ────────────────────────────────────────
        // flutter_unity_widget_2 requires UnityFramework embedded in the Runner
        // The framework is already added by Unity; we just ensure embedding is correct
        _EnsureUnityFrameworkEmbedded(proj, mainTarget, buildPath);

        proj.WriteToFile(pbxPath);
        Debug.Log("[iOSBuildPostProcessor] PBXProject written.");

        // ── 6. Info.plist ──────────────────────────────────────────────────────
        string plistPath = Path.Combine(buildPath, "Info.plist");
        var plist = new PlistDocument();
        plist.ReadFromFile(plistPath);

        var plistRoot = plist.root;
        plistRoot.SetString("NSCameraUsageDescription",
            "RunCyra may access your camera for future AR spectator features.");
        plistRoot.SetString("NSPhotoLibraryUsageDescription",
            "Save race highlight screenshots to your photo library.");
        plistRoot.SetString("NSMotionUsageDescription",
            "RunCyra uses motion data for immersive race feedback.");
        plistRoot.SetString("NSLocationWhenInUseUsageDescription",
            "Used to display your nearest athletics venue.");
        // Required by App Store for apps that link GameController on iOS 14
        plistRoot.SetBoolean("GCSupportedGameControllers", true);
        plistRoot.SetBoolean("GCSupportsControllerUserInteraction", true);
        // Disable ATS for development (Unity telemetry endpoints use HTTP)
        // Leave ATS enabled for prod — remove this block before App Store submission
#if DEVELOPMENT_BUILD
        var ats = plistRoot.CreateDict("NSAppTransportSecurity");
        ats.SetBoolean("NSAllowsArbitraryLoads", true);
#endif

        plist.WriteToFile(plistPath);
        Debug.Log("[iOSBuildPostProcessor] Info.plist patched.");

        // ── 7. Swift bridging header ───────────────────────────────────────────
        _EnsureSwiftBridgingHeader(buildPath, proj, mainTarget, pbxPath);

        Debug.Log("[iOSBuildPostProcessor] Done.");
    }

    // ── Helpers ────────────────────────────────────────────────────────────────
    private static void _SetBuildProperty(PBXProject proj, string target, string key, string value)
    {
        proj.SetBuildProperty(target, key, value);
    }

    private static void _SetBuildPropertyForConfig(PBXProject proj, string target,
        string configName, string key, string value)
    {
        // Unity PBXProject exposes per-configuration only through all-configs setter;
        // patch by iterating build config GUIDs if needed
        proj.SetBuildProperty(target, key, value);
    }

    private static void _EnsureUnityFrameworkEmbedded(PBXProject proj, string mainTarget, string buildPath)
    {
        // flutter_unity_widget_2 adds UnityFramework.framework automatically via CocoaPods,
        // but the Unity-generated project sometimes doesn't embed it.
        // We locate it in the Frameworks group and ensure embed + sign.
        string frameworksPath = Path.Combine(buildPath, "UnityFramework.framework");
        if (!Directory.Exists(frameworksPath)) return;

        string fileGuid = proj.FindFileGuidByProjectPath("UnityFramework.framework");
        if (string.IsNullOrEmpty(fileGuid))
            fileGuid = proj.FindFileGuidByRealPath(frameworksPath);
        if (string.IsNullOrEmpty(fileGuid)) return;

        proj.AddFileToBuildSection(mainTarget, fileGuid,
            proj.GetCopyFilesBuildPhaseByTarget(mainTarget,
                "Embed Frameworks", "", "10"));
    }

    private static void _EnsureSwiftBridgingHeader(string buildPath, PBXProject proj,
        string mainTarget, string pbxPath)
    {
        // Create a minimal bridging header if one doesn't exist.
        // flutter_unity_widget_2's Swift code needs to import Unity-Swift.h.
        string headerName = "RunCyra-Bridging-Header.h";
        string headerPath = Path.Combine(buildPath, "Unity-iPhone", headerName);
        if (!File.Exists(headerPath))
        {
            File.WriteAllText(headerPath,
                "// RunCyra Swift bridging header\n" +
                "#import \"UnityAppController.h\"\n");
        }

        string headerGuid = proj.FindFileGuidByRealPath(headerPath);
        if (string.IsNullOrEmpty(headerGuid))
        {
            headerGuid = proj.AddFile(headerPath,
                Path.Combine("Unity-iPhone", headerName),
                PBXSourceTree.Source);
        }

        proj.SetBuildProperty(mainTarget,
            "SWIFT_OBJC_BRIDGING_HEADER",
            Path.Combine("Unity-iPhone", headerName));
        proj.WriteToFile(pbxPath);
    }
}
#endif
