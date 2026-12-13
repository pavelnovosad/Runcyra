using UnityEngine;

namespace RunCyra.Track
{
    /// <summary>
    /// The field-event facilities that live inside the track: the jump runways and
    /// pits, the throwing circles and their sectors, the vault box, the water
    /// jump. All at World Athletics dimensions.
    ///
    /// An athletics infield is not an empty lawn. Without a long jump pit, a vault
    /// runway and a shot circle it reads as a football pitch with a track drawn
    /// round it, which is what this stadium's infield was.
    ///
    /// Layout follows normal practice: the jump runways run alongside the
    /// straights so their approach is parallel to the sprint lanes, and the
    /// throwing circles sit on the two D areas at the ends, firing their sectors
    /// across the middle of the field where nothing else stands.
    /// </summary>
    public static class StadiumFieldEventBuilder
    {
        private const float SurfaceY = 0.070f;   // just under the tartan's 0.072
        private const float PaintY   = 0.074f;

        // ── World Athletics dimensions ───────────────────────────────────────
        /// <summary>Jump runways are at least 40 m long and 1.22 m wide.</summary>
        private const float RunwayLength = 40f;
        private const float RunwayWidth  = 1.22f;
        /// <summary>The take-off board is 1.22 m × 0.20 m.</summary>
        private const float BoardLength  = 1.22f;
        private const float BoardDepth   = 0.20f;
        /// <summary>Landing pits are 2.75 m to 3 m wide and at least 9 m long.</summary>
        private const float PitLength    = 9f;
        private const float PitWidth     = 2.75f;
        /// <summary>Long jump take-off is 1-3 m from the near end of the pit.</summary>
        private const float LongJumpBoardToPit = 1.5f;
        /// <summary>Triple jump take-off is 13 m out for men, 11 m for women.</summary>
        private const float TripleJumpBoardToPit = 13f;

        /// <summary>Shot put circle: 2.135 m diameter.</summary>
        private const float ShotCircleRadius = 1.0675f;
        /// <summary>Discus and hammer circle: 2.50 m diameter.</summary>
        private const float DiscusCircleRadius = 1.25f;
        /// <summary>Throwing sector for shot, discus and hammer.</summary>
        private const float ThrowSectorDegrees = 34.92f;
        /// <summary>Javelin sector, struck from the centre of the 8 m arc.</summary>
        private const float JavelinSectorDegrees = 28.65f;
        private const float JavelinArcRadius = 8f;

        /// <summary>Pole vault landing area: 6 m × 6 m minimum.</summary>
        private const float VaultPitSize = 6f;
        /// <summary>High jump landing area: 6 m × 4 m minimum, uprights 4 m apart.</summary>
        private const float HighJumpMatWidth = 6f;
        private const float HighJumpMatDepth = 4f;
        private const float HighJumpUprightGap = 4f;

        /// <summary>Steeplechase water jump: 3.66 m square of water.</summary>
        private const float WaterJumpSize = 3.66f;

        public static GameObject Build(Transform parent, TrackMaterialSet mats)
        {
            var root = new GameObject("FieldEvents");
            root.transform.SetParent(parent, false);

            var paint = new TrackPaintBatch(PaintY);
            var centre = Centre();

            // Jump runways down each side of the infield, pointing at the ends, so
            // an approach run is parallel to the home straight.
            BuildJumpRunway(root.transform, mats, paint, "LongJump",
                            centre + new Vector3(-24f, 0f, 0f), +1f, LongJumpBoardToPit);
            BuildJumpRunway(root.transform, mats, paint, "TripleJump",
                            centre + new Vector3(24f, 0f, 0f), -1f, TripleJumpBoardToPit);

            BuildPoleVault(root.transform, mats, paint, centre + new Vector3(-12f, 0f, 0f));
            BuildHighJump(root.transform, mats, paint, centre + new Vector3(14f, 0f, 46f));

            // Throwing circles on the two D areas, firing across the field.
            BuildThrowingCircle(root.transform, mats, paint, "ShotPut",
                                centre + new Vector3(-14f, 0f, -46f), 0f,
                                ShotCircleRadius, ThrowSectorDegrees, 24f, cage: false);
            BuildThrowingCircle(root.transform, mats, paint, "DiscusHammer",
                                centre + new Vector3(14f, 0f, -46f), 0f,
                                DiscusCircleRadius, ThrowSectorDegrees, 30f, cage: true);
            // The javelin arc sits far enough up the field that its 36 m run-up
            // still lands inside the kerb — at z = −52 the runway ran out through
            // the bend and across the running lanes.
            BuildJavelin(root.transform, mats, paint, centre + new Vector3(0f, 0f, -34f));

            // The water jump belongs against the inside of the second bend, where
            // a steeplechase track detours to reach it — not out in the middle of
            // the pitch.
            BuildWaterJump(root.transform, mats, paint, centre + new Vector3(0f, 0f, 72f));

            var go = new GameObject("FieldEventMarkings");
            go.transform.SetParent(root.transform, false);
            go.AddComponent<MeshFilter>().sharedMesh = paint.ToMesh("FieldEventMarkings");
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = mats.White;
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;

            return root;
        }

