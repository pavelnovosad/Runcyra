using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Track
{
    /// <summary>
    /// Accumulates the hundreds of small painted marks a certified track carries
    /// — start lines, hurdle marks, exchange-zone bars, lane numbers — into a
    /// single mesh per colour. Painting each mark as its own GameObject would
    /// cost hundreds of draw calls for a few square metres of paint; merged, the
    /// whole set of white markings is one renderer.
    /// </summary>
    public sealed class TrackPaintBatch
    {
        private readonly List<Vector3> _vertices = new List<Vector3>();
        private readonly List<Vector3> _normals  = new List<Vector3>();
        private readonly List<Vector2> _uvs      = new List<Vector2>();
        private readonly List<int>     _tris     = new List<int>();

        /// <summary>Height the paint is laid at. The geometry helpers sample the
        /// running line at ground zero, so every mark has to be lifted onto the
        /// surface it is painted on.</summary>
        private readonly float _y;

        public TrackPaintBatch(float y = 0f) { _y = y; }

        public int QuadCount { get; private set; }

        /// <summary>
        /// Adds an axis-aligned rectangle of paint centred on <paramref name="centre"/>,
        /// rotated so its length runs along <paramref name="forward"/>.
        /// </summary>
        public void AddQuad(Vector3 centre, Vector3 forward, float width, float length)
        {
            var f = forward.sqrMagnitude < 1e-6f ? Vector3.forward : forward.normalized;
            var r = Vector3.Cross(Vector3.up, f).normalized;
            float hw = width * 0.5f, hl = length * 0.5f;
            centre.y = _y;

            int b = _vertices.Count;
            _vertices.Add(centre - r * hw - f * hl);
            _vertices.Add(centre + r * hw - f * hl);
            _vertices.Add(centre - r * hw + f * hl);
            _vertices.Add(centre + r * hw + f * hl);
            for (int i = 0; i < 4; i++) _normals.Add(Vector3.up);
            _uvs.Add(Vector2.zero); _uvs.Add(Vector2.right); _uvs.Add(Vector2.up); _uvs.Add(Vector2.one);
            _tris.Add(b); _tris.Add(b + 2); _tris.Add(b + 1);
            _tris.Add(b + 1); _tris.Add(b + 2); _tris.Add(b + 3);
            QuadCount++;
        }

        /// <summary>
        /// Adds a mark spanning one lane's full width, laid across the running
        /// direction at <paramref name="distanceToFinish"/> — the shape of every
        /// staggered start line and hurdle mark on a real track.
        /// </summary>
        public void AddLaneCrossMark(int lane, float distanceToFinish, float depth,
                                     bool straightEvent, float laneCoverage = 1f)
        {
            TrackGeometry.Sample(lane, -distanceToFinish, straightEvent, out var p, out var f);
            AddQuad(p, f, TrackGeometry.LaneWidth * laneCoverage, depth);
        }

        /// <summary>
        /// Adds a curved stripe that stays a constant distance from the finish
        /// while crossing several lanes — a waterfall start or a break line. It
        /// is emitted as a run of short segments so it follows the bend.
        /// </summary>
        public void AddPathStripe(int fromLane, int toLane, float distanceToFinish,
                                  float depth, bool straightEvent, int segmentsPerLane = 4)
        {
            int lo = Mathf.Min(fromLane, toLane), hi = Mathf.Max(fromLane, toLane);
            int segments = Mathf.Max(2, (hi - lo + 1) * Mathf.Max(1, segmentsPerLane));
            for (int i = 0; i < segments; i++)
            {
                float laneF = Mathf.Lerp(lo - 0.5f, hi + 0.5f, (i + 0.5f) / segments);
                int laneA = Mathf.Clamp(Mathf.RoundToInt(laneF), 1, TrackGeometry.LaneCount);
                TrackGeometry.Sample(laneA, -distanceToFinish, straightEvent, out _, out var f);
                // Interpolate the position across the lane band so the stripe is
                // continuous rather than stepping lane by lane.
                var p = LateralPoint(laneF, distanceToFinish, straightEvent);
                float step = (hi - lo + 1) * TrackGeometry.LaneWidth / segments;
                AddQuad(p, f, step * 1.06f, depth);
            }
        }

        /// <summary>
        /// Position at a fractional lane index — lane 1.0 is lane 1's measure
        /// line, 1.5 is the line between lanes 1 and 2.
        /// </summary>
        public static Vector3 LateralPoint(float laneF, float distanceToFinish, bool straightEvent)
        {
            int a = Mathf.Clamp(Mathf.FloorToInt(laneF), 1, TrackGeometry.LaneCount);
            int b = Mathf.Clamp(a + 1, 1, TrackGeometry.LaneCount);
            float mix = Mathf.Clamp01(laneF - a);
            TrackGeometry.Sample(a, -distanceToFinish, straightEvent, out var pa, out _);
            TrackGeometry.Sample(b, -distanceToFinish, straightEvent, out var pb, out _);
            if (a == b)
            {
                // Past lane 8: extrapolate outward along the lane normal so marks
                // painted on the outer apron still land in the right place.
                TrackGeometry.Sample(a - 1, -distanceToFinish, straightEvent, out var pPrev, out _);
                return pa + (pa - pPrev) * (laneF - a);
            }
            return Vector3.Lerp(pa, pb, mix);
        }

        // ── Painted digits ───────────────────────────────────────────────────
        // Lane numbers are painted on real tracks behind each start line. A
        // five-by-three stroke grid is enough to read them at broadcast distance
        // and costs four quads per digit.

        private static readonly string[] Glyphs =
        {
            "111101101101111", // 0
            "010110010010111", // 1
            "111001111100111", // 2
            "111001111001111", // 3
            "101101111001001", // 4
            "111100111001111", // 5
            "111100111101111", // 6
            "111001001001001", // 7
            "111101111101111", // 8
            "111101111001111", // 9
        };

        /// <summary>
        /// Paints a digit centred on <paramref name="centre"/>, its upright
        /// running along <paramref name="forward"/> (so it reads correctly to an
        /// athlete approaching along the lane).
        /// </summary>
        public void AddDigit(int digit, Vector3 centre, Vector3 forward, float height)
        {
            digit = Mathf.Clamp(digit, 0, 9);
            var glyph = Glyphs[digit];
            var f = forward.sqrMagnitude < 1e-6f ? Vector3.forward : forward.normalized;
            var r = Vector3.Cross(Vector3.up, f).normalized;

            float cell = height / 5f;
            for (int row = 0; row < 5; row++)
            {
                for (int col = 0; col < 3; col++)
                {
                    if (glyph[row * 3 + col] != '1') continue;
                    // Row 0 is the top of the glyph: it must sit furthest along
                    // the running direction so the digit is not upside down.
                    var offset = f * ((2 - row) * cell) + r * ((col - 1) * cell);
                    AddQuad(centre + offset, f, cell * 1.02f, cell * 1.02f);
                }
            }
        }

        public void AddNumber(int value, Vector3 centre, Vector3 forward, float height)
        {
            string s = Mathf.Abs(value).ToString();
            var f = forward.sqrMagnitude < 1e-6f ? Vector3.forward : forward.normalized;
            var r = Vector3.Cross(Vector3.up, f).normalized;
            float digitWidth = height * 0.6f;
            float total = s.Length * digitWidth + (s.Length - 1) * height * 0.12f;
            for (int i = 0; i < s.Length; i++)
            {
                float x = -total * 0.5f + digitWidth * 0.5f + i * (digitWidth + height * 0.12f);
                AddDigit(s[i] - '0', centre + r * x, f, height);
            }
        }

        public bool IsEmpty => _tris.Count == 0;

        public Mesh ToMesh(string name)
        {
            var mesh = new Mesh { name = name };
            if (_vertices.Count > 65000) mesh.indexFormat = UnityEngine.Rendering.IndexFormat.UInt32;
            mesh.SetVertices(_vertices);
            mesh.SetNormals(_normals);
            mesh.SetUVs(0, _uvs);
            mesh.SetTriangles(_tris, 0);
            mesh.RecalculateBounds();
            return mesh;
        }
    }
}
