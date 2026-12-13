using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using Object = UnityEngine.Object;

namespace RunCyra.Editor
{
    /// <summary>Repair and finish existing campus assets without re-exporting FBX.</summary>
    public static class CampusRealismFinish
    {
        private const string ScenePath = "Assets/Scenes/MainMapScene.unity";
        private const string BasePipeline = "Assets/URP/UniversalRenderPipelineAsset.asset";
        private static string Work => Path.GetFullPath("../work/realism");

        private static void Backup(string path)
        {
            var dst = Path.Combine(Work, "before", path);
            if (File.Exists(dst)) return;
            Directory.CreateDirectory(Path.GetDirectoryName(dst));
            File.Copy(path, dst);
        }

        // Include the FBX root's axis/unit conversion as well as its child.
        // The exported meshes are centred already; placement owns translation.
        internal static void CopyMeshBasis(Transform source, Transform target)
        {
            target.localRotation = CampusMeshRotation(source);
            target.localScale = source.lossyScale;
            target.localPosition = Vector3.zero;
        }

        private static Quaternion CampusMeshRotation(Transform source)
        {
            // u_props exports FBX -Z forward, whereas its placement manifest
            // uses (x,z,y). Convert the imported local frame as well as position.
            // Validated on X23 strips, manholes, parking masts and X22 equipment.
            // Independently verified on palm trunks, wall palms and Trees_Bark.
            string path=AssetDatabase.GetAssetPath(source);
            return (path.StartsWith("Assets/Art/Campus/Props/",StringComparison.Ordinal) ||
                    path.StartsWith("Assets/Art/Campus/Flora/",StringComparison.Ordinal))
                ? Quaternion.Euler(0,180,0)*source.rotation : source.rotation;
        }

        private static MeshCollider EnsureMeshCollider(GameObject owner)
        {
            // Unity's missing-component wrapper can be non-null to the CLR.
            var collider = owner.GetComponent<MeshCollider>();
            if (collider == null) collider = owner.AddComponent<MeshCollider>();
            return collider;
        }

        private static void VerifyBasisConversion()
        {
            var parent = new GameObject("BasisTestParent");
            var child = new GameObject("BasisTestMesh");
            var target = new GameObject("BasisTestTarget");
            try
            {
                child.transform.SetParent(parent.transform, false);
                parent.transform.rotation = Quaternion.Euler(-90, 0, 0);
                parent.transform.localScale = Vector3.one * 0.01f;
                child.transform.localRotation = Quaternion.Euler(0, 0, 35);
                child.transform.localScale = Vector3.one * 100f;
                CopyMeshBasis(child.transform, target.transform);
                foreach (var axis in new[] { Vector3.up, Vector3.right, Vector3.forward })
                    if ((child.transform.TransformVector(axis) - target.transform.TransformVector(axis)).magnitude > 1e-4f)
                        throw new InvalidOperationException("FBX axis/unit conversion check failed");
                CopyMeshBasis(child.transform, target.transform);
                if (Mathf.Abs(target.transform.localScale.x - 1f) > 1e-5f)
                    throw new InvalidOperationException("FBX conversion accumulated a unit scale");
                var collider = EnsureMeshCollider(target);
                if (collider == null || EnsureMeshCollider(target) != collider ||
                    target.GetComponents<MeshCollider>().Length != 1)
                    throw new InvalidOperationException("Mesh collider creation/reuse check failed");
                Object.DestroyImmediate(collider);
                if (EnsureMeshCollider(target) == null)
                    throw new InvalidOperationException("Destroyed mesh collider replacement failed");
                Debug.Log("[RCFinish] axis, ancestor transform, unit scale, collider creation/reuse and repeated-application checks passed");
            }
            finally { Object.DestroyImmediate(parent); Object.DestroyImmediate(target); }
        }

        private static int RepairPrefabs(string namePrefix = null, bool floraOnly = false)
        {
            int changed = 0, examined = 0;
            var sources = new Dictionary<Mesh, Transform>();
            var models = new HashSet<string>();
            Transform SourceBasis(Mesh mesh)
            {
                if (mesh == null) return null;
                string modelPath = AssetDatabase.GetAssetPath(mesh);
                if (!modelPath.EndsWith(".fbx", StringComparison.OrdinalIgnoreCase)) return null;
                if (models.Add(modelPath))
                {
                    var model = AssetDatabase.LoadAssetAtPath<GameObject>(modelPath);
                    if (model != null)
                        foreach (var f in model.GetComponentsInChildren<MeshFilter>(true))
                            if (f.sharedMesh != null) sources[f.sharedMesh] = f.transform;
                }
                if (!sources.TryGetValue(mesh, out var source))
                    throw new InvalidOperationException("No source basis for " + modelPath);
                return source;
            }
            bool BasisDiffers(MeshFilter filter, Transform source) => source != null &&
                (Quaternion.Angle(filter.transform.localRotation, CampusMeshRotation(source)) > 0.01f ||
                 (filter.transform.localScale - source.lossyScale).sqrMagnitude > 1e-8f);
            var folders = (floraOnly ? new[] { "Assets/Art/Campus/FloraPrefabs" } :
                new[] { "Assets/Art/Campus/Prefabs", "Assets/Art/Campus/FloraPrefabs" })
                .Where(AssetDatabase.IsValidFolder).ToArray();
            if (folders.Length == 0) throw new DirectoryNotFoundException("Campus prefab libraries missing");
            AssetDatabase.StartAssetEditing();
            try
            {
            foreach (var guid in AssetDatabase.FindAssets("t:Prefab", folders))
            {
                string path = AssetDatabase.GUIDToAssetPath(guid);
                if (!path.EndsWith(".prefab", StringComparison.OrdinalIgnoreCase)) continue;
                if(namePrefix!=null && !Path.GetFileName(path).StartsWith(namePrefix,StringComparison.Ordinal))continue;
                if (++examined % 250 == 0) Debug.Log($"[RCFinish] checked {examined}, repaired {changed} prefabs");
                // Inspect persistent assets read-only first. Most have already
                // been corrected by the importer; avoid instantiating thousands
                // of unchanged prefabs and cooking all their physics meshes.
                var asset = AssetDatabase.LoadAssetAtPath<GameObject>(path);
                if (asset == null) continue;
                var filters = asset.GetComponentsInChildren<MeshFilter>(true);
                bool needsBasis = filters.Any(f => f.transform.parent == asset.transform &&
                    BasisDiffers(f, SourceBasis(f.sharedMesh)));
                bool needsCollider = asset.GetComponents<MeshCollider>().Any(c =>
                    c.sharedMesh != null && filters.Any(f => f.gameObject != asset && f.sharedMesh == c.sharedMesh));
                if (!needsBasis && !needsCollider) continue;
                // Persistent assets avoid instantiating/cooking thousands of
                // physics meshes. Isolate only prefabs needing component moves.
                bool isolated = needsCollider;
                var root = isolated ? PrefabUtility.LoadPrefabContents(path) : asset;
                if (root == null) continue;
                try
                {
                bool dirty = false;
                foreach (var mf in root.GetComponentsInChildren<MeshFilter>(true))
                {
                    if (mf.sharedMesh == null || mf.transform.parent != root.transform) continue;
                    var source = SourceBasis(mf.sharedMesh);
                    if (BasisDiffers(mf, source))
                    {
                        Backup(path);
                        CopyMeshBasis(source, mf.transform);
                        dirty = true;
                    }
                }
                // MeshCollider must use the SAME local basis as its mesh renderer.
                foreach (var old in root.GetComponents<MeshCollider>())
                {
                    var meshOwner = root.GetComponentsInChildren<MeshFilter>(true)
                        .FirstOrDefault(f => f.sharedMesh == old.sharedMesh);
                    if (meshOwner == null || meshOwner.gameObject == root) continue;
                    Backup(path);
                    var col = EnsureMeshCollider(meshOwner.gameObject);
                    col.sharedMesh = old.sharedMesh;
                    col.convex = old.convex;
                    col.cookingOptions = old.cookingOptions;
                    col.sharedMaterial = old.sharedMaterial;
                    col.isTrigger = old.isTrigger;
                    col.enabled = old.enabled;
                    Object.DestroyImmediate(old);
                    dirty = true;
                }
                if (dirty)
                {
                    Bounds? localBounds = null;
                    foreach(var mf in root.GetComponentsInChildren<MeshFilter>(true))
                    {
                        if(mf.sharedMesh==null)continue;
                        var b=mf.sharedMesh.bounds;
                        var matrix=root.transform.worldToLocalMatrix*mf.transform.localToWorldMatrix;
                        for(int corner=0;corner<8;corner++)
                        {
                            var p=matrix.MultiplyPoint3x4(b.center+Vector3.Scale(b.extents,
                                new Vector3((corner&1)==0?-1:1,(corner&2)==0?-1:1,(corner&4)==0?-1:1)));
                            var bounds=localBounds??new Bounds(p,Vector3.zero);bounds.Encapsulate(p);localBounds=bounds;
                        }
                    }
                    if(localBounds.HasValue)
                    {
                        var b=localBounds.Value;
                        foreach(var box in root.GetComponents<BoxCollider>()){box.center=b.center;box.size=b.size;}
                        foreach(var lod in root.GetComponents<LODGroup>())
                        {lod.localReferencePoint=b.center;lod.size=Mathf.Max(b.size.x,b.size.y,b.size.z);}
                    }
                    EditorUtility.SetDirty(root);
                    if(isolated)PrefabUtility.SaveAsPrefabAsset(root,path);
                    else PrefabUtility.SavePrefabAsset(root);
                    changed++;
                }
                }
                finally { if(isolated)PrefabUtility.UnloadPrefabContents(root); }
            }
            }
            finally { AssetDatabase.StopAssetEditing(); }
            return changed;
        }

