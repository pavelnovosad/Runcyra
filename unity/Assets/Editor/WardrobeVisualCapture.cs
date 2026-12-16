using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using RunCyra.Athlete;
using RunCyra.Career;

namespace RunCyra.Editor
{
    /// <summary>
    /// Vyfotí atleta z Blender pipeline přímo v Unity — jediný způsob, jak
    /// ověřit, že se tělo, kostra i navlečené oblečení chovají v enginu stejně
    /// jako v Blenderu.
    ///
    ///   Unity -batchmode -projectPath … -executeMethod RunCyra.Editor.WardrobeVisualCapture.Capture
    ///   (bez -nographics, render potřebuje GPU)
    /// </summary>
    public static class WardrobeVisualCapture
    {
        private static string OutputDir =>
            Path.Combine(Application.temporaryCachePath, "runcyra_wardrobe");

        private static readonly (string name, string[] items)[] Looks =
        {
            ("starter", new[] { "singlet_chalk", "shorts_chalk", "socks_white", "shoe_club", "bib_club" }),
            ("voltage", new[] { "singlet_voltage", "shorts_voltage", "socks_ankle", "shoe_voltage", "sleeve_voltage" }),
            ("aurum", new[] { "singlet_aurum", "shorts_aurum", "socks_aurum", "shoe_aurum", "bib_champs" }),
        };

        public static void Capture()
        {
            AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
            Directory.CreateDirectory(OutputDir);
            EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            SetUpEnvironment();
            SetUpTonemapping();

            var sun = new GameObject("Sun").AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.intensity = 1.9f;
            sun.color = new Color(1f, 0.96f, 0.9f);
            sun.transform.rotation = Quaternion.Euler(38f, 152f, 0f);
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.95f, 0.98f, 1.05f);
            RenderSettings.ambientEquatorColor = new Color(0.72f, 0.73f, 0.76f);
            RenderSettings.ambientGroundColor = new Color(0.40f, 0.38f, 0.36f);

            var rim = new GameObject("Rim").AddComponent<Light>();
            rim.type = LightType.Directional;
            rim.intensity = 1.4f;
            rim.color = new Color(0.92f, 0.95f, 1f);
            rim.transform.rotation = Quaternion.Euler(18f, -35f, 0f);

            var backdrop = GameObject.CreatePrimitive(PrimitiveType.Plane);
            backdrop.transform.localScale = new Vector3(3f, 1f, 3f);
            backdrop.transform.position = new Vector3(0f, -0.46f, 0f);
            var backdropMaterial = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
            backdropMaterial.SetColor("_BaseColor", new Color(0.22f, 0.22f, 0.24f));
            backdrop.GetComponent<Renderer>().sharedMaterial = backdropMaterial;

            var camera = new GameObject("Cam").AddComponent<UnityEngine.Camera>();
            camera.fieldOfView = 24f;
            var cameraData = camera.GetUniversalAdditionalCameraData();
            if (cameraData != null) cameraData.renderPostProcessing = true;
            camera.backgroundColor = new Color(0.14f, 0.15f, 0.17f);
            camera.clearFlags = CameraClearFlags.Skybox;

            foreach (var look in Looks)
            {
                var state = BuildState(look.items);
                AthleteRigBuilder.ApplyStateAppearance(state);
                int wardrobeCount = AthleteRigBuilder.PreferredWardrobe?.Count ?? -1;
                Debug.Log($"[WardrobeCapture] {look.name}: tělo={AthleteRigBuilder.PreferredBodyResource} " +
                          $"kusů v seznamu={wardrobeCount}");
                if (AthleteRigBuilder.PreferredWardrobe != null)
                {
                    foreach (var piece in AthleteRigBuilder.PreferredWardrobe)
                    {
                        var prefab = Resources.Load<GameObject>("Models/Athlete/" + piece.Key);
                        Debug.Log($"[WardrobeCapture]   {piece.Key} → prefab={(prefab != null)} textura={piece.Value}");
                    }
                }

                var runner = new GameObject("Runner_" + look.name).transform;
                var anim = AthleteRigBuilder.Build(runner);
                Report(runner, look.name, anim != null);

                Shoot(camera, runner, look.name + "_front", new Vector3(0f, 0.95f, -4.6f), new Vector3(0f, 0.95f, 0f));
                Shoot(camera, runner, look.name + "_side", new Vector3(4.6f, 0.95f, 0f), new Vector3(0f, 0.95f, 0f));
                Shoot(camera, runner, look.name + "_face", new Vector3(0.35f, 1.42f, -1.05f), new Vector3(0f, 1.35f, 0f));

                Object.DestroyImmediate(runner.gameObject);
            }

            Debug.Log($"[WardrobeCapture] hotovo → {OutputDir}");
            EditorApplication.Exit(0);
        }

        /// <summary>
        /// Nasadí stejné HDRI studio jako Blender — bez prostředí je URP
        /// osvětlení ploché a kůže vypadá špinavě.
        /// </summary>
        private static void SetUpEnvironment()
        {
            const string path = "Assets/Resources/Textures/Athlete/studio_hdri.hdr";
            var importer = AssetImporter.GetAtPath(path) as TextureImporter;
            if (importer != null && importer.textureShape != TextureImporterShape.TextureCube)
            {
                importer.textureShape = TextureImporterShape.TextureCube;
                importer.generateCubemap = TextureImporterGenerateCubemap.Cylindrical;
                importer.SaveAndReimport();
            }

            var cubemap = AssetDatabase.LoadAssetAtPath<Cubemap>(path);
            if (cubemap == null)
            {
                Debug.LogWarning("[WardrobeCapture] HDRI se nenačetlo, zůstává ploché světlo");
                return;
            }

            var skyboxShader = Shader.Find("Skybox/Cubemap");
            if (skyboxShader == null) return;
            var skybox = new Material(skyboxShader);
            skybox.SetTexture("_Tex", cubemap);
            skybox.SetFloat("_Exposure", 1.15f);
            skybox.SetFloat("_Rotation", 150f);
            RenderSettings.skybox = skybox;
            RenderSettings.ambientMode = AmbientMode.Skybox;
            RenderSettings.ambientIntensity = 1.1f;
            DynamicGI.UpdateEnvironment();
        }