        private static Vector3 Centre()
            => new Vector3(TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ);

        // ── Jumps ────────────────────────────────────────────────────────────

        /// <summary>
        /// A jump runway with its take-off board and sand pit.
        /// <paramref name="direction"/> is the way the athlete runs along Z.
        /// </summary>
        private static void BuildJumpRunway(Transform root, TrackMaterialSet mats,
                                            TrackPaintBatch paint, string name,
                                            Vector3 pitNearEnd, float direction,
                                            float boardToPit)
        {
            var fwd = new Vector3(0f, 0f, direction);

            // Sand pit, starting at the near end and running away from the runway.
            var pitCentre = pitNearEnd + fwd * (PitLength * 0.5f);
            Spawn(root, name + "_Pit", Quad(PitWidth, PitLength), mats.Sand,
                  pitCentre + Vector3.up * (SurfaceY - 0.02f));

            // Take-off board, set back from the pit by the event's distance.
            var board = pitNearEnd - fwd * boardToPit;
            paint.AddQuad(board, fwd, BoardLength, BoardDepth);

            // Runway, running back from the board.
            var runwayCentre = board - fwd * (RunwayLength * 0.5f);
            Spawn(root, name + "_Runway", Quad(RunwayWidth, RunwayLength), mats.Tartan,
                  runwayCentre + Vector3.up * SurfaceY);

            // Runway edge lines: 50 mm, the full length.
            for (int side = -1; side <= 1; side += 2)
            {
                var offset = new Vector3(side * RunwayWidth * 0.5f, 0f, 0f);
                paint.AddQuad(runwayCentre + offset, fwd, TrackGeometry.LineWidth, RunwayLength);
            }
        }

        private static void BuildPoleVault(Transform root, TrackMaterialSet mats,
                                           TrackPaintBatch paint, Vector3 boxAt)
        {
            var fwd = Vector3.forward;

            var runwayCentre = boxAt - fwd * (RunwayLength * 0.5f);
            Spawn(root, "PoleVault_Runway", Quad(RunwayWidth, RunwayLength), mats.Tartan,
                  runwayCentre + Vector3.up * SurfaceY);
            paint.AddQuad(boxAt, fwd, BoardLength, BoardDepth);

            // Landing area beyond the box, and the two uprights beside it.
            Spawn(root, "PoleVault_Pit", Quad(VaultPitSize, VaultPitSize), mats.Blue,
                  boxAt + fwd * (VaultPitSize * 0.5f + 0.4f) + Vector3.up * (SurfaceY + 0.35f));
            for (int side = -1; side <= 1; side += 2)
            {
                SpawnBox(root, "PoleVault_Upright",
                         boxAt + new Vector3(side * 2.2f, 2.6f, 0.6f),
                         new Vector3(0.12f, 5.2f, 0.12f), mats.Metal);
            }
        }