        private static void Set(SerializedObject so, string key, int value)
        {
            var p = so.FindProperty(key);
            if (p == null) throw new InvalidOperationException("Missing render setting " + key);
            if (p.propertyType == SerializedPropertyType.Boolean) p.boolValue = value != 0;
            else p.intValue = value;
        }

        private static Object Profile(string label, int shadows, float distance, bool reflections)
        {
            string path = "Assets/URP/Campus_" + label + ".asset";
            if (!File.Exists(path) && !AssetDatabase.CopyAsset(BasePipeline, path))
                throw new IOException("Could not create " + path);
            var obj = AssetDatabase.LoadMainAssetAtPath(path);
            var so = new SerializedObject(obj);
            Set(so, "m_MainLightShadowmapResolution", shadows);
            Set(so, "m_ReflectionProbeBlending", reflections ? 1 : 0);
            Set(so, "m_ReflectionProbeBoxProjection", reflections ? 1 : 0);
            // The campus A/B render on Metal shows colour corruption with
            // SRP batching. Keep the verified path until it is profiled/fixed.
            Set(so, "m_UseSRPBatcher", 0);
            so.FindProperty("m_ShadowDistance").floatValue = distance;
            so.ApplyModifiedPropertiesWithoutUndo();
            EditorUtility.SetDirty(obj);
            return obj;
        }

        private static void QualityProfiles()
        {
            var mobile = Profile("Mobile", 1024, 45f, false);
            var balanced = Profile("Balanced", 2048, 80f, true);
            var high = Profile("High", 2048, 140f, true);
            const string qualityPath = "ProjectSettings/QualitySettings.asset";
            Backup(qualityPath);
            var obj = AssetDatabase.LoadAllAssetsAtPath(qualityPath).First();
            var so = new SerializedObject(obj);
            var levels = so.FindProperty("m_QualitySettings");
            for (int i = 0; i < levels.arraySize; i++)
                levels.GetArrayElementAtIndex(i).FindPropertyRelative("customRenderPipeline").objectReferenceValue =
                    i < 2 ? mobile : i < 4 ? balanced : high;
            so.ApplyModifiedPropertiesWithoutUndo();
        }

        private static int FinishMaterials()
        {
            int count = 0;
            foreach (var guid in AssetDatabase.FindAssets("t:Material", new[] { "Assets/Art/Campus/Materials" }))
            {
                string path = AssetDatabase.GUIDToAssetPath(guid);
                var m = AssetDatabase.LoadAssetAtPath<Material>(path);
                if (m == null || !m.HasProperty("_Smoothness")) continue;
                string name = m.name.Split('.')[0];
                if (name != "MAT_Facade_Blade" && !name.StartsWith("MAT_PV_Glass", StringComparison.Ordinal)) continue;
                Backup(path);
                bool hasMask = m.HasProperty("_MetallicGlossMap") && m.GetTexture("_MetallicGlossMap") != null;
                m.SetFloat("_Smoothness", hasMask ? 1f : name == "MAT_Facade_Blade" ? 0.63f : 0.78f);
                if (m.HasProperty("_Metallic")) m.SetFloat("_Metallic", name == "MAT_Facade_Blade" ? 1f : 0.15f);
                CampusMaterialImporter.FinishArchitecturalSurfaces(m);
                EditorUtility.SetDirty(m);
                count++;
            }
            return count;
        }

