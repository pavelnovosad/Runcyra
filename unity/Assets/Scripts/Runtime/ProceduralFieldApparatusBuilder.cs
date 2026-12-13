using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Procedurally builds the static apparatus for the jumping/throwing sectors — landing mats,
/// throwing circles, uprights/standards — and assembles a complete High Jump rig (two standards,
/// a crossbar from <see cref="FieldImplementMeshFactory"/>, and a landing mat). Code-built geometry,
/// consistent with the rest of the project; no imported art needed.
/// </summary>
public static class ProceduralFieldApparatusBuilder
{
    /// <summary>Axis-aligned box mesh centred on the origin (used for mats and planting boxes).</summary>
    public static Mesh BuildBox(Vector3 size, string name = "Box")
    {
        Vector3 h = size * 0.5f;
        var verts = new Vector3[]
        {
            new(-h.x,-h.y,-h.z), new(h.x,-h.y,-h.z), new(h.x,h.y,-h.z), new(-h.x,h.y,-h.z), // back
            new(-h.x,-h.y, h.z), new(h.x,-h.y, h.z), new(h.x,h.y, h.z), new(-h.x,h.y, h.z), // front
        };
        var tris = new List<int>();
        void Quad(int a, int b, int c, int d) { tris.Add(a); tris.Add(b); tris.Add(c); tris.Add(a); tris.Add(c); tris.Add(d); }
        Quad(0, 1, 2, 3); // back
        Quad(5, 4, 7, 6); // front
        Quad(4, 0, 3, 7); // left
        Quad(1, 5, 6, 2); // right
        Quad(3, 2, 6, 7); // top
        Quad(4, 5, 1, 0); // bottom

        var mesh = new Mesh { name = name };
        mesh.SetVertices(new List<Vector3>(verts));
        mesh.SetTriangles(tris, 0);
        mesh.RecalculateNormals();
        mesh.RecalculateBounds();
        return mesh;
    }

    /// <summary>Flat annulus (throwing circle ring) on the XZ plane, centred on the origin.</summary>
    public static Mesh BuildRing(float outerRadius, float innerRadius, int segments = 48, string name = "ThrowingCircle")
    {
        segments = Mathf.Max(8, segments);
        innerRadius = Mathf.Clamp(innerRadius, 0f, outerRadius - 0.001f);
        var verts = new List<Vector3>();
        var tris = new List<int>();

        for (int i = 0; i <= segments; i++)
        {
            float t = (float)i / segments * Mathf.PI * 2f;
            float c = Mathf.Cos(t), s = Mathf.Sin(t);
            verts.Add(new Vector3(c * outerRadius, 0f, s * outerRadius));
            verts.Add(new Vector3(c * innerRadius, 0f, s * innerRadius));
        }
        for (int i = 0; i < segments; i++)
        {
            int o0 = i * 2, in0 = i * 2 + 1, o1 = i * 2 + 2, in1 = i * 2 + 3;
            tris.Add(o0); tris.Add(o1); tris.Add(in0);
            tris.Add(in0); tris.Add(o1); tris.Add(in1);
        }

        var mesh = new Mesh { name = name };
        mesh.SetVertices(verts);
        mesh.SetTriangles(tris, 0);
        mesh.RecalculateNormals();
        mesh.RecalculateBounds();
        return mesh;
    }

    /// <summary>Vertical upright/standard (a thin box post).</summary>
    public static Mesh BuildPost(float height, float thickness = 0.05f)
    {
        return BuildBox(new Vector3(thickness, height, thickness), "Standard");
    }

