using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Track
{
    /// <summary>Materials the track builder paints with. Supplied by the caller
    /// so the track shares the scene's existing PBR set rather than inventing a
    /// second, subtly different palette.</summary>
    public sealed class TrackMaterialSet
    {
        public Material Tartan;      // the red synthetic running surface
        public Material Apron;       // the surround/run-off, a shade darker
        public Material White;       // all standard markings
        public Material Blue;        // 4×400 m exchange marks
        public Material Yellow;      // 4×100 m exchange marks
        public Material Green;       // 800 m break line
        public Material Grass;       // infield turf
        public Material MownGrass;   // the lighter band a roller leaves
        public Material Sand;        // jump pits
        public Material SeatAccent;  // the contrasting rows a stand is patterned with
        public Material Concrete;
        public Material Metal;
    }

    /// <summary>
    /// Builds the running surface of a certified 400 m track: the tartan oval,
    /// its kerb, all eight lanes, and the full set of painted markings a World
    /// Athletics facility carries — every start line at its real distance from
    /// the finish, hurdle marks at their real spacings, relay exchange zones,
    /// the break line and the lane numbers.
    ///
    /// The distances are the point of this class. A start line is not placed by
    /// eye; it is placed at exactly the race distance back from the finish along
    /// that lane's own measure line, which is what produces a correct stagger
    /// without ever computing one.
    /// </summary>
    public static class StadiumTrackBuilder
    {
        // The tartan's top face keeps the height the old straight-only surface had
        // (a 12 mm slab centred on y = 0.066), because the athlete rig's sole line
        // was calibrated against it. Paint sits a few millimetres proud so it
        // never z-fights, and the kerb stands 50 mm above the running surface.
        private const float SurfaceY = 0.072f;
        private const float PaintY   = 0.076f;
        private const float KerbTopY = 0.122f;

        /// <summary>Standard mark depths: lines are 50 mm, wider bars 80 mm.</summary>
        private const float LineDepth = TrackGeometry.LineWidth;

        public static GameObject Build(Transform parent, TrackMaterialSet mats)
        {
            var root = new GameObject("TrackSurface");
            root.transform.SetParent(parent, false);

            BuildRunningSurface(root.transform, mats);
            BuildKerb(root.transform, mats);
            BuildLaneLines(root.transform, mats);
            BuildMarkings(root.transform, mats);
            BuildInfield(root.transform, mats);

            return root;
        }

        // ── Surfaces ─────────────────────────────────────────────────────────

        private static void BuildRunningSurface(Transform root, TrackMaterialSet mats)
        {
            // The eight lanes: kerb radius out to the outside edge of lane 8.
            var track = OvalMeshFactory.BuildRing(
                TrackGeometry.KerbRadius, TrackGeometry.OuterEdgeRadius, SurfaceY);
            Spawn(root, "TartanOval", track, mats.Tartan, Offset());

            // The surround: a 2 m apron outside lane 8 carrying the drainage
            // channel, then the flat area photographers and officials stand on.
            var apron = OvalMeshFactory.BuildRing(
                TrackGeometry.OuterEdgeRadius, TrackGeometry.OuterEdgeRadius + 2.0f,
                SurfaceY - 0.005f);
            Spawn(root, "TrackApron", apron, mats.Apron, Offset());

            // The sprint straight extension. On a real track the home straight is
            // prolonged past the bend's tangent point so the 100 m and 110 m
            // hurdles can start on straight tartan; without it those races would
            // begin on the grass outside the bend.
            BuildSprintExtension(root, mats);
        }

        private static void BuildSprintExtension(Transform root, TrackMaterialSet mats)
        {
            float half = TrackGeometry.StraightLength * 0.5f;
            float extension = TrackGeometry.SprintStraightExtension;
            float innerX = TrackGeometry.KerbRadius;
            float outerX = TrackGeometry.OuterEdgeRadius;

            // Tartan pad behind the bend tangent, spanning all eight lanes.
            var pad = OvalMeshFactory.BuildQuad(outerX - innerX, extension);
            var padGo = Spawn(root, "SprintStraightExtension", pad, mats.Tartan,
                new Vector3((innerX + outerX) * 0.5f + TrackGeometry.WorldOriginX,
                            SurfaceY,
                            -half - extension * 0.5f + TrackGeometry.WorldOriginZ));
            padGo.transform.localRotation = Quaternion.identity;

            // Run-off past the finish line: sprinters need room to decelerate.
            var runOff = OvalMeshFactory.BuildQuad(outerX - innerX, TrackGeometry.FinishRunOff);
            Spawn(root, "FinishRunOff", runOff, mats.Tartan,
                new Vector3((innerX + outerX) * 0.5f + TrackGeometry.WorldOriginX,
                            SurfaceY,
                            half + TrackGeometry.FinishRunOff * 0.5f + TrackGeometry.WorldOriginZ));
        }

        private static void BuildKerb(Transform root, TrackMaterialSet mats)
        {
            // A standard kerb is a 50 mm × 50 mm white raised edge on the inside
            // of lane 1. It is what makes lane 1 measurable, and from trackside it
            // is the brightest line in the stadium.
            var top = OvalMeshFactory.BuildRing(
                TrackGeometry.KerbRadius - 0.05f, TrackGeometry.KerbRadius, KerbTopY);
            Spawn(root, "KerbTop", top, mats.White, Offset());

            // The kerb's outer face is the one runners see, so it faces the track;
            // its inner face is seen from the infield.
            var face = OvalMeshFactory.BuildWall(
                TrackGeometry.KerbRadius, SurfaceY, KerbTopY, facingOutward: true);
            Spawn(root, "KerbFace", face, mats.White, Offset());

            var inner = OvalMeshFactory.BuildWall(
                TrackGeometry.KerbRadius - 0.05f, SurfaceY, KerbTopY);
            Spawn(root, "KerbInnerFace", inner, mats.White, Offset());
        }

        private static void BuildLaneLines(Transform root, TrackMaterialSet mats)
        {
            // Eight 50 mm lines: one on the outside of each lane. Lane 1's inner
            // boundary is the kerb itself, so there is no ninth line.
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                float outerEdge = TrackGeometry.KerbRadius + lane * TrackGeometry.LaneWidth;
                var mesh = OvalMeshFactory.BuildRing(outerEdge - LineDepth, outerEdge, PaintY);
                Spawn(root, $"LaneLine_{lane}", mesh, mats.White, Offset());
            }
        }

        private static void BuildInfield(Transform root, TrackMaterialSet mats)
        {
            var turf = OvalMeshFactory.BuildFilledOval(
                TrackGeometry.KerbRadius - 0.05f, SurfaceY - 0.01f, uvMetresPerTile: 4f);
            Spawn(root, "InfieldTurf", turf, mats.Grass, Offset());
            BuildMowingStripes(root, mats);
        }

        /// <summary>
        /// The alternating light and dark bands a roller leaves in the grass.
        /// Every televised infield has them, and their absence is one of the
        /// things that makes a rendered pitch read as a flat green sheet.
        /// </summary>
        private static void BuildMowingStripes(Transform root, TrackMaterialSet mats)
        {
            const float stripeWidth = 5f;
            float halfWidth = TrackGeometry.KerbRadius - 0.6f;
            float halfLength = TrackGeometry.StraightLength * 0.5f + halfWidth;

            var batch = new TrackPaintBatch(SurfaceY - 0.008f);
            int stripes = Mathf.RoundToInt(halfWidth * 2f / stripeWidth);
            for (int i = 0; i < stripes; i += 2)
            {
                float x = -halfWidth + (i + 0.5f) * stripeWidth;
                // Bands are clipped to the infield's width at that station, so the
                // mown area follows the D shape rather than overhanging the kerb.
                float inset = Mathf.Abs(x) / halfWidth;
                float length = 2f * (halfLength - halfWidth * (1f - Mathf.Sqrt(Mathf.Max(0f, 1f - inset * inset))));
                batch.AddQuad(
                    new Vector3(x + TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ),
                    Vector3.forward, stripeWidth, length);
            }

            var go = new GameObject("InfieldMowingStripes");
            go.transform.SetParent(root, false);
            go.AddComponent<MeshFilter>().sharedMesh = batch.ToMesh("MowingStripes");
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = mats.MownGrass ?? mats.Grass;
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            mr.receiveShadows = true;
        }

        // ── Markings ─────────────────────────────────────────────────────────

        private static void BuildMarkings(Transform root, TrackMaterialSet mats)
        {
            // TrackGeometry samples the running line at ground zero; markings have
            // to be lifted onto the tartan or they are buried under it.
            var white = new TrackPaintBatch(PaintY);
            var yellow = new TrackPaintBatch(PaintY);
            var blue = new TrackPaintBatch(PaintY);
            var green = new TrackPaintBatch(PaintY);

            // The finish line gets its own renderer rather than being merged into
            // the general white paint: it is the one marking other systems need to
            // find by name, and the one worth being able to check in isolation.
            var finish = new TrackPaintBatch(PaintY);
            PaintFinishLine(finish);
            EmitBatch(root, "FinishLine", finish, mats.White);

            PaintStartLines(white);
            PaintLaneNumbers(white);
            PaintHurdleMarks(white);
            PaintRelayZones(yellow, blue);
            PaintBreakLine(green);
            PaintDistanceMarkers(white);

            EmitBatch(root, "Markings_White", white, mats.White);
            EmitBatch(root, "Markings_Relay4x100", yellow, mats.Yellow);
            EmitBatch(root, "Markings_Relay4x400", blue, mats.Blue);
            EmitBatch(root, "Markings_BreakLine", green, mats.Green);
        }

        private static void PaintFinishLine(TrackPaintBatch b)
        {
            // The common finish line: one 50 mm white line across all eight lanes,
            // perpendicular to the home straight.
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                b.AddLaneCrossMark(lane, 0f, LineDepth, straightEvent: true);
            }
        }

        /// <summary>
        /// Every track race distance this venue is marked for. Because each start
        /// is painted at exactly the race distance back along the lane's own
        /// measure line, the staggers emerge from the geometry: on a full lap the
        /// lanes end up 7.67 m apart, on a half lap 3.83 m.
        /// </summary>
        private static readonly float[] StaggeredStarts = { 200f, 300f, 400f, 800f };

        private static void PaintStartLines(TrackPaintBatch b)
        {
            // Sprints share one straight line across the track: no stagger,
            // because the home straight is the same length in every lane.
            foreach (float d in new[] { 60f, 100f, 110f })
            {
                for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
                {
                    b.AddLaneCrossMark(lane, d, LineDepth, straightEvent: true);
                }
            }

            // Lap races: one short mark per lane, painted where the athlete in
            // that lane actually stands at the gun.
            //
            // This used to work the position out for itself, as the lane's own
            // line at -(distance - one turn of stagger) for the 800 m and at
            // -distance otherwise. For a race run entirely in lane that agrees; for
            // the 800 m it does not, because an 800 m is two laps of LANE ONE plus
            // one bend of the athlete's own, and sampling the athlete's lane wraps
            // at that lane's lap length instead. Measured, it put lane 2's mark
            // 15.2 m from where its runner stands and lane 8's more than a hundred.
            foreach (float d in StaggeredStarts)
            {
                for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
                {
                    TrackGeometry.SampleRace(lane, 0f, d, out var p, out var f);
                    b.AddQuad(p, f, TrackGeometry.LaneWidth, LineDepth);
                }
            }

            // 1500 m: a waterfall line — a single curve every runner starts from.
            b.AddPathStripe(1, TrackGeometry.LaneCount, 1500f, LineDepth, straightEvent: false);
        }

        private static void PaintLaneNumbers(TrackPaintBatch b)
        {
            // Painted behind the 100 m start so a sprinter walking to the blocks
            // can find their lane, exactly as on a real track.
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                TrackGeometry.SampleSprintStraight(lane, -103.5f, out var p, out var f);
                b.AddNumber(lane, p, f, 0.60f);
            }
        }

        private static void PaintHurdleMarks(TrackPaintBatch b)
        {
            foreach (var layout in TrackGeometry.HurdleLayouts)
            {
                bool straight = TrackGeometry.IsStraightEvent(layout.Distance);
                for (int i = 0; i < layout.Count; i++)
                {
                    float toFinish = layout.Distance - layout.DistanceToHurdle(i);
                    for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
                    {
                        MarkLaneEdges(b, lane, toFinish, straight, 0.20f);
                    }
                }
            }
        }

        private static void MarkLaneEdges(TrackPaintBatch b, int lane, float toFinish,
                                          bool straight, float stubLength)
        {
            // One small stub against the inside edge of the lane, the size a real
            // hurdle mark is. Two fat blocks per lane per hurdle — 640 of them
            // across four events — read as litter scattered over the track.
            TrackGeometry.Sample(lane, -toFinish, straight, out var p, out var f);
            var side = Vector3.Cross(Vector3.up, f).normalized;
            float half = TrackGeometry.LaneWidth * 0.5f;
            b.AddQuad(p - side * (half - 0.05f), f, 0.08f, stubLength);
        }

        private static void PaintRelayZones(TrackPaintBatch yellow, TrackPaintBatch blue)
        {
            // 4×100 m: three take-over zones, one at each stage line, of the
            // length TrackGeometry holds — 30 m since 2018, when the separate
            // acceleration zone was folded into it. The zone is centred on the
            // stage line here; that is a layout choice rather than something the
            // rule fixes, and the test checks the same one, so the paint and the
            // geometry cannot end up describing different zones.
            float zoneHalf = TrackGeometry.RelayZoneLength * 0.5f;
            foreach (float stage in TrackGeometry.Relay4x100Stages)
            {
                float toFinish = 400f - stage;
                for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
                {
                    yellow.AddLaneCrossMark(lane, toFinish + zoneHalf, LineDepth, false);
                    yellow.AddLaneCrossMark(lane, toFinish - zoneHalf, LineDepth, false);
                }
            }

            // 4×400 m: every stage is a whole lap, so all three exchanges happen
            // at the same place — the finish line — inside a 20 m zone. They get
            // a second colour so the two relays stay legible on the same tartan.
            for (int lane = 1; lane <= TrackGeometry.LaneCount; lane++)
            {
                blue.AddLaneCrossMark(lane, 10f, LineDepth, false);
                blue.AddLaneCrossMark(lane, -10f, LineDepth, false);
            }
        }

        private static void PaintBreakLine(TrackPaintBatch green)
        {
            // 800 m runners may cut to the inside once they clear the first bend.
            // The break line is the arc that says where — and it is the same arc
            // the athletes actually cut at, read from TrackGeometry rather than
            // worked out again here. Two expressions of one distance drift the
            // moment either is touched, and then the field breaks somewhere other
            // than where the paint says they may.
            const float Metres800 = 800f;
            float toFinish = Metres800 - TrackGeometry.BreakDistance(Metres800);
            green.AddPathStripe(1, TrackGeometry.LaneCount,
                Mathf.Repeat(toFinish, TrackGeometry.LapLength(1)), LineDepth, false);
        }

        private static void PaintDistanceMarkers(TrackPaintBatch b)
        {
            // Small stubs on the inside of lane 1 every 10 m of the home straight
            // — coaches' marks, and the detail that tells the eye the surface has
            // a scale.
            for (float d = 10f; d <= 80f; d += 10f)
            {
                TrackGeometry.SampleSprintStraight(1, -d, out var p, out var f);
                var side = Vector3.Cross(Vector3.up, f).normalized;
                b.AddQuad(p - side * (TrackGeometry.LaneWidth * 0.5f + 0.12f), f, 0.10f, 0.40f);
            }
        }

        // ── Plumbing ─────────────────────────────────────────────────────────

        private static Vector3 Offset()
            => new Vector3(TrackGeometry.WorldOriginX, 0f, TrackGeometry.WorldOriginZ);

        private static void EmitBatch(Transform root, string name, TrackPaintBatch batch, Material material)
        {
            if (batch.IsEmpty) return;
            // Paint batches are built in world coordinates already, so they sit at
            // the local origin rather than at the oval offset.
            Spawn(root, name, batch.ToMesh(name), material, Vector3.zero);
        }

        private static GameObject Spawn(Transform parent, string name, Mesh mesh,
                                        Material material, Vector3 localPosition)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            go.transform.localPosition = localPosition;
            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = material;
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            mr.receiveShadows = true;
            return go;
        }
    }
}