        private static void BuildHighJump(Transform root, TrackMaterialSet mats,
                                          TrackPaintBatch paint, Vector3 matAt)
        {
            Spawn(root, "HighJump_Mat", Quad(HighJumpMatWidth, HighJumpMatDepth), mats.Blue,
                  matAt + Vector3.up * (SurfaceY + 0.35f));

            for (int side = -1; side <= 1; side += 2)
            {
                SpawnBox(root, "HighJump_Upright",
                         matAt + new Vector3(side * HighJumpUprightGap * 0.5f, 1.3f, -HighJumpMatDepth * 0.5f - 0.4f),
                         new Vector3(0.10f, 2.6f, 0.10f), mats.Metal);
            }
            // Crossbar between them.
            SpawnBox(root, "HighJump_Bar",
                     matAt + new Vector3(0f, 2.1f, -HighJumpMatDepth * 0.5f - 0.4f),
                     new Vector3(HighJumpUprightGap, 0.04f, 0.04f), mats.White);

            // The approach apron the curved run-up crosses. Kept to the size a
            // run-up actually uses: a 22 × 16 m slab of tartan dominates the
            // infield in every wide shot.
            Spawn(root, "HighJump_Apron", Quad(15f, 11f), mats.Tartan,
                  matAt + new Vector3(0f, SurfaceY - 0.002f, -6.5f));
        }

        // ── Throws ───────────────────────────────────────────────────────────

        /// <summary>
        /// A throwing circle with its sector lines fanning out at the certified
        /// angle, and optionally the safety cage a discus or hammer needs.
        /// </summary>
        private static void BuildThrowingCircle(Transform root, TrackMaterialSet mats,
                                                TrackPaintBatch paint, string name,
                                                Vector3 circleAt, float headingDegrees,
                                                float circleRadius, float sectorDegrees,
                                                float sectorLength, bool cage)
        {
            var fwd = Quaternion.Euler(0f, headingDegrees, 0f) * Vector3.forward;

            // The concrete circle and its painted rim.
            Spawn(root, name + "_Circle", Disc(circleRadius, 32), mats.Concrete,
                  circleAt + Vector3.up * SurfaceY);
            Ring(paint, circleAt, circleRadius, TrackGeometry.LineWidth, 32);

            // Sector lines, struck from the centre of the circle.
            float half = sectorDegrees * 0.5f;
            for (int side = -1; side <= 1; side += 2)
            {
                var dir = Quaternion.Euler(0f, headingDegrees + side * half, 0f) * Vector3.forward;
                paint.AddQuad(circleAt + dir * (sectorLength * 0.5f), dir,
                              TrackGeometry.LineWidth, sectorLength);
            }

            if (!cage) return;

            // A C-shaped cage of uprights behind and around the circle.
            for (int i = 0; i <= 8; i++)
            {
                float a = Mathf.Lerp(110f, 250f, i / 8f);
                var dir = Quaternion.Euler(0f, headingDegrees + a, 0f) * Vector3.forward;
                SpawnBox(root, name + "_CagePost", circleAt + dir * 3.4f + Vector3.up * 3.5f,
                         new Vector3(0.10f, 7f, 0.10f), mats.Metal);
            }
        }

        private static void BuildJavelin(Transform root, TrackMaterialSet mats,
                                         TrackPaintBatch paint, Vector3 arcAt)
        {
            var fwd = Vector3.forward;

            // Runway: 4 m wide, running back from the throwing arc.
            var runwayCentre = arcAt - fwd * 18f;
            Spawn(root, "Javelin_Runway", Quad(4f, 36f), mats.Tartan,
                  runwayCentre + Vector3.up * SurfaceY);
            for (int side = -1; side <= 1; side += 2)
            {
                paint.AddQuad(runwayCentre + new Vector3(side * 2f, 0f, 0f), fwd,
                              TrackGeometry.LineWidth, 36f);
            }

            // The 8 m arc the throw is measured from, struck about a centre 8 m
            // back down the runway.
            var arcCentre = arcAt - fwd * JavelinArcRadius;
            for (int i = 0; i <= 24; i++)
            {
                float a = Mathf.Lerp(-40f, 40f, i / 24f);
                var dir = Quaternion.Euler(0f, a, 0f) * fwd;
                paint.AddQuad(arcCentre + dir * JavelinArcRadius, dir,
                              0.30f, TrackGeometry.LineWidth * 1.5f);
            }

            // Sector lines from the arc's centre.
            float half = JavelinSectorDegrees * 0.5f;
            for (int side = -1; side <= 1; side += 2)
            {
                var dir = Quaternion.Euler(0f, side * half, 0f) * fwd;
                paint.AddQuad(arcCentre + dir * 26f, dir, TrackGeometry.LineWidth, 52f);
            }
        }

