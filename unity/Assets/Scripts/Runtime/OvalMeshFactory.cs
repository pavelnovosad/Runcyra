using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Track
{
    /// <summary>
    /// Mesh generation for the 400 m oval. Everything here is built from the same
    /// "capsule offset" idea: the track's spine is the straight segment joining
    /// the two bend centres, and every feature of a standard track — the kerb,
    /// each lane line, the tartan surface, the infield — is that spine offset by
    /// a constant radius. Offsetting a segment gives two parallel straights
    /// capped by two semicircles, which is exactly the shape of a running track.
    ///
    /// Building real curved meshes rather than rows of scaled cubes matters twice
    /// over: the bends actually read as bends, and one draw call replaces the
    /// thousands of primitives the old straight-only builder emitted.
    /// </summary>
    public static class OvalMeshFactory
    {
        /// <summary>Angular resolution of the bends: one segment per ~0.35°.</summary>
        public const int DefaultBendSegments = 256;

        /// <summary>Metres per segment along the straights. The straights are flat,
        /// so this is not about silhouette — it is about giving 84 m of surface
        /// enough vertices for lighting, lightmap UVs and bounds to behave.</summary>
        public const float StraightSegmentLength = 2f;

        /// <summary>
        /// Samples the closed loop at a constant offset from the spine, returning
        /// points in oval-local space together with their outward normals. The
        /// loop starts at the finish line and runs in the athletes' direction.
        /// </summary>
        public static void SampleLoop(
            float radius, int bendSegments,
            out Vector3[] points, out Vector3[] normals, out float[] arcLengths)
        {
            bendSegments = Mathf.Max(8, bendSegments);
            int straightSegments = Mathf.Max(1, Mathf.RoundToInt(
                TrackGeometry.StraightLength / StraightSegmentLength));
            float half = TrackGeometry.StraightLength * 0.5f;

            var p = new List<Vector3>(bendSegments * 2 + 4);
            var n = new List<Vector3>(bendSegments * 2 + 4);

            // Bend 1: centre (0, +half), θ from 0 to π.
            for (int i = 0; i <= bendSegments; i++)
            {
                float theta = Mathf.PI * i / bendSegments;
                var dir = new Vector3(Mathf.Cos(theta), 0f, Mathf.Sin(theta));
                p.Add(new Vector3(0f, 0f, half) + dir * radius);
                n.Add(dir);
            }

            // Back straight: x = −radius, from z = +half down to −half.
            for (int i = 1; i <= straightSegments; i++)
            {
                p.Add(new Vector3(-radius, 0f, Mathf.Lerp(half, -half, i / (float)straightSegments)));
                n.Add(Vector3.left);
            }

            // Bend 2: centre (0, −half), θ from π to 2π.
            for (int i = 0; i <= bendSegments; i++)
            {
                float theta = Mathf.PI + Mathf.PI * i / bendSegments;
                var dir = new Vector3(Mathf.Cos(theta), 0f, Mathf.Sin(theta));
                p.Add(new Vector3(0f, 0f, -half) + dir * radius);
                n.Add(dir);
            }

            // Home straight: x = +radius, back up to the finish line.
            for (int i = 1; i <= straightSegments; i++)
            {
                p.Add(new Vector3(radius, 0f, Mathf.Lerp(-half, half, i / (float)straightSegments)));
                n.Add(Vector3.right);
            }

            points = p.ToArray();
            normals = n.ToArray();

            arcLengths = new float[points.Length];
            arcLengths[0] = 0f;
            for (int i = 1; i < points.Length; i++)
            {
                arcLengths[i] = arcLengths[i - 1] + Vector3.Distance(points[i - 1], points[i]);
            }
        }

        /// <summary>
        /// A closed band between two offsets of the spine — the tartan surface,
        /// a lane line, the kerb top, the run-off apron.
        ///
        /// U runs 0..1 across the band and V advances by one unit per band-width
        /// travelled, so the mapping is isotropic (no stretched granules) and a
        /// surface shader can still read "fraction across the track" from U. The
        /// tartan shader needs exactly that: it derives the lane index from
        /// <c>uv.x * laneCount</c>, so feeding it metres paints nonsense.
        /// </summary>
        public static Mesh BuildRing(float innerRadius, float outerRadius, float y = 0f,
                                     int bendSegments = DefaultBendSegments)
        {
            SampleLoop(innerRadius, bendSegments, out var inner, out _, out var innerArc);
            SampleLoop(outerRadius, bendSegments, out var outer, out _, out _);

            int ring = inner.Length;
            var vertices = new Vector3[ring * 2];
            var normals  = new Vector3[ring * 2];
            var uvs      = new Vector2[ring * 2];
            float bandWidth = Mathf.Max(0.001f, outerRadius - innerRadius);

            for (int i = 0; i < ring; i++)
            {
                vertices[i]        = new Vector3(inner[i].x, y, inner[i].z);
                vertices[i + ring] = new Vector3(outer[i].x, y, outer[i].z);
                normals[i]         = Vector3.up;
                normals[i + ring]  = Vector3.up;
                float v = innerArc[i] / bandWidth;
                uvs[i]        = new Vector2(0f, v);
                uvs[i + ring] = new Vector2(1f, v);
            }

            var tris = new List<int>((ring - 1) * 6);
            for (int i = 0; i < ring - 1; i++)
            {
                int a = i, b = i + 1, c = i + ring, d = i + 1 + ring;
                // Wound so the face normal points up. Getting this backwards makes
                // the whole surface backface-cull when seen from above — the track
                // simply is not there, and what you see is whatever lies beneath it.
                tris.Add(a); tris.Add(b); tris.Add(c);
                tris.Add(b); tris.Add(d); tris.Add(c);
            }

            return Finish("OvalRing", vertices, normals, uvs, tris);
        }

        /// <summary>
        /// The filled area inside a given offset — the infield inside the kerb.
        /// The stadium shape is convex, so a triangle fan from the centre is both
        /// correct and cheap.
        /// </summary>
        public static Mesh BuildFilledOval(float radius, float y = 0f,
                                           int bendSegments = DefaultBendSegments,
                                           float uvMetresPerTile = 1f)
        {
            SampleLoop(radius, bendSegments, out var loop, out _, out _);
            int ring = loop.Length;
            float tile = Mathf.Max(0.001f, uvMetresPerTile);

            var vertices = new Vector3[ring + 1];
            var normals  = new Vector3[ring + 1];
            var uvs      = new Vector2[ring + 1];

            vertices[0] = new Vector3(0f, y, 0f);
            normals[0]  = Vector3.up;
            uvs[0]      = Vector2.zero;
            for (int i = 0; i < ring; i++)
            {
                vertices[i + 1] = new Vector3(loop[i].x, y, loop[i].z);
                normals[i + 1]  = Vector3.up;
                uvs[i + 1]      = new Vector2(loop[i].x / tile, loop[i].z / tile);
            }

            var tris = new List<int>(ring * 3);
            for (int i = 0; i < ring - 1; i++)
            {
                // Fan wound to face up, same reasoning as BuildRing.
                tris.Add(0); tris.Add(i + 2); tris.Add(i + 1);
            }

            return Finish("FilledOval", vertices, normals, uvs, tris);
        }

        /// <summary>
        /// An upright wall following an offset of the spine — the kerb's outer
        /// face, the perimeter of a raised surface, the moat wall.
        /// </summary>
        /// <param name="facingOutward">Which side the wall is meant to be seen
        /// from. A kerb is looked at from the track outside it; a moat wall is
        /// looked at from the track inside it.</param>
        public static Mesh BuildWall(float radius, float bottomY, float topY,
                                     bool facingOutward = false,
                                     int bendSegments = DefaultBendSegments,
                                     float uvMetresPerTile = 1f)
        {
            SampleLoop(radius, bendSegments, out var loop, out var normals, out var arc);
            int ring = loop.Length;
            float tile = Mathf.Max(0.001f, uvMetresPerTile);

            var vertices = new Vector3[ring * 2];
            var norms    = new Vector3[ring * 2];
            var uvs      = new Vector2[ring * 2];

            for (int i = 0; i < ring; i++)
            {
                vertices[i]        = new Vector3(loop[i].x, bottomY, loop[i].z);
                vertices[i + ring] = new Vector3(loop[i].x, topY,    loop[i].z);
                norms[i]           = normals[i];
                norms[i + ring]    = normals[i];
                uvs[i]             = new Vector2(arc[i] / tile, 0f);
                uvs[i + ring]      = new Vector2(arc[i] / tile, (topY - bottomY) / tile);
            }

            var tris = new List<int>((ring - 1) * 6);
            for (int i = 0; i < ring - 1; i++)
            {
                int a = i, b = i + 1, c = i + ring, d = i + 1 + ring;
                if (facingOutward)
                {
                    tris.Add(a); tris.Add(c); tris.Add(b);
                    tris.Add(b); tris.Add(c); tris.Add(d);
                }
                else
                {
                    tris.Add(a); tris.Add(b); tris.Add(c);
                    tris.Add(b); tris.Add(d); tris.Add(c);
                }
            }
            if (facingOutward)
            {
                for (int i = 0; i < norms.Length; i++) norms[i] = -norms[i];
            }

            return Finish("OvalWall", vertices, norms, uvs, tris);
        }

        /// <summary>
        /// A flat quad lying on the track, given its centre, heading and size.
        /// Used for every painted mark that is not a full ring: start lines,
        /// exchange-zone bars, hurdle marks, lane numbers, take-off boards.
        /// </summary>
        public static Mesh BuildQuad(float width, float length)
        {
            float hw = width * 0.5f, hl = length * 0.5f;
            var vertices = new[]
            {
                new Vector3(-hw, 0f, -hl), new Vector3(hw, 0f, -hl),
                new Vector3(-hw, 0f,  hl), new Vector3(hw, 0f,  hl),
            };
            var normals = new[] { Vector3.up, Vector3.up, Vector3.up, Vector3.up };
            var uvs = new[] { Vector2.zero, Vector2.right, Vector2.up, Vector2.one };
            var tris = new List<int> { 0, 2, 1, 1, 2, 3 };
            return Finish("TrackQuad", vertices, normals, uvs, tris);
        }

        /// <summary>
        /// A painted strip that follows a lane across a span of the path — used
        /// for waterfall start lines and any mark that must stay equidistant from
        /// the finish while crossing several lanes of a bend.
        /// </summary>
        public static Mesh BuildPathStripe(int fromLane, int toLane, float distanceToFinish,
                                           float stripeWidth, bool straightEvent,
                                           int samplesPerLane = 6)
        {
            fromLane = Mathf.Clamp(fromLane, 1, TrackGeometry.LaneCount);
            toLane   = Mathf.Clamp(toLane,   1, TrackGeometry.LaneCount);
            int lanes = Mathf.Abs(toLane - fromLane) + 1;
            int steps = Mathf.Max(2, lanes * Mathf.Max(2, samplesPerLane));

            var left  = new Vector3[steps];
            var right = new Vector3[steps];
            float half = stripeWidth * 0.5f;

            for (int i = 0; i < steps; i++)
            {
                float t = i / (float)(steps - 1);
                // Fractional lane index sweeps the stripe across the track.
                float laneF = Mathf.Lerp(fromLane - 0.5f, toLane + 0.5f, t);
                int laneA = Mathf.Clamp(Mathf.FloorToInt(laneF), 1, TrackGeometry.LaneCount);
                int laneB = Mathf.Clamp(laneA + 1, 1, TrackGeometry.LaneCount);
                float mix = Mathf.Clamp01(laneF - laneA);

                TrackGeometry.Sample(laneA, -distanceToFinish, straightEvent, out var pA, out var fA);
                TrackGeometry.Sample(laneB, -distanceToFinish, straightEvent, out var pB, out var fB);
                var p = Vector3.Lerp(pA, pB, mix);
                var f = Vector3.Slerp(fA, fB, mix).normalized;

                left[i]  = p - f * half;
                right[i] = p + f * half;
            }

            var vertices = new Vector3[steps * 2];
            var normals  = new Vector3[steps * 2];
            var uvs      = new Vector2[steps * 2];
            for (int i = 0; i < steps; i++)
            {
                vertices[i]         = left[i];
                vertices[i + steps] = right[i];
                normals[i]          = Vector3.up;
                normals[i + steps]  = Vector3.up;
                uvs[i]              = new Vector2(i / (float)(steps - 1), 0f);
                uvs[i + steps]      = new Vector2(i / (float)(steps - 1), 1f);
            }

            var tris = new List<int>((steps - 1) * 6);
            for (int i = 0; i < steps - 1; i++)
            {
                int a = i, b = i + 1, c = i + steps, d = i + 1 + steps;
                tris.Add(a); tris.Add(c); tris.Add(b);
                tris.Add(b); tris.Add(c); tris.Add(d);
            }

            return Finish("PathStripe", vertices, normals, uvs, tris);
        }

        private static Mesh Finish(string name, Vector3[] vertices, Vector3[] normals,
                                   Vector2[] uvs, List<int> tris)
        {
            var mesh = new Mesh { name = name };
            if (vertices.Length > 65000) mesh.indexFormat = UnityEngine.Rendering.IndexFormat.UInt32;
            mesh.vertices = vertices;
            mesh.normals  = normals;
            mesh.uv       = uvs;
            mesh.triangles = tris.ToArray();
            mesh.RecalculateBounds();
            return mesh;
        }
    }
}