    /// <summary>
    /// Assembles a complete High Jump rig at <paramref name="barHeightMeters"/>: two standards
    /// <paramref name="barLength"/> apart, a crossbar resting between them, and a landing mat
    /// behind. Returns the root GameObject (caller positions/parents it).
    /// </summary>
    public static GameObject AssembleHighJump(float barHeightMeters = 2.0f, float barLength = 4.0f)
    {
        var root = new GameObject("HighJumpRig");
        float standardHeight = Mathf.Max(barHeightMeters + 0.5f, 2.6f);

        AddMeshChild(root, "Standard_L", BuildPost(standardHeight),
            new Vector3(-barLength * 0.5f, standardHeight * 0.5f, 0f));
        AddMeshChild(root, "Standard_R", BuildPost(standardHeight),
            new Vector3(barLength * 0.5f, standardHeight * 0.5f, 0f));

        AddMeshChild(root, "Crossbar", FieldImplementMeshFactory.BuildCrossbar(barLength, 0.015f),
            new Vector3(0f, barHeightMeters, 0f));

        AddMeshChild(root, "LandingMat", BuildBox(new Vector3(barLength + 1f, 0.7f, 2.5f)),
            new Vector3(0f, 0.35f, 1.6f));

        return root;
    }

    /// <summary>The pole-vault planting box — a shallow sunken trough the pole is planted into.</summary>
    public static Mesh BuildPlantingBox()
    {
        return BuildBox(new Vector3(0.6f, 0.2f, 1.0f), "PlantingBox");
    }

    /// <summary>Long Jump / Triple Jump takeoff board (with a thin foul-line strip on top).</summary>
    public static GameObject AssembleTakeoffBoard()
    {
        var root = new GameObject("TakeoffBoard");
        AddMeshChild(root, "Board", BuildBox(new Vector3(1.22f, 0.10f, 0.20f)), Vector3.zero);
        // Plasticine foul-line indicator strip at the front edge.
        AddMeshChild(root, "FoulLine", BuildBox(new Vector3(1.22f, 0.105f, 0.01f)), new Vector3(0f, 0.003f, 0.10f));
        return root;
    }

    /// <summary>
    /// Assembles a complete Pole Vault rig: two tall standards, a crossbar at
    /// <paramref name="barHeightMeters"/>, the planting box at ground level and a large landing mat.
    /// </summary>
    public static GameObject AssemblePoleVault(float barHeightMeters = 5.0f, float barLength = 4.5f)
    {
        var root = new GameObject("PoleVaultRig");
        float standardHeight = Mathf.Max(barHeightMeters + 0.6f, 6.2f);

        AddMeshChild(root, "Standard_L", BuildPost(standardHeight, 0.06f),
            new Vector3(-barLength * 0.5f, standardHeight * 0.5f, 0f));
        AddMeshChild(root, "Standard_R", BuildPost(standardHeight, 0.06f),
            new Vector3(barLength * 0.5f, standardHeight * 0.5f, 0f));

        AddMeshChild(root, "Crossbar", FieldImplementMeshFactory.BuildCrossbar(barLength, 0.015f),
            new Vector3(0f, barHeightMeters, 0f));

        AddMeshChild(root, "PlantingBox", BuildPlantingBox(), new Vector3(0f, -0.1f, -0.6f));

        AddMeshChild(root, "LandingMat", BuildBox(new Vector3(barLength + 1.5f, 0.8f, 5.0f)),
            new Vector3(0f, 0.4f, 1.8f));

        return root;
    }

    /// <summary>
    /// Assembles an official trackside Ultrasonic Wind Gauge Station with digital readout pylon,
    /// anemometer mast and sonic transducers according to World Athletics rules.
    /// </summary>
    public static GameObject AssembleWindGaugeStation(float measuredWindMps = 0f)
    {
        var root = new GameObject("WindGaugeStation");
        // Base tripod / pylon
        AddMeshChild(root, "TripodBase", BuildBox(new Vector3(0.5f, 0.08f, 0.5f)), new Vector3(0f, 0.04f, 0f));
        // Vertical mast to official 1.22m height
        AddMeshChild(root, "Mast", BuildPost(1.22f, 0.04f), new Vector3(0f, 0.61f, 0f));
        // Ultrasonic transducer head
        AddMeshChild(root, "AnemometerHead", BuildBox(new Vector3(0.25f, 0.12f, 0.25f)), new Vector3(0f, 1.22f, 0f));
        // Digital LED display screen facing the track
        AddMeshChild(root, "DigitalReadout", BuildBox(new Vector3(0.35f, 0.20f, 0.08f)), new Vector3(0f, 0.85f, 0.15f));
        return root;
    }

