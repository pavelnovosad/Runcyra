using NUnit.Framework;
using UnityEngine;

/// <summary>
/// Tests for the procedural 3D implement meshes, the projectile flight math, and the throw
/// animator wiring.
/// </summary>
public class FieldImplement3DTests
{
    private static void AssertValidMesh(Mesh m, string label)
    {
        Assert.IsNotNull(m, $"{label}: mesh is null");
        Assert.Greater(m.vertexCount, 0, $"{label}: no vertices");
        var tris = m.triangles;
        Assert.Greater(tris.Length, 0, $"{label}: no triangles");
        Assert.AreEqual(0, tris.Length % 3, $"{label}: triangle list not a multiple of 3");
        for (int i = 0; i < tris.Length; i++)
        {
            Assert.GreaterOrEqual(tris[i], 0, $"{label}: negative index");
            Assert.Less(tris[i], m.vertexCount, $"{label}: index out of range (mesh would not render)");
        }
        Assert.Greater(m.bounds.size.magnitude, 0f, $"{label}: degenerate bounds");
    }

    [Test]
    public void AllImplementMeshes_AreValid()
    {
        AssertValidMesh(FieldImplementMeshFactory.BuildShot(), "Shot");
        AssertValidMesh(FieldImplementMeshFactory.BuildDiscus(), "Discus");
        AssertValidMesh(FieldImplementMeshFactory.BuildJavelin(), "Javelin");
        AssertValidMesh(FieldImplementMeshFactory.BuildCrossbar(), "Crossbar");
    }

    [Test]
    public void ImplementMeshes_HaveRoughlyExpectedDimensions()
    {
        // Javelin is long along Z; crossbar is long along X; shot is small and roughly cubic.
        var javelin = FieldImplementMeshFactory.BuildJavelin(2.6f, 0.012f);
        Assert.Greater(javelin.bounds.size.z, 2.0f);
        Assert.Less(javelin.bounds.size.x, 0.1f);

        var bar = FieldImplementMeshFactory.BuildCrossbar(4.0f, 0.015f);
        Assert.Greater(bar.bounds.size.x, 3.5f);

        var shot = FieldImplementMeshFactory.BuildShot(0.06f);
        Assert.That(shot.bounds.size.x, Is.EqualTo(0.12f).Within(0.01f));
    }

    [Test]
    public void Trajectory_StartsAtReleaseHeight_AndLandsAtTargetDistance()
    {
        float d = 20f, angle = 37f, h0 = 2f;
        var start = ProjectileTrajectory.PointAt01(d, angle, h0, 0f);
        var land = ProjectileTrajectory.PointAt01(d, angle, h0, 1f);

        Assert.AreEqual(0f, start.x, 0.001f);
        Assert.AreEqual(h0, start.y, 0.001f);
        Assert.That(land.x, Is.EqualTo(d).Within(0.1f));
        Assert.That(land.y, Is.EqualTo(0f).Within(0.2f));
    }

    [Test]
    public void Trajectory_ApexIsAboveReleaseAndLanding()
    {
        float apex = ProjectileTrajectory.ApexHeight(20f, 37f, 2f);
        Assert.Greater(apex, 2f);
        var land = ProjectileTrajectory.PointAt01(20f, 37f, 2f, 1f);
        Assert.Greater(apex, land.y);
    }

    [Test]
    public void Trajectory_LongerThrow_FliesLonger()
    {
        float shortT = ProjectileTrajectory.FlightTime(15f, 37f, 2f);
        float longT = ProjectileTrajectory.FlightTime(30f, 37f, 2f);
        Assert.Greater(shortT, 0f);
        Assert.Greater(longT, shortT);
    }

    [Test]
    public void Trajectory_HorizontalProgressIsMonotonic()
    {
        float prev = -1f;
        for (int i = 0; i <= 10; i++)
        {
            float x = ProjectileTrajectory.PointAt01(25f, 36f, 1.8f, i / 10f).x;
            Assert.Greater(x, prev);
            prev = x;
        }
    }

    [Test]
    public void ThrowAnimator_BuildsImplementMesh()
    {
        var go = new GameObject("throw");
        try
        {
            var anim = go.AddComponent<ThrowTrajectoryAnimator>();   // RequireComponent adds MeshFilter
            anim.implement = ThrowTrajectoryAnimator.Implement.Javelin;
            anim.BuildMesh();
            var mf = go.GetComponent<MeshFilter>();
            Assert.IsNotNull(mf.sharedMesh);
            Assert.Greater(mf.sharedMesh.vertexCount, 0);
        }
        finally
        {
            Object.DestroyImmediate(go);
        }
    }
}
