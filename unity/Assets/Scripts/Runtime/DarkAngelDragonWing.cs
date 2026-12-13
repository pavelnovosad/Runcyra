using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// The Dark Angel's wings: a draconic hand of four fingers fanning from a
    /// mechanical wrist, with skinned membrane stretched between them.
    ///
    /// The membrane is a real <see cref="SkinnedMeshRenderer"/> weighted to the finger
    /// bones rather than a stack of rigid panels — that is the whole trick. When the
    /// fingers spread, fold or lag behind a wingbeat, the skin between them stretches
    /// and slackens with them, which is what a rigid panel per finger can never do and
    /// what makes a wing read as flesh instead of scenery.
    ///
    /// Mechanically: hexagonal machined spars, actuator pistons across each joint,
    /// glowing joint cores and a wrist claw. Everything is built in the wing root's
    /// space in metres.
    /// </summary>
    public static class DarkAngelDragonWing
    {
        private const int Fingers = 4;

        // Finger geometry as fractions of stature, outermost finger first.
        // A dragon's hand is most of the wing: these run long on purpose, giving a
        // spread span of roughly two and a half body heights.
        private static readonly float[] ProximalLength = { 0.430f, 0.395f, 0.335f, 0.255f };
        private static readonly float[] DistalLength = { 0.400f, 0.340f, 0.272f, 0.190f };
        private static readonly float[] FanAngle = { 6f, 33f, 63f, 96f };
        private static readonly float[] FanPitch = { -4f, 4f, 12f, 20f };

        /// <summary>Builds fingers, membrane and hardware onto an existing arm chain.</summary>
        public static void Build(DarkAngelSkinRig rig, DarkAngelSkinRig.Wing wing,
                                 DarkAngelSkeleton sk, float armLength, int quality)
        {
            float h = sk.height;
            string side = wing.isLeft ? "L" : "R";

            wing.fingerProximal = new Transform[Fingers];
            wing.fingerDistal = new Transform[Fingers];
            wing.fingerProximalRest = new Quaternion[Fingers];
            wing.fingerDistalRest = new Quaternion[Fingers];
            wing.fingerFan = new float[Fingers];
            wing.fingerLag = new float[Fingers];
            wing.fingerLagVelocity = new float[Fingers];
            wing.fingerSeed = new float[Fingers];

            for (int i = 0; i < Fingers; i++)
            {
                float lp = ProximalLength[i] * h;
                float ld = DistalLength[i] * h;
                float sign = wing.chordSign;

                var proximal = Spar(wing.carpus, $"DA_Finger{side}{i}", Vector3.zero, lp,
                                    h * (0.0195f - i * 0.0018f), h * (0.0145f - i * 0.0014f),
                                    Quaternion.Euler(FanPitch[i], FanAngle[i] * sign, 0f));
                var distal = Spar(proximal, $"DA_Finger{side}{i}b", new Vector3(0f, 0f, lp), ld,
                                  h * (0.0145f - i * 0.0014f), h * (0.0042f - i * 0.0005f),
                                  Quaternion.Euler(9f + i * 3f, 5f * sign, 0f));

                wing.fingerProximal[i] = proximal;
                wing.fingerDistal[i] = distal;
                wing.fingerProximalRest[i] = proximal.localRotation;
                wing.fingerDistalRest[i] = distal.localRotation;
                wing.fingerFan[i] = FanAngle[i];
                wing.fingerSeed[i] = Random.value * 71f;

                Joint(proximal, $"DA_Knuckle{side}{i}", Vector3.zero, h * 0.017f);
                Joint(distal, $"DA_Knuckle{side}{i}b", Vector3.zero, h * 0.013f);

                // A claw finishes every finger, longest on the leading spar.
                var claw = new GameObject($"DA_FingerClaw{side}{i}");
                claw.transform.SetParent(distal, false);
                claw.transform.localPosition = new Vector3(0f, 0f, ld);
                claw.transform.localRotation = Quaternion.Euler(14f, 0f, 0f);
                claw.AddComponent<MeshFilter>().sharedMesh =
                    DarkAngelMeshFactory.BuildSpike(h * (0.075f - i * 0.012f), h * (0.0075f - i * 0.0008f),
                                                    0.35f, 6, "DA_FingerClaw");
                claw.AddComponent<MeshRenderer>().sharedMaterial = DarkAngelSkinProfile.Plate;
            }

            // Index 0 doubles as the animator's "digit" so the existing flap chain and
            // the wing-tip trail keep working unchanged.
            wing.digit = wing.fingerProximal[0];
            wing.digitRest = wing.fingerProximalRest[0];
            if (wing.tip != null)
            {
                Object.DestroyImmediate(wing.tip.gameObject);
            }
            wing.tip = new GameObject("DA_WingTip" + side).transform;
            wing.tip.SetParent(wing.fingerDistal[0], false);
            wing.tip.localPosition = new Vector3(0f, 0f, DistalLength[0] * h);

            Hardware(wing, sk, armLength, h, side);
            wing.membrane = BuildMembrane(wing, h, side, quality);
        }

        // ── hardware ─────────────────────────────────────────────────────────────

        private static Transform Spar(Transform parent, string name, Vector3 localPos, float length,
                                      float rootRadius, float tipRadius, Quaternion rest)
        {
            var bone = new GameObject(name).transform;
            bone.SetParent(parent, false);
            bone.localPosition = localPos;
            bone.localRotation = rest;

            // Hexagonal machined section — flat facets read as engineered, round ones
            // read as bone, and this wing is meant to be both.
            var stations = new List<DarkAngelMeshFactory.Station>
            {
                new DarkAngelMeshFactory.Station(Vector3.zero, rootRadius, rootRadius * 0.78f, 0.12f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, length * 0.32f),
                    Mathf.Lerp(rootRadius, tipRadius, 0.32f), Mathf.Lerp(rootRadius, tipRadius, 0.32f) * 0.72f, 0.15f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, length * 0.72f),
                    Mathf.Lerp(rootRadius, tipRadius, 0.72f), Mathf.Lerp(rootRadius, tipRadius, 0.72f) * 0.7f, 0.18f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, length), tipRadius, tipRadius * 0.7f, 0.2f),
            };
            var go = new GameObject(name + "_Spar");
            go.transform.SetParent(bone, false);
            go.AddComponent<MeshFilter>().sharedMesh =
                DarkAngelMeshFactory.BuildShell(stations, 6, true, name + "_Spar");
            go.AddComponent<MeshRenderer>().sharedMaterial = DarkAngelSkinProfile.Machined;
            return bone;
        }

        /// <summary>Housing plus a glowing core at a joint.</summary>
        private static void Joint(Transform bone, string name, Vector3 localPos, float radius)
        {
            var housing = new GameObject(name);
            housing.transform.SetParent(bone, false);
            housing.transform.localPosition = localPos;
            housing.AddComponent<MeshFilter>().sharedMesh = DarkAngelMeshFactory.BuildShell(
                new List<DarkAngelMeshFactory.Station>
                {
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, -radius * 0.55f), radius * 0.78f, radius * 0.78f, 0.15f),
                    new DarkAngelMeshFactory.Station(Vector3.zero, radius, radius, 0.2f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, radius * 0.55f), radius * 0.78f, radius * 0.78f, 0.15f),
                }, 6, true, name);
            housing.AddComponent<MeshRenderer>().sharedMaterial = DarkAngelSkinProfile.Machined;

            var core = new GameObject(name + "_Core");
            core.transform.SetParent(housing.transform, false);
            core.AddComponent<MeshFilter>().sharedMesh = DarkAngelMeshFactory.BuildShell(
                new List<DarkAngelMeshFactory.Station>
                {
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, -radius * 0.62f), radius * 0.42f, radius * 0.42f, 1f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, radius * 0.62f), radius * 0.42f, radius * 0.42f, 1f),
                }, 8, true, name + "_Core");
            var mr = core.AddComponent<MeshRenderer>();
            mr.sharedMaterial = DarkAngelSkinProfile.Glow;
            mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
        }

        /// <summary>Actuators across the arm joints, leading-edge blades and the wrist claw.</summary>
        private static void Hardware(DarkAngelSkinRig.Wing wing, DarkAngelSkeleton sk,
                                     float armLength, float h, string side)
        {
            // Piston pairs bridging shoulder→elbow and elbow→wrist.
            Piston(wing.humerus, "DA_ActuatorA" + side, h * 0.140f, h * 0.016f, wing.chordSign);
            Piston(wing.radius, "DA_ActuatorB" + side, h * 0.118f, h * 0.013f, wing.chordSign);

            Joint(wing.humerus, "DA_ShoulderJoint" + side, Vector3.zero, h * 0.030f);
            Joint(wing.radius, "DA_ElbowJoint" + side, Vector3.zero, h * 0.024f);
            Joint(wing.carpus, "DA_WristJoint" + side, Vector3.zero, h * 0.020f);

            // Wrist claw — the thumb of a dragon's hand.
            var claw = new GameObject("DA_WristClaw" + side);
            claw.transform.SetParent(wing.carpus, false);
            claw.transform.localRotation = Quaternion.Euler(-42f, -28f * wing.chordSign, 0f);
            claw.AddComponent<MeshFilter>().sharedMesh =
                DarkAngelMeshFactory.BuildSpike(h * 0.115f, h * 0.011f, 0.30f, 6, "DA_WristClaw");
            claw.AddComponent<MeshRenderer>().sharedMaterial = DarkAngelSkinProfile.Plate;

            // Fairing over the wing root: without it the arm simply appears out of the
            // shoulder blade, and the join is the first place the eye checks.
            var fairing = new List<DarkAngelMeshFactory.Station>
            {
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, -h * 0.030f), h * 0.052f, h * 0.044f, 0.5f),
                new DarkAngelMeshFactory.Station(Vector3.zero, h * 0.060f, h * 0.050f, 0.45f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, h * 0.060f), h * 0.046f, h * 0.038f, 0.4f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, h * 0.115f), h * 0.030f, h * 0.026f, 0.35f),
            };
            var fairingGo = new GameObject("DA_WingFairing" + side);
            fairingGo.transform.SetParent(wing.humerus, false);
            fairingGo.AddComponent<MeshFilter>().sharedMesh =
                DarkAngelMeshFactory.BuildShell(fairing, 9, true, "DA_WingFairing");
            fairingGo.AddComponent<MeshRenderer>().sharedMaterial = DarkAngelSkinProfile.Plate;

            // Blades along the leading edge.
            for (int i = 0; i < 3; i++)
            {
                float t = 0.25f + i * 0.28f;
                var blade = new GameObject($"DA_LeadingBlade{side}{i}");
                blade.transform.SetParent(i == 0 ? wing.humerus : wing.radius, false);
                blade.transform.localPosition = new Vector3(0f, 0f,
                    (i == 0 ? 0.5f : (i - 0.5f) * 0.45f) * armLength);
                blade.transform.localRotation = Quaternion.Euler(-96f, 0f, 0f);
                blade.AddComponent<MeshFilter>().sharedMesh =
                    DarkAngelMeshFactory.BuildSpike(h * (0.058f - i * 0.010f), h * 0.0065f, 0.2f, 5, "DA_Blade");
                blade.AddComponent<MeshRenderer>().sharedMaterial = DarkAngelSkinProfile.Plate;
            }
        }

        private static void Piston(Transform bone, string name, float length, float radius, float chordSign)
        {
            for (int i = 0; i < 2; i++)
            {
                float offset = (i == 0 ? 1f : -1f) * radius * 1.9f;
                var rod = new GameObject($"{name}_{i}");
                rod.transform.SetParent(bone, false);
                rod.transform.localPosition = new Vector3(offset * chordSign, -radius * 1.4f, length * 0.12f);
                rod.AddComponent<MeshFilter>().sharedMesh = DarkAngelMeshFactory.BuildShell(
                    new List<DarkAngelMeshFactory.Station>
                    {
                        new DarkAngelMeshFactory.Station(Vector3.zero, radius, radius, 0.9f),
                        new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, length * 0.45f), radius * 0.62f, radius * 0.62f, 0.9f),
                        new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, length), radius * 0.5f, radius * 0.5f, 0.9f),
                    }, 6, true, name);
                rod.AddComponent<MeshRenderer>().sharedMaterial = DarkAngelSkinProfile.Machined;
            }
        }

        // ── membrane ─────────────────────────────────────────────────────────────

        /// <summary>
        /// Builds one skinned mesh spanning every finger gap. Each vertex is weighted to
        /// the two segments of the finger on either side of it, so a spread, a fold or a
        /// lagging fingertip all stretch the skin correctly.
        /// </summary>
        private static SkinnedMeshRenderer BuildMembrane(DarkAngelSkinRig.Wing wing, float h,
                                                         string side, int quality)
        {
            var host = new GameObject("DA_Membrane" + side);
            host.transform.SetParent(wing.root, false);

            int across = quality >= 2 ? 7 : quality == 1 ? 5 : 4;
            int along = quality >= 2 ? 9 : quality == 1 ? 7 : 5;

            var bones = new List<Transform>();
            var bindposes = new List<Matrix4x4>();
            var verts = new List<Vector3>();
            var uvs = new List<Vector2>();
            var weights = new List<BoneWeight>();
            var tris = new List<int>();

            Matrix4x4 toLocal = host.transform.worldToLocalMatrix;

            int BoneIndex(Transform t)
            {
                int existing = bones.IndexOf(t);
                if (existing >= 0)
                {
                    return existing;
                }
                bones.Add(t);
                bindposes.Add(t.worldToLocalMatrix * host.transform.localToWorldMatrix);
                return bones.Count - 1;
            }

            // Panels between neighbouring fingers, then the arm panel that ties the
            // innermost finger back to the shoulder.
            for (int panel = 0; panel < Fingers; panel++)
            {
                bool armPanel = panel == Fingers - 1;
                Transform aProx = wing.fingerProximal[panel];
                Transform aDist = wing.fingerDistal[panel];
                Transform bProx = armPanel ? wing.humerus : wing.fingerProximal[panel + 1];
                Transform bDist = armPanel ? wing.radius : wing.fingerDistal[panel + 1];

                float aLenProx = ProximalLength[panel] * h;
                float aLenDist = DistalLength[panel] * h;
                float bLenProx = armPanel ? 0f : ProximalLength[panel + 1] * h;
                float bLenDist = armPanel ? 0f : DistalLength[panel + 1] * h;

                int ia0 = BoneIndex(aProx), ia1 = BoneIndex(aDist);
                int ib0 = BoneIndex(bProx), ib1 = BoneIndex(bDist);

                // Dragon wings are scalloped: the free edge sags in between fingers.
                // Uneven scallops: identical arcs between every finger look stamped.
                float scallop = armPanel ? 0.10f : Mathf.Lerp(0.30f, 0.20f, panel / (float)(Fingers - 1));
                scallop *= 0.82f + Mathf.Abs(Mathf.Sin(panel * 23.7f + (wing.isLeft ? 0f : 1.3f))) * 0.36f;
                int start = verts.Count;

                for (int r = 0; r <= along; r++)
                {
                    float rr = r / (float)along;
                    for (int a = 0; a <= across; a++)
                    {
                        float aa = a / (float)across;
                        float rEff = rr * (1f - scallop * Mathf.Sin(aa * Mathf.PI));

                        Vector3 pa = RibPoint(aProx, aDist, aLenProx, aLenDist, rEff);
                        Vector3 pb = armPanel
                            ? Vector3.Lerp(wing.carpus.position, wing.root.position, rEff * 0.92f)
                            : RibPoint(bProx, bDist, bLenProx, bLenDist, rEff);

                        Vector3 world = Vector3.Lerp(pa, pb, aa);
                        // Slack: real membrane is never a taut plane between the spars.
                        // Real membrane bellies out between the spars instead of
                        // stretching flat like a sail on a frame.
                        float slack = Mathf.Sin(aa * Mathf.PI) * Mathf.Sin(rEff * Mathf.PI) * h * 0.055f;
                        world -= wing.root.up * slack;

                        verts.Add(toLocal.MultiplyPoint3x4(world));
                        uvs.Add(new Vector2(aa, rEff));

                        float split = Mathf.SmoothStep(0f, 1f, Mathf.InverseLerp(0.42f, 0.72f, rEff));
                        weights.Add(new BoneWeight
                        {
                            boneIndex0 = ia0, weight0 = (1f - aa) * (1f - split),
                            boneIndex1 = ia1, weight1 = (1f - aa) * split,
                            boneIndex2 = ib0, weight2 = aa * (1f - split),
                            boneIndex3 = ib1, weight3 = aa * split,
                        });
                    }
                }

                // Solidify: a second layer under the first, stitched round the rim.
                // A membrane with no thickness shows a zero-width edge wherever the
                // silhouette turns, and that razor edge is pure computer graphics.
                int layerVerts = verts.Count - start;
                Vector3 thickness = host.transform.InverseTransformDirection(-wing.root.up) * (h * 0.0060f);
                int stridePlan = across + 1;
                for (int v = 0; v < layerVerts; v++)
                {
                    // Thick where the skin wraps a spar, thin in the open span and at
                    // the free edge — a membrane of constant thickness is a sheet of
                    // card, and it shows on every silhouette.
                    float aa = (v % stridePlan) / (float)across;
                    float rr = (v / stridePlan) / (float)along;
                    float nearSpar = 1f - Mathf.Sin(aa * Mathf.PI);
                    float taper = Mathf.Lerp(0.35f, 1f, nearSpar) * Mathf.Lerp(1f, 0.45f, rr);
                    verts.Add(verts[start + v] + thickness * taper);
                    uvs.Add(uvs[start + v]);
                    weights.Add(weights[start + v]);
                }

                int stride = across + 1;
                int under = start + layerVerts;
                for (int r = 0; r < along; r++)
                {
                    for (int a = 0; a < across; a++)
                    {
                        int v0 = start + r * stride + a;
                        int v1 = v0 + 1;
                        int v2 = v0 + stride;
                        int v3 = v2 + 1;
                        tris.Add(v0); tris.Add(v2); tris.Add(v3);
                        tris.Add(v0); tris.Add(v3); tris.Add(v1);

                        int u0 = under + r * stride + a;
                        int u1 = u0 + 1;
                        int u2 = u0 + stride;
                        int u3 = u2 + 1;
                        tris.Add(u0); tris.Add(u3); tris.Add(u2);
                        tris.Add(u0); tris.Add(u1); tris.Add(u3);
                    }
                }

                // Rim walls along all four borders of the panel.
                void Wall(int topA, int topB)
                {
                    int bottomA = topA + layerVerts;
                    int bottomB = topB + layerVerts;
                    tris.Add(topA); tris.Add(bottomA); tris.Add(bottomB);
                    tris.Add(topA); tris.Add(bottomB); tris.Add(topB);
                }
                for (int a = 0; a < across; a++)
                {
                    Wall(start + a + 1, start + a);                                     // root edge
                    Wall(start + along * stride + a, start + along * stride + a + 1);    // free edge
                }
                for (int r = 0; r < along; r++)
                {
                    Wall(start + r * stride, start + (r + 1) * stride);                          // leading rib
                    Wall(start + (r + 1) * stride + across, start + r * stride + across);        // trailing rib
                }
            }

            var mesh = new Mesh { name = "DA_MembraneMesh" + side };
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.boneWeights = weights.ToArray();
            mesh.bindposes = bindposes.ToArray();
            mesh.RecalculateNormals();
            mesh.RecalculateTangents();
            mesh.RecalculateBounds();

            var smr = host.AddComponent<SkinnedMeshRenderer>();
            smr.sharedMesh = mesh;
            smr.bones = bones.ToArray();
            smr.rootBone = wing.root;
            smr.sharedMaterial = DarkAngelSkinProfile.Membrane;
            smr.updateWhenOffscreen = true;
            // Bindpose-derived bounds on a runtime skin come out wildly oversized,
            // which throws off every bounds query in the game (camera framing included).
            smr.localBounds = mesh.bounds;
            smr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.TwoSided;
            return smr;
        }

        /// <summary>World point a fraction <paramref name="r"/> along a two-segment finger.</summary>
        private static Vector3 RibPoint(Transform proximal, Transform distal,
                                        float proximalLength, float distalLength, float r)
        {
            float total = proximalLength + distalLength;
            float travel = r * total;
            if (travel <= proximalLength || distal == null)
            {
                return proximal.TransformPoint(new Vector3(0f, 0f, travel));
            }
            return distal.TransformPoint(new Vector3(0f, 0f, travel - proximalLength));
        }
    }
}
