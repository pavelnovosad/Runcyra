using System.Linq;
using NUnit.Framework;
using RunCyra.Editor;

namespace RunCyra.Tests
{
    /// <summary>
    /// Which nodes of an imported FBX make up one prefab's LOD chain.
    ///
    /// This is the rule that decides whether a prefab gets built at all, and
    /// it has failed silently twice: once building nothing for every
    /// single-LOD proto (39 of 73 — an FBX holding one object imports with
    /// that object as the ROOT, so iterating children found none), and once,
    /// while fixing that, threatening to clone a multi-object FBX's root into
    /// itself because the root is named after the file, which is also the
    /// prefab name. Neither failure raises; the only symptom is a count.
    ///
    /// It runs outside the editor because it is pure string work — no
    /// AssetDatabase, no scene, no 3-hour import to find out.
    /// </summary>
    [TestFixture]
    public class CampusImporterNodePickingTests
    {
        [Test]
        public void MultiLodFbx_PicksTheLodsAndNotTheRoot()
        {
            // Blender writes the LODs as siblings; Unity adds a root named
            // after the file, which carries no mesh of its own.
            var names = new[] { "tree.001", "tree.001_LOD0", "tree.001_LOD1", "tree.001_LOD2" };
            var hasMesh = new[] { false, true, true, true };

            var picked = CampusPropImporter.PickNodes("tree.001", names, hasMesh);

            Assert.AreEqual(new[] { "tree.001_LOD0", "tree.001_LOD1", "tree.001_LOD2" },
                            picked, "the root must not join its own LOD chain");
        }

        [Test]
        public void SingleObjectFbx_PicksTheRootItself()
        {
            // The 39-of-73 case: one object in the file becomes the prefab
            // root, so there is no child to find.
            var picked = CampusPropImporter.PickNodes(
                "GW_FV2_Fern", new[] { "GW_FV2_Fern_LOD0" }, new[] { true });

            Assert.AreEqual(new[] { "GW_FV2_Fern_LOD0" }, picked);
        }

        [Test]
        public void BareNameWithMesh_IsAcceptedWhenNoLodNodesExist()
        {
            var picked = CampusPropImporter.PickNodes(
                "Kiosk", new[] { "Kiosk" }, new[] { true });

            Assert.AreEqual(new[] { "Kiosk" }, picked);
        }

        [Test]
        public void BareNameWithoutMesh_IsNotAPart()
        {
            // A container node named like the prefab contributes no geometry;
            // taking it would produce a prefab with an empty renderer.
            var picked = CampusPropImporter.PickNodes(
                "Empty", new[] { "Empty" }, new[] { false });

            Assert.IsEmpty(picked);
        }

        [Test]
        public void APrefabDoesNotStealANodeBelongingToALongerName()
        {
            // "Cube.0" must not swallow "Cube.007_LOD0". Names in this project
            // really do collide this way — the campus is full of Cube.NNN.
            var names = new[] { "Cube.0_LOD0", "Cube.007_LOD0", "Cube.007_LOD1" };
            var hasMesh = new[] { true, true, true };

            Assert.AreEqual(new[] { "Cube.0_LOD0" },
                            CampusPropImporter.PickNodes("Cube.0", names, hasMesh));
            Assert.AreEqual(new[] { "Cube.007_LOD0", "Cube.007_LOD1" },
                            CampusPropImporter.PickNodes("Cube.007", names, hasMesh));
        }

        [Test]
        public void LodsComeBackInAscendingLevelOrder()
        {
            // Deliberately shuffled and past LOD9: an ordinal sort would put
            // _LOD10 before _LOD2 and hand Unity a chain whose "cheapest"
            // level is the heaviest.
            var names = new[] { "t_LOD2", "t_LOD10", "t_LOD0", "t_LOD1" };
            var hasMesh = new[] { true, true, true, true };

            Assert.AreEqual(new[] { "t_LOD0", "t_LOD1", "t_LOD2", "t_LOD10" },
                            CampusPropImporter.PickNodes("t", names, hasMesh));
        }

        [Test]
        public void NothingMatches_YieldsNothingRatherThanGuessing()
        {
            var picked = CampusPropImporter.PickNodes(
                "Missing", new[] { "other_LOD0", "another" }, new[] { true, true });

            Assert.IsEmpty(picked, "a wrong guess ships the wrong geometry silently");
        }

        [Test]
        public void SingleMeshFallback_AppliesOnlyWhenExactlyOneNodeHasGeometry()
        {
            // Unity renames a node on import often enough to be worth a
            // fallback, but only when it cannot be ambiguous.
            Assert.AreEqual(new[] { "renamed_by_unity" },
                CampusPropImporter.PickNodes("Whatever",
                    new[] { "renamed_by_unity" }, new[] { true }));

            Assert.IsEmpty(CampusPropImporter.PickNodes("Whatever",
                new[] { "one", "two" }, new[] { true, true }),
                "two candidates is a guess, not a fallback");
        }
    }
}
