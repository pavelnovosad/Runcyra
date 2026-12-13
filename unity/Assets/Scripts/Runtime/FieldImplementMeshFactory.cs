using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Procedurally builds the 3D meshes for the throwing implements and bar apparatus used by the
/// field events (shot, discus, javelin, and the High Jump / Pole Vault crossbar). Matches the
/// project's existing "build geometry in code" approach (GrassFieldMeshBuilder, ProceduralTrack…)
/// so no imported art assets are needed and everything is mobile-friendly.
///
/// All builders return a watertight <see cref="Mesh"/> with recalculated normals and valid
/// triangle indices, ready to drop on a MeshFilter.
/// </summary>
public static class FieldImplementMeshFactory
{
    /// <summary>Shot put — a metal sphere (UV sphere). Default 6 cm radius (7.26 kg men's shot).</summary>
    public static Mesh BuildShot(float radius = 0.06f, int segments = 16)
    {
        return BuildUvSphere(radius, radius, segments, "ShotPut");
    }

    /// <summary>Discus — a flattened lens (UV sphere scaled on its axis). ~11 cm radius, ~4.5 cm thick.</summary>
    public static Mesh BuildDiscus(float radius = 0.11f, float thickness = 0.045f, int segments = 20)
    {
        return BuildUvSphere(radius, thickness * 0.5f, segments, "Discus");
    }

    /// <summary>Crossbar for High Jump / Pole Vault — a thin cylinder along local X.</summary>
    public static Mesh BuildCrossbar(float length = 4.0f, float radius = 0.015f, int sides = 10)
    {
        return BuildCylinder(length, radius, sides, Axis.X, "Crossbar");
    }

    /// <summary>Relay baton — a short hand-held tube along local Y (WA spec: 28-30 cm, ~38 mm diameter).</summary>
    public static Mesh BuildBaton(float length = 0.30f, float radius = 0.019f, int sides = 12)
    {
        return BuildCylinder(length, radius, sides, Axis.Y, "RelayBaton");
    }

    /// <summary>
    /// Javelin — a long tapered shaft along local Z with a pointed tip. ~2.6 m, ~12 mm shaft.
    /// </summary>
    public static Mesh BuildJavelin(float length = 2.6f, float shaftRadius = 0.012f, int sides = 8)
    {
        sides = Mathf.Max(3, sides);
        var verts = new List<Vector3>();
        var tris = new List<int>();

        // Three rings along Z: tail (z=0, small), mid (full radius), then a single tip vertex.
        float tailZ = 0f;
        float midZ = length * 0.25f;
        float headZ = length;            // tip
        float tailR = shaftRadius * 0.4f;
        float midR = shaftRadius;

        int tailStart = AddRing(verts, tailZ, tailR, sides, Axis.Z);
        int midStart = AddRing(verts, midZ, midR, sides, Axis.Z);
        // Shaft body between mid ring and a near-tip ring.
        float neckZ = length * 0.92f;
        float neckR = shaftRadius * 0.5f;
        int neckStart = AddRing(verts, neckZ, neckR, sides, Axis.Z);

        BridgeRings(tris, tailStart, midStart, sides);
        BridgeRings(tris, midStart, neckStart, sides);

        // Tip cone.
        int tipIndex = verts.Count;
        verts.Add(new Vector3(0f, 0f, headZ));
        for (int i = 0; i < sides; i++)
        {
            int a = neckStart + i;
            int b = neckStart + (i + 1) % sides;
            tris.Add(a); tris.Add(b); tris.Add(tipIndex);
        }

        // Tail cap.
        int tailCenter = verts.Count;
        verts.Add(new Vector3(0f, 0f, tailZ));
        for (int i = 0; i < sides; i++)
        {
            int a = tailStart + i;
            int b = tailStart + (i + 1) % sides;
            tris.Add(b); tris.Add(a); tris.Add(tailCenter);
        }

        return Finalize(verts, tris, "Javelin");
    }

    /// <summary>
    /// Hammer — a composite mesh with a solid spherical head, a high-tensile steel wire cable along local -Z,
    /// and a rigid triangular grip handle at the end. WA spec: Men 7.26kg, Women 4.0kg, wire length ~1.175m to 1.215m.
    /// </summary>
    public static Mesh BuildHammer(float headRadius = 0.06f, float wireLength = 1.18f, float handleWidth = 0.11f, int segments = 14)
    {
        var verts = new List<Vector3>();
        var tris = new List<int>();

        // 1. Spherical metal head centered at (0, 0, 0)
        int rings = segments;
        int sectors = segments;
        int headVertStart = verts.Count;
        for (int r = 0; r <= rings; r++)
        {
            float v = (float)r / rings;
            float phi = v * Mathf.PI;
            float y = Mathf.Cos(phi);
            float ringR = Mathf.Sin(phi);
            for (int s = 0; s <= sectors; s++)
            {
                float u = (float)s / sectors;
                float theta = u * Mathf.PI * 2f;
                float x = ringR * Mathf.Cos(theta);
                float z = ringR * Mathf.Sin(theta);
                verts.Add(new Vector3(x * headRadius, y * headRadius, z * headRadius));
            }
        }
        int cols = sectors + 1;
        for (int r = 0; r < rings; r++)
        {
            for (int s = 0; s < sectors; s++)
            {
                int curr = headVertStart + r * cols + s;
                int next = curr + cols;
                tris.Add(curr); tris.Add(next); tris.Add(curr + 1);
                tris.Add(curr + 1); tris.Add(next); tris.Add(next + 1);
            }
        }

        // 2. Steel wire cable extending along -Z from head to handle
        float wireRadius = 0.003f;
        int wireStartRing = AddRing(verts, -headRadius, wireRadius, 6, Axis.Z);
        int wireEndRing = AddRing(verts, -(headRadius + wireLength), wireRadius, 6, Axis.Z);
        BridgeRings(tris, wireStartRing, wireEndRing, 6);

        // 3. Triangular grip handle at the end
        float handleZ = -(headRadius + wireLength);
        float hHalf = handleWidth * 0.5f;
        float hThick = 0.008f;
        int hStart = verts.Count;
        verts.Add(new Vector3(-hHalf, -hThick, handleZ - 0.04f));
        verts.Add(new Vector3(hHalf, -hThick, handleZ - 0.04f));
        verts.Add(new Vector3(hHalf, hThick, handleZ - 0.04f));
        verts.Add(new Vector3(-hHalf, hThick, handleZ - 0.04f));
        verts.Add(new Vector3(0f, 0f, handleZ));

        tris.Add(hStart); tris.Add(hStart + 1); tris.Add(hStart + 4);
        tris.Add(hStart + 1); tris.Add(hStart + 2); tris.Add(hStart + 4);
        tris.Add(hStart + 2); tris.Add(hStart + 3); tris.Add(hStart + 4);
        tris.Add(hStart + 3); tris.Add(hStart); tris.Add(hStart + 4);

        return Finalize(verts, tris, "Hammer");
    }

