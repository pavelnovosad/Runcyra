using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Procedural geometry for the Dark Angel mythic skin: armour shells, flight
    /// feathers, halo arcs and blade spikes.
    ///
    /// Everything is lofted from cross-section rings so the same routine produces a
    /// pauldron, a greave or a helmet crest — only the station list changes. Meshes
    /// are authored in the rig's authoring scale (see <see cref="AthleteRigBuilder"/>)
    /// and grow along +Z, which is the direction a bone's child geometry points.
    /// </summary>
    public static class DarkAngelMeshFactory
    {
        /// <summary>One cross-section of a lofted shell.</summary>
        public struct Station
        {
            public Vector3 center;
            public float halfWidth;
            public float halfHeight;
            /// <summary>0 = hard faceted box, 1 = smooth ellipse.</summary>
            public float roundness;
            /// <summary>Roll of the section around its own forward axis, degrees.</summary>
            public float roll;

            public Station(Vector3 center, float halfWidth, float halfHeight,
                           float roundness = 0.55f, float roll = 0f)
            {
                this.center = center;
                this.halfWidth = halfWidth;
                this.halfHeight = halfHeight;
                this.roundness = roundness;
                this.roll = roll;
            }
        }

        /// <summary>
        /// Lofts a closed shell through <paramref name="stations"/>. Sections are
        /// oriented perpendicular to the spine, so a curved station list produces a
        /// curved plate (shoulder cop, greave, helmet) with no shearing.
        /// </summary>
        public static Mesh BuildShell(IList<Station> stations, int sides = 10,
                                      bool capEnds = true, string name = "DA_Shell")
        {
            if (stations == null || stations.Count < 2)
            {
                return null;
            }

            sides = Mathf.Max(4, sides);
            var verts = new List<Vector3>(stations.Count * sides + 2);
            var uvs = new List<Vector2>(stations.Count * sides + 2);
            var tris = new List<int>(stations.Count * sides * 6);

            for (int s = 0; s < stations.Count; s++)
            {
                Station st = stations[s];
                Vector3 forward = SpineDirection(stations, s);
                Vector3 up = Mathf.Abs(Vector3.Dot(forward, Vector3.up)) > 0.94f ? Vector3.forward : Vector3.up;
                Quaternion frame = Quaternion.LookRotation(forward, up) * Quaternion.Euler(0f, 0f, st.roll);
                float exponent = Mathf.Lerp(0.42f, 1f, Mathf.Clamp01(st.roundness));
                float v = stations.Count > 1 ? s / (float)(stations.Count - 1) : 0f;

                for (int i = 0; i < sides; i++)
                {
                    float a = i / (float)sides * Mathf.PI * 2f;
                    float c = Mathf.Cos(a);
                    float sn = Mathf.Sin(a);
                    float x = st.halfWidth * Mathf.Sign(c) * Mathf.Pow(Mathf.Abs(c), exponent);
                    float y = st.halfHeight * Mathf.Sign(sn) * Mathf.Pow(Mathf.Abs(sn), exponent);
                    verts.Add(st.center + frame * new Vector3(x, y, 0f));
                    uvs.Add(new Vector2(i / (float)sides, v));
                }
            }

            for (int s = 0; s < stations.Count - 1; s++)
            {
                int a0 = s * sides;
                int b0 = (s + 1) * sides;
                for (int i = 0; i < sides; i++)
                {
                    int j = (i + 1) % sides;
                    // Wound so the outward face is the front face: with the section
                    // running counter-clockwise in local XY, the visible triangle has
                    // to step to the next ring first.
                    tris.Add(a0 + i); tris.Add(b0 + j); tris.Add(b0 + i);
                    tris.Add(a0 + i); tris.Add(a0 + j); tris.Add(b0 + j);
                }
            }

            if (capEnds)
            {
                AddCap(verts, uvs, tris, 0, sides, flip: false);
                AddCap(verts, uvs, tris, (stations.Count - 1) * sides, sides, flip: true);
            }

            return Finalize(verts, uvs, tris, name);
        }

        /// <summary>A tapered blade spike (halo thorn, pauldron horn, gauntlet claw).</summary>
        public static Mesh BuildSpike(float length, float baseRadius, float bend = 0.18f,
                                      int sides = 6, string name = "DA_Spike")
        {
            var stations = new List<Station>(6);
            const int steps = 5;
            for (int i = 0; i <= steps; i++)
            {
                float t = i / (float)steps;
                float r = baseRadius * Mathf.Pow(1f - t, 1.35f);
                stations.Add(new Station(
                    new Vector3(0f, -bend * t * t * length, t * length),
                    r, r * 0.62f, 0.35f, t * 26f));
            }
            return BuildShell(stations, sides, true, name);
        }

        /// <summary>
        /// One arc of the halo: a torus slice of <paramref name="arcDegrees"/>, lying
        /// in the local XZ plane so the ring's axis is +Y.
        /// </summary>
        public static Mesh BuildHaloArc(float radius, float tube, float arcDegrees,
                                        int segments = 20, int sides = 6, string name = "DA_HaloArc")
        {
            segments = Mathf.Max(2, segments);
            sides = Mathf.Max(3, sides);
            var verts = new List<Vector3>((segments + 1) * sides);
            var uvs = new List<Vector2>((segments + 1) * sides);
            var tris = new List<int>(segments * sides * 6);

            for (int s = 0; s <= segments; s++)
            {
                float t = s / (float)segments;
                float a = Mathf.Deg2Rad * arcDegrees * (t - 0.5f);
                Vector3 center = new Vector3(Mathf.Sin(a) * radius, 0f, Mathf.Cos(a) * radius);
                Vector3 outward = center.normalized;
                // Taper the arc towards its ends so shards read as broken fragments.
                float taper = Mathf.Lerp(0.35f, 1f, Mathf.Sin(t * Mathf.PI));
                for (int i = 0; i < sides; i++)
                {
                    float b = i / (float)sides * Mathf.PI * 2f;
                    Vector3 p = center
                              + outward * (Mathf.Cos(b) * tube * taper)
                              + Vector3.up * (Mathf.Sin(b) * tube * taper * 0.72f);
                    verts.Add(p);
                    uvs.Add(new Vector2(i / (float)sides, t));
                }
            }

            for (int s = 0; s < segments; s++)
            {
                int a0 = s * sides;
                int b0 = (s + 1) * sides;
                for (int i = 0; i < sides; i++)
                {
                    int j = (i + 1) % sides;
                    tris.Add(a0 + i); tris.Add(b0 + j); tris.Add(b0 + i);
                    tris.Add(a0 + i); tris.Add(a0 + j); tris.Add(b0 + j);
                }
            }

            return Finalize(verts, uvs, tris, name);
        }

        /// <summary>A flat emissive quad used for sigils, shockwave rings and glyph veins.</summary>
        public static Mesh BuildQuad(float width, float height, string name = "DA_Quad")
        {
            var mesh = new Mesh { name = name };
            float hw = width * 0.5f;
            float hh = height * 0.5f;
            mesh.SetVertices(new List<Vector3>
            {
                new Vector3(-hw, -hh, 0f), new Vector3(hw, -hh, 0f),
                new Vector3(hw, hh, 0f), new Vector3(-hw, hh, 0f),
            });
            mesh.SetUVs(0, new List<Vector2>
            {
                new Vector2(0f, 0f), new Vector2(1f, 0f), new Vector2(1f, 1f), new Vector2(0f, 1f),
            });
            mesh.SetTriangles(new[] { 0, 2, 1, 0, 3, 2 }, 0);
            mesh.RecalculateNormals();
            mesh.RecalculateBounds();
            return mesh;
        }

        // ── helpers ──────────────────────────────────────────────────────────────

        private static Vector3 SpineDirection(IList<Station> stations, int index)
        {
            Vector3 dir;
            if (index == 0)
            {
                dir = stations[1].center - stations[0].center;
            }
            else if (index == stations.Count - 1)
            {
                dir = stations[index].center - stations[index - 1].center;
            }
            else
            {
                dir = stations[index + 1].center - stations[index - 1].center;
            }
            return dir.sqrMagnitude < 1e-8f ? Vector3.forward : dir.normalized;
        }

        private static void AddCap(List<Vector3> verts, List<Vector2> uvs, List<int> tris,
                                   int ringStart, int sides, bool flip)
        {
            Vector3 center = Vector3.zero;
            for (int i = 0; i < sides; i++)
            {
                center += verts[ringStart + i];
            }
            center /= sides;
            int c = verts.Count;
            verts.Add(center);
            uvs.Add(new Vector2(0.5f, flip ? 0f : 1f));
            for (int i = 0; i < sides; i++)
            {
                int j = (i + 1) % sides;
                if (flip)
                {
                    tris.Add(c); tris.Add(ringStart + j); tris.Add(ringStart + i);
                }
                else
                {
                    tris.Add(c); tris.Add(ringStart + i); tris.Add(ringStart + j);
                }
            }
        }

        private static Mesh Finalize(List<Vector3> verts, List<Vector2> uvs, List<int> tris, string name)
        {
            var mesh = new Mesh { name = name };
            if (verts.Count > 65535)
            {
                mesh.indexFormat = UnityEngine.Rendering.IndexFormat.UInt32;
            }
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateNormals();
            mesh.RecalculateTangents();
            mesh.RecalculateBounds();
            return mesh;
        }
    }
}
