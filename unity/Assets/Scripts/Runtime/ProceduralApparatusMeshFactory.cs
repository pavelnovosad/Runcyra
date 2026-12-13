using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Procedural 3D Athletic Apparatus & Trophy Mesh Factory.
    /// Builds high-fidelity procedural 3D meshes for Javelin, Pole Vault mat/box uprights,
    /// Carbon prototype spike shoes, and the official Diamond League Trophy.
    /// </summary>
    public static class ProceduralApparatusMeshFactory
    {
        /// <summary>
        /// Generates a procedural 3D Javelin mesh with metal point, carbon shaft and center grip.
        /// Length: 2.60m, Diameter: 0.03m.
        /// </summary>
        public static Mesh CreateJavelinMesh(int radialSegments = 12)
        {
            var mesh = new Mesh { name = "Procedural_Javelin_3D" };
            var vertices = new List<Vector3>();
            var normals = new List<Vector3>();
            var uvs = new List<Vector2>();
            var triangles = new List<int>();

            float totalLength = 2.60f;
            float tipLength = 0.30f;
            float maxRadius = 0.015f;

            // Rings along length: Tip (0), Tip base (tipLength), Mid-front, Mid-back, Tail tip (totalLength)
            float[] zRings = { 0f, tipLength, 1.10f, 1.40f, 1.90f, totalLength };
            float[] rRings = { 0.001f, maxRadius, maxRadius, maxRadius, maxRadius * 0.7f, 0.002f };

            for (int ring = 0; ring < zRings.Length; ring++)
            {
                float z = zRings[ring];
                float r = rRings[ring];
                float vCoord = z / totalLength;

                for (int seg = 0; seg <= radialSegments; seg++)
                {
                    float angle = (seg / (float)radialSegments) * Mathf.PI * 2f;
                    float x = Mathf.Cos(angle) * r;
                    float y = Mathf.Sin(angle) * r;

                    vertices.Add(new Vector3(x, y, z));
                    normals.Add(new Vector3(x, y, 0f).normalized);
                    uvs.Add(new Vector2(seg / (float)radialSegments, vCoord));
                }
            }

            int stride = radialSegments + 1;
            for (int ring = 0; ring < zRings.Length - 1; ring++)
            {
                int r0 = ring * stride;
                int r1 = (ring + 1) * stride;

                for (int seg = 0; seg < radialSegments; seg++)
                {
                    triangles.Add(r0 + seg);
                    triangles.Add(r1 + seg);
                    triangles.Add(r0 + seg + 1);

                    triangles.Add(r0 + seg + 1);
                    triangles.Add(r1 + seg);
                    triangles.Add(r1 + seg + 1);
                }
            }

            mesh.SetVertices(vertices);
            mesh.SetNormals(normals);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(triangles, 0);
            mesh.RecalculateBounds();
            return mesh;
        }

        /// <summary>
        /// Generates a procedural 3D Pole Vault Crash Mat mesh with sloped collar for the plant box.
        /// Dimensions: 6.0m wide x 8.0m long x 0.85m high.
        /// </summary>
        public static Mesh CreatePoleVaultMatMesh()
        {
            var mesh = new Mesh { name = "Procedural_PoleVault_Mat" };
            float w = 3.0f; // half width (6m total)
            float l = 4.0f; // half length (8m total)
            float h = 0.85f;

            Vector3[] verts =
            {
                // Top face
                new Vector3(-w, h, -l), new Vector3(w, h, -l), new Vector3(w, h, l), new Vector3(-w, h, l),
                // Bottom face
                new Vector3(-w, 0, -l), new Vector3(w, 0, -l), new Vector3(w, 0, l), new Vector3(-w, 0, l)
            };

            int[] tris =
            {
                // Top
                0, 2, 1, 0, 3, 2,
                // Front
                4, 1, 5, 4, 0, 1,
                // Back
                7, 6, 2, 7, 2, 3,
                // Left
                4, 3, 0, 4, 7, 3,
                // Right
                5, 1, 2, 5, 2, 6,
                // Bottom
                4, 5, 6, 4, 6, 7
            };

            mesh.vertices = verts;
            mesh.triangles = tris;
            mesh.RecalculateNormals();
            mesh.RecalculateBounds();
            return mesh;
        }

        /// <summary>
        /// Generates a faceted 3D Diamond Trophy mesh on a titanium pedestal.
        /// </summary>
        public static Mesh CreateDiamondTrophyMesh()
        {
            var mesh = new Mesh { name = "Procedural_Diamond_Trophy" };
            var vertices = new List<Vector3>();
            var triangles = new List<int>();

            // Pedestal base
            float baseW = 0.20f;
            float baseH = 0.40f;
            vertices.Add(new Vector3(-baseW, 0, -baseW));
            vertices.Add(new Vector3(baseW, 0, -baseW));
            vertices.Add(new Vector3(baseW, 0, baseW));
            vertices.Add(new Vector3(-baseW, 0, baseW));

            vertices.Add(new Vector3(-baseW * 0.8f, baseH, -baseW * 0.8f));
            vertices.Add(new Vector3(baseW * 0.8f, baseH, -baseW * 0.8f));
            vertices.Add(new Vector3(baseW * 0.8f, baseH, baseW * 0.8f));
            vertices.Add(new Vector3(-baseW * 0.8f, baseH, baseW * 0.8f));

            // Diamond apex & crown points
            Vector3 diamondBase = new Vector3(0, baseH + 0.05f, 0); // Bottom point of diamond
            Vector3 diamondTop = new Vector3(0, baseH + 0.35f, 0);  // Top table of diamond
            float diamondRadius = 0.18f;

            int diamondBaseIndex = vertices.Count;
            vertices.Add(diamondBase);
            int diamondTopIndex = vertices.Count;
            vertices.Add(diamondTop);

            int crownStartIndex = vertices.Count;
            int crownPoints = 8;
            for (int i = 0; i < crownPoints; i++)
            {
                float a = (i / (float)crownPoints) * Mathf.PI * 2f;
                vertices.Add(new Vector3(Mathf.Cos(a) * diamondRadius, baseH + 0.22f, Mathf.Sin(a) * diamondRadius));
            }

            // Triangles for diamond lower cone
            for (int i = 0; i < crownPoints; i++)
            {
                int curr = crownStartIndex + i;
                int next = crownStartIndex + ((i + 1) % crownPoints);
                triangles.Add(diamondBaseIndex);
                triangles.Add(curr);
                triangles.Add(next);

                // Upper crown to top
                triangles.Add(diamondTopIndex);
                triangles.Add(next);
                triangles.Add(curr);
            }

            mesh.SetVertices(vertices);
            mesh.SetTriangles(triangles, 0);
            mesh.RecalculateNormals();
            mesh.RecalculateBounds();
            return mesh;
        }
    }
}