        [MenuItem("Tools/RunCyra/Campus/Apply Realism Finish", priority = 89)]
        public static void Apply()
        {
            Directory.CreateDirectory(Work);
            VerifyBasisConversion();
            Backup(ScenePath);
            EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            CampusMaterialImporter.Build();
            int fixedPrefabs = RepairPrefabs();
            QualityProfiles();
            int materials = FinishMaterials();
            AssetDatabase.SaveAssets();
            var scene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
            CampusEnvironmentImporter.Import();
            int disabled = 0;
            foreach (var light in Object.FindObjectsByType<Light>())
            {
                if (light.type != LightType.Directional || light == RenderSettings.sun ||
                    light.name.IndexOf("moon", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                if (light.enabled) { light.enabled = false; disabled++; }
            }
            if (RenderSettings.sun == null) throw new InvalidOperationException("Campus has no main sun");
            RenderSettings.sun.enabled = true;
            int hidden = 0;
            var world = GameObject.Find("CampusWorld");
            if (world == null) throw new InvalidOperationException("CampusWorld missing");
            foreach (var r in world.GetComponentsInChildren<MeshRenderer>())
                if (CampusPropImporter.IsAtmosphereCard(r.sharedMaterials.Select(m => m != null ? m.name : "").ToArray()))
                { r.gameObject.SetActive(false); hidden++; }
            EditorSceneManager.MarkSceneDirty(scene);
            EditorSceneManager.SaveScene(scene);
            AssetDatabase.SaveAssets();
            var report = $"{{\"prefabsRepaired\":{fixedPrefabs},\"materialsFinished\":{materials},\"extraSunsDisabled\":{disabled},\"skyCardsHidden\":{hidden}}}";
            File.WriteAllText(Path.Combine(Work, "unity_finish.json"), report);
            Debug.Log("[RCFinish] " + report);
        }

        public static void ApplyBatch()
        {
            try { Apply(); EditorApplication.Exit(0); }
            catch (Exception ex) { Debug.LogException(ex); EditorApplication.Exit(1); }
        }

        private static void Capture(string suffix = "", bool postProcessing = true, bool stadiumOnly = false, string onlyShot = null)
        {
            // Give each view its own camera state. Reusing the stadium camera
            // for the aerial view produced an invalid blue readback; the same
            // saved scene rendered correctly with a fresh aerial camera.
            if (!stadiumOnly && onlyShot == null)
            {
                foreach (var view in new[] { "stadium", "aerial", "park" })
                    Capture(suffix, postProcessing, false, view);
                return;
            }
            var dir = Path.Combine(Work, "unity_after" + suffix);
            Directory.CreateDirectory(dir);
            var cameraObject = new GameObject("RCReviewCamera");
            var camera = cameraObject.AddComponent<UnityEngine.Camera>();
            camera.clearFlags = CameraClearFlags.Skybox;
            camera.nearClipPlane = 0.2f;
            camera.farClipPlane = 4000;
            camera.allowHDR = true;
            // Resolve MSAA explicitly before readback; SMAA handles fine edges.
            camera.allowMSAA = true;
            var cameraData = camera.GetUniversalAdditionalCameraData();
            cameraData.renderPostProcessing = postProcessing;
            cameraData.antialiasing = AntialiasingMode.SubpixelMorphologicalAntiAliasing;
            cameraData.antialiasingQuality = AntialiasingQuality.High;
            var shots = new[] {
                ("stadium", new Vector3(-60, 12, -300), new Vector3(0, 25, 0)),
                ("aerial", new Vector3(-420, 430, -620), new Vector3(0, 20, 0)),
                ("park", new Vector3(-120, 3, -560), new Vector3(60, 8, -420))
            };
            try
            {
                foreach (var shot in shots)
                {
                    if (stadiumOnly && shot.Item1 != "stadium") continue;
                    if (onlyShot != null && shot.Item1 != onlyShot) continue;
                    camera.transform.position = shot.Item2;
                    camera.transform.LookAt(shot.Item3);
                    camera.fieldOfView = 55;
                    var rt = new RenderTexture(1200, 675, 24, RenderTextureFormat.ARGB32) { antiAliasing = 4 };
                    var resolved = new RenderTexture(1200,675,0,RenderTextureFormat.ARGB32);
                    Texture2D tex = null;
                    var previous = RenderTexture.active;
                    try
                    {
                        camera.targetTexture = rt;
                        camera.Render();
                        // Resolve the multisampled target before CPU readback.
                        Graphics.Blit(rt,resolved);
                        RenderTexture.active = resolved;
                        tex = new Texture2D(rt.width, rt.height, TextureFormat.RGB24, false);
                        tex.ReadPixels(new Rect(0, 0, rt.width, rt.height), 0, 0);
                        tex.Apply();
                        File.WriteAllBytes(Path.Combine(dir, shot.Item1 + ".png"), tex.EncodeToPNG());
                        Debug.Log("[RCFinish] captured " + shot.Item1);
                    }
                    finally
                    {
                        camera.targetTexture = null;
                        RenderTexture.active = previous;
                        if (tex != null) Object.DestroyImmediate(tex);
                        rt.Release();
                        Object.DestroyImmediate(rt);
                        resolved.Release();
                        Object.DestroyImmediate(resolved);
                    }
                }
            }
            finally { Object.DestroyImmediate(cameraObject); }
        }

        public static void CaptureBatch()
        {
            try { EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single); Capture(); EditorApplication.Exit(0); }
            catch (Exception ex) { Debug.LogException(ex); EditorApplication.Exit(1); }
        }

        public static void CaptureReadbackBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                Capture("_resolved", true, true);
                EditorApplication.Exit(0);
            }
            catch (Exception ex) { Debug.LogException(ex); EditorApplication.Exit(1); }
        }