    /// <summary>
    /// Assembles an official World Athletics Hammer & Discus Throwing Safety Cage (protective
    /// netting structure with 34.92° sector opening, 2.50m concrete circle ring, and pivoting front gates).
    /// </summary>
    public static GameObject AssembleThrowingCage(float circleRadius = 1.25f)
    {
        var root = new GameObject("ThrowingCageRig");
        // Concrete throwing circle rim (2.50m diameter for Discus)
        AddMeshChild(root, "DiscusCircleRim", BuildRing(circleRadius + 0.05f, circleRadius), new Vector3(0f, 0.01f, 0f));
        // Rear protective cage posts (8.0m netting posts)
        float postHeight = 8.0f;
        AddMeshChild(root, "CagePost_RearL", BuildPost(postHeight, 0.08f), new Vector3(-2.8f, postHeight * 0.5f, -2.5f));
        AddMeshChild(root, "CagePost_RearR", BuildPost(postHeight, 0.08f), new Vector3(2.8f, postHeight * 0.5f, -2.5f));
        AddMeshChild(root, "CagePost_SideL", BuildPost(postHeight, 0.08f), new Vector3(-3.2f, postHeight * 0.5f, 0f));
        AddMeshChild(root, "CagePost_SideR", BuildPost(postHeight, 0.08f), new Vector3(3.2f, postHeight * 0.5f, 0f));
        // Pivoting front safety gate panels (3.2m width)
        AddMeshChild(root, "PivotGate_L", BuildBox(new Vector3(0.06f, postHeight, 3.2f)), new Vector3(-2.2f, postHeight * 0.5f, 2.0f));
        AddMeshChild(root, "PivotGate_R", BuildBox(new Vector3(0.06f, postHeight, 3.2f)), new Vector3(2.2f, postHeight * 0.5f, 2.0f));
        return root;
    }

    /// <summary>
    /// Assembles an official World Athletics Hammer Throw Safety Cage (heavy-duty 10m high protective
    /// netting structure, 2.135m concrete throwing circle, rear enclosure and movable front gates).
    /// </summary>
    public static GameObject AssembleHammerCage(float circleRadius = 1.0675f)
    {
        var root = new GameObject("HammerCageRig");
        // Concrete throwing circle rim (2.135m diameter for Hammer Throw)
        AddMeshChild(root, "HammerCircleRim", BuildRing(circleRadius + 0.05f, circleRadius), new Vector3(0f, 0.01f, 0f));
        // High 10.0m steel netting posts
        float postHeight = 10.0f;
        AddMeshChild(root, "HammerPost_RearL", BuildPost(postHeight, 0.09f), new Vector3(-2.6f, postHeight * 0.5f, -2.4f));
        AddMeshChild(root, "HammerPost_RearR", BuildPost(postHeight, 0.09f), new Vector3(2.6f, postHeight * 0.5f, -2.4f));
        AddMeshChild(root, "HammerPost_SideL", BuildPost(postHeight, 0.09f), new Vector3(-3.0f, postHeight * 0.5f, 0f));
        AddMeshChild(root, "HammerPost_SideR", BuildPost(postHeight, 0.09f), new Vector3(3.0f, postHeight * 0.5f, 0f));
        // Movable front safety gates (10m high, 2.0m panels)
        AddMeshChild(root, "HammerGate_L", BuildBox(new Vector3(0.06f, postHeight, 2.0f)), new Vector3(-2.0f, postHeight * 0.5f, 2.2f));
        AddMeshChild(root, "HammerGate_R", BuildBox(new Vector3(0.06f, postHeight, 2.0f)), new Vector3(2.0f, postHeight * 0.5f, 2.2f));
        return root;
    }

    private static void AddMeshChild(GameObject parent, string name, Mesh mesh, Vector3 localPos)
    {
        var child = new GameObject(name);
        child.transform.SetParent(parent.transform, false);
        child.transform.localPosition = localPos;
        child.AddComponent<MeshFilter>().sharedMesh = mesh;
        child.AddComponent<MeshRenderer>();
    }
}
