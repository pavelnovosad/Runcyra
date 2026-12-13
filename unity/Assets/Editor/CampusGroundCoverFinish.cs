using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEngine;
using Object = UnityEngine.Object;

namespace RunCyra.Editor
{
    /// <summary>Terrain details use an identity root and geometry already in Unity axes.</summary>
    internal static class CampusGroundCoverFinish
    {
        private const string DirectoryPath = "Assets/Art/Campus/GroundCover/Prepared";

        internal static GameObject Prepare(GameObject source)
        {
            if (AssetDatabase.GetAssetPath(source).StartsWith(DirectoryPath + "/", StringComparison.Ordinal))
                return source;
            var filters = source.GetComponentsInChildren<MeshFilter>(true);
            if (filters.Length != 1 || filters[0].sharedMesh.subMeshCount != 1)
                throw new InvalidOperationException("Ground cover requires one mesh/material: " + source.name);
            var filter = filters[0];
            var renderer = filter.GetComponent<MeshRenderer>();
            if (renderer == null || renderer.sharedMaterials.Length != 1 || renderer.sharedMaterial == null)
                throw new InvalidOperationException("Ground cover material missing: " + source.name);
            if (!AssetDatabase.IsValidFolder(DirectoryPath))
                AssetDatabase.CreateFolder("Assets/Art/Campus/GroundCover", "Prepared");

            // Include the FBX root conversion (-90 degrees about X), then put
            // the lowest vertex on the terrain. Terrain need not interpret a
            // model importer's Transform to find the blades' upright axis.
            var mesh = Object.Instantiate(filter.sharedMesh);
            mesh.name = source.name + "_Upright";
            var matrix = filter.transform.localToWorldMatrix;
            var vertices = mesh.vertices;
            for (int i = 0; i < vertices.Length; i++) vertices[i] = matrix.MultiplyPoint3x4(vertices[i]);
            float floor = vertices.Min(v => v.y);
            for (int i = 0; i < vertices.Length; i++) vertices[i].y -= floor;
            mesh.vertices = vertices;
            var normals = mesh.normals;
            var normalMatrix = matrix.inverse.transpose;
            for (int i = 0; i < normals.Length; i++) normals[i] = normalMatrix.MultiplyVector(normals[i]).normalized;
            mesh.normals = normals;
            var tangents = mesh.tangents;
            for (int i = 0; i < tangents.Length; i++)
            {
                var tangent = matrix.MultiplyVector(new Vector3(tangents[i].x, tangents[i].y, tangents[i].z)).normalized;
                tangents[i] = new Vector4(tangent.x, tangent.y, tangent.z, tangents[i].w * (matrix.determinant < 0 ? -1 : 1));
            }
            mesh.tangents = tangents;
            if (matrix.determinant < 0)
            {
                var triangles = mesh.triangles;
                for (int i = 0; i < triangles.Length; i += 3)
                    (triangles[i], triangles[i + 1]) = (triangles[i + 1], triangles[i]);
                mesh.triangles = triangles;
            }
            mesh.RecalculateBounds();
            if (Mathf.Abs(mesh.bounds.min.y) > .0001f || mesh.bounds.size.y <= .001f)
                throw new InvalidOperationException("Invalid rooted cover bounds: " + source.name);
            if (mesh.vertexCount != filter.sharedMesh.vertexCount || mesh.triangles.Length != filter.sharedMesh.triangles.Length)
                throw new InvalidOperationException("Ground cover topology changed");
            string meshPath = $"{DirectoryPath}/{source.name}.asset";
            var savedMesh = AssetDatabase.LoadAssetAtPath<Mesh>(meshPath);
            if (savedMesh == null) { AssetDatabase.CreateAsset(mesh, meshPath); savedMesh = mesh; }
            else { EditorUtility.CopySerialized(mesh, savedMesh); Object.DestroyImmediate(mesh); EditorUtility.SetDirty(savedMesh); }

            // Keep the exported PBR maps, and render the reverse of every thin
            // blade. Use a dedicated material so other campus objects are not changed.
            var original = AssetDatabase.LoadAssetAtPath<Material>("Assets/Art/Campus/Materials/" + renderer.sharedMaterial.name + ".mat");
            if (original == null) throw new InvalidOperationException("Missing baked cover material: " + renderer.sharedMaterial.name);
            var material = new Material(original) { name = original.name + "_Detail", enableInstancing = true, doubleSidedGI = true };
            if (material.HasProperty("_Cull")) material.SetFloat("_Cull", 0);
            if (material.HasProperty("_Smoothness")) material.SetFloat("_Smoothness", .18f);
            string materialPath = $"{DirectoryPath}/{original.name}_Detail.mat";
            var savedMaterial = AssetDatabase.LoadAssetAtPath<Material>(materialPath);
            if (savedMaterial == null) { AssetDatabase.CreateAsset(material, materialPath); savedMaterial = material; }
            else { EditorUtility.CopySerialized(material, savedMaterial); Object.DestroyImmediate(material); EditorUtility.SetDirty(savedMaterial); }
            var root = new GameObject(source.name + "_Detail");
            try
            {
                root.AddComponent<MeshFilter>().sharedMesh = savedMesh;
                root.AddComponent<MeshRenderer>().sharedMaterial = savedMaterial;
                var prefab = PrefabUtility.SaveAsPrefabAsset(root, $"{DirectoryPath}/{source.name}.prefab");
                var probe = new DetailPrototype { prototype = prefab, usePrototypeMesh = true, useInstancing = true,
                    renderMode = DetailRenderMode.VertexLit, minWidth = .8f, maxWidth = 1.4f, minHeight = .8f, maxHeight = 1.5f };
                if (!probe.Validate(out string error)) throw new InvalidOperationException(error);
                Debug.Log($"[CoverFinish] {source.name}: sourceRotation={filter.transform.eulerAngles}, rootMin={savedMesh.bounds.min.y}, height={savedMesh.bounds.size.y}, triangles={savedMesh.triangles.Length / 3}, material={AssetDatabase.GetAssetPath(original)}");
                return prefab;
            }
            finally { Object.DestroyImmediate(root); }
        }

