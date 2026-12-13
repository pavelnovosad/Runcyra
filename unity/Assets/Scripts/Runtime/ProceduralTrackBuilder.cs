using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace RunCyra.Track
{
    /// <summary>
    /// Generates a procedural 400 m IAAF-compliant athletics track mesh at runtime.
    ///
    /// Track geometry (IAAF Rule 160):
    ///   Inner radius (lane 1 inside edge) : 36.50 m
    ///   Lane width                        : 1.22 m
    ///   Straight length                   : 84.39 m
    ///   Lanes                             : 8 (extendable to 10)
    ///
    /// UV layout: U = across track (0=inner edge, 1=outer edge), V = along track (0→1 one full lap).
    /// The TartanTrack shader reads lane count from _LaneCount material property.
    ///
    /// Scene hierarchy produced:
    ///   TrackRoot/
    ///     TrackSurface       ← MeshFilter + MeshRenderer (TartanTrack shader)
    ///     InfieldGrass       ← flat quad, green
    ///     CurbInner          ← thin raised kerb (white aluminium)
    ///     CurbOuter          ← outer raised kerb
    ///     LaneMarkings       ← additional line markings mesh (optional high-quality)
    /// </summary>
    [RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
    public class ProceduralTrackBuilder : MonoBehaviour
    {
        [Header("Track Dimensions")]
        public int   laneCount      = 8;
        public float laneWidth      = 1.22f;
        public float innerRadius    = 36.50f;
        public float straightLength = 84.39f;

        [Header("Mesh Quality")]
        [Range(24, 128)]
        public int   curveSegments  = 64;     // per semicircle
        [Range(4, 32)]
        public int   straightSegs   = 8;      // along each straight
        public int   radialSegs     = 4;      // across track width

        [Header("Materials")]
        public Material trackMaterial;        // RunCyra/TartanTrack
        public Material grassMaterial;
        public Material kerbMaterial;

        [Header("Auto Build")]
        public bool buildOnAwake = true;

        // ── Runtime ──────────────────────────────────────────────────────────────
        private MeshFilter   _mf;
        private MeshRenderer _mr;
        private GameObject   _infieldObj;
        private GameObject   _kerbInner;
        private GameObject   _kerbOuter;

        private float TotalTrackWidth => laneCount * laneWidth;
        private float OuterRadius     => innerRadius + TotalTrackWidth;

        void Awake()
        {
            _mf = GetComponent<MeshFilter>();
            _mr = GetComponent<MeshRenderer>();
            if (buildOnAwake) Build();
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void Build()
        {
            _mf.mesh = GenerateTrackMesh();
            // Auto-assign photorealistic tartan material if slot is empty
            if (trackMaterial == null) trackMaterial = RealisticMaterialLibrary.TartanTrack();
            if (trackMaterial != null) _mr.sharedMaterial = trackMaterial;
            BuildInfield();
            BuildKerbs();
        }

        /// <summary>Sets material property on the track surface (e.g. _WetFactor).</summary>
        public void SetMaterialFloat(string propertyName, float value)
        {
            _mr.material.SetFloat(propertyName, value);
        }

        // ── Track surface mesh ────────────────────────────────────────────────────
        private Mesh GenerateTrackMesh()
        {
            var verts   = new List<Vector3>();
            var uvs     = new List<Vector2>();
            var tris    = new List<int>();
            var normals = new List<Vector3>();

            // We build the track as a strip going around the full 400 m loop.
            // The strip has (radialSegs+1) vertices across its width at each step.
            // V coordinate accumulates proportionally along the lap.

            float totalLapLength = 2f * straightLength + 2f * Mathf.PI * (innerRadius + TotalTrackWidth * 0.5f);

            // Sample the centreline as a list of (position, tangent, lapV)
            var samples = BuildCentrelineSamples(totalLapLength);

            int stepsCount = samples.Count;

            for (int s = 0; s < stepsCount; s++)
            {
                var (pos, tangent, v) = samples[s];
                Vector3 right = Vector3.Cross(tangent, Vector3.up).normalized;

                for (int r = 0; r <= radialSegs; r++)
                {
                    float t = (float)r / radialSegs;                // 0 inner .. 1 outer
                    float offset = Mathf.Lerp(-TotalTrackWidth * 0.5f, TotalTrackWidth * 0.5f, t);
                    verts.Add(pos + right * offset);
                    normals.Add(Vector3.up);
                    uvs.Add(new Vector2(t, v));
                }
            }

            // Triangles
            int cols = radialSegs + 1;
            for (int s = 0; s < stepsCount - 1; s++)
            {
                for (int r = 0; r < radialSegs; r++)
                {
                    int i0 = s * cols + r;
                    int i1 = i0 + 1;
                    int i2 = i0 + cols;
                    int i3 = i2 + 1;
                    tris.Add(i0); tris.Add(i2); tris.Add(i1);
                    tris.Add(i1); tris.Add(i2); tris.Add(i3);
                }
            }

            var mesh = new Mesh
            {
                name           = "ProceduralTrack",
                indexFormat    = IndexFormat.UInt32
            };
            mesh.SetVertices(verts);
            mesh.SetNormals(normals);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateBounds();
            mesh.UploadMeshData(false);
            return mesh;
        }

        // ── Centreline sampling ───────────────────────────────────────────────────
        private List<(Vector3 pos, Vector3 tangent, float v)> BuildCentrelineSamples(float totalLen)
        {
            var list = new List<(Vector3, Vector3, float)>();
            float accLen = 0f;
            float centreR = innerRadius + TotalTrackWidth * 0.5f;

            void AddSample(Vector3 p, Vector3 t)
            {
                list.Add((p, t.normalized, accLen / totalLen));
            }

            // ── Straight A (bottom, goes +Z) ──────────────────────────────────
            float straightStep = straightLength / straightSegs;
            for (int i = 0; i <= straightSegs; i++)
            {
                float z = -straightLength * 0.5f + i * straightStep;
                AddSample(new Vector3(centreR, 0, z), Vector3.forward);
                if (i < straightSegs) accLen += straightStep;
            }

            // ── Curve B (right semicircle, +Z→−Z) ────────────────────────────
            Vector3 curveCenter_B = new Vector3(0, 0, straightLength * 0.5f);
            for (int i = 0; i <= curveSegments; i++)
            {
                float angle   = Mathf.PI - Mathf.PI * i / curveSegments; // π → 0
                float sin     = Mathf.Sin(angle);
                float cos     = Mathf.Cos(angle);
                Vector3 pos   = curveCenter_B + new Vector3(centreR * cos, 0, centreR * sin);
                // Tangent = derivative wrt angle (−sin, 0, cos) rotated for direction
                Vector3 tan   = new Vector3(sin, 0, -cos); // moving −Z as angle decreases
                float arcStep = Mathf.PI / curveSegments * centreR;
                AddSample(pos, tan);
                if (i < curveSegments) accLen += arcStep;
            }

            // ── Straight C (top, goes −Z) ─────────────────────────────────────
            for (int i = 0; i <= straightSegs; i++)
            {
                float z = straightLength * 0.5f - i * straightStep;
                AddSample(new Vector3(-centreR, 0, z), -Vector3.forward);
                if (i < straightSegs) accLen += straightStep;
            }

            // ── Curve D (left semicircle, −Z→+Z) ─────────────────────────────
            Vector3 curveCenter_D = new Vector3(0, 0, -straightLength * 0.5f);
            for (int i = 0; i <= curveSegments; i++)
            {
                float angle   = Mathf.PI * i / curveSegments; // 0 → π (left side)
                float sin     = Mathf.Sin(angle);
                float cos     = Mathf.Cos(angle);
                Vector3 pos   = curveCenter_D + new Vector3(-centreR * cos, 0, -centreR * sin);
                Vector3 tan   = new Vector3(sin, 0, cos);
                float arcStep = Mathf.PI / curveSegments * centreR;
                AddSample(pos, tan);
                if (i < curveSegments) accLen += arcStep;
            }

            return list;
        }

        // ── Infield grass ─────────────────────────────────────────────────────────
        private void BuildInfield()
        {
            if (_infieldObj != null) Destroy(_infieldObj);
            _infieldObj = new GameObject("InfieldGrass");
            _infieldObj.transform.SetParent(transform, false);
            _infieldObj.transform.localPosition = new Vector3(0, -0.02f, 0);

            var mf = _infieldObj.AddComponent<MeshFilter>();
            var mr = _infieldObj.AddComponent<MeshRenderer>();

            // Flat ellipse approximating the infield
            var verts = new List<Vector3>();
            var tris  = new List<int>();
            var uvs   = new List<Vector2>();

            float rx = innerRadius - 0.5f;
            float rz = innerRadius - 0.5f + straightLength * 0.5f;
            int segs = 64;
            verts.Add(Vector3.zero);
            uvs.Add(new Vector2(0.5f, 0.5f));

            for (int i = 0; i < segs; i++)
            {
                float a = Mathf.PI * 2 * i / segs;
                verts.Add(new Vector3(Mathf.Cos(a) * rx, 0, Mathf.Sin(a) * rz));
                uvs.Add(new Vector2(Mathf.Cos(a) * 0.5f + 0.5f, Mathf.Sin(a) * 0.5f + 0.5f));
            }
            for (int i = 0; i < segs; i++)
                tris.AddRange(new[]{ 0, i + 1, (i + 1) % segs + 1 });

            var mesh = new Mesh { name = "Infield" };
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateBounds();
            mesh.RecalculateNormals();
            mf.mesh = mesh;
            if (grassMaterial != null) mr.sharedMaterial = grassMaterial;
        }

        // ── Kerbs ─────────────────────────────────────────────────────────────────
        private void BuildKerbs()
        {
            _kerbInner = BuildKerb("KerbInner", 0f,              kerbMaterial);
            _kerbOuter = BuildKerb("KerbOuter", TotalTrackWidth, kerbMaterial);
        }

        private GameObject BuildKerb(string name, float radialOffset, Material mat)
        {
            const float kerbHeight = 0.05f;
            const float kerbWidth  = 0.05f;

            var go  = new GameObject(name);
            go.transform.SetParent(transform, false);
            var mf  = go.AddComponent<MeshFilter>();
            var mr  = go.AddComponent<MeshRenderer>();

            var verts = new List<Vector3>();
            var tris  = new List<int>();
            var uvs   = new List<Vector2>();

            var samples = BuildCentrelineSamples(1f);
            float edgeOffset = -TotalTrackWidth * 0.5f + radialOffset;

            for (int s = 0; s < samples.Count; s++)
            {
                var (pos, tangent, v) = samples[s];
                Vector3 right = Vector3.Cross(tangent, Vector3.up).normalized;
                Vector3 p     = pos + right * edgeOffset;

                verts.Add(p);
                verts.Add(p + Vector3.up * kerbHeight);
                // Negative edgeOffset = inner kerb (extends inward, -right direction).
                // Positive edgeOffset = outer kerb (extends outward, +right direction).
                verts.Add(p + right * kerbWidth * Mathf.Sign(edgeOffset));
                verts.Add(p + right * kerbWidth * Mathf.Sign(edgeOffset) + Vector3.up * kerbHeight);

                uvs.Add(new Vector2(0, v));
                uvs.Add(new Vector2(0.5f, v));
                uvs.Add(new Vector2(1, v));
                uvs.Add(new Vector2(0.5f, v));

                if (s < samples.Count - 1)
                {
                    int b = s * 4;
                    tris.AddRange(new[]{ b,b+1,b+4, b+1,b+5,b+4 });
                    tris.AddRange(new[]{ b+1,b+3,b+5, b+3,b+7,b+5 });
                }
            }

            var mesh = new Mesh { name = name, indexFormat = IndexFormat.UInt32 };
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateBounds();
            mesh.RecalculateNormals();
            mf.mesh = mesh;
            if (mat != null) mr.sharedMaterial = mat;
            return go;
        }

#if UNITY_EDITOR
        private void OnDrawGizmos()
        {
            Gizmos.color = Color.red;
            Gizmos.DrawWireSphere(transform.position, innerRadius);
            Gizmos.color = Color.yellow;
            Gizmos.DrawWireSphere(transform.position, OuterRadius);
        }
#endif
    }
}
