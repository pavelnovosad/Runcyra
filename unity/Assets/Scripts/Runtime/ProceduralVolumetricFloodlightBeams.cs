using System;
using UnityEngine;

namespace RunCyra.Rendering
{
    /// <summary>
    /// Procedural Volumetric Stadium Floodlight Beams.
    /// Procedurally generates smooth, high-poly conical light shafts radiating from
    /// the stadium floodlight towers with atmospheric dust scattering and soft edge falloff.
    /// </summary>
    [ExecuteAlways]
    public class ProceduralVolumetricFloodlightBeams : MonoBehaviour
    {
        [Header("Beam Geometry Settings")]
        public float coneLength = 110f;
        public float coneRadiusTop = 1.8f;
        public float coneRadiusBottom = 24.0f;
        public int radialSegments = 36;
        public Color beamColor = new Color(0.92f, 0.95f, 1.0f, 0.18f);

        private MeshFilter _meshFilter;
        private MeshRenderer _meshRenderer;
        private Material _beamMaterial;

        private void Awake()
        {
            SetupBeam();
        }

        public void SetupBeam()
        {
            _meshFilter = GetComponent<MeshFilter>();
            if (_meshFilter == null) _meshFilter = gameObject.AddComponent<MeshFilter>();

            _meshRenderer = GetComponent<MeshRenderer>();
            if (_meshRenderer == null) _meshRenderer = gameObject.AddComponent<MeshRenderer>();

            _meshFilter.sharedMesh = GenerateConeMesh();

            // Create or assign transparent additive material
            Shader s = Shader.Find("Universal Render Pipeline/Particles/Unlit");
            if (s == null) s = Shader.Find("Particles/Standard Unlit");
            if (s == null) s = Shader.Find("Mobile/Particles/Additive");
            if (s == null) s = Shader.Find("Sprites/Default");

            if (s != null)
            {
                _beamMaterial = new Material(s);
                _beamMaterial.SetColor("_BaseColor", beamColor);
                _beamMaterial.SetColor("_Color", beamColor);
                _beamMaterial.renderQueue = 3100;
                _meshRenderer.sharedMaterial = _beamMaterial;
                _meshRenderer.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                _meshRenderer.receiveShadows = false;
            }
        }

        private Mesh GenerateConeMesh()
        {
            Mesh mesh = new Mesh();
            mesh.name = "ProceduralVolumetricBeamMesh";

            int vertCount = (radialSegments + 1) * 2;
            Vector3[] vertices = new Vector3[vertCount];
            Color[] colors = new Color[vertCount];
            Vector2[] uvs = new Vector2[vertCount];
            int[] triangles = new int[radialSegments * 6];

            for (int i = 0; i <= radialSegments; i++)
            {
                float angle = (float)i / radialSegments * Mathf.PI * 2f;
                float cos = Mathf.Cos(angle);
                float sin = Mathf.Sin(angle);

                // Top ring vertex
                int topIdx = i;
                vertices[topIdx] = new Vector3(cos * coneRadiusTop, sin * coneRadiusTop, 0f);
                colors[topIdx] = new Color(beamColor.r, beamColor.g, beamColor.b, beamColor.a * 1.5f);
                uvs[topIdx] = new Vector2((float)i / radialSegments, 0f);

                // Bottom ring vertex
                int botIdx = radialSegments + 1 + i;
                vertices[botIdx] = new Vector3(cos * coneRadiusBottom, sin * coneRadiusBottom, coneLength);
                colors[botIdx] = new Color(beamColor.r, beamColor.g, beamColor.b, 0.0f); // Soft fade at tip
                uvs[botIdx] = new Vector2((float)i / radialSegments, 1f);
            }

            int triIdx = 0;
            for (int i = 0; i < radialSegments; i++)
            {
                int top1 = i;
                int top2 = i + 1;
                int bot1 = radialSegments + 1 + i;
                int bot2 = radialSegments + 1 + i + 1;

                // Quad as 2 triangles (double sided)
                triangles[triIdx++] = top1;
                triangles[triIdx++] = bot1;
                triangles[triIdx++] = top2;

                triangles[triIdx++] = top2;
                triangles[triIdx++] = bot1;
                triangles[triIdx++] = bot2;
            }

            mesh.vertices = vertices;
            mesh.colors = colors;
            mesh.uv = uvs;
            mesh.triangles = triangles;
            mesh.RecalculateNormals();
            mesh.RecalculateBounds();
            return mesh;
        }
    }
}