        // ── Steeplechase ─────────────────────────────────────────────────────

        private static void BuildWaterJump(Transform root, TrackMaterialSet mats,
                                           TrackPaintBatch paint, Vector3 at)
        {
            // The water slopes from the barrier down to track level over 3.66 m.
            Spawn(root, "WaterJump_Water", Quad(WaterJumpSize, WaterJumpSize), mats.Blue,
                  at + Vector3.up * (SurfaceY - 0.06f));
            SpawnBox(root, "WaterJump_Barrier", at + new Vector3(0f, 0.46f, -WaterJumpSize * 0.5f),
                     new Vector3(WaterJumpSize, 0.91f, 0.13f), mats.White);
        }

        // ── Mesh helpers ─────────────────────────────────────────────────────

        private static Mesh Quad(float width, float length) => OvalMeshFactory.BuildQuad(width, length);

        /// <summary>A flat disc, for throwing circles.</summary>
        private static Mesh Disc(float radius, int segments)
        {
            var vertices = new Vector3[segments + 2];
            var normals = new Vector3[segments + 2];
            var uvs = new Vector2[segments + 2];
            vertices[0] = Vector3.zero;
            normals[0] = Vector3.up;
            uvs[0] = new Vector2(0.5f, 0.5f);
            for (int i = 0; i <= segments; i++)
            {
                float a = Mathf.PI * 2f * i / segments;
                vertices[i + 1] = new Vector3(Mathf.Cos(a) * radius, 0f, Mathf.Sin(a) * radius);
                normals[i + 1] = Vector3.up;
                uvs[i + 1] = new Vector2(Mathf.Cos(a) * 0.5f + 0.5f, Mathf.Sin(a) * 0.5f + 0.5f);
            }
            var tris = new System.Collections.Generic.List<int>(segments * 3);
            for (int i = 0; i < segments; i++)
            {
                tris.Add(0); tris.Add(i + 2); tris.Add(i + 1);
            }
            var mesh = new Mesh { name = "ThrowCircle" };
            mesh.vertices = vertices;
            mesh.normals = normals;
            mesh.uv = uvs;
            mesh.triangles = tris.ToArray();
            mesh.RecalculateBounds();
            return mesh;
        }

        /// <summary>Paints a circular line — a throwing circle's rim.</summary>
        private static void Ring(TrackPaintBatch paint, Vector3 centre, float radius,
                                 float width, int segments)
        {
            float step = Mathf.PI * 2f * radius / segments;
            for (int i = 0; i < segments; i++)
            {
                float a = Mathf.PI * 2f * i / segments;
                var dir = new Vector3(Mathf.Cos(a), 0f, Mathf.Sin(a));
                var tangent = new Vector3(-Mathf.Sin(a), 0f, Mathf.Cos(a));
                paint.AddQuad(centre + dir * radius, tangent, width, step * 1.1f);
            }
        }

        private static void Spawn(Transform parent, string name, Mesh mesh,
                                  Material material, Vector3 position)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            go.transform.localPosition = position;
            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = material;
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            mr.receiveShadows = true;
        }

        private static void SpawnBox(Transform parent, string name, Vector3 position,
                                     Vector3 size, Material material)
        {
            var go = GameObject.CreatePrimitive(PrimitiveType.Cube);
            go.name = name;
            go.transform.SetParent(parent, false);
            go.transform.localPosition = position;
            go.transform.localScale = size;
            go.GetComponent<MeshRenderer>().sharedMaterial = material;
            var collider = go.GetComponent<Collider>();
            if (collider != null)
            {
                if (Application.isPlaying) Object.Destroy(collider);
                else Object.DestroyImmediate(collider);
            }
        }
    }
}