        internal static void RefreshMaterials()
        {
            foreach(var guid in AssetDatabase.FindAssets("t:Material",new[]{DirectoryPath}))
            {
                var detail=AssetDatabase.LoadAssetAtPath<Material>(AssetDatabase.GUIDToAssetPath(guid));
                string sourceName=detail.name.Replace("_Detail","");
                var source=AssetDatabase.LoadAssetAtPath<Material>("Assets/Art/Campus/Materials/"+sourceName+".mat");
                if(source==null)throw new InvalidOperationException("Missing baked material: "+sourceName);
                detail.CopyPropertiesFromMaterial(source);
                detail.enableInstancing=true;detail.doubleSidedGI=true;
                if(detail.HasProperty("_Cull"))detail.SetFloat("_Cull",0);
                if(detail.HasProperty("_Smoothness"))detail.SetFloat("_Smoothness",.18f);
                EditorUtility.SetDirty(detail);
                if(detail.GetTexture("_BaseMap")==null)throw new InvalidOperationException("Missing baked cover albedo");
            }
        }

        internal static bool UseInstanceCounts(TerrainData terrain)
        {
            if(terrain.detailScatterMode==DetailScatterMode.InstanceCountMode)return false;
            var maps=new int[terrain.detailPrototypes.Length][,];
            for(int i=0;i<maps.Length;i++)
            {
                maps[i]=terrain.GetDetailLayer(0,0,terrain.detailResolution,terrain.detailResolution,i);
                foreach(int count in maps[i])
                    if(count<0 || count>16)throw new InvalidOperationException("Map is not an instance-count map");
            }
            terrain.SetDetailScatterMode(DetailScatterMode.InstanceCountMode);
            // A mode switch may reinterpret existing values; restore the authored counts.
            for(int i=0;i<maps.Length;i++)terrain.SetDetailLayer(0,0,i,maps[i]);
            EditorUtility.SetDirty(terrain);
            return true;
        }

        internal static int RepairExisting(TerrainData terrain)
        {
            var prototypes = terrain.detailPrototypes;
            int changed = 0;
            for (int i = 0; i < prototypes.Length; i++)
            {
                var previous = prototypes[i].prototype;
                if (previous == null) throw new InvalidOperationException("Missing detail prototype " + i);
                var prepared = Prepare(previous);
                if (prepared == previous) continue;
                prototypes[i].prototype = prepared;
                if (!prototypes[i].Validate(out string error)) throw new InvalidOperationException(error);
                changed++;
            }
            if (changed > 0)
            {
                terrain.detailPrototypes = prototypes;
                EditorUtility.SetDirty(terrain);
            }
            return changed;
        }
    }
}
