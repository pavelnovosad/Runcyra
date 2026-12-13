using System.Collections.Generic;
using NUnit.Framework;
using UnityEngine;
using RunCyra.Athlete;

/// <summary>
/// Machine verification of what a human reviewer would eyeball in the editor:
/// anatomical proportions, left/right symmetry, ground contact and rendering
/// integrity (valid meshes, materials and shaders on every part).
/// </summary>
public class AthleteRigProportionTests
{
    private Transform _runner;
    private AthleteProceduralAnimation _anim;

    [SetUp]
    public void SetUp()
    {
        // Build a bare rig: the wardrobe selection is static, so without this
        // a fixture inherits whatever kit an earlier test chose.
        AthleteRigBuilder.ResetAppearanceState();
        _runner = new GameObject("ProportionRunner").transform;
        _anim = AthleteRigBuilder.Build(_runner);
    }

    [TearDown]
    public void TearDown()
    {
        if (_runner != null)
        {
            Object.DestroyImmediate(_runner.gameObject);
        }
    }

    private Bounds ComputeBodyBounds()
    {
        var renderers = _runner.GetComponentsInChildren<Renderer>(true);
        var bounds = renderers[0].bounds;
        foreach (var r in renderers)
        {
            bounds.Encapsulate(r.bounds);
        }
        return bounds;
    }

    [Test]
    public void LimbChains_AreLeftRightSymmetric()
    {
        float legL = Vector3.Distance(_anim.thighL.position, _anim.shinL.position)
                   + Vector3.Distance(_anim.shinL.position, _anim.footL.position);
        float legR = Vector3.Distance(_anim.thighR.position, _anim.shinR.position)
                   + Vector3.Distance(_anim.shinR.position, _anim.footR.position);
        Assert.AreEqual(legL, legR, 1e-4f, "leg chains must match");

        float armL = Vector3.Distance(_anim.upperArmL.position, _anim.foreArmL.position)
                   + Vector3.Distance(_anim.foreArmL.position, _anim.handL.position);
        float armR = Vector3.Distance(_anim.upperArmR.position, _anim.foreArmR.position)
                   + Vector3.Distance(_anim.foreArmR.position, _anim.handR.position);
        Assert.AreEqual(armL, armR, 1e-4f, "arm chains must match");
    }

    [Test]
    public void Proportions_AreHuman()
    {
        var bounds = ComputeBodyBounds();
        float height = bounds.size.y;
        // Real-world stature: an elite sprinter stands 1.7–1.95 m.
        Assert.That(height, Is.InRange(1.70f, 1.95f), "athlete must be real-human sized");

        // Legs roughly half of standing height (human: 0.45–0.55).
        float legLength = _anim.thighL.position.y - (bounds.min.y);
        Assert.That(legLength / height, Is.InRange(0.42f, 0.58f), "leg-to-height ratio");

        // Head ≈ 1/7 of height (stylized tolerance 1/9 … 1/5).
        var headRenderer = AthleteRigBuilder.FindDeep(_runner, "Head").GetComponent<Renderer>();
        float headHeight = headRenderer.bounds.size.y;
        Assert.That(headHeight / height, Is.InRange(0.11f, 0.20f), "head-to-height ratio");

        // Knee sits between hip and ankle, closer to the middle.
        float hipY = _anim.thighL.position.y;
        float kneeY = _anim.shinL.position.y;
        float ankleY = _anim.footL.position.y;
        Assert.Greater(hipY, kneeY, "hip above knee");
        Assert.Greater(kneeY, ankleY, "knee above ankle");
        float kneeRatio = (hipY - kneeY) / (hipY - ankleY);
        Assert.That(kneeRatio, Is.InRange(0.40f, 0.60f), "knee splits the leg near the middle");

        // Elbow splits the arm near the middle too.
        float shoulderY = _anim.upperArmL.position.y;
        float elbowY = _anim.foreArmL.position.y;
        float wristY = _anim.handL.position.y;
        float elbowRatio = (shoulderY - elbowY) / (shoulderY - wristY);
        Assert.That(elbowRatio, Is.InRange(0.40f, 0.60f), "elbow splits the arm near the middle");
    }

