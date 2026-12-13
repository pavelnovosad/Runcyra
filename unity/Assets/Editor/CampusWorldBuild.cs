using System;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// One command that rebuilds the whole campus in MainMapScene from the
    /// blender_unity export: terrain, prop library, vegetation, materials.
    ///
    /// Order matters. Terrain first so the ground exists to sit things on,
    /// then the libraries (which create the prefabs), then materials last —
    /// the material pass reaches back into the prefabs the libraries just
    /// wrote and fills their empty renderer slots.
    ///
    /// Run: -executeMethod RunCyra.Editor.CampusWorldBuild.BuildBatch
    /// </summary>
    public static class CampusWorldBuild
    {
        private const string ScenePath = "Assets/Scenes/MainMapScene.unity";

        public static void BuildBatch()
        {
            try { Build(); EditorApplication.Exit(0); }
            catch (Exception e) { Debug.LogError($"[CampusWorld] {e}"); EditorApplication.Exit(1); }
        }

        /// <summary>
        /// Ground, ground cover and lighting only — no prop or vegetation
        /// libraries. Cheap enough to run as a check that the export and the
        /// importers agree, without waiting for 6 987 prefabs to be built.
        /// </summary>
        public static void BuildGroundBatch()
        {
            try
            {
                var scene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                PurgeLegacyPlaceholders(scene);
                CampusTerrainImporter.Import();
                CampusDetailImporter.Import();
                CampusEnvironmentImporter.Import();
                EditorSceneManager.MarkSceneDirty(scene);
                EditorSceneManager.SaveScene(scene);
                Debug.Log("[CampusWorld] ground, cover and lighting imported");
                EditorApplication.Exit(0);
            }
            catch (Exception e)
            {
                Debug.LogError($"[CampusWorld] {e}");
                EditorApplication.Exit(1);
            }
        }

        /// <summary>
        /// Vegetation only: 83 FBX and 74 prefabs instead of 6 971, which is
        /// the cheapest honest test of a change to how prefabs are built.
        /// Materials are built first so the new prefabs come out painted.
        /// </summary>
        public static void BuildFloraBatch()
        {
            try
            {
                var scene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                CampusMaterialImporter.Build();
                CampusPropImporter.ImportFlora();
                EditorSceneManager.MarkSceneDirty(scene);
                EditorSceneManager.SaveScene(scene);
                Debug.Log("[CampusWorld] vegetation rebuilt");
                EditorApplication.Exit(0);
            }
            catch (Exception e)
            {
                Debug.LogError($"[CampusWorld] {e}");
                EditorApplication.Exit(1);
            }
        }

        [MenuItem("Tools/RunCyra/Campus/Rebuild Campus World (All Stages)", priority = 90)]
        public static void Build()
        {
            var scene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
            PurgeLegacyPlaceholders(scene);

            // Materials first: the library importers paint each prefab as
            // they build it, which avoids re-opening all 6 971 of them.
            CampusMaterialImporter.Build();
            CampusTerrainImporter.Import();
            CampusPropImporter.Import();
            CampusPropImporter.ImportFlora();
            CampusDetailImporter.Import();
            CampusMaterialImporter.Import();
            CampusEnvironmentImporter.Import();

            EditorSceneManager.MarkSceneDirty(scene);
            EditorSceneManager.SaveScene(scene);
            Debug.Log("[CampusWorld] MainMapScene rebuilt from the Blender campus");
        }

        /// <summary>
        /// The map scene still carries the stand-in world the old enforcer
        /// built: primitive lawn and plaza planes and four scaled FBX blocks.
        /// They sit inside the real terrain and read as flat green patches in
        /// the middle of the campus.
        /// </summary>
        private static void PurgeLegacyPlaceholders(UnityEngine.SceneManagement.Scene scene)
        {
            var doomed = new System.Collections.Generic.HashSet<string>
            {
                "WorldRoot", "Buildings", "Environment", "MapRoot", "Props",
            };
            var n = 0;
            foreach (var root in scene.GetRootGameObjects())
            {
                if (!doomed.Contains(root.name)) continue;
                UnityEngine.Object.DestroyImmediate(root);
                n++;
            }
            if (n > 0) Debug.Log($"[CampusWorld] removed {n} legacy placeholder roots");
        }
    }
}
