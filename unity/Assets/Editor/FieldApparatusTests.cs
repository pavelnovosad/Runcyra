using NUnit.Framework;
using UnityEngine;

/// <summary>Tests for the procedural field apparatus meshes, the High Jump assembler, and the
/// crossbar dislodge controller.</summary>
public class FieldApparatusTests
{
    private static void AssertValidMesh(Mesh m, string label)
    {
        Assert.IsNotNull(m, $"{label}: null");
        Assert.Greater(m.vertexCount, 0, $"{label}: no verts");
        var tris = m.triangles;
        Assert.Greater(tris.Length, 0, $"{label}: no tris");
        Assert.AreEqual(0, tris.Length % 3, $"{label}: tri count");
        for (int i = 0; i < tris.Length; i++)
        {
            Assert.Less(tris[i], m.vertexCount, $"{label}: index out of range");
            Assert.GreaterOrEqual(tris[i], 0);
        }
    }

    [Test]
    public void ApparatusMeshes_AreValid()
    {
        AssertValidMesh(ProceduralFieldApparatusBuilder.BuildBox(new Vector3(2f, 1f, 3f)), "Box");
        AssertValidMesh(ProceduralFieldApparatusBuilder.BuildRing(1.067f, 0.95f), "Ring");
        AssertValidMesh(ProceduralFieldApparatusBuilder.BuildPost(2.5f), "Post");
    }

    [Test]
    public void Box_MatchesRequestedDimensions()
    {
        var m = ProceduralFieldApparatusBuilder.BuildBox(new Vector3(2f, 1f, 3f));
        Assert.That(m.bounds.size.x, Is.EqualTo(2f).Within(0.001f));
        Assert.That(m.bounds.size.y, Is.EqualTo(1f).Within(0.001f));
        Assert.That(m.bounds.size.z, Is.EqualTo(3f).Within(0.001f));
    }

    [Test]
    public void Ring_ClampsInnerRadiusBelowOuter()
    {
        // Inner >= outer would be degenerate; the builder must clamp and still produce a valid mesh.
        var m = ProceduralFieldApparatusBuilder.BuildRing(1.0f, 5.0f);
        AssertValidMesh(m, "DegenerateRing");
    }

    [Test]
    public void AssembleHighJump_BuildsRigWithBarAtHeight()
    {
        var rig = ProceduralFieldApparatusBuilder.AssembleHighJump(2.10f, 4.0f);
        try
        {
            Assert.AreEqual(4, rig.transform.childCount, "Two standards, a crossbar and a mat");
            var crossbar = rig.transform.Find("Crossbar");
            Assert.IsNotNull(crossbar);
            Assert.That(crossbar.localPosition.y, Is.EqualTo(2.10f).Within(0.001f));
            Assert.IsNotNull(crossbar.GetComponent<MeshFilter>().sharedMesh);
        }
        finally
        {
            Object.DestroyImmediate(rig);
        }
    }

    [Test]
    public void AssemblePoleVault_BuildsFullRigWithTallBar()
    {
        var rig = ProceduralFieldApparatusBuilder.AssemblePoleVault(5.0f, 4.5f);
        try
        {
            Assert.AreEqual(5, rig.transform.childCount, "Two standards, crossbar, planting box and mat");
            var bar = rig.transform.Find("Crossbar");
            Assert.IsNotNull(bar);
            Assert.That(bar.localPosition.y, Is.EqualTo(5.0f).Within(0.001f));
            Assert.IsNotNull(rig.transform.Find("PlantingBox"));
        }
        finally
        {
            Object.DestroyImmediate(rig);
        }
    }

    [Test]
    public void AssembleTakeoffBoard_HasBoardAndFoulLine()
    {
        var board = ProceduralFieldApparatusBuilder.AssembleTakeoffBoard();
        try
        {
            Assert.AreEqual(2, board.transform.childCount);
            Assert.IsNotNull(board.transform.Find("Board"));
            Assert.IsNotNull(board.transform.Find("FoulLine"));
            AssertValidMesh(board.transform.Find("Board").GetComponent<MeshFilter>().sharedMesh, "Board");
        }
        finally
        {
            Object.DestroyImmediate(board);
        }
    }

    [Test]
    public void PlantingBox_IsValid()
    {
        AssertValidMesh(ProceduralFieldApparatusBuilder.BuildPlantingBox(), "PlantingBox");
    }

    [Test]
    public void CrossbarDislodge_TogglesStateAndResets()
    {
        var go = new GameObject("bar");
        try
        {
            var ctrl = go.AddComponent<CrossbarDislodgeController>();
            ctrl.CaptureRest();
            Assert.IsFalse(ctrl.IsDislodged);

            ctrl.Dislodge(1f);
            Assert.IsTrue(ctrl.IsDislodged, "Knocking the bar off must flag it dislodged");

            ctrl.ResetBar();
            Assert.IsFalse(ctrl.IsDislodged, "Resetting (raising the bar) clears the dislodged flag");
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }
}
