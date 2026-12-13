using System;
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEngine;
using RunCyra;

namespace RunCyra.EditorTools
{
    /// <summary>
    /// CLI bridge for headless automation, CI/CD pipeline triggers, and game diagnostics.
    /// Can be invoked via Unity CLI:
    ///   unity run -- --project unity -executeMethod RunCyra.EditorTools.RunCyraCliBridge.AuditProjectHealth -quit -batchmode
    ///   unity run -- --project unity -executeMethod RunCyra.EditorTools.RunCyraCliBridge.ExportDisciplineManifest -quit -batchmode
    /// Or triggered directly within the Unity Editor via the menu bar.
    /// </summary>
    public static class RunCyraCliBridge
    {
        [MenuItem("RunCyra/CLI/Audit Project Health", false, 50)]
        public static void AuditProjectHealth()
        {
            Debug.Log("[RunCyraCliBridge] Starting Project Health Audit...");
            var report = new HealthAuditReport
            {
                timestamp = DateTime.UtcNow.ToString("o"),
                unityVersion = Application.unityVersion,
                platform = Application.platform.ToString(),
            };

            // 1. Audit Disciplines
            try
            {
                var profiles = StadiumRaceController.DisciplineProfiles;
                report.disciplineCount = profiles != null ? profiles.Length : 0;
                report.fieldDisciplinesCount = 0;
                if (profiles != null)
                {
                    foreach (var p in profiles)
                    {
                        if (StadiumRaceController.IsFieldDiscipline(p.Name))
                            report.fieldDisciplinesCount++;
                    }
                }
                report.disciplinesOk = report.disciplineCount >= 16;
            }
            catch (Exception ex)
            {
                report.errors.Add($"Discipline audit failed: {ex.Message}");
            }

            // 2. Audit World Records
            try
            {
                int wrCount = 0;
                if (StadiumRaceController.DisciplineProfiles != null)
                {
                    foreach (var p in StadiumRaceController.DisciplineProfiles)
                    {
                        float wrM = WorldRecordRegistry.GetBaselineWR(p.Name, false);
                        float wrW = WorldRecordRegistry.GetBaselineWR(p.Name, true);
                        if (wrM > 0f && wrW > 0f) wrCount++;
                    }
                }
                report.registeredWorldRecordsCount = wrCount;
            }
            catch (Exception ex)
            {
                report.errors.Add($"WR audit failed: {ex.Message}");
            }

            // 3. Audit Scenes
            string[] sceneGuids = AssetDatabase.FindAssets("t:Scene", new[] { "Assets/Scenes" });
            report.scannedSceneCount = sceneGuids.Length;
            foreach (var guid in sceneGuids)
            {
                string path = AssetDatabase.GUIDToAssetPath(guid);
                report.scenes.Add(path);
            }

            // 4. Audit Shaders
            string[] shaderGuids = AssetDatabase.FindAssets("t:Shader", new[] { "Assets/Shaders" });
            report.customShaderCount = shaderGuids.Length;

            // 5. Save report to disk
            string outputDir = Path.Combine(Directory.GetCurrentDirectory(), "work");
            if (!Directory.Exists(outputDir))
            {
                Directory.CreateDirectory(outputDir);
            }

            string json = JsonUtility.ToJson(report, true);
            string outputPath = Path.Combine(outputDir, "cli_audit_report.json");
            File.WriteAllText(outputPath, json);

            Debug.Log($"[RunCyraCliBridge] Health Audit Complete! Saved to '{outputPath}'. Disciplines: {report.disciplineCount}, Field: {report.fieldDisciplinesCount}, Scenes: {report.scannedSceneCount}");
        }

        [MenuItem("RunCyra/CLI/Export Discipline Manifest", false, 51)]
        public static void ExportDisciplineManifest()
        {
            Debug.Log("[RunCyraCliBridge] Exporting Discipline Manifest...");
            var manifest = new DisciplineManifest
            {
                generatedAt = DateTime.UtcNow.ToString("o"),
                disciplines = new List<DisciplineManifestEntry>()
            };

            var profiles = StadiumRaceController.DisciplineProfiles;
            if (profiles != null)
            {
                foreach (var p in profiles)
                {
                    bool isField = StadiumRaceController.IsFieldDiscipline(p.Name);
                    float wrMen = WorldRecordRegistry.GetBaselineWR(p.Name, false);
                    float wrWomen = WorldRecordRegistry.GetBaselineWR(p.Name, true);
                    bool isVertical = FieldEventScoreboardService.IsVerticalJump(p.Name);

                    manifest.disciplines.Add(new DisciplineManifestEntry
                    {
                        name = p.Name,
                        label = p.Label,
                        category = p.Category.ToString(),
                        isField = isField,
                        isVertical = isVertical,
                        hurdles = p.Hurdles,
                        hurdleCount = p.HurdleCount,
                        baseDuration = p.BaseDuration,
                        displayDistance = p.DisplayDistance,
                        unit = isField ? "m" : "s",
                        wrMen = wrMen,
                        wrWomen = wrWomen,
                        wrMenFormatted = isField ? $"{wrMen:0.00}m" : $"{wrMen:0.00}s",
                        wrWomenFormatted = isField ? $"{wrWomen:0.00}m" : $"{wrWomen:0.00}s",
                        cue = p.Cue
                    });
                }
            }

            string outputDir = Path.Combine(Directory.GetCurrentDirectory(), "work");
            if (!Directory.Exists(outputDir))
            {
                Directory.CreateDirectory(outputDir);
            }

            string json = JsonUtility.ToJson(manifest, true);
            string outputPath = Path.Combine(outputDir, "discipline_manifest.json");
            File.WriteAllText(outputPath, json);

            Debug.Log($"[RunCyraCliBridge] Exported {manifest.disciplines.Count} disciplines to '{outputPath}'.");
        }

        [Serializable]
        public class HealthAuditReport
        {
            public string timestamp;
            public string unityVersion;
            public string platform;
            public int disciplineCount;
            public int fieldDisciplinesCount;
            public int registeredWorldRecordsCount;
            public bool disciplinesOk;
            public int scannedSceneCount;
            public int customShaderCount;
            public List<string> scenes = new List<string>();
            public List<string> errors = new List<string>();
        }

        [Serializable]
        public class DisciplineManifestEntry
        {
            public string name;
            public string label;
            public string category;
            public bool isField;
            public bool isVertical;
            public bool hurdles;
            public int hurdleCount;
            public float baseDuration;
            public float displayDistance;
            public string unit;
            public float wrMen;
            public float wrWomen;
            public string wrMenFormatted;
            public string wrWomenFormatted;
            public string cue;
        }

        [Serializable]
        public class DisciplineManifest
        {
            public string generatedAt;
            public List<DisciplineManifestEntry> disciplines;
        }
    }
}
