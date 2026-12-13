using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// A torn mantle hanging off the wing roots, simulated as cloth.
    ///
    /// Everything else on this character is a rigid shell bolted to a bone, and that is
    /// what makes an otherwise detailed model read as a figurine: nothing hangs, nothing
    /// lags, nothing keeps swinging after the body has stopped. The mantle is the one
    /// piece with its own physics — a grid of verlet particles under gravity, drag and
    /// wind, with the skinned cloth weighted to the bone chains they drive.
    ///
    /// It also breaks the silhouette. A closed, symmetrical outline is a statue's; a
    /// ragged hem moving out of sync with the body is a creature's.
    /// </summary>
    public sealed class DarkAngelMantle
    {
        private const int Chains = 5;
        private const int Segments = 4;

        private readonly Transform[,] _bones = new Transform[Chains, Segments];
        private readonly Vector3[,] _point = new Vector3[Chains, Segments + 1];
        private readonly Vector3[,] _previous = new Vector3[Chains, Segments + 1];
        private readonly float[] _segmentLength = new float[Segments];
        private readonly float[] _chainSeed = new float[Chains];

        private Transform _root;
        private Transform _attach;
        private Vector3[] _anchorLocal;
        private float _stature = 1.86f;
        private bool _seeded;

        public SkinnedMeshRenderer cloth { get; private set; }
        public Transform root => _root;
        public bool IsValid => _root != null && cloth != null;

        /// <summary>Builds the mantle across the athlete's upper back.</summary>
        public static DarkAngelMantle Build(DarkAngelSkinRig rig, DarkAngelSkeleton sk, int quality)
        {
            if (sk?.chest == null)
            {
                return null;
            }

            var mantle = new DarkAngelMantle { _stature = sk.height };
            float h = sk.height;

            var rootGo = new GameObject("DA_Mantle");
            rootGo.transform.SetPositionAndRotation(
                sk.chest.position + sk.up * (h * 0.125f) - sk.forward * (h * 0.048f),
                Quaternion.LookRotation(-sk.up, -sk.forward));
            rootGo.transform.SetParent(sk.chest, true);
            mantle._root = rootGo.transform;
            mantle._attach = sk.chest;
            rig.parts.Add(rootGo.transform);

            // Anchors spread across the shoulders, sagging toward the middle of the back.
            // Wide enough to sit on both shoulders, not a towel down the spine.
            float span = h * 0.205f;
            mantle._anchorLocal = new Vector3[Chains];
            for (int c = 0; c < Chains; c++)
            {
                float t = Chains == 1 ? 0.5f : c / (float)(Chains - 1);
                float lateral = Mathf.Lerp(-span, span, t);
                float sag = Mathf.Sin(t * Mathf.PI) * h * 0.012f;
                mantle._anchorLocal[c] = new Vector3(lateral, sag, 0f);
                mantle._chainSeed[c] = c * 17.3f + (sk.forward.x + 1f) * 5f;
            }

            // Longer at the sides than in the middle, so the hem is not a straight line.
            // Short first segment so the cloth grips the shoulders before it falls.
            float length = h * 0.66f;
            float[] share = { 0.62f, 1.10f, 1.20f, 1.08f };
            for (int s = 0; s < Segments; s++)
            {
                mantle._segmentLength[s] = length / Segments * share[s % share.Length];
            }

            for (int c = 0; c < Chains; c++)
            {
                Transform parent = mantle._root;
                for (int s = 0; s < Segments; s++)
                {
                    var bone = new GameObject($"DA_MantleBone{c}_{s}").transform;
                    bone.SetParent(parent, false);
                    bone.localPosition = s == 0
                        ? mantle._anchorLocal[c]
                        : new Vector3(0f, 0f, mantle._segmentLength[s - 1]);
                    bone.localRotation = Quaternion.identity;
                    mantle._bones[c, s] = bone;
                    parent = bone;
                }
            }

            mantle.BuildCloth(quality);
            mantle.ResetToRest();
            return mantle;
        }

        // ── cloth mesh ───────────────────────────────────────────────────────────

        private void BuildCloth(int quality)
        {
            int cols = quality >= 2 ? (Chains - 1) * 3 + 1 : (Chains - 1) * 2 + 1;
            int rows = Segments;

            var host = new GameObject("DA_MantleCloth");
            host.transform.SetParent(_root, false);

            var bones = new List<Transform>();
            var bindposes = new List<Matrix4x4>();
            var verts = new List<Vector3>();
            var uvs = new List<Vector2>();
            var weights = new List<BoneWeight>();
            var tris = new List<int>();

            for (int c = 0; c < Chains; c++)
            {
                for (int s = 0; s < Segments; s++)
                {
                    bones.Add(_bones[c, s]);
                    bindposes.Add(_bones[c, s].worldToLocalMatrix * host.transform.localToWorldMatrix);
                }
            }

            int Index(int c, int s) => c * Segments + s;

            for (int r = 0; r <= rows; r++)
            {
                float rowT = r / (float)rows;
                for (int x = 0; x <= cols; x++)
                {
                    float colT = x / (float)cols;
                    float chainF = colT * (Chains - 1);
                    int chainA = Mathf.Clamp(Mathf.FloorToInt(chainF), 0, Chains - 1);
                    int chainB = Mathf.Min(chainA + 1, Chains - 1);
                    float lateral = chainF - chainA;

                    int seg = Mathf.Clamp(Mathf.FloorToInt(rowT * rows), 0, Segments - 1);
                    float along = rowT * rows - seg;

                    Vector3 a = SamplePoint(chainA, seg, along);
                    Vector3 b = SamplePoint(chainB, seg, along);
                    Vector3 world = Vector3.Lerp(a, b, lateral);

                    // Flare the hem outward and add a hanging fold between chains.
                    Vector3 outward = (_root.right * (colT - 0.5f) * 2f);
                    world += outward * (_stature * 0.105f * rowT * rowT);
                    world += _root.forward * 0f;

                    verts.Add(host.transform.InverseTransformPoint(world));
                    uvs.Add(new Vector2(colT, rowT));

                    int boneA = Index(chainA, seg);
                    int boneB = Index(chainB, seg);
                    int boneA2 = Index(chainA, Mathf.Min(seg + 1, Segments - 1));
                    int boneB2 = Index(chainB, Mathf.Min(seg + 1, Segments - 1));
                    float lower = Mathf.SmoothStep(0f, 1f, along);
                    weights.Add(new BoneWeight
                    {
                        boneIndex0 = boneA, weight0 = (1f - lateral) * (1f - lower),
                        boneIndex1 = boneA2, weight1 = (1f - lateral) * lower,
                        boneIndex2 = boneB, weight2 = lateral * (1f - lower),
                        boneIndex3 = boneB2, weight3 = lateral * lower,
                    });
                }
            }

            int stride = cols + 1;
            for (int r = 0; r < rows; r++)
            {
                for (int x = 0; x < cols; x++)
                {
                    int v0 = r * stride + x;
                    int v1 = v0 + 1;
                    int v2 = v0 + stride;
                    int v3 = v2 + 1;
                    tris.Add(v0); tris.Add(v2); tris.Add(v3);
                    tris.Add(v0); tris.Add(v3); tris.Add(v1);
                }
            }

            var mesh = new Mesh { name = "DA_MantleCloth" };
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.boneWeights = weights.ToArray();
            mesh.bindposes = bindposes.ToArray();
            mesh.RecalculateNormals();
            mesh.RecalculateTangents();
            mesh.RecalculateBounds();

            cloth = host.AddComponent<SkinnedMeshRenderer>();
            cloth.sharedMesh = mesh;
            cloth.bones = bones.ToArray();
            cloth.rootBone = _root;
            cloth.sharedMaterial = DarkAngelSkinProfile.Cloth;
            cloth.updateWhenOffscreen = true;
            cloth.localBounds = mesh.bounds;
            cloth.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.TwoSided;
        }

        private Vector3 SamplePoint(int chain, int segment, float along)
        {
            var bone = _bones[chain, segment];
            return bone.TransformPoint(new Vector3(0f, 0f, _segmentLength[segment] * along));
        }

        // ── simulation ───────────────────────────────────────────────────────────

        /// <summary>Drops every particle back onto its rest position under the anchors.</summary>
        public void ResetToRest()
        {
            for (int c = 0; c < Chains; c++)
            {
                Vector3 p = _root.TransformPoint(_anchorLocal[c]);
                _point[c, 0] = p;
                _previous[c, 0] = p;
                for (int s = 0; s < Segments; s++)
                {
                    p += Vector3.down * _segmentLength[s];
                    _point[c, s + 1] = p;
                    _previous[c, s + 1] = p;
                }
            }
            _seeded = true;
        }

        /// <summary>
        /// One verlet step: gravity and drag on free particles, hard distance constraints
        /// back up the chain, then the bones are aimed down the resulting curve.
        /// </summary>
        public void Simulate(float dt, Vector3 bodyVelocity, float airspeed)
        {
            if (!IsValid || dt <= 0f)
            {
                return;
            }
            if (!_seeded)
            {
                ResetToRest();
            }

            float t = Time.time;
            Vector3 gravity = Vector3.down * (9.81f * _stature * 0.34f);
            // Air pushes back against travel, and a little turbulence keeps the cloth
            // alive even when the athlete is standing still.
            Vector3 drag = -bodyVelocity * (1.4f + airspeed * 1.6f);

            for (int c = 0; c < Chains; c++)
            {
                _point[c, 0] = _root.TransformPoint(_anchorLocal[c]);
                _previous[c, 0] = _point[c, 0];

                for (int s = 1; s <= Segments; s++)
                {
                    Vector3 current = _point[c, s];
                    Vector3 velocity = (current - _previous[c, s]) * 0.94f;

                    float gust = Mathf.PerlinNoise(_chainSeed[c] + s * 0.7f, t * (0.7f + airspeed * 2.2f)) - 0.5f;
                    Vector3 wind = (_root.forward * gust + _root.right * gust * 0.6f)
                                 * (_stature * (0.55f + airspeed * 2.6f));

                    _previous[c, s] = current;
                    _point[c, s] = current + velocity + (gravity + drag + wind) * (dt * dt);
                }

                // Two constraint passes keep the chain from stretching visibly.
                for (int pass = 0; pass < 2; pass++)
                {
                    for (int s = 1; s <= Segments; s++)
                    {
                        Vector3 delta = _point[c, s] - _point[c, s - 1];
                        float length = delta.magnitude;
                        if (length < 1e-5f)
                        {
                            delta = Vector3.down * 1e-4f;
                            length = delta.magnitude;
                        }
                        _point[c, s] = _point[c, s - 1] + delta / length * _segmentLength[s - 1];
                    }
                }

                // Keep the cloth off the body: nothing may cross in front of the spine.
                for (int s = 1; s <= Segments; s++)
                {
                    Vector3 fromAnchor = _point[c, s] - _point[c, 0];
                    float into = Vector3.Dot(fromAnchor, _root.forward);
                    if (into < 0f)
                    {
                        _point[c, s] -= _root.forward * into;
                    }
                }

                for (int s = 0; s < Segments; s++)
                {
                    var bone = _bones[c, s];
                    Vector3 dir = _point[c, s + 1] - _point[c, s];
                    if (dir.sqrMagnitude < 1e-8f)
                    {
                        continue;
                    }
                    bone.position = _point[c, s];
                    bone.rotation = Quaternion.LookRotation(dir.normalized, _root.forward);
                }
            }
        }
    }
}