    // ── Primitive builders ──────────────────────────────────────────────────────────────────

    private enum Axis { X, Y, Z }

    private static Mesh BuildUvSphere(float radius, float axisRadius, int segments, string name)
    {
        segments = Mathf.Max(4, segments);
        int rings = segments;
        int sectors = segments;
        var verts = new List<Vector3>();
        var tris = new List<int>();

        for (int r = 0; r <= rings; r++)
        {
            float v = (float)r / rings;
            float phi = v * Mathf.PI;             // 0..PI
            float y = Mathf.Cos(phi);
            float ringRadius = Mathf.Sin(phi);
            for (int s = 0; s <= sectors; s++)
            {
                float u = (float)s / sectors;
                float theta = u * Mathf.PI * 2f;
                float x = ringRadius * Mathf.Cos(theta);
                float z = ringRadius * Mathf.Sin(theta);
                verts.Add(new Vector3(x * radius, y * axisRadius, z * radius));
            }
        }

        int cols = sectors + 1;
        for (int r = 0; r < rings; r++)
        {
            for (int s = 0; s < sectors; s++)
            {
                int a = r * cols + s;
                int b = a + cols;
                tris.Add(a); tris.Add(b); tris.Add(a + 1);
                tris.Add(a + 1); tris.Add(b); tris.Add(b + 1);
            }
        }

        return Finalize(verts, tris, name);
    }

    private static Mesh BuildCylinder(float length, float radius, int sides, Axis axis, string name)
    {
        sides = Mathf.Max(3, sides);
        var verts = new List<Vector3>();
        var tris = new List<int>();

        int start0 = AddRing(verts, -length * 0.5f, radius, sides, axis);
        int start1 = AddRing(verts, length * 0.5f, radius, sides, axis);
        BridgeRings(tris, start0, start1, sides);

        // End caps.
        int c0 = verts.Count; verts.Add(AxisPoint(axis, -length * 0.5f, Vector2.zero));
        for (int i = 0; i < sides; i++) { tris.Add(start0 + (i + 1) % sides); tris.Add(start0 + i); tris.Add(c0); }
        int c1 = verts.Count; verts.Add(AxisPoint(axis, length * 0.5f, Vector2.zero));
        for (int i = 0; i < sides; i++) { tris.Add(start1 + i); tris.Add(start1 + (i + 1) % sides); tris.Add(c1); }

        return Finalize(verts, tris, name);
    }

    private static int AddRing(List<Vector3> verts, float along, float radius, int sides, Axis axis)
    {
        int start = verts.Count;
        for (int i = 0; i < sides; i++)
        {
            float t = (float)i / sides * Mathf.PI * 2f;
            verts.Add(AxisPoint(axis, along, new Vector2(Mathf.Cos(t) * radius, Mathf.Sin(t) * radius)));
        }
        return start;
    }

    private static Vector3 AxisPoint(Axis axis, float along, Vector2 ring) => axis switch
    {
        Axis.X => new Vector3(along, ring.x, ring.y),
        Axis.Y => new Vector3(ring.x, along, ring.y),
        _      => new Vector3(ring.x, ring.y, along),
    };

    private static void BridgeRings(List<int> tris, int startA, int startB, int sides)
    {
        for (int i = 0; i < sides; i++)
        {
            int a0 = startA + i;
            int a1 = startA + (i + 1) % sides;
            int b0 = startB + i;
            int b1 = startB + (i + 1) % sides;
            tris.Add(a0); tris.Add(b0); tris.Add(a1);
            tris.Add(a1); tris.Add(b0); tris.Add(b1);
        }
    }

    private static Mesh Finalize(List<Vector3> verts, List<int> tris, string name)
    {
        var mesh = new Mesh { name = name };
        if (verts.Count > 65535)
        {
            mesh.indexFormat = UnityEngine.Rendering.IndexFormat.UInt32;
        }
        mesh.SetVertices(verts);
        mesh.SetTriangles(tris, 0);
        mesh.RecalculateNormals();
        mesh.RecalculateBounds();
        return mesh;
    }
}