    [Test]
    public void RestPose_TouchesTheGroundExactly()
    {
        var bounds = ComputeBodyBounds();

        // The legacy ground line sits ≈ 0.42–0.47 below the runner root; the rig
        // must neither float above it nor punch through it.
        Assert.That(bounds.min.y, Is.InRange(-0.50f, -0.38f),
            "lowest point of the body (shoe soles) sits on the legacy ground line");

        // Soles are the lowest body parts — nothing hangs below the shoes.
        var shoe = AthleteRigBuilder.FindDeep(_runner, "LeftSpikePlate").GetComponent<Renderer>();
        Assert.LessOrEqual(bounds.min.y, shoe.bounds.min.y + 0.03f,
            "spike plates define the contact point");
    }

    [Test]
    public void Face_IsSymmetricAndOrdered()
    {
        var eyeL = AthleteRigBuilder.FindDeep(_runner, "LeftEye");
        var eyeR = AthleteRigBuilder.FindDeep(_runner, "RightEye");
        var mouth = AthleteRigBuilder.FindDeep(_runner, "Mouth");
        var nose = AthleteRigBuilder.FindDeep(_runner, "NoseRidge");

        Assert.AreEqual(eyeL.position.x, -eyeR.position.x, 1e-3f, "eyes mirrored across the midline");
        Assert.AreEqual(eyeL.position.y, eyeR.position.y, 1e-3f, "eyes level");
        Assert.Less(nose.position.y, eyeL.position.y, "nose below the eyes");
        Assert.Less(mouth.position.y, nose.position.y, "mouth below the nose");
        Assert.AreEqual(0f, mouth.position.x, 1e-3f, "mouth centred");
    }

    [Test]
    public void Rendering_EveryPartHasValidMeshMaterialAndShader()
    {
        var renderers = _runner.GetComponentsInChildren<Renderer>(true);
        Assert.Greater(renderers.Length, 40, "full body part count");

        foreach (var r in renderers)
        {
            Assert.IsNotNull(r.sharedMaterial, $"{r.name}: material missing");
            Assert.IsNotNull(r.sharedMaterial.shader, $"{r.name}: shader missing");
            StringAssert.DoesNotContain("InternalError", r.sharedMaterial.shader.name,
                $"{r.name}: shader failed to compile (magenta)");

            // Skinned parts carry their mesh on the renderer, rigid parts on a MeshFilter.
            Mesh mesh = null;
            if (r is SkinnedMeshRenderer skinned)
            {
                mesh = skinned.sharedMesh;
            }
            else
            {
                var filter = r.GetComponent<MeshFilter>();
                Assert.IsNotNull(filter, $"{r.name}: mesh filter missing");
                mesh = filter.sharedMesh;
            }
            Assert.IsNotNull(mesh, $"{r.name}: mesh missing");
            Assert.Greater(mesh.vertexCount, 0, $"{r.name}: empty mesh");
        }
    }

    [Test]
    public void BodyVolume_HasNoStrayGeometryFarFromTheSkeleton()
    {
        // Everything must live within a tight standing-pose box around the body —
        // a part orphaned at the origin or flung out by a bad offset fails this.
        var bounds = ComputeBodyBounds();
        Assert.Less(bounds.size.x, 1.3f, "width stays within arm carriage");
        Assert.Less(bounds.size.z, 1.0f, "depth stays within stride stance");
        Assert.Less(bounds.size.y, 2.0f, "height stays within real stature");

        foreach (var r in _runner.GetComponentsInChildren<Renderer>(true))
        {
            Assert.Less(Vector3.Distance(r.bounds.center, bounds.center), 1.8f,
                $"{r.name}: part sits impossibly far from the body");
        }
    }
}
