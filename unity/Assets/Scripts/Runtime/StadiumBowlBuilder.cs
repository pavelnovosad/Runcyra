using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Track
{
    /// <summary>
    /// Builds the seating bowl as a continuous stepped ring following the oval,
    /// which is the shape a real stadium takes: the stands are the track offset
    /// outwards, so every seat looks at the same distance of track.
    ///
    /// The whole bowl is a handful of merged meshes rather than thousands of
    /// primitives — one for the terrace steps, one for the seat backs, one for
    /// the perimeter wall and one for the roof — so a 50 000-seat stand costs a
    /// few draw calls instead of a frame budget.
    /// </summary>
    public static class StadiumBowlBuilder
    {
        public static GameObject Build(Transform parent, StadiumBowlSpec spec, TrackMaterialSet mats)
        {
            var root = new GameObject("SeatingBowl");
            root.transform.SetParent(parent, false);
            root.transform.localPosition = new Vector3(
                TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ);

            BuildMoat(root.transform, spec, mats);
            BuildTerraces(root.transform, spec, mats);
            BuildSeatRows(root.transform, spec, mats);
            BuildPerimeter(root.transform, spec, mats);
            if (spec.HasRoof) BuildRoof(root.transform, spec, mats);

            return root;
        }

        /// <summary>
        /// The flat strip between the outer edge of the apron and the first row —
        /// where photographers kneel and officials wait — closed off by the wall
        /// the front row sits on top of.
        /// </summary>
        private static void BuildMoat(Transform root, StadiumBowlSpec spec, TrackMaterialSet mats)
        {
            float apronOuter = TrackGeometry.OuterEdgeRadius + 2f;
            if (spec.FirstRowRadius <= apronOuter) return;

            var floor = OvalMeshFactory.BuildRing(apronOuter, spec.FirstRowRadius, 0.06f);
            Spawn(root, "Moat", floor, mats.Concrete);

            var wall = OvalMeshFactory.BuildWall(spec.FirstRowRadius, 0.06f, spec.FirstRowHeight);
            Spawn(root, "MoatWall", wall, mats.Concrete);
        }

        /// <summary>
        /// Every row's tread and riser, merged into one mesh per deck. The steps
        /// overlap by a hair so no daylight shows between rows.
        /// </summary>
        private static void BuildTerraces(Transform root, StadiumBowlSpec spec, TrackMaterialSet mats)
        {
            var lower = BuildTerraceRange(spec, 0, spec.LowerRows);
            Spawn(root, "LowerDeckTerrace", lower, mats.Concrete);

            if (!spec.HasUpperTier) return;

            // The upper deck is carried on a wall above the lower deck's back row,
            // which is what gives a two-tier bowl its overhang.
            float carryRadius = spec.RowRadius(spec.LowerRows - 1) + spec.Tread;
            float carryBottom = spec.RowHeight(spec.LowerRows - 1) + spec.Riser;
            float carryTop = spec.RowHeight(spec.LowerRows);
            if (carryTop > carryBottom)
            {
                var riser = OvalMeshFactory.BuildWall(carryRadius, carryBottom, carryTop);
                Spawn(root, "UpperDeckFront", riser, mats.Concrete);

                var concourse = OvalMeshFactory.BuildRing(
                    carryRadius, spec.RowRadius(spec.LowerRows), carryBottom);
                Spawn(root, "Concourse", concourse, mats.Concrete);
            }

            var upper = BuildTerraceRange(spec, spec.LowerRows, spec.TotalRows);
            Spawn(root, "UpperDeckTerrace", upper, mats.Concrete);
        }

        private static Mesh BuildTerraceRange(StadiumBowlSpec spec, int fromRow, int toRow)
        {
            var combine = new List<CombineInstance>();
            for (int row = fromRow; row < toRow; row++)
            {
                float radius = spec.RowRadius(row);
                float height = spec.RowHeight(row);
                float tread = row < spec.LowerRows ? spec.Tread : spec.UpperTread;
                float riser = row < spec.LowerRows ? spec.Riser : spec.UpperRiser;

                // Tread: the flat the seats bolt to.
                combine.Add(new CombineInstance
                {
                    mesh = OvalMeshFactory.BuildRing(radius, radius + tread + 0.01f, height),
                    transform = Matrix4x4.identity,
                });
                // Riser: the vertical face up to the next row.
                combine.Add(new CombineInstance
                {
                    mesh = OvalMeshFactory.BuildWall(radius + tread, height, height + riser + 0.01f),
                    transform = Matrix4x4.identity,
                });
            }
            return Merge("Terrace", combine);
        }

        /// <summary>
        /// A low continuous bar on each tread standing in for the row of moulded
        /// seats. At the distance the bowl is ever seen from, a per-seat mesh buys
        /// nothing but draw calls — the crowd cards in front of them carry the
        /// detail.
        /// </summary>
        /// <summary>
        /// Rows in which the accent colour is laid, counting from the front. Real
        /// stands are patterned — a couple of contrasting bands break up what would
        /// otherwise be a solid ribbon of plastic, and they give the eye something
        /// to judge the bowl's depth against.
        /// </summary>
        private static bool IsAccentRow(int row) => row == 3 || row == 4 || row == 14 || row == 25;

        private static void BuildSeatRows(Transform root, StadiumBowlSpec spec, TrackMaterialSet mats)
        {
            var main = new List<CombineInstance>();
            var accent = new List<CombineInstance>();

            for (int row = 0; row < spec.TotalRows; row++)
            {
                float radius = spec.RowRadius(row);
                float height = spec.RowHeight(row);
                float tread = row < spec.LowerRows ? spec.Tread : spec.UpperTread;
                // Seat backs sit at the rear of the tread, 0.42 m proud of it.
                float backRadius = radius + tread * 0.62f;
                var target = IsAccentRow(row) ? accent : main;

                target.Add(new CombineInstance
                {
                    mesh = OvalMeshFactory.BuildWall(backRadius, height + 0.02f, height + 0.44f),
                    transform = Matrix4x4.identity,
                });
                target.Add(new CombineInstance
                {
                    mesh = OvalMeshFactory.BuildRing(backRadius - 0.32f, backRadius, height + 0.44f),
                    transform = Matrix4x4.identity,
                });
            }

            Spawn(root, "SeatRows", Merge("SeatRows", main), mats.Blue);
            if (accent.Count > 0)
            {
                Spawn(root, "SeatRowsAccent", Merge("SeatRowsAccent", accent),
                      mats.SeatAccent ?? mats.White);
            }
        }

        /// <summary>The outer wall that closes the bowl off from the concourse.</summary>
        private static void BuildPerimeter(Transform root, StadiumBowlSpec spec, TrackMaterialSet mats)
        {
            var wall = OvalMeshFactory.BuildWall(spec.BackRadius, 0f, spec.TopHeight, facingOutward: true);
            Spawn(root, "BowlPerimeterWall", wall, mats.Concrete);
        }

        /// <summary>
        /// A canopy ring cantilevered back over the top rows, with the columns that
        /// carry it standing behind the last row of seats.
        /// </summary>
        private static void BuildRoof(Transform root, StadiumBowlSpec spec, TrackMaterialSet mats)
        {
            float outer = spec.BackRadius + 2f;
            float inner = Mathf.Max(spec.FirstRowRadius + 2f, outer - spec.RoofOverhang);
            float y = spec.TopHeight + spec.RoofClearance;

            var canopy = OvalMeshFactory.BuildRing(inner, outer, y);
            Spawn(root, "RoofCanopy", canopy, mats.White);

            // Fascia: the visible front edge of the canopy, and where a real
            // stadium hangs its ring of floodlights.
            var fascia = OvalMeshFactory.BuildWall(inner, y - 1.2f, y);
            Spawn(root, "RoofFascia", fascia, mats.Metal);

            // Columns behind the back row, spaced evenly by arc length.
            float loop = TrackGeometry.OffsetLoopLength(outer);
            int columns = Mathf.Max(12, Mathf.RoundToInt(loop / 18f));
            var combine = new List<CombineInstance>(columns);
            var column = BuildColumnMesh(0.35f, y);
            for (int i = 0; i < columns; i++)
            {
                TrackGeometry.SampleOffset(outer, loop * i / columns, out var p, out _);
                combine.Add(new CombineInstance
                {
                    mesh = column,
                    transform = Matrix4x4.Translate(new Vector3(
                        p.x - TrackGeometry.WorldOriginX, 0f, p.z - TrackGeometry.WorldOriginZ)),
                });
            }
            Spawn(root, "RoofColumns", Merge("RoofColumns", combine), mats.Metal);
        }

        private static Mesh BuildColumnMesh(float width, float height)
        {
            var primitive = GameObject.CreatePrimitive(PrimitiveType.Cube);
            var mesh = Object.Instantiate(primitive.GetComponent<MeshFilter>().sharedMesh);
            if (Application.isPlaying) Object.Destroy(primitive); else Object.DestroyImmediate(primitive);

            // Unity's cube is 1 m centred on the origin; stand it on the ground.
            var verts = mesh.vertices;
            for (int i = 0; i < verts.Length; i++)
            {
                verts[i] = new Vector3(
                    verts[i].x * width,
                    (verts[i].y + 0.5f) * height,
                    verts[i].z * width);
            }
            mesh.vertices = verts;
            mesh.RecalculateBounds();
            return mesh;
        }

        private static Mesh Merge(string name, List<CombineInstance> parts)
        {
            var mesh = new Mesh { name = name, indexFormat = UnityEngine.Rendering.IndexFormat.UInt32 };
            mesh.CombineMeshes(parts.ToArray(), true, true, false);
            mesh.RecalculateBounds();
            return mesh;
        }

        private static void Spawn(Transform parent, string name, Mesh mesh, Material material)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = material;
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.On;
            mr.receiveShadows = true;
        }
    }
}