        public static void CaptureAerialProbeBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                var origin = new Vector3(-420, 430, -620);
                var ray = new Ray(origin, (new Vector3(0,20,0)-origin).normalized);
                Physics.SyncTransforms();
                var lines = new List<string>();
                foreach (var hit in Physics.RaycastAll(ray, 5000).OrderBy(h => h.distance).Take(20))
                    lines.Add($"HIT {hit.distance} {hit.point} {hit.collider.name} parent={hit.collider.transform.parent?.name}");
                foreach (var r in Object.FindObjectsByType<MeshRenderer>())
                    if (r.bounds.IntersectRay(ray, out float distance) &&
                        (r.bounds.size.magnitude > 1000 || r.bounds.min.y > 100))
                        lines.Add($"BOUNDS {distance} {r.name} parent={r.transform.parent?.name} center={r.bounds.center} size={r.bounds.size} mats={string.Join(",",r.sharedMaterials.Select(m=>m?.name))}");
                File.WriteAllLines(Path.Combine(Work,"aerial_occluders.txt"), lines);
                Capture("_aerial_probe", true, false, "aerial");
                EditorApplication.Exit(0);
            }
            catch(Exception ex) { Debug.LogException(ex); EditorApplication.Exit(1); }
        }

        [Serializable] private class FlagPlacement { public string name; public float oldY; public float newY; }
        [Serializable] private class FlagPlacements { public FlagPlacement[] items; }

        [Serializable] private class FramePoint { public string name; public Vector3 current; public Vector3 corrected; }
        [Serializable] private class FramePoints { public List<FramePoint> points=new List<FramePoint>(); }

        public static void AuditAggregateFrameBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var targets=new[]{"GW_Parking_Masts","GW_Manholes","GW_X22_geo_met"};
                var report=new FramePoints();
                foreach(var name in targets)
                {
                    var filter=Object.FindObjectsByType<MeshFilter>().First(f=>f.name==name+"_LOD0");
                    var root=filter.transform.parent;
                    using(var data=MeshUtility.AcquireReadOnlyMeshData(filter.sharedMesh))
                    using(var vertices=new Unity.Collections.NativeArray<Vector3>(data[0].vertexCount,Unity.Collections.Allocator.Temp))
                    {
                        data[0].GetVertices(vertices);
                        int step=Mathf.Max(1,vertices.Length/200);
                        for(int i=0;i<vertices.Length;i+=step)
                        {
                            var p=filter.transform.TransformPoint(vertices[i]);
                            var corrected=root.TransformPoint(Quaternion.Euler(0,180,0)*root.InverseTransformPoint(p));
                            report.points.Add(new FramePoint{name=name,current=p,corrected=corrected});
                        }
                    }
                }
                File.WriteAllText(Path.Combine(Work,"aggregate_frame_points.json"),JsonUtility.ToJson(report));
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void ClearWeatherAndInspectCanopiesBatch()
        {
            try
            {
                Backup(ScenePath);
                var scene=EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var world=GameObject.Find("CampusWorld");
                if(world==null)throw new InvalidOperationException("CampusWorld missing");
                var hidden=new List<string>();
                foreach(var t in world.GetComponentsInChildren<Transform>(true))
                {
                    if(!t.name.StartsWith("GW_Strike_",StringComparison.Ordinal) || !t.gameObject.activeSelf)continue;
                    t.gameObject.SetActive(false);
                    PrefabUtility.RecordPrefabInstancePropertyModifications(t.gameObject);
                    hidden.Add(t.name);
                }
                EditorSceneManager.MarkSceneDirty(scene);
                if(!EditorSceneManager.SaveScene(scene))throw new IOException("Clear-weather scene save failed");
                File.WriteAllLines(Path.Combine(Work,"clear_weather_disabled.txt"),hidden);
                Capture("_clear_weather",true,false,"park");
                var cameraPosition=new Vector3(-120,3,-560);
                var lines=new List<string>{$"quality={QualitySettings.names[QualitySettings.GetQualityLevel()]} lodBias={QualitySettings.lodBias}"};
                int count=0;
                foreach(var group in world.GetComponentsInChildren<LODGroup>())
                {
                    if(Vector3.Distance(group.transform.position,cameraPosition)>180)continue;
                    var filters=group.GetComponentsInChildren<MeshFilter>();
                    if(!filters.Any(f=>AssetDatabase.GetAssetPath(f.sharedMesh).StartsWith("Assets/Art/Campus/Flora/",StringComparison.Ordinal)))continue;
                    var lods=group.GetLODs();
                    lines.Add($"{group.name} position={group.transform.position} size={group.size} thresholds={string.Join(",",lods.Select(l=>l.screenRelativeTransitionHeight))}");
                    group.ForceLOD(0);count++;
                }
                lines.Add($"forcedNearGroups={count}");
                File.WriteAllLines(Path.Combine(Work,"canopy_lod_inspection.txt"),lines);
                // Diagnostic override is deliberately not saved.
                Capture("_canopy_lod0",true,false,"park");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void ApplyCanopyFinishBatch()
        {
            try
            {
                var changed=new List<string>();
                foreach(var guid in AssetDatabase.FindAssets("t:Material",new[]{"Assets/Art/Campus/Materials"}))
                {
                    var path=AssetDatabase.GUIDToAssetPath(guid);
                    var mat=AssetDatabase.LoadAssetAtPath<Material>(path);
                    if(mat==null || !mat.HasProperty("_Cull") || mat.GetFloat("_Cull")==0)continue;
                    float clip=mat.GetFloat("_AlphaClip"),cutoff=mat.GetFloat("_Cutoff"),surface=mat.GetFloat("_Surface");
                    Backup(path);
                    if(!CampusMaterialImporter.FinishArchitecturalSurfaces(mat) || mat.GetFloat("_Cull")!=0)continue;
                    if(mat.GetFloat("_AlphaClip")!=clip || mat.GetFloat("_Cutoff")!=cutoff || mat.GetFloat("_Surface")!=surface)
                        throw new InvalidOperationException("Foliage alpha changed: "+mat.name);
                    EditorUtility.SetDirty(mat);changed.Add(mat.name);
                }
                AssetDatabase.SaveAssets();
                var scene=EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var world=GameObject.Find("CampusWorld");
                if(world==null)throw new InvalidOperationException("CampusWorld missing");
                if(world.GetComponentsInChildren<Transform>(true).Any(t=>t.name.StartsWith("GW_Strike_",StringComparison.Ordinal) && t.gameObject.activeInHierarchy))
                    throw new InvalidOperationException("Static lightning active in clear-weather scene");
                File.WriteAllLines(Path.Combine(Work,"canopy_materials_finished.txt"),changed);
                Capture("_canopy_finished",true,false,"park");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void VerifyAndCaptureBirchBatch()
        {
            try
            {
                RepairPrefabs("tree.003",true);
                const string path="Assets/Art/Campus/FloraPrefabs/tree.003.prefab";
                var prefab=AssetDatabase.LoadAssetAtPath<GameObject>(path);
                var filters=prefab.GetComponentsInChildren<MeshFilter>(true).OrderBy(f=>f.name).ToArray();
                int[] expected={30519,8780,2414};
                if(filters.Length!=3)throw new InvalidOperationException("Birch LODs missing");
                Bounds? bounds=null;
                for(int i=0;i<filters.Length;i++)
                {
                    var f=filters[i];var mesh=f.sharedMesh;
                    ulong triangles=0;
                    for(int sub=0;sub<mesh.subMeshCount;sub++)triangles+=mesh.GetIndexCount(sub)/3;
                    if(triangles!=(ulong)expected[i])throw new InvalidOperationException("Birch triangle budget changed");
                    var materials=f.GetComponent<Renderer>().sharedMaterials;
                    if(materials.Length!=2 || materials.Any(m=>m==null) || !materials.Any(m=>m.name=="GW_FV2_Birch_Leaf"))
                        throw new InvalidOperationException("Birch material remapping changed");
                    var b=mesh.bounds;var matrix=prefab.transform.worldToLocalMatrix*f.transform.localToWorldMatrix;
                    for(int corner=0;corner<8;corner++)
                    {
                        var point=matrix.MultiplyPoint3x4(b.center+Vector3.Scale(b.extents,new Vector3((corner&1)==0?-1:1,(corner&2)==0?-1:1,(corner&4)==0?-1:1)));
                        if(bounds.HasValue){var value=bounds.Value;value.Encapsulate(point);bounds=value;}else bounds=new Bounds(point,Vector3.zero);
                    }
                }
                Backup(path);
                var group=prefab.GetComponent<LODGroup>();var box=bounds.Value;
                group.localReferencePoint=box.center;group.size=Mathf.Max(box.size.x,box.size.y,box.size.z);
                EditorUtility.SetDirty(prefab);PrefabUtility.SavePrefabAsset(prefab);AssetDatabase.SaveAssets();
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var world=GameObject.Find("CampusWorld");
                int instances=world.GetComponentsInChildren<Transform>(true).Count(t=>t.name=="tree.003");
                File.WriteAllText(Path.Combine(Work,"birch_unity_verified.json"),$"{{\"instances\":{instances},\"lodTriangles\":[30519,8780,2414],\"materialsValid\":true}}");
                Capture("_birch_canopy",true,false,"park");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void FinishOakCanopyBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                Capture("_oak_before",true,false,"park");
                string exported=Path.Combine(Work,"oak_export/flora/tree.fbx");
                if(!File.Exists(exported))throw new FileNotFoundException(exported);
                foreach(string target in new[]{"../blender_unity/out/flora/tree.fbx","Assets/Art/Campus/Flora/tree.fbx"})
                {
                    string saved=Path.Combine(Work,"before_oak_canopy",target.StartsWith("Assets/")?"unity_tree.fbx":"export_tree.fbx");
                    Directory.CreateDirectory(Path.GetDirectoryName(saved));
                    if(!File.Exists(saved))File.Copy(target,saved);
                    File.Copy(exported,target,true);
                }
                AssetDatabase.ImportAsset("Assets/Art/Campus/Flora/tree.fbx",ImportAssetOptions.ForceUpdate);
                RepairPrefabs("tree",true);
                const string path="Assets/Art/Campus/FloraPrefabs/tree.prefab";
                var prefab=AssetDatabase.LoadAssetAtPath<GameObject>(path);
                var filters=prefab.GetComponentsInChildren<MeshFilter>(true).OrderBy(f=>f.name).ToArray();
                int[] expected={30112,9120,2553};
                if(filters.Length!=3)throw new InvalidOperationException("Oak LODs missing");
                Bounds? bounds=null;
                for(int i=0;i<filters.Length;i++)
                {
                    var f=filters[i];var mesh=f.sharedMesh;
                    ulong triangles=0;
                    for(int sub=0;sub<mesh.subMeshCount;sub++)triangles+=mesh.GetIndexCount(sub)/3;
                    if(triangles!=(ulong)expected[i])throw new InvalidOperationException("Oak triangle budget changed");
                    var materials=f.GetComponent<Renderer>().sharedMaterials;
                    if(materials.Length!=2 || materials.Any(m=>m==null) || !materials.Any(m=>m.name=="GW_FV2_Oak_Leaf"))
                        throw new InvalidOperationException("Oak material remapping changed");
                    var b=mesh.bounds;var matrix=prefab.transform.worldToLocalMatrix*f.transform.localToWorldMatrix;
                    for(int corner=0;corner<8;corner++)
                    {
                        var point=matrix.MultiplyPoint3x4(b.center+Vector3.Scale(b.extents,new Vector3((corner&1)==0?-1:1,(corner&2)==0?-1:1,(corner&4)==0?-1:1)));
                        if(bounds.HasValue){var value=bounds.Value;value.Encapsulate(point);bounds=value;}else bounds=new Bounds(point,Vector3.zero);
                    }
                }
                Backup(path);
                var group=prefab.GetComponent<LODGroup>();var box=bounds.Value;
                group.localReferencePoint=box.center;group.size=Mathf.Max(box.size.x,box.size.y,box.size.z);
                EditorUtility.SetDirty(prefab);PrefabUtility.SavePrefabAsset(prefab);AssetDatabase.SaveAssets();
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var world=GameObject.Find("CampusWorld");
                int instances=world.GetComponentsInChildren<Transform>(true).Count(t=>t.name=="tree");
                File.WriteAllText(Path.Combine(Work,"oak_unity_verified.json"),$"{{\"instances\":{instances},\"lodTriangles\":[30112,9120,2553],\"materialsValid\":true}}");
                Capture("_oak_canopy",true,false,"park");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void FinishLawnBatch()
        {
            try
            {
                const string path="Assets/Art/Campus/TerrainLayers/grass.terrainlayer";
                Backup(path);
                var layer=AssetDatabase.LoadAssetAtPath<TerrainLayer>(path);
                if(!CampusTerrainImporter.FinishLawnLayer(layer))throw new InvalidOperationException("Lawn PBR assets missing");
                EditorUtility.SetDirty(layer);AssetDatabase.SaveAssets();
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var lines=new List<string>();
                foreach(var terrain in Object.FindObjectsByType<Terrain>())
                    lines.Add($"{terrain.name} layers={string.Join(",",terrain.terrainData.terrainLayers.Select(l=>l.name))} details={terrain.terrainData.detailPrototypes.Length} detailDistance={terrain.detailObjectDistance} detailDensity={terrain.detailObjectDensity} foliageEnabled={terrain.drawTreesAndFoliage}");
                if(!Object.FindObjectsByType<Terrain>().Any(t=>t.terrainData.terrainLayers.Contains(layer)))
                    throw new InvalidOperationException("Finished lawn layer is not assigned to scene terrain");
                File.WriteAllLines(Path.Combine(Work,"lawn_terrain_verified.txt"),lines);
                Capture("_lawn",true,false,"park");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void FinishGroundCoverBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var terrain=Object.FindObjectsByType<Terrain>().First(t=>t.name=="CampusTerrain");
                var td=terrain.terrainData;
                string path=AssetDatabase.GetAssetPath(td);
                string backup=Path.Combine(Work,"before_ground_cover",Path.GetFileName(path));
                Directory.CreateDirectory(Path.GetDirectoryName(backup));
                if(!File.Exists(backup))File.Copy(path,backup);
                var before=new List<int[,]>();
                for(int i=0;i<td.detailPrototypes.Length;i++)before.Add(td.GetDetailLayer(0,0,td.detailResolution,td.detailResolution,i));
                if(!File.Exists(Path.Combine(Work,"unity_after_cover_before","park.png")))Capture("_cover_before",true,false,"park");
                bool modeChanged=CampusGroundCoverFinish.UseInstanceCounts(td);
                CampusGroundCoverFinish.RefreshMaterials();
                int changed=CampusGroundCoverFinish.RepairExisting(td);
                AssetDatabase.SaveAssets();
                for(int i=0;i<before.Count;i++)
                {
                    var after=td.GetDetailLayer(0,0,td.detailResolution,td.detailResolution,i);
                    if(!before[i].Cast<int>().SequenceEqual(after.Cast<int>()))throw new InvalidOperationException("Detail density changed: "+i);
                    var p=td.detailPrototypes[i].prototype;
                    if(p.transform.localRotation!=Quaternion.identity || p.transform.localScale!=Vector3.one)
                        throw new InvalidOperationException("Detail root must be identity");
                    if(Mathf.Abs(p.GetComponent<MeshFilter>().sharedMesh.bounds.min.y)>.0001f)
                        throw new InvalidOperationException("Detail mesh is not grounded");
                }
                if(CampusGroundCoverFinish.UseInstanceCounts(td) || CampusGroundCoverFinish.RepairExisting(td)!=0)throw new InvalidOperationException("Cover finish must be idempotent");
                WriteCoverTransforms(terrain);
                terrain.Flush();
                Capture("_cover_finished",true,false,"park");
                File.WriteAllText(Path.Combine(Work,"ground_cover_finished.txt"),$"scatterModeChanged={modeChanged} scatterMode={td.detailScatterMode} prototypesChanged={changed} densityMapsUnchanged={before.Count} identityRoots=true grounded=true repeatChanges=0");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        private static void WriteCoverTransforms(Terrain terrain)
        {
            var td=terrain.terrainData;var lines=new List<string>();
            int px=Mathf.FloorToInt((-120-terrain.transform.position.x)/td.size.x*td.detailPatchCount);
            int pz=Mathf.FloorToInt((-560-terrain.transform.position.z)/td.size.z*td.detailPatchCount);
            lines.Add($"terrainPosition={terrain.transform.position} size={td.size} scatter={td.detailScatterMode} patches={td.detailPatchCount} distance={terrain.detailObjectDistance} density={terrain.detailObjectDensity} groundY={terrain.SampleHeight(new Vector3(-120,0,-560))+terrain.transform.position.y}");
            for(int i=0;i<td.detailPrototypes.Length;i++)
            {
                var d=td.detailPrototypes[i];
                var transforms=td.ComputeDetailInstanceTransforms(px,pz,i,terrain.detailObjectDensity,out Bounds bounds);
                var patch=td.GetDetailLayer(px*td.detailResolutionPerPatch,pz*td.detailResolutionPerPatch,td.detailResolutionPerPatch,td.detailResolutionPerPatch,i);
                long expected=0;foreach(int count in patch)expected+=count;
                if(td.detailScatterMode==DetailScatterMode.InstanceCountMode && transforms.Length!=expected)
                    throw new InvalidOperationException($"Expected {expected} instances in layer {i}, got {transforms.Length}");
                lines.Add($"layer={i} authoredInstances={expected} density={d.density} targetCoverage={d.targetCoverage} densityScaling={d.useDensityScaling} countInCameraPatch={transforms.Length} bounds={bounds}");
                foreach(var t in transforms.Take(3))lines.Add($"position=({t.posX},{t.posY},{t.posZ}) scale=({t.scaleXZ},{t.scaleY})");
            }
            File.WriteAllLines(Path.Combine(Work,"ground_cover_transforms.txt"),lines);
        }

        public static void InspectGroundCoverBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var terrain=Object.FindObjectsByType<Terrain>().First(t=>t.name=="CampusTerrain");
                var td=terrain.terrainData;var lines=new List<string>();
                int res=td.detailResolution;
                int x=Mathf.Clamp(Mathf.RoundToInt((-120-terrain.transform.position.x)/td.size.x*res)-32,0,res-64);
                int z=Mathf.Clamp(Mathf.RoundToInt((-560-terrain.transform.position.z)/td.size.z*res)-32,0,res-64);
                for(int i=0;i<td.detailPrototypes.Length;i++)
                {
                    var d=td.detailPrototypes[i];var p=d.prototype;
                    bool valid=d.Validate(out string error);
                    var map=td.GetDetailLayer(x,z,64,64,i);long count=0;foreach(int v in map)count+=v;
                    lines.Add($"LAYER {i}: valid={valid} reason={error} nearDensitySum={count} width={d.minWidth}..{d.maxWidth} height={d.minHeight}..{d.maxHeight} mesh={d.usePrototypeMesh} instanced={d.useInstancing} renderMode={d.renderMode} prototype={AssetDatabase.GetAssetPath(p)}");
                    if(p==null)continue;
                    lines.Add($"ROOT {p.name} rotation={p.transform.eulerAngles} scale={p.transform.lossyScale} rootMesh={p.GetComponent<MeshFilter>()!=null} rootRenderer={p.GetComponent<MeshRenderer>()!=null}");
                    foreach(var f in p.GetComponentsInChildren<MeshFilter>(true))
                    {
                        var r=f.GetComponent<MeshRenderer>();
                        lines.Add($"MESH {f.name} bounds={f.sharedMesh.bounds} rotation={f.transform.eulerAngles} scale={f.transform.lossyScale} materials={string.Join(",",r.sharedMaterials.Select(m=>m==null?"NULL":m.name+":"+m.shader.name))}");
                    }
                }
                File.WriteAllLines(Path.Combine(Work,"ground_cover_inspection.txt"),lines);
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void RepairFloraFramesBatch()
        {
            try
            {
                int changed=RepairPrefabs(floraOnly:true);
                AssetDatabase.SaveAssets();
                File.WriteAllText(Path.Combine(Work,"flora_frames_repaired.json"),$"{{\"prefabsRepaired\":{changed}}}");
                AuditFloraFrameBatch();
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void CaptureAlignedFloraBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                Capture("_aligned_flora",true,false,"park");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void AuditFloraFrameBatch()
        {
            try
            {
                var report=new FramePoints();
                foreach(var name in new[]{"GW_SAP_PalmTrunkP","JGL_Wall_PalmTrunks","Trees_Bark"})
                {
                    var prefab=AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Art/Campus/FloraPrefabs/"+name+".prefab");
                    var filter=prefab.GetComponentsInChildren<MeshFilter>(true).First();
                    using(var data=MeshUtility.AcquireReadOnlyMeshData(filter.sharedMesh))
                    using(var vertices=new Unity.Collections.NativeArray<Vector3>(data[0].vertexCount,Unity.Collections.Allocator.Temp))
                    {
                        data[0].GetVertices(vertices);
                        for(int i=0;i<vertices.Length;i+=Mathf.Max(1,vertices.Length/300))
                        {
                            var p=prefab.transform.InverseTransformPoint(filter.transform.TransformPoint(vertices[i]));
                            report.points.Add(new FramePoint{name=name,current=p,corrected=Quaternion.Euler(0,180,0)*p});
                        }
                    }
                }
                File.WriteAllText(Path.Combine(Work,"flora_frame_points.json"),JsonUtility.ToJson(report));
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void CaptureAlignedWorldBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                Capture("_aligned_world");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void RepairPropFramesBatch()
        {
            try
            {
                int changed=RepairPrefabs();
                AssetDatabase.SaveAssets();
                File.WriteAllText(Path.Combine(Work,"prop_frames_repaired.json"),$"{{\"prefabsRepaired\":{changed}}}");
                AuditAggregateFrameBatch();
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void GroundClubFlagsBatch()
        {
            try
            {
                var scene=EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var plan=JsonUtility.FromJson<FlagPlacements>(File.ReadAllText(Path.Combine(Work,"club_flag_placements.json")));
                var changes=new List<(Transform,float)>();
                foreach(var item in plan.items)
                {
                    var obj=GameObject.Find(item.name);
                    if(obj==null)throw new InvalidOperationException("Missing flag object: "+item.name);
                    float y=obj.transform.position.y;
                    if(Mathf.Abs(y-item.newY)<0.01f)continue;
                    if(Mathf.Abs(y-item.oldY)>0.1f)throw new InvalidOperationException("Unexpected flag height: "+item.name);
                    changes.Add((obj.transform,item.newY));
                }
                Backup(ScenePath);
                foreach(var pair in changes)
                {
                    var pos=pair.Item1.position;pos.y=pair.Item2;pair.Item1.position=pos;
                    PrefabUtility.RecordPrefabInstancePropertyModifications(pair.Item1);
                }
                EditorSceneManager.MarkSceneDirty(scene);EditorSceneManager.SaveScene(scene);
                File.WriteAllText(Path.Combine(Work,"club_flags_unity_verified.json"),$"{{\"objectsGrounded\":{changes.Count}}}");
                Capture("_grounded_flags",true,true);
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void RepairX23PlacementBatch()
        {
            try
            {
                int changed=RepairPrefabs("GW_X23_");
                if(RepairPrefabs("GW_X23_")!=0)throw new InvalidOperationException("Basis repair is not repeatable");
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var filter=Object.FindObjectsByType<MeshFilter>()
                    .First(f=>f.name=="GW_X23_em_cyan_LOD0");
                float nearest=float.PositiveInfinity;
                using(var data=MeshUtility.AcquireReadOnlyMeshData(filter.sharedMesh))
                using(var vertices=new Unity.Collections.NativeArray<Vector3>(data[0].vertexCount,Unity.Collections.Allocator.Temp))
                {
                    data[0].GetVertices(vertices);
                    foreach(var v in vertices)
                        nearest=Mathf.Min(nearest,Vector3.Distance(filter.transform.TransformPoint(v),new Vector3(-683.8f,56,59.5f)));
                }
                if(nearest>0.5f)throw new InvalidOperationException("Tower strip does not match Blender: "+nearest);
                File.WriteAllText(Path.Combine(Work,"x23_placement_verified.json"),$"{{\"prefabsRepaired\":{changed},\"towerVertexErrorMetres\":{nearest.ToString(System.Globalization.CultureInfo.InvariantCulture)},\"repeatCheck\":true}}");
                Capture("_x23_placed");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void InspectRemainingPlacementBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var go=new GameObject("PlacementReview");
                var cam=go.AddComponent<UnityEngine.Camera>();
                cam.fieldOfView=55;cam.aspect=1200f/675;
                var rows=new List<string>();
                foreach(var filter in Object.FindObjectsByType<MeshFilter>())
                {
                    if(filter.name!="GW_X23_em_cyan_LOD0" && filter.name!="GW_X23_em_pink_LOD0") continue;
                    using(var data=MeshUtility.AcquireReadOnlyMeshData(filter.sharedMesh))
                    using(var vertices=new Unity.Collections.NativeArray<Vector3>(data[0].vertexCount,Unity.Collections.Allocator.Temp))
                    {
                        data[0].GetVertices(vertices);
                        rows.Add($"MESH {filter.name} matrix={filter.transform.localToWorldMatrix}");
                        int found=0;
                        foreach(var v in vertices)
                        {
                            var world=filter.transform.TransformPoint(v);
                            if(world.y>40 && found++<24) rows.Add($"VERTEX {filter.name} {world}");
                        }
                    }
                }
                var probes=new[]{("park_pole",new Vector3(-120,3,-560),new Vector3(60,8,-420),new Vector2(942,210)),
                    ("park_pole2",new Vector3(-120,3,-560),new Vector3(60,8,-420),new Vector2(785,245)),
                    ("flag",new Vector3(-60,12,-300),new Vector3(0,25,0),new Vector2(174,243))};
                foreach(var p in probes)
                {
                    cam.transform.position=p.Item2;cam.transform.LookAt(p.Item3);
                    var ray=cam.ViewportPointToRay(new Vector3(p.Item4.x/1200,1-p.Item4.y/675,0));
                    foreach(var r in Object.FindObjectsByType<MeshRenderer>())
                        if(r.enabled && r.bounds.IntersectRay(ray,out var distance))
                            rows.Add($"{p.Item1} distance={distance} name={r.name} parent={r.transform.parent?.name} bounds={r.bounds} mats={string.Join(",",r.sharedMaterials.Select(m=>m?.name))}");
                }
                File.WriteAllLines(Path.Combine(Work,"remaining_placement.txt"),rows);
                Object.DestroyImmediate(go);
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void CaptureRepairedMetalsBatch()
        {
            try
            {
                AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                Capture("_metals_finished");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void RefreshFacadeBakeBatch()
        {
            try
            {
                Backup("Assets/Art/Campus/Materials/MAT_Facade_Blade.mat");
                CampusMaterialImporter.RebuildMaterial("MAT_Facade_Blade");
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                Capture("_corrected_metal",true,true);
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void ReviewSkyReflectionBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                const string path="Assets/Art/Campus/Lighting/CampusSkyReflection.exr";
                Directory.CreateDirectory(Path.GetDirectoryName(path));
                var go=new GameObject("SkyReflectionBake");
                var probe=go.AddComponent<ReflectionProbe>();
                probe.mode=ReflectionProbeMode.Baked;
                probe.resolution=128; probe.hdr=true;
                probe.cullingMask=0;
                probe.clearFlags=ReflectionProbeClearFlags.Skybox;
                if(!Lightmapping.BakeReflectionProbe(probe,path))
                    throw new InvalidOperationException("Sky reflection bake failed");
                Object.DestroyImmediate(go);
                AssetDatabase.ImportAsset(path,ImportAssetOptions.ForceSynchronousImport);
                var cube=AssetDatabase.LoadAssetAtPath<Cubemap>(path);
                if(cube==null)throw new InvalidOperationException("Sky reflection cubemap missing");
                RenderSettings.defaultReflectionMode=DefaultReflectionMode.Custom;
                RenderSettings.customReflectionTexture=cube;
                Capture("_sky_reflection",true,true);
                // Review first. No lighting changes are saved to the scene here.
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void ApplyFoliageFinishBatch()
        {
            try
            {
                int count=0;
                foreach(var guid in AssetDatabase.FindAssets("t:Material",new[]{"Assets/Art/Campus/Materials"}))
                {
                    var path=AssetDatabase.GUIDToAssetPath(guid);
                    var mat=AssetDatabase.LoadAssetAtPath<Material>(path);
                    if(mat==null || mat.shader.name!="Universal Render Pipeline/Lit")continue;
                    Backup(path);
                    if(!CampusMaterialImporter.FinishArchitecturalSurfaces(mat))continue;
                    EditorUtility.SetDirty(mat);count++;
                }
                AssetDatabase.SaveAssets();
                var scene=EditorSceneManager.OpenScene(ScenePath,OpenSceneMode.Single);
                var cameras=Object.FindObjectsByType<UnityEngine.Camera>();
                foreach(var camera in cameras)
                {
                    camera.allowMSAA=true;
                    var data=camera.GetUniversalAdditionalCameraData();
                    data.antialiasing=AntialiasingMode.SubpixelMorphologicalAntiAliasing;
                    data.antialiasingQuality=AntialiasingQuality.High;
                    data.renderPostProcessing=true;
                    EditorUtility.SetDirty(data);
                }
                Backup(ScenePath);
                EditorSceneManager.MarkSceneDirty(scene);
                EditorSceneManager.SaveScene(scene);
                File.WriteAllText(Path.Combine(Work,"foliage_finish.json"),$"{{\"materials\":{count},\"cameras\":{cameras.Length},\"devicePerformanceVerified\":false}}");
                Capture("_surfaces");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void InspectFoliageBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                var rows = new List<string>();
                var copies = new Dictionary<Material, Material>();
                foreach (var r in Object.FindObjectsByType<MeshRenderer>())
                {
                    var mats = r.sharedMaterials;
                    for (int i=0;i<mats.Length;i++)
                    {
                        var m=mats[i];
                        if (m==null) continue;
                        if (m.name.Contains("Facade") || m.name.StartsWith("MAT_PV"))
                            rows.Add($"{r.name} material={m.name} bounds={r.bounds} smoothness={m.GetFloat("_Smoothness")}");
                        if (!(m.name.StartsWith("GW_FV2_") || m.name.StartsWith("GW_SAP_")) ||
                            !(m.name.EndsWith("_Leaf") || m.name.EndsWith("_Needle"))) continue;
                        if (!copies.TryGetValue(m,out var copy))
                        {
                            copy=new Material(m);
                            copy.SetFloat("_Cull",0);
                            copy.SetFloat("_Smoothness",Mathf.Min(m.GetFloat("_Smoothness"),0.4f));
                            copies.Add(m,copy);
                        }
                        mats[i]=copy;
                    }
                    r.sharedMaterials=mats;
                }
                File.WriteAllLines(Path.Combine(Work,"foliage_facade_inspection.txt"),rows);
                Capture("_leaf_review",true,true);
                foreach(var copy in copies.Values) Object.DestroyImmediate(copy);
                EditorApplication.Exit(0);
            }
            catch(Exception ex) { Debug.LogException(ex); EditorApplication.Exit(1); }
        }

        public static void RepairUnsupportedGatesBatch()
        {
            try
            {
                var scene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                var world = GameObject.Find("CampusWorld");
                if (world == null) throw new InvalidOperationException("CampusWorld missing");
                var transforms = world.GetComponentsInChildren<Transform>(true);
                var deck = transforms.FirstOrDefault(t => t.name == "GW_X11_deck");
                if (deck != null && deck.gameObject.activeInHierarchy &&
                    deck.GetComponentsInChildren<MeshRenderer>().Any(r => r.enabled))
                    throw new InvalidOperationException("Concourse deck is visible; retain its gates.");
                var hidden = new List<string>();
                Backup(ScenePath);
                // Both hills instances share the southern mesh/prefab. The
                // +97-degree Blender rotation accidentally placed the west
                // instance east of campus, across the sea. Mirror the angle
                // around the world origin, including its centred-mesh offset.
                foreach (var t in transforms)
                {
                    if (t.name != "GW_FarHills_S" || t.position.x < 700) continue;
                    if (Mathf.Abs(Mathf.DeltaAngle(t.eulerAngles.y, -97)) > 1)
                        throw new InvalidOperationException("Unexpected west-hills transform");
                    var delta = Quaternion.Euler(0,194,0);
                    t.SetPositionAndRotation(delta*t.position, delta*t.rotation);
                    hidden.Add("West hills moved back to west: " + t.position);
                }
                foreach (var t in transforms)
                {
                    if (!t.name.StartsWith("GW_X11_gate_", StringComparison.Ordinal) ||
                        !t.gameObject.activeInHierarchy) continue;
                    t.gameObject.SetActive(false);
                    hidden.Add(t.name);
                }
                EditorSceneManager.MarkSceneDirty(scene);
                EditorSceneManager.SaveScene(scene);
                File.WriteAllLines(Path.Combine(Work,"unsupported_gates_unity.txt"), hidden);
                Capture("_grounded");
                EditorApplication.Exit(0);
            }
            catch(Exception ex) { Debug.LogException(ex); EditorApplication.Exit(1); }
        }

        public static void InspectPlacementBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                Physics.SyncTransforms();
                var go = new GameObject("PlacementProbe");
                var camera = go.AddComponent<UnityEngine.Camera>();
                camera.transform.position = new Vector3(-60,12,-300);
                camera.transform.LookAt(new Vector3(0,25,0));
                camera.fieldOfView=55; camera.aspect=1200f/675f;
                var ray=camera.ViewportPointToRay(new Vector3(84f/1200f,1f-194f/675f,0));
                var lines=new List<string>();
                foreach(var hit in Physics.RaycastAll(ray,5000).OrderBy(h=>h.distance).Take(12))
                {
                    var root=PrefabUtility.GetNearestPrefabInstanceRoot(hit.collider.gameObject);
                    lines.Add($"GATE HIT {hit.distance} {hit.point} collider={hit.collider.name} root={root?.name} rootPosition={root?.transform.position} source={AssetDatabase.GetAssetPath(PrefabUtility.GetCorrespondingObjectFromSource(root))}");
                }
                foreach(var r in Object.FindObjectsByType<MeshRenderer>())
                {
                    bool gate=r.bounds.IntersectRay(ray,out float distance) && r.bounds.min.y>20;
                    bool elevated=r.bounds.min.y>80 && r.bounds.size.magnitude>200;
                    if(!gate&&!elevated)continue;
                    lines.Add($"{(gate?"GATE BOUNDS":"HIGH")} {distance} name={r.name} parent={r.transform.parent?.name} position={r.transform.position} rotation={r.transform.eulerAngles} center={r.bounds.center} size={r.bounds.size} mats={string.Join(",",r.sharedMaterials.Select(m=>m?.name))}");
                }
                File.WriteAllLines(Path.Combine(Work,"placement_inspection.txt"),lines);
                Object.DestroyImmediate(go);
                Capture("_camera_check");
                EditorApplication.Exit(0);
            }
            catch(Exception ex){Debug.LogException(ex);EditorApplication.Exit(1);}
        }

        public static void ApplyRenderCorrectionsBatch()
        {
            try
            {
                QualityProfiles();
                foreach (var guid in AssetDatabase.FindAssets("t:Material", new[] { "Assets/Art/Campus/Materials" }))
                {
                    string path = AssetDatabase.GUIDToAssetPath(guid);
                    var m = AssetDatabase.LoadAssetAtPath<Material>(path);
                    if (m == null || m.shader == null || m.shader.name != "Universal Render Pipeline/Lit") continue;
                    Backup(path);
                    BaseShaderGUI.SetupMaterialBlendMode(m);
                    EditorUtility.SetDirty(m);
                }
                AssetDatabase.SaveAssets();
                Backup(ScenePath);
                var scene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                var world = GameObject.Find("CampusWorld");
                if (world == null) throw new InvalidOperationException("CampusWorld missing");
                int hidden = 0;
                foreach (var r in world.GetComponentsInChildren<MeshRenderer>())
                {
                    bool card = CampusPropImporter.IsAtmosphereCard(r.sharedMaterials.Select(m => m != null ? m.name : "").ToArray());
                    for (var t = r.transform; !card && t != null && t != world.transform; t = t.parent)
                        card = t.name == "GW_Overcast_Deck" || t.name.StartsWith("GW_Storm_", StringComparison.Ordinal) ||
                               t.name.StartsWith("GW_W3_Cirrus", StringComparison.Ordinal);
                    if (!card) continue;
                    r.gameObject.SetActive(false); hidden++;
                }
                EditorSceneManager.MarkSceneDirty(scene);
                EditorSceneManager.SaveScene(scene);
                AssetDatabase.SaveAssets();
                File.WriteAllText(Path.Combine(Work, "unity_render_corrections.json"),
                    $"{{\"srpBatching\":false,\"atmosphereRenderersHidden\":{hidden},\"devicePerformanceVerified\":false}}");
                Capture("_corrected");
                EditorApplication.Exit(0);
            }
            catch (Exception ex) { Debug.LogException(ex); EditorApplication.Exit(1); }
        }

        public static void CaptureShadingDiagnosticsBatch()
        {
            bool batching = GraphicsSettings.useScriptableRenderPipelineBatching;
            try
            {
                EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                GraphicsSettings.useScriptableRenderPipelineBatching = false;
                Capture("_no_batching", false, true);
                RenderSettings.ambientMode = AmbientMode.Flat;
                RenderSettings.ambientLight = new Color(0.25f, 0.25f, 0.25f);
                var sh = new SphericalHarmonicsL2();
                sh.AddAmbientLight(new Color(0.25f, 0.25f, 0.25f));
                RenderSettings.ambientProbe = sh;
                foreach (var light in Object.FindObjectsByType<Light>())
                    light.shadows = LightShadows.None;
                var renderers = Object.FindObjectsByType<Renderer>();
                foreach (var r in renderers)
                {
                    r.lightProbeUsage = LightProbeUsage.Off;
                    r.reflectionProbeUsage = ReflectionProbeUsage.Off;
                    r.lightmapIndex = -1;
                }
                Capture("_no_probes_shadows", false, true);
                var shader = Shader.Find("Universal Render Pipeline/Unlit");
                if (shader == null) throw new InvalidOperationException("URP Unlit missing");
                var copies = new Dictionary<Material, Material>();
                foreach (var r in renderers)
                {
                    var mats = r.sharedMaterials;
                    for (int i = 0; i < mats.Length; i++)
                    {
                        var source = mats[i];
                        if (source == null) continue;
                        if (!copies.TryGetValue(source, out var m))
                        {
                            m = new Material(shader);
                            if (source.HasProperty("_BaseMap")) m.SetTexture("_BaseMap", source.GetTexture("_BaseMap"));
                            if (source.HasProperty("_BaseColor")) m.SetColor("_BaseColor", source.GetColor("_BaseColor"));
                            copies[source] = m;
                        }
                        mats[i] = m;
                    }
                    r.sharedMaterials = mats;
                }
                Capture("_unlit", false, true);
                GraphicsSettings.useScriptableRenderPipelineBatching = batching;
                EditorApplication.Exit(0);
            }
            catch (Exception ex)
            {
                GraphicsSettings.useScriptableRenderPipelineBatching = batching;
                Debug.LogException(ex); EditorApplication.Exit(1);
            }
        }

        public static void CaptureDiagnosticsBatch()
        {
            try
            {
                EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                // Keep this a transient diagnostic: no material or scene save.
                var copies = new Dictionary<Material, Material>();
                foreach (var renderer in Object.FindObjectsByType<Renderer>())
                {
                    var materials = renderer.sharedMaterials;
                    for (int i = 0; i < materials.Length; i++)
                    {
                        var source = materials[i];
                        if (source == null) continue;
                        if (!copies.TryGetValue(source, out var m))
                        {
                            m = new Material(source);
                            m.DisableKeyword("_NORMALMAP");
                            m.DisableKeyword("_METALLICSPECGLOSSMAP");
                            if (m.HasProperty("_Smoothness")) m.SetFloat("_Smoothness", 0f);
                            if (m.HasProperty("_Metallic")) m.SetFloat("_Metallic", 0f);
                            copies[source] = m;
                        }
                        materials[i] = m;
                    }
                    renderer.sharedMaterials = materials;
                }
                Capture("_diffuse_diagnostic", false, true);
                EditorApplication.Exit(0);
            }
            catch (Exception ex) { Debug.LogException(ex); EditorApplication.Exit(1); }
        }

        public static void ApplyAndCaptureBatch()
        {
            try { Apply(); Capture(); EditorApplication.Exit(0); }
            catch (Exception ex) { Debug.LogException(ex); EditorApplication.Exit(1); }
        }
    }
}