        /// <summary>
        /// URP bez tonemappingu vykreslí kůži tvrdě a tmavě; Blender používá AgX,
        /// tady se přidá Neutral tonemap, aby snímky odpovídaly.
        /// </summary>
        private static void SetUpTonemapping()
        {
            var profile = ScriptableObject.CreateInstance<VolumeProfile>();
            var tonemapping = profile.Add<Tonemapping>(true);
            tonemapping.mode.overrideState = true;
            tonemapping.mode.value = TonemappingMode.Neutral;

            var exposure = profile.Add<ColorAdjustments>(true);
            exposure.postExposure.overrideState = true;
            exposure.postExposure.value = 0.45f;
            exposure.contrast.overrideState = true;
            exposure.contrast.value = 6f;
            exposure.saturation.overrideState = true;
            exposure.saturation.value = 4f;

            var volumeObject = new GameObject("PostProcess");
            var volume = volumeObject.AddComponent<Volume>();
            volume.isGlobal = true;
            volume.priority = 10f;
            volume.sharedProfile = profile;
        }

        private static WorldGameState BuildState(IEnumerable<string> items)
        {
            var state = new WorldGameState
            {
                coins = 999999,
                prestige = 99,
                inventory = new List<WorldInventoryEntry>(),
            };
            foreach (var id in items)
            {
                AthleteWardrobeService.Purchase(state, id);
                AthleteWardrobeService.Equip(state, id);
            }
            return state;
        }

        private static void Report(Transform runner, string look, bool rigged)
        {
            int skinned = 0, garments = 0;
            foreach (var renderer in runner.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                skinned++;
                bool bonesOk = renderer.bones != null && renderer.bones.Length > 0;
                foreach (var bone in renderer.bones ?? new Transform[0])
                {
                    if (bone == null) bonesOk = false;
                }
                if (!bonesOk)
                {
                    Debug.LogWarning($"[WardrobeCapture] {look}: {renderer.name} má nenavázané kosti");
                }
            }
            var garmentRoot = FindDeep(runner, AthleteGarmentBinder.GarmentRootName);
            if (garmentRoot != null) garments = garmentRoot.childCount;
            foreach (var renderer in runner.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                var material = renderer.sharedMaterial;
                if (System.Environment.GetEnvironmentVariable("HIDE_BODY") == "1" &&
                    renderer.name.IndexOf("Athlete_Body", System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    renderer.enabled = false;      // diagnostika prostrčení
                }
                var dm = renderer.sharedMesh;
                Debug.Log($"[WardrobeCapture]   DIAG mesh '{renderer.name}': verts={(dm ? dm.vertexCount : -1)} " +
                          $"uv={(dm && dm.uv != null ? dm.uv.Length : -1)} sub={(dm ? dm.subMeshCount : -1)} " +
                          $"cloth={(renderer.GetComponent<Cloth>() != null)} " +
                          $"tex={(renderer.sharedMaterial != null && renderer.sharedMaterial.mainTexture != null ? renderer.sharedMaterial.mainTexture.name : "žádná")}");
                Debug.Log($"[WardrobeCapture]   mesh '{renderer.name}' → materiál '" +
                          (material != null ? material.name : "žádný") + "' shader '" +
                          (material != null && material.shader != null ? material.shader.name : "-") + "'");
            }
            Debug.Log($"[WardrobeCapture] {look}: rig={rigged} skinnedMeshů={skinned} kusů oblečení={garments}");
        }

        private static Transform FindDeep(Transform parent, string name)
        {
            foreach (var child in parent.GetComponentsInChildren<Transform>(true))
            {
                if (child.name == name) return child;
            }
            return null;
        }

        private static void Shoot(UnityEngine.Camera camera, Transform target, string shot, Vector3 position, Vector3 lookAt)
        {
            camera.transform.position = position;
            camera.transform.LookAt(lookAt);

            var texture = new RenderTexture(900, 1400, 24, RenderTextureFormat.ARGB32) { antiAliasing = 4 };
            camera.targetTexture = texture;

            // První snímek URP bývá vybledlý — zahřívací render se zahodí.
            for (int i = 0; i < 2; i++)
            {
                var request = new RenderPipeline.StandardRequest { destination = texture };
                if (RenderPipeline.SupportsRenderRequest(camera, request))
                {
                    RenderPipeline.SubmitRenderRequest(camera, request);
                }
                else
                {
                    camera.Render();
                }
            }

            RenderTexture.active = texture;
            var image = new Texture2D(texture.width, texture.height, TextureFormat.RGB24, false);
            image.ReadPixels(new Rect(0, 0, texture.width, texture.height), 0, 0);
            image.Apply();
            RenderTexture.active = null;
            camera.targetTexture = null;

            File.WriteAllBytes(Path.Combine(OutputDir, $"{shot}.png"), image.EncodeToPNG());
            Object.DestroyImmediate(image);
            texture.Release();
        }
    }
}
