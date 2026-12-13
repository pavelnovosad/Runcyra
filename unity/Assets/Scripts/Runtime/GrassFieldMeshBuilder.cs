using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Procedural grass mesh builder — mobile compatible replacement for geometry-shader grass.
///
/// Generates a Mesh where each blade is a 7-vertex bent triangle strip (3 segments).
/// Per-blade data is baked into UV channels so the GrassField vertex shader can
/// animate them without a geometry stage (which is unavailable on Metal/iOS).
///
/// UV layout per vertex:
///   UV0.xy  = (lateral position -1..1,  normalised height 0..1)
///   UV1.xy  = (per-blade random 0..1,   blade row phase for wave)
///   UV2.xy  = blade root position in local XZ (for wind seed + dry mask UV)
///
/// Attach to any GameObject that also has MeshFilter + MeshRenderer.
/// Assign the GrassField material to the MeshRenderer.
/// Call Build() from another script or set buildOnAwake = true.
/// </summary>
[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
public class GrassFieldMeshBuilder : MonoBehaviour
{
    [Header("Coverage")]
    public int   bladeCount     = 8000;   // target blade count (clamped to mesh limits)
    public float areaWidth      = 20f;    // metres
    public float areaDepth      = 10f;    // metres
    public float edgeFadeWidth  = 1.5f;   // margin where blades are sparser

    [Header("Blade Geometry")]
    public float bladeHeight      = 0.12f;
    public float bladeWidth       = 0.008f;
    public float bladeForward     = 0.04f;  // Z lean of tip
    [Range(1,4)]
    public float bladeCurve       = 2.0f;
    public float heightVariance   = 0.35f;

    [Header("Grid")]
    public bool  regularGrid      = false;
    public float gridJitter       = 0.8f;   // 0=perfect grid, 1=fully random within cell

    [Header("Auto Build")]
    public bool buildOnAwake      = true;

    // ── Lifecycle ──────────────────────────────────────────────────────────────
    private MeshFilter   _mf;
    private MeshRenderer _mr;

    private void Awake()
    {
        _mf = GetComponent<MeshFilter>();
        _mr = GetComponent<MeshRenderer>();
        if (buildOnAwake) Build();
    }

    // ── Public API ─────────────────────────────────────────────────────────────
    public void Build()
    {
        // UInt32 index format is used, so no 65535 vertex limit.
        // Cap to a practical memory budget (100k blades × 7 verts = 700k verts).
        int maxBlades = Mathf.Min(bladeCount, 100_000);
        Build(maxBlades);
    }

    // Vertices per blade: root pair + mid pair + tip pair + apex = 7
    private const int VertsPerBlade = 7;
    // Triangles per blade: 2 quad segs (4 tris) + 1 tip tri = 5 tris = 15 indices
    private const int IndicesPerBlade = 15;

    public void Build(int count)
    {
        count = Mathf.Max(1, count);

        var positions = new List<Vector3>(count * VertsPerBlade);
        var normals   = new List<Vector3>(count * VertsPerBlade);
        var uv0s      = new List<Vector2>(count * VertsPerBlade);
        var uv1s      = new List<Vector2>(count * VertsPerBlade);
        var uv2s      = new List<Vector2>(count * VertsPerBlade);
        var triangles = new List<int>(count * IndicesPerBlade);

        // Row count for wave phasing
        int rowCount = Mathf.Max(1, Mathf.RoundToInt(Mathf.Sqrt(count * (areaDepth / areaWidth))));

        for (int i = 0; i < count; i++)
        {
            float rand01 = Random.value;

            // Root position
            Vector2 root;
            if (regularGrid)
            {
                int cols = Mathf.CeilToInt(count / (float)rowCount);
                int row  = i / cols;
                int col  = i % cols;
                float jx = (Random.value - 0.5f) * gridJitter * (areaWidth  / cols);
                float jz = (Random.value - 0.5f) * gridJitter * (areaDepth  / rowCount);
                root = new Vector2(
                    Mathf.Lerp(-areaWidth  * 0.5f, areaWidth  * 0.5f, (col + 0.5f) / cols)   + jx,
                    Mathf.Lerp(-areaDepth  * 0.5f, areaDepth  * 0.5f, (row + 0.5f) / rowCount) + jz);
            }
            else
            {
                root = new Vector2(
                    (Random.value - 0.5f) * areaWidth,
                    (Random.value - 0.5f) * areaDepth);
            }

            // Edge fade: fewer blades at boundary
            float edgeX = Mathf.InverseLerp(0f, edgeFadeWidth,
                                              areaWidth * 0.5f - Mathf.Abs(root.x));
            float edgeZ = Mathf.InverseLerp(0f, edgeFadeWidth,
                                              areaDepth * 0.5f - Mathf.Abs(root.y));
            if (Random.value > edgeX * edgeZ) continue;

            // Per-blade properties
            float h      = bladeHeight * (1f - heightVariance * 0.5f + rand01 * heightVariance);
            float w      = bladeWidth  * (0.8f + rand01 * 0.4f);
            float angle  = Random.Range(0f, Mathf.PI * 2f);  // random facing (billboard)
            float rowPh  = Mathf.InverseLerp(-areaDepth * 0.5f, areaDepth * 0.5f, root.y) * Mathf.PI * 2f;

            // Right vector for blade width in XZ plane
            Vector3 right = new Vector3(Mathf.Cos(angle), 0, Mathf.Sin(angle));
            // Forward vector for blade lean
            Vector3 fwd   = new Vector3(-Mathf.Sin(angle), 0, Mathf.Cos(angle));

            // Emit 7 vertices: 2-segment strip (root → mid → tip) + apex
            //   row 0: left(0), right(1)   ← root, t=0
            //   row 1: left(2), right(3)   ← mid,  t=0.5
            //   row 2: left(4), right(5)   ← tip,  t=1.0
            //   apex :      (6)             ← centre tip
            // Triangles: seg0→row0..row1 (2 tris), seg1→row1..row2 (2 tris), apex tri (1 tri)
            int baseIdx = positions.Count;

            for (int seg = 0; seg < 2; seg++)   // 2 segments = 3 rows + apex = 7 verts
            {
                float t0 = seg       / 2.0f;
                float t1 = (seg + 1) / 2.0f;

                // Width narrows toward tip
                float wSeg0 = w * (1f - t0 * 0.65f);
                float wSeg1 = w * (1f - t1 * 0.65f);

                // Height: curved extrusion
                float y0 = Mathf.Pow(t0, 1.0f / bladeCurve) * h;
                float y1 = Mathf.Pow(t1, 1.0f / bladeCurve) * h;

                // Forward lean: increases with height
                float fwdLean0 = bladeForward * t0 * t0;
                float fwdLean1 = bladeForward * t1 * t1;

                // Only add left/right pair for lower segment start, apex for final tip
                if (seg == 0)
                {
                    // Root pair
                    positions.Add(new Vector3(root.x - right.x * wSeg0, y0, root.y - right.z * wSeg0) + fwd * fwdLean0);
                    positions.Add(new Vector3(root.x + right.x * wSeg0, y0, root.y + right.z * wSeg0) + fwd * fwdLean0);
                    uv0s.Add(new Vector2(-1f, t0)); uv0s.Add(new Vector2(1f, t0));
                    uv1s.Add(new Vector2(rand01, rowPh)); uv1s.Add(new Vector2(rand01, rowPh));
                    uv2s.Add(root); uv2s.Add(root);
                    Vector3 n = Vector3.Lerp(Vector3.up, fwd, 0.3f).normalized;
                    normals.Add(n); normals.Add(n);
                }

                // Upper pair of this segment
                positions.Add(new Vector3(root.x - right.x * wSeg1, y1, root.y - right.z * wSeg1) + fwd * fwdLean1);
                positions.Add(new Vector3(root.x + right.x * wSeg1, y1, root.y + right.z * wSeg1) + fwd * fwdLean1);
                uv0s.Add(new Vector2(-1f, t1)); uv0s.Add(new Vector2(1f, t1));
                uv1s.Add(new Vector2(rand01, rowPh)); uv1s.Add(new Vector2(rand01, rowPh));
                uv2s.Add(root); uv2s.Add(root);
                Vector3 nUp = Vector3.Lerp(Vector3.up, fwd, 0.5f * t1).normalized;
                normals.Add(nUp); normals.Add(nUp);
            }

            // Apex vertex at tip
            float yTip = h;
            float fwdTip = bladeForward;
            positions.Add(new Vector3(root.x, yTip, root.y) + fwd * fwdTip);
            uv0s.Add(new Vector2(0f, 1f));
            uv1s.Add(new Vector2(rand01, rowPh));
            uv2s.Add(root);
            normals.Add(fwd.normalized);

            // Triangles: 2 segments × 2 tris each + 1 apex tri = 5 tris per blade
            // Vertex layout per blade: 0L,0R (root), 2L,2R (mid), 4L,4R (tip), apex(6)
            // Segment 0 quad: verts 0,1,2,3  (root→mid)
            // Segment 1 quad: verts 2,3,4,5  (mid→tip)
            // Apex triangle:  verts 4,5,6    (tip→apex)
            for (int seg = 0; seg < 2; seg++)
            {
                int b = baseIdx + seg * 2;
                triangles.Add(b);     triangles.Add(b+1); triangles.Add(b+2);
                triangles.Add(b+2);   triangles.Add(b+1); triangles.Add(b+3);
            }
            // Apex triangle: closes the tip into a point
            {
                int b = baseIdx + 4;
                triangles.Add(b);   triangles.Add(b+1); triangles.Add(b+2); // 4L,4R,apex
            }
        }

        // Build mesh
        var mesh = new Mesh { name = "GrassField_" + count };
        mesh.indexFormat = UnityEngine.Rendering.IndexFormat.UInt32;
        mesh.SetVertices(positions);
        mesh.SetNormals(normals);
        mesh.SetUVs(0, uv0s);
        mesh.SetUVs(1, uv1s);
        mesh.SetUVs(2, uv2s);
        mesh.SetTriangles(triangles, 0);
        mesh.RecalculateBounds();
        // Expand bounds upward to avoid culling tall blades
        var b2 = mesh.bounds;
        b2.Expand(new Vector3(0, bladeHeight * 2, 0));
        mesh.bounds = b2;

        if (_mf != null) _mf.sharedMesh = mesh;
    }
}
