using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Assembles the Dark Angel mythic skin over an athlete: obsidian armour fitted to
    /// the body's own bones, two four-segment wing chains carrying a membrane and a
    /// hundred layered flight feathers, and a floating halo.
    ///
    /// Placement is done in world space against the character frame measured by
    /// <see cref="DarkAngelSkeleton"/> and only then parented to a bone, so the skin
    /// fits whichever skeleton is actually driving the visible mesh — the procedural
    /// driver rig or a retargeted skinned body — and every dimension below is a
    /// fraction of the athlete's real stature in metres.
    ///
    /// Nothing here animates: the builder authors the spread rest pose and
    /// <see cref="DarkAngelWingAnimator"/> takes it from there.
    /// </summary>
    public static class DarkAngelSkinBuilder
    {
        public const string SkinRootName = "DarkAngelSkin";

        private static readonly string[] HideParts =
        {
            "LeftKitStripe", "RightKitStripe", "RaceBib", "BibNumberBarA", "BibNumberBarB",
            "ChestPanel", "Hair", "HairBack", "Ponytail", "HairBand",
            "LeftWristband", "RightWristband", "LeftEar", "RightEar",
        };

        /// <summary>
        /// Face and hair sub-meshes to switch off entirely. The mask covers the face
        /// geometrically, but eyes, lashes and hair cards keep catching light through
        /// the visor slot and read as a person wearing a costume rather than as a
        /// creature — and they are separate renderers on every body we ship.
        /// </summary>
        private static readonly string[] HideFragments =
        {
            "eye", "lash", "brow", "hair", "teeth", "tongue", "beard", "stubble",
        };

        /// <summary>Builds the skin. Returns null when no usable skeleton was found.</summary>
        public static DarkAngelSkinRig Build(AthleteProceduralAnimation anim, int qualityPreset = 2)
        {
            var skeleton = DarkAngelSkeleton.Resolve(anim);
            if (skeleton == null)
            {
                return null;
            }

            var rig = new DarkAngelSkinRig { skeleton = skeleton, unit = skeleton.height };

            var existing = anim.transform.Find(SkinRootName);
            if (existing != null)
            {
                Discard(existing);
            }
            var root = new GameObject(SkinRootName).transform;
            root.SetParent(anim.transform, false);
            rig.skinRoot = root;

            BuildArmour(rig, skeleton);
            rig.left = BuildWing(rig, skeleton, isLeft: true, quality: qualityPreset);
            rig.right = BuildWing(rig, skeleton, isLeft: false, quality: qualityPreset);
            BuildHalo(rig, skeleton, anim, qualityPreset);
            rig.mantle = DarkAngelMantle.Build(rig, skeleton, qualityPreset);
            Shroud(anim, rig);

            return rig;
        }

        /// <summary>Removes the skin and restores the athlete's own materials.</summary>
        public static void Unbuild(DarkAngelSkinRig rig)
        {
            if (rig == null)
            {
                return;
            }

            foreach (var r in rig.hiddenRenderers)
            {
                if (r != null) r.enabled = true;
            }
            rig.hiddenRenderers.Clear();

            foreach (var pair in rig.shroudedRenderers)
            {
                if (pair.Key != null) pair.Key.sharedMaterials = pair.Value;
            }
            rig.shroudedRenderers.Clear();

            foreach (var part in rig.parts)
            {
                Discard(part);
            }
            rig.parts.Clear();
            Discard(rig.skinRoot);
            rig.skinRoot = null;
            rig.halo = null;
            rig.left = null;
            rig.right = null;
        }

        private static void Discard(Transform t)
        {
            if (t == null)
            {
                return;
            }
            var go = t.gameObject;
            if (Application.isPlaying) Object.Destroy(go); else Object.DestroyImmediate(go);
        }

        // ── armour ───────────────────────────────────────────────────────────────

        private static void BuildArmour(DarkAngelSkinRig rig, DarkAngelSkeleton sk)
        {
            float h = sk.height;
            Vector3 hipP = sk.hip.position;
            Vector3 chestP = sk.chest.position;
            Vector3 neckP = sk.neck != null ? sk.neck.position : chestP + sk.up * (h * 0.11f);

            // ── cuirass ──────────────────────────────────────────────────────────
            // Five stations from the pelvis to the collarbone. Widths clear the body
            // by ~2 cm so the plate reads as armour worn over it, not as the torso.
            Vector3 bottom = hipP + sk.up * (h * 0.005f) + sk.forward * (h * 0.004f);
            Vector3 top = neckP + sk.up * (h * 0.010f);
            // The breastplate stops at the ribs; the belly below it is articulated, the
            // way real armour has to be for the wearer to bend. One shell from hip to
            // collar is a barrel, and a barrel is what makes a torso look extruded.
            Vector3 ribs = Vector3.Lerp(bottom, top, 0.40f);
            float[] halfWidth = { 0.090f, 0.098f, 0.108f, 0.110f, 0.098f };
            float[] halfDepth = { 0.059f, 0.064f, 0.067f, 0.065f, 0.053f };
            float[] round = { 0.40f, 0.34f, 0.30f, 0.30f, 0.34f };
            var cuirass = new List<DarkAngelMeshFactory.Station>(halfWidth.Length);
            float torsoLength = Vector3.Distance(ribs, top);
            for (int i = 0; i < halfWidth.Length; i++)
            {
                float t = i / (float)(halfWidth.Length - 1);
                cuirass.Add(new DarkAngelMeshFactory.Station(
                    new Vector3(0f, 0f, t * torsoLength), halfWidth[i] * h, halfDepth[i] * h, round[i]));
            }
            Transform torsoBone = sk.torso != null ? sk.torso : sk.chest;
            Piece(rig, torsoBone, "DA_Cuirass",
                  DarkAngelMeshFactory.BuildShell(cuirass, 12, true, "DA_Cuirass"),
                  ribs, sk.Aim(top - ribs), DarkAngelSkinProfile.Plate);

            // Belly lames, riding up under the breastplate.
            LameStack(rig, torsoBone, "DA_Abdomen", sk, bottom, ribs,
                      h * 0.082f, h * 0.092f, 3, DarkAngelSkinProfile.Plate);

            // Keel: the raised ridge down the centre of the chest that every breastplate
            // has, and the highlight that finally gives the torso a direction.
            var keel = new List<DarkAngelMeshFactory.Station>
            {
                new DarkAngelMeshFactory.Station(Vector3.zero, h * 0.016f, h * 0.008f, 0.6f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, torsoLength * 0.45f),
                                                 h * 0.020f, h * 0.013f, 0.55f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, torsoLength * 0.52f),
                                                 h * 0.011f, h * 0.006f, 0.5f),
            };
            // Stops short of the sternum so the sigil keeps the middle of the chest.
            Piece(rig, torsoBone, "DA_Keel",
                  DarkAngelMeshFactory.BuildShell(keel, 7, true, "DA_Keel"),
                  ribs + sk.forward * (h * 0.058f), sk.Aim(top - ribs),
                  DarkAngelSkinProfile.Machined);

            // Spine thorns down the back.
            for (int i = 0; i < 5; i++)
            {
                float t = i / 4f;
                Vector3 at = Vector3.Lerp(bottom, top, Mathf.Lerp(0.36f, 0.92f, t)) -
                             sk.forward * (h * Mathf.Lerp(0.062f, 0.048f, t));
                Piece(rig, sk.torso != null ? sk.torso : sk.chest, "DA_SpineThorn" + i,
                      Spike(h * Mathf.Lerp(0.070f, 0.034f, t), h * 0.012f),
                      at, sk.Aim(sk.up * 0.72f - sk.forward * 0.7f), DarkAngelSkinProfile.Plate);
            }

            // Chest sigil and the veins bleeding out of it.
            Vector3 sternum = Vector3.Lerp(bottom, top, 0.70f) + sk.forward * (h * 0.066f);
            rig.chestSigil = Piece(rig, sk.chest, "DA_ChestSigil",
                DarkAngelMeshFactory.BuildQuad(h * 0.125f, h * 0.096f, "DA_ChestSigil"),
                sternum, Quaternion.LookRotation(sk.forward, sk.up),
                DarkAngelSkinProfile.Sigil, accent: true);

            for (int i = 0; i < 6; i++)
            {
                float side = i % 2 == 0 ? 1f : -1f;
                int row = i / 2;
                Vector3 at = sternum + sk.right * (side * h * 0.032f) - sk.up * (row * h * 0.042f)
                           - sk.forward * (h * 0.002f);
                Piece(rig, sk.chest, "DA_Vein" + i, Spike(h * (0.070f - row * 0.015f), h * 0.004f),
                      at, sk.Aim(sk.right * side * 0.75f - sk.up * (0.55f + row * 0.2f)),
                      DarkAngelSkinProfile.Glow, accent: true);
            }

            // Faulds over the pelvis and a gorget at the throat: without them the
            // bare under-suit reads as nudity between cuirass, cuisses and helm.
            Vector3 faulds = hipP + sk.up * (h * 0.012f);
            LameStack(rig, sk.hip, "DA_Faulds", sk,
                      faulds, faulds - sk.up * (h * 0.085f), h * 0.098f, h * 0.086f, 3,
                      DarkAngelSkinProfile.PlateCoarse);
            for (int i = 0; i < 2; i++)
            {
                float side = i == 0 ? 1f : -1f;
                Vector3 from = faulds + sk.right * (side * h * 0.058f) - sk.up * (h * 0.030f);
                LimbShell(rig, sk.hip, "DA_Tasset" + i, sk,
                          from, from - sk.up * (h * 0.085f) + sk.right * (side * h * 0.012f),
                          h * 0.045f, h * 0.038f, DarkAngelSkinProfile.PlateCoarse);
            }
            if (sk.neck != null)
            {
                // The gorget runs right up under the hood: a bare strip of neck between
                // collar and helmet is where a costume always shows.
                Vector3 throat = neckP - sk.up * (h * 0.020f);
                LameStack(rig, sk.neck, "DA_Gorget", sk,
                          throat, throat + sk.up * (h * 0.098f), h * 0.060f, h * 0.046f, 2,
                          DarkAngelSkinProfile.PlateFine);
            }

            Border(rig, sk.torso != null ? sk.torso : sk.chest, "DA_CuirassHem", sk,
                   bottom, top - bottom, h * 0.064f, h * 0.016f, DarkAngelSkinProfile.Machined);
            Border(rig, sk.torso != null ? sk.torso : sk.chest, "DA_CuirassCollar", sk,
                   Vector3.Lerp(bottom, top, 0.92f), top - bottom, h * 0.100f, h * 0.014f,
                   DarkAngelSkinProfile.Machined);

            // Glowing seams down the cuirass — two diagonals off the sigil.
            for (int i = 0; i < 2; i++)
            {
                float side = i == 0 ? 1f : -1f;
                Vector3 a = sternum + sk.right * (side * h * 0.030f) + sk.up * (h * 0.010f);
                Vector3 b = Vector3.Lerp(bottom, top, 0.16f) + sk.right * (side * h * 0.070f)
                          + sk.forward * (h * 0.045f);
                Trim(rig, sk.torso != null ? sk.torso : sk.chest, "DA_TrimTorso" + i, sk, a, b, h * 0.0016f);
            }

            // Yoke across the upper back. Under all the plating the body is still a
            // sprinter's — narrow-shouldered and light — and that silhouette reads as a
            // person in a costume however good the armour is. The mass has to change.
            if (sk.upperArmL != null && sk.upperArmR != null)
            {
                Vector3 shoulderLine = (sk.upperArmL.position + sk.upperArmR.position) * 0.5f;
                Vector3 yokeFrom = sk.upperArmR.position + sk.up * (h * 0.020f) - sk.forward * (h * 0.020f);
                Vector3 yokeTo = sk.upperArmL.position + sk.up * (h * 0.020f) - sk.forward * (h * 0.020f);
                float span = Vector3.Distance(yokeFrom, yokeTo);
                var yoke = new List<DarkAngelMeshFactory.Station>
                {
                    new DarkAngelMeshFactory.Station(Vector3.zero, h * 0.030f, h * 0.034f, 0.5f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, span * 0.30f), h * 0.048f, h * 0.052f, 0.45f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, span * 0.50f), h * 0.052f, h * 0.056f, 0.45f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, span * 0.70f), h * 0.048f, h * 0.052f, 0.45f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, span), h * 0.030f, h * 0.034f, 0.5f),
                };
                Piece(rig, sk.chest, "DA_Yoke",
                      DarkAngelMeshFactory.BuildShell(yoke, 10, true, "DA_Yoke"),
                      yokeFrom, sk.Aim(yokeTo - yokeFrom), DarkAngelSkinProfile.Plate);

                // Dorsal ridge running from the yoke down the spine.
                Vector3 ridgeTop = shoulderLine - sk.forward * (h * 0.052f) - sk.up * (h * 0.010f);
                LameStack(rig, sk.chest, "DA_DorsalRidge", sk,
                          ridgeTop, ridgeTop - sk.up * (h * 0.130f),
                          h * 0.030f, h * 0.022f, 3, DarkAngelSkinProfile.PlateCoarse);
            }

            BuildLimbArmour(rig, sk, left: true);
            BuildLimbArmour(rig, sk, left: false);
            BuildHelm(rig, sk);
        }

        private static void BuildLimbArmour(DarkAngelSkinRig rig, DarkAngelSkeleton sk, bool left)
        {
            float h = sk.height;
            // sk.right is the athlete's right, so the left limb's outward direction is
            // the negative one — getting this backwards mirrors the whole set.
            float sign = left ? -1f : 1f;
            string side = left ? "L" : "R";
            Transform shoulder = left ? sk.shoulderL : sk.shoulderR;
            Transform upperArm = left ? sk.upperArmL : sk.upperArmR;
            Transform foreArm = left ? sk.foreArmL : sk.foreArmR;
            Transform hand = left ? sk.handL : sk.handR;
            Transform thigh = left ? sk.thighL : sk.thighR;
            Transform shin = left ? sk.shinL : sk.shinR;
            Transform foot = left ? sk.footL : sk.footR;

            // ── pauldron ─────────────────────────────────────────────────────────
            if (upperArm != null)
            {
                Vector3 joint = upperArm.position;
                Vector3 outward = (sk.right * sign).normalized;
                Vector3 from = joint - outward * (h * 0.012f) + sk.up * (h * 0.028f);
                Vector3 to = joint + outward * (h * 0.075f) - sk.up * (h * 0.055f);
                // A spaulder of three lames: a single cone over the deltoid is the
                // shape a modelling package makes, not the shape a smith makes.
                Transform copBone = shoulder != null ? shoulder : upperArm;
                LameStack(rig, copBone, "DA_Pauldron" + side, sk, from, to,
                          h * 0.052f, h * 0.030f, 3, DarkAngelSkinProfile.Plate);

                // The left shoulder carries a third horn — a deliberate asymmetry, so
                // the two halves of the character can never read as a mirror.
                int horns = left ? 3 : 2;
                for (int i = 0; i < horns; i++)
                {
                    Vector3 at = joint + outward * (h * (0.015f + i * 0.026f)) + sk.up * (h * 0.040f)
                               - sk.forward * (h * 0.012f);
                    Piece(rig, shoulder != null ? shoulder : upperArm, $"DA_PauldronHorn{side}{i}",
                          Spike(h * (0.135f - i * 0.042f), h * (0.011f - i * 0.003f)),
                          at, sk.Aim(sk.up * (0.78f - i * 0.1f) - sk.forward * 0.55f + outward * (0.18f + i * 0.1f)),
                          DarkAngelSkinProfile.Plate);
                }

                Trim(rig, shoulder != null ? shoulder : upperArm, "DA_TrimPauldron" + side, sk,
                     joint + outward * (h * 0.030f) + sk.up * (h * 0.020f) + sk.forward * (h * 0.045f),
                     joint + outward * (h * 0.062f) - sk.up * (h * 0.045f) - sk.forward * (h * 0.030f),
                     h * 0.0016f);

                // Upper-arm sleeve, fitted between shoulder and elbow.
                if (foreArm != null)
                {
                    LimbShell(rig, upperArm, "DA_Rerebrace" + side, sk,
                              Vector3.Lerp(joint, foreArm.position, 0.18f),
                              Vector3.Lerp(joint, foreArm.position, 0.92f),
                              h * 0.033f, h * 0.027f);
                }
            }

            // ── forearm ──────────────────────────────────────────────────────────
            if (foreArm != null && hand != null)
            {
                Vector3 elbow = foreArm.position;
                Vector3 wrist = hand.position;
                LameStack(rig, foreArm, "DA_Vambrace" + side, sk,
                          Vector3.Lerp(elbow, wrist, 0.06f), Vector3.Lerp(elbow, wrist, 0.98f),
                          h * 0.028f, h * 0.022f, 2, DarkAngelSkinProfile.Plate);
                Border(rig, foreArm, "DA_VambraceBorder" + side, sk,
                       Vector3.Lerp(elbow, wrist, 0.06f), wrist - elbow, h * 0.029f, h * 0.008f,
                       DarkAngelSkinProfile.Machined);

                Vector3 blade = Vector3.Lerp(elbow, wrist, 0.12f)
                              + (elbow - wrist).normalized * (h * 0.01f)
                              - sk.forward * (h * 0.020f);
                Piece(rig, foreArm, "DA_ArmBlade" + side, Spike(h * 0.105f, h * 0.009f),
                      blade, sk.Aim((elbow - wrist).normalized * 0.8f - sk.forward * 0.5f),
                      DarkAngelSkinProfile.Plate);
                Strap(rig, foreArm, "DA_ArmStrap" + side, sk,
                      Vector3.Lerp(elbow, wrist, 0.55f), wrist - elbow,
                      h * 0.030f, h * 0.009f, sign);
                Piece(rig, foreArm, "DA_ArmVein" + side, Spike(h * 0.085f, h * 0.004f),
                      Vector3.Lerp(elbow, wrist, 0.35f) - sk.forward * (h * 0.024f),
                      sk.Aim(wrist - elbow), DarkAngelSkinProfile.Glow, accent: true);
            }

            // ── gauntlet claws ───────────────────────────────────────────────────
            if (hand != null && foreArm != null)
            {
                Vector3 down = (hand.position - foreArm.position).normalized;
                LimbShell(rig, hand, "DA_Gauntlet" + side, sk,
                          hand.position - down * (h * 0.012f), hand.position + down * (h * 0.062f),
                          h * 0.030f, h * 0.024f, DarkAngelSkinProfile.PlateFine);

                // One flat manica over the back of the hand instead of a lame per
                // finger: separate finger plates stick out sideways and read as
                // cutlery, and a bare human hand next to a scaled body is the loudest
                // reminder that this is a costume.
                Vector3 backOfHand = hand.position + down * (h * 0.040f) - sk.forward * (h * 0.012f);
                var manica = new List<DarkAngelMeshFactory.Station>
                {
                    new DarkAngelMeshFactory.Station(Vector3.zero, h * 0.030f, h * 0.010f, 0.5f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, h * 0.035f), h * 0.031f, h * 0.011f, 0.45f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, h * 0.062f), h * 0.024f, h * 0.008f, 0.4f),
                };
                Piece(rig, hand, "DA_Manica" + side,
                      DarkAngelMeshFactory.BuildShell(manica, 8, true, "DA_Manica"),
                      backOfHand, sk.Aim(down), DarkAngelSkinProfile.PlateFine);
                for (int i = 0; i < 3; i++)
                {
                    Vector3 at = hand.position + down * (h * 0.042f) + sk.right * (sign * (i - 1) * h * 0.017f);
                    Piece(rig, hand, $"DA_Claw{side}{i}", Spike(h * 0.055f, h * 0.007f),
                          at, sk.Aim(down + sk.right * (sign * (i - 1) * 0.22f) - sk.forward * 0.12f),
                          DarkAngelSkinProfile.Plate);
                }
            }

            // ── legs ─────────────────────────────────────────────────────────────
            if (thigh != null && shin != null)
            {
                LameStack(rig, thigh, "DA_Cuisse" + side, sk,
                          Vector3.Lerp(thigh.position, shin.position, 0.02f),
                          Vector3.Lerp(thigh.position, shin.position, 0.96f),
                          h * 0.050f, h * 0.039f, 3, DarkAngelSkinProfile.PlateCoarse);
                Border(rig, thigh, "DA_CuisseBorder" + side, sk,
                       Vector3.Lerp(thigh.position, shin.position, 0.02f),
                       shin.position - thigh.position, h * 0.051f, h * 0.012f,
                       DarkAngelSkinProfile.Machined);
                Strap(rig, thigh, "DA_ThighStrap" + side, sk,
                      Vector3.Lerp(thigh.position, shin.position, 0.30f),
                      shin.position - thigh.position, h * 0.052f, h * 0.013f, sign);
                Trim(rig, thigh, "DA_TrimCuisse" + side, sk,
                     Vector3.Lerp(thigh.position, shin.position, 0.10f) + sk.forward * (h * 0.042f),
                     Vector3.Lerp(thigh.position, shin.position, 0.88f) + sk.forward * (h * 0.034f),
                     h * 0.0022f);
            }

            if (shin != null && foot != null)
            {
                LameStack(rig, shin, "DA_Greave" + side, sk,
                          Vector3.Lerp(shin.position, foot.position, 0.06f),
                          Vector3.Lerp(shin.position, foot.position, 0.94f),
                          h * 0.038f, h * 0.026f, 3, DarkAngelSkinProfile.PlateCoarse);
                Border(rig, shin, "DA_GreaveBorder" + side, sk,
                       Vector3.Lerp(shin.position, foot.position, 0.06f),
                       foot.position - shin.position, h * 0.039f, h * 0.010f,
                       DarkAngelSkinProfile.Machined);
                Strap(rig, shin, "DA_ShinStrap" + side, sk,
                      Vector3.Lerp(shin.position, foot.position, 0.42f),
                      foot.position - shin.position, h * 0.040f, h * 0.011f, sign);
                Trim(rig, shin, "DA_TrimGreave" + side, sk,
                     Vector3.Lerp(shin.position, foot.position, 0.10f) + sk.forward * (h * 0.030f),
                     Vector3.Lerp(shin.position, foot.position, 0.86f) + sk.forward * (h * 0.022f),
                     h * 0.0022f);
                Vector3 calf = Vector3.Lerp(shin.position, foot.position, 0.16f) - sk.forward * (h * 0.035f);
                Piece(rig, shin, "DA_CalfBlade" + side, Spike(h * 0.090f, h * 0.008f),
                      calf, sk.Aim((shin.position - foot.position).normalized * 0.8f - sk.forward * 0.6f),
                      DarkAngelSkinProfile.Plate);
            }

            if (foot != null && shin != null)
            {
                Vector3 ankle = foot.position;
                Vector3 toe = ankle + sk.forward * (h * 0.125f) - sk.up * (h * 0.030f);
                LimbShell(rig, foot, "DA_Sabaton" + side, sk,
                          ankle - sk.up * (h * 0.004f) - sk.forward * (h * 0.030f), toe,
                          h * 0.040f, h * 0.020f, DarkAngelSkinProfile.PlateCoarse);
                for (int i = 0; i < 2; i++)
                {
                    Piece(rig, foot, $"DA_ToeClaw{side}{i}", Spike(h * 0.040f, h * 0.005f),
                          toe + sk.right * (sign * (i * 2 - 1) * h * 0.012f),
                          sk.Aim(sk.forward - sk.up * 0.25f), DarkAngelSkinProfile.Plate);
                }
            }
        }

        private static void BuildHelm(DarkAngelSkinRig rig, DarkAngelSkeleton sk)
        {
            if (sk.head == null)
            {
                return;
            }

            float h = sk.height;
            Vector3 c = sk.HeadCentre;
            float r = sk.HeadRadius * 1.26f;   // clearance over the skull

            // Skull shell: jaw line to crown, widest at the temples.
            var helm = new List<DarkAngelMeshFactory.Station>();
            float[] w = { 0.68f, 1.08f, 1.24f, 1.16f, 0.72f };
            float[] d = { 0.70f, 1.10f, 1.26f, 1.16f, 0.66f };
            Vector3 from = c - sk.up * (r * 1.10f);
            Vector3 to = c + sk.up * (r * 1.15f);
            float len = Vector3.Distance(from, to);
            for (int i = 0; i < w.Length; i++)
            {
                float t = i / (float)(w.Length - 1);
                helm.Add(new DarkAngelMeshFactory.Station(
                    new Vector3(0f, 0f, t * len), w[i] * r, d[i] * r, 0.6f));
            }
            Piece(rig, sk.head, "DA_Helm", DarkAngelMeshFactory.BuildShell(helm, 9, true, "DA_Helm"),
                  from, sk.Aim(to - from), DarkAngelSkinProfile.PlateFine);

            // Hood: a closed shell lofted front-to-back over the whole skull. The
            // vertical helm alone leaves gaps at the jaw and temples, and a face
            // showing through armour is the one thing a profile shot never forgives.
            var hood = new List<DarkAngelMeshFactory.Station>();
            Vector3 nape = c - sk.forward * (r * 1.10f);
            // A skull, not an egg: broad cranium, a pinch behind the brow, then a
            // muzzle that narrows and drops away. The head is where the eye lands
            // first, so a featureless ovoid there undoes the whole body.
            Vector3 browFront = c + sk.forward * (r * 1.70f);
            float hoodLen = Vector3.Distance(nape, browFront);
            float[] hw = { 0.42f, 1.02f, 1.22f, 1.06f, 0.74f, 0.46f };
            float[] hh = { 0.50f, 1.10f, 1.24f, 0.98f, 0.66f, 0.40f };
            float[] drop = { 0.02f, 0.00f, -0.02f, 0.06f, 0.16f, 0.26f };
            float[] hoodRound = { 0.55f, 0.6f, 0.55f, 0.4f, 0.3f, 0.25f };
            for (int i = 0; i < hw.Length; i++)
            {
                float t = i / (float)(hw.Length - 1);
                hood.Add(new DarkAngelMeshFactory.Station(
                    new Vector3(0f, -drop[i] * r, t * hoodLen),
                    hw[i] * r, hh[i] * r, hoodRound[i]));
            }
            Piece(rig, sk.head, "DA_Hood", DarkAngelMeshFactory.BuildShell(hood, 9, true, "DA_Hood"),
                  nape, sk.Aim(browFront - nape), DarkAngelSkinProfile.PlateFine);

            // Face plate: a curved mask that stands proud of the face, brow to chin,
            // beaked at the nose line. Built station by station in world space so it
            // wraps the face instead of sinking into the skull.
            Vector3 browPoint = c + sk.up * (r * 0.48f) + sk.forward * (r * 0.74f);
            Vector3 nose = c - sk.up * (r * 0.10f) + sk.forward * (r * 1.34f);
            Vector3 chin = c - sk.up * (r * 0.74f) + sk.forward * (r * 0.74f);
            var visor = new List<DarkAngelMeshFactory.Station>();
            Vector3[] spine = { browPoint, Vector3.Lerp(browPoint, nose, 0.6f), nose,
                                Vector3.Lerp(nose, chin, 0.55f), chin };
            float[] vw = { 1.22f, 1.30f, 1.14f, 0.90f, 0.52f };
            float[] vd = { 0.50f, 0.60f, 0.62f, 0.50f, 0.28f };
            float travelled = 0f;
            for (int i = 0; i < spine.Length; i++)
            {
                if (i > 0)
                {
                    travelled += Vector3.Distance(spine[i - 1], spine[i]);
                }
                visor.Add(new DarkAngelMeshFactory.Station(
                    new Vector3(0f, 0f, travelled), vw[i] * r, vd[i] * r, 0.18f));
            }
            rig.visor = Piece(rig, sk.head, "DA_Visor",
                              DarkAngelMeshFactory.BuildShell(visor, 7, true, "DA_Visor"),
                              browPoint, sk.Aim(chin - browPoint), DarkAngelSkinProfile.PlateFine);

            // Brow ridge: the heavy bar every predator skull carries over its eyes,
            // and the thing that turns a smooth head into a face with an expression.
            var brow = new List<DarkAngelMeshFactory.Station>
            {
                new DarkAngelMeshFactory.Station(Vector3.zero, r * 0.20f, r * 0.16f, 0.4f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, r * 0.62f), r * 0.26f, r * 0.21f, 0.35f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, r * 1.24f), r * 0.20f, r * 0.16f, 0.4f),
            };
            Piece(rig, sk.head, "DA_BrowRidge",
                  DarkAngelMeshFactory.BuildShell(brow, 7, true, "DA_BrowRidge"),
                  c + sk.right * (-r * 0.62f) + sk.up * (r * 0.30f) + sk.forward * (r * 0.72f),
                  sk.Aim(sk.right), DarkAngelSkinProfile.PlateFine);

            // Eye slits under the brow. A creature with no eyes is a prop; two lit
            // slots are enough to make the mask look back at you.
            for (int i = 0; i < 2; i++)
            {
                float eyeSide = i == 0 ? 1f : -1f;
                // Sat on the outside of the mask, above the muzzle line — tucked under
                // the brow they simply never survive to the camera.
                // Built as a short cone driven out through the skull rather than a flat
                // card laid on it: a quad placed by eye keeps ending up inside the
                // geometry, a cone always breaks the surface.
                Vector3 outward = (sk.forward * 0.62f + sk.right * (eyeSide * 0.95f) + sk.up * 0.18f).normalized;
                Piece(rig, sk.head, "DA_Eye" + i,
                      DarkAngelMeshFactory.BuildSpike(r * 0.30f, r * 0.15f, 0.05f, 6, "DA_Eye"),
                      c + sk.right * (eyeSide * r * 1.02f) + sk.up * (r * 0.46f) + sk.forward * (r * 0.66f),
                      sk.Aim(outward), DarkAngelSkinProfile.Halo, accent: true);
            }

            // Lower jaw, hinged back under the ear line.
            LimbShell(rig, sk.head, "DA_Jaw", sk,
                      c - sk.up * (r * 0.62f) - sk.forward * (r * 0.30f),
                      c - sk.up * (r * 0.78f) + sk.forward * (r * 1.18f),
                      r * 0.62f, r * 0.30f, DarkAngelSkinProfile.PlateFine);

            // Jaw guards closing the sides of the head — a profile view is where an
            // uncovered face gives the whole helmet away.
            for (int i = 0; i < 2; i++)
            {
                float jawSide = i == 0 ? 1f : -1f;
                LimbShell(rig, sk.head, "DA_JawGuard" + i, sk,
                          c + sk.right * (jawSide * r * 0.72f) - sk.up * (r * 0.34f) - sk.forward * (r * 0.42f),
                          c + sk.right * (jawSide * r * 0.56f) - sk.up * (r * 0.86f) + sk.forward * (r * 0.46f),
                          r * 0.34f, r * 0.22f, DarkAngelSkinProfile.PlateFine);
            }

            // Cheek wings flaring back off the mask.
            for (int i = 0; i < 2; i++)
            {
                float cheekSide = i == 0 ? 1f : -1f;
                Piece(rig, sk.head, "DA_Cheek" + i, Spike(h * 0.085f, h * 0.009f),
                      c + sk.right * (cheekSide * r * 0.92f) - sk.up * (r * 0.34f) + sk.forward * (r * 0.28f),
                      sk.Aim(-sk.forward * 0.8f + sk.right * (cheekSide * 0.5f) - sk.up * 0.25f),
                      DarkAngelSkinProfile.Plate);
            }

            // The one bright thing on the face.
            Piece(rig, sk.head, "DA_MaskSigil",
                  DarkAngelMeshFactory.BuildQuad(r * 1.05f, r * 1.25f, "DA_MaskSigil"),
                  c + sk.forward * (r * 1.30f) + sk.up * (r * 0.04f),
                  Quaternion.LookRotation(sk.forward, sk.up),
                  DarkAngelSkinProfile.Sigil, accent: true);

            // Crown: four horns swept back off the temples.
            for (int i = 0; i < 4; i++)
            {
                float side = i < 2 ? 1f : -1f;
                int rank = i % 2;
                Vector3 at = c + sk.right * (side * r * (0.55f + rank * 0.28f))
                               + sk.up * (r * (0.62f - rank * 0.22f))
                               - sk.forward * (r * 0.30f);
                Piece(rig, sk.head, "DA_Crown" + i,
                      Spike(h * (0.150f - rank * 0.042f), h * (0.014f - rank * 0.003f)),
                      at, sk.Aim(sk.up * (0.80f - rank * 0.12f) - sk.forward * (0.5f + rank * 0.12f)
                                 + sk.right * (side * (0.22f + rank * 0.16f))),
                      DarkAngelSkinProfile.Plate);
            }
        }

        /// <summary>
        /// A hair-thin emissive rod run along an edge of a plate. Cheap, and it is what
        /// keeps black armour from reading as a silhouette-less blob in dark scenes.
        /// </summary>
        private static void Trim(DarkAngelSkinRig rig, Transform bone, string name,
                                 DarkAngelSkeleton sk, Vector3 from, Vector3 to, float radius)
        {
            float len = Vector3.Distance(from, to);
            if (len < 1e-4f || bone == null)
            {
                return;
            }
            var stations = new List<DarkAngelMeshFactory.Station>
            {
                new DarkAngelMeshFactory.Station(Vector3.zero, radius, radius, 1f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, len * 0.5f), radius * 1.15f, radius * 1.15f, 1f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, len), radius * 0.6f, radius * 0.6f, 1f),
            };
            Piece(rig, bone, name, DarkAngelMeshFactory.BuildShell(stations, 5, true, name),
                  from, sk.Aim(to - from), DarkAngelSkinProfile.Glow, accent: true);
        }

        /// <summary>
        /// A limb covered in overlapping lames instead of one smooth tube. Real armour
        /// is made of plates that slide over each other, and the shadow line under each
        /// lip is what stops a leg guard reading as an extruded cylinder.
        /// </summary>
        private static void LameStack(DarkAngelSkinRig rig, Transform bone, string name,
                                      DarkAngelSkeleton sk, Vector3 from, Vector3 to,
                                      float radiusFrom, float radiusTo, int lames, Material material)
        {
            // Damage: armour that has been used is never a complete matched set.
            int damaged = Mathf.Abs(name.GetHashCode()) % (lames + 3);
            for (int i = 0; i < lames; i++)
            {
                if (i == damaged && lames > 2)
                {
                    continue;   // this plate is simply gone
                }
                float a = i / (float)lames;
                float b = (i + 1.28f) / lames;   // overlap the plate below
                Vector3 lameFrom = Vector3.Lerp(from, to, a);
                Vector3 lameTo = Vector3.Lerp(from, to, Mathf.Min(b, 1f));
                float rA = Mathf.Lerp(radiusFrom, radiusTo, a);
                float rB = Mathf.Lerp(radiusFrom, radiusTo, Mathf.Min(b, 1f));

                float len = Vector3.Distance(lameFrom, lameTo);
                if (len < 1e-4f)
                {
                    continue;
                }
                var stations = new List<DarkAngelMeshFactory.Station>
                {
                    // The lip flares slightly where it laps over the plate beneath —
                    // enough for a shadow line, not enough to stripe the body.
                    new DarkAngelMeshFactory.Station(Vector3.zero, rA * 1.018f, rA * 0.965f, 0.5f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, len * 0.18f), rA, rA * 0.92f, 0.5f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, len * 0.82f),
                        Mathf.Lerp(rA, rB, 0.82f), Mathf.Lerp(rA, rB, 0.82f) * 0.92f, 0.5f),
                    new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, len), rB * 0.97f, rB * 0.89f, 0.5f),
                };
                Piece(rig, bone, $"{name}{i}",
                      DarkAngelMeshFactory.BuildShell(stations, 9, true, name),
                      lameFrom, sk.Aim(lameTo - lameFrom), material);

                // A dark gasket just under the lip. Plates that meet skin with no
                // contact shadow look glued on rather than strapped down.
                Border(rig, bone, $"{name}Gasket{i}", sk, lameFrom, lameTo - lameFrom,
                       rA * 0.972f, len * 0.06f, DarkAngelSkinProfile.UnderSuit);
            }
        }

        /// <summary>
        /// A raised border running round the edge of a plate. Armour edges are rolled or
        /// riveted, never knife-sharp, and the highlight the roll catches is most of
        /// what reads as "made of metal" at a distance.
        /// </summary>
        private static void Border(DarkAngelSkinRig rig, Transform bone, string name,
                                   DarkAngelSkeleton sk, Vector3 at, Vector3 along,
                                   float radius, float thickness, Material material)
        {
            Vector3 dir = along.sqrMagnitude > 1e-8f ? along.normalized : sk.up;
            var stations = new List<DarkAngelMeshFactory.Station>
            {
                new DarkAngelMeshFactory.Station(Vector3.zero, radius * 0.99f, radius * 0.93f, 0.55f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, thickness * 0.5f),
                                                 radius * 1.06f, radius * 1.0f, 0.55f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, thickness), radius * 0.99f, radius * 0.93f, 0.55f),
            };
            Piece(rig, bone, name, DarkAngelMeshFactory.BuildShell(stations, 12, true, name),
                  at, sk.Aim(dir), material);
        }

        /// <summary>
        /// A strap with its buckle. Armour is held on by something, and the little
        /// leather-and-metal fittings are what the eye uses to decide a thing was made
        /// and worn rather than modelled in one piece.
        /// </summary>
        private static void Strap(DarkAngelSkinRig rig, Transform bone, string name,
                                  DarkAngelSkeleton sk, Vector3 at, Vector3 along,
                                  float radius, float width, float side)
        {
            Vector3 dir = along.sqrMagnitude > 1e-8f ? along.normalized : sk.up;
            var band = new List<DarkAngelMeshFactory.Station>
            {
                new DarkAngelMeshFactory.Station(Vector3.zero, radius, radius * 0.96f, 0.75f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, width), radius, radius * 0.96f, 0.75f),
            };
            Piece(rig, bone, name, DarkAngelMeshFactory.BuildShell(band, 10, true, name),
                  at, sk.Aim(dir), DarkAngelSkinProfile.Cloth);

            // Buckle: a small plate sitting proud on the outboard side.
            var buckle = new List<DarkAngelMeshFactory.Station>
            {
                new DarkAngelMeshFactory.Station(Vector3.zero, width * 0.85f, width * 0.30f, 0.2f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, width * 0.55f),
                                                 width * 0.70f, width * 0.26f, 0.2f),
            };
            Piece(rig, bone, name + "Buckle",
                  DarkAngelMeshFactory.BuildShell(buckle, 6, true, name + "Buckle"),
                  at + sk.right * (side * radius * 0.95f) + dir * (width * 0.5f),
                  sk.Aim(sk.right * side), DarkAngelSkinProfile.Machined);
        }

        /// <summary>Tapered shell wrapped around a limb segment between two world points.</summary>
        private static void LimbShell(DarkAngelSkinRig rig, Transform bone, string name,
                                      DarkAngelSkeleton sk, Vector3 from, Vector3 to,
                                      float radiusFrom, float radiusTo, Material material = null)
        {
            float len = Vector3.Distance(from, to);
            if (len < 1e-4f)
            {
                return;
            }
            var stations = new List<DarkAngelMeshFactory.Station>
            {
                new DarkAngelMeshFactory.Station(Vector3.zero, radiusFrom, radiusFrom * 0.92f, 0.55f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, len * 0.5f),
                    Mathf.Lerp(radiusFrom, radiusTo, 0.5f), Mathf.Lerp(radiusFrom, radiusTo, 0.5f) * 0.92f, 0.5f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, len), radiusTo, radiusTo * 0.92f, 0.5f),
            };
            Piece(rig, bone, name, DarkAngelMeshFactory.BuildShell(stations, 8, true, name),
                  from, sk.Aim(to - from), material != null ? material : DarkAngelSkinProfile.Plate);
        }

        // ── wings ────────────────────────────────────────────────────────────────

        private static DarkAngelSkinRig.Wing BuildWing(DarkAngelSkinRig rig, DarkAngelSkeleton sk,
                                                       bool isLeft, int quality)
        {
            var wing = new DarkAngelSkinRig.Wing
            {
                isLeft = isLeft,
                chordSign = isLeft ? -1f : 1f,
            };

            float h = sk.height;
            float sign = isLeft ? -1f : 1f;   // outward along sk.right for this side
            string side = isLeft ? "L" : "R";

            // Root sits on the shoulder blade, angled out, up and back.
            Vector3 anchor = sk.chest.position
                           + sk.right * (sign * h * 0.040f)
                           + sk.up * (h * 0.060f)
                           - sk.forward * (h * 0.055f);
            Vector3 outward = (sk.right * sign * 0.82f + sk.up * 0.46f - sk.forward * 0.34f).normalized;

            wing.root = new GameObject("DA_Wing" + side).transform;
            wing.root.SetPositionAndRotation(anchor, Quaternion.LookRotation(outward, sk.up));
            wing.root.SetParent(sk.chest, true);
            wing.rootRest = wing.root.localRotation;
            rig.parts.Add(wing.root);

            // Arm spars as fractions of stature — a 4.3 m span when spread.
            float asym = isLeft ? 1.015f : 0.985f;
            float l1 = 0.240f * h * asym, l2 = 0.300f * h * asym, l3 = 0.120f * h;

            wing.humerus = Segment(wing.root, "DA_Humerus" + side, Vector3.zero, l1,
                                   h * 0.030f, h * 0.021f,
                                   Quaternion.Euler(-27f + (isLeft ? 1.6f : -1.4f), 5f * wing.chordSign, 0f));
            wing.radius = Segment(wing.humerus, "DA_Radius" + side, new Vector3(0f, 0f, l1), l2,
                                  h * 0.021f, h * 0.014f, Quaternion.Euler(19f, -8f * wing.chordSign, 0f));
            wing.carpus = Segment(wing.radius, "DA_Carpus" + side, new Vector3(0f, 0f, l2), l3,
                                  h * 0.014f, h * 0.011f, Quaternion.Euler(11f, 0f, 0f));

            wing.humerusRest = wing.humerus.localRotation;
            wing.radiusRest = wing.radius.localRotation;
            wing.carpusRest = wing.carpus.localRotation;

            Trim(rig, wing.humerus, "DA_TrimWing" + side, sk,
                 wing.humerus.position, wing.radius.position, h * 0.0018f);

            // Fingers, actuators, claws and the skinned membrane between them.
            DarkAngelDragonWing.Build(rig, wing, sk, l1 + l2, quality);

            return wing;
        }

        private static Transform Segment(Transform parent, string name, Vector3 localPos, float length,
                                         float rootRadius, float tipRadius, Quaternion rest)
        {
            var bone = new GameObject(name).transform;
            bone.SetParent(parent, false);
            bone.localPosition = localPos;
            bone.localRotation = rest;

            var arm = new List<DarkAngelMeshFactory.Station>
            {
                new DarkAngelMeshFactory.Station(Vector3.zero, rootRadius, rootRadius * 0.72f, 0.55f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, length * 0.55f),
                                                 Mathf.Lerp(rootRadius, tipRadius, 0.55f),
                                                 Mathf.Lerp(rootRadius, tipRadius, 0.55f) * 0.7f, 0.5f),
                new DarkAngelMeshFactory.Station(new Vector3(0f, 0f, length), tipRadius, tipRadius * 0.7f, 0.5f),
            };
            var go = new GameObject(name + "_Plate");
            go.transform.SetParent(bone, false);
            go.AddComponent<MeshFilter>().sharedMesh = DarkAngelMeshFactory.BuildShell(arm, 7, true, name + "_Plate");
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = DarkAngelSkinProfile.Machined;
            return bone;
        }

        // ── halo ─────────────────────────────────────────────────────────────────

        private static void BuildHalo(DarkAngelSkinRig rig, DarkAngelSkeleton sk,
                                      AthleteProceduralAnimation anim, int quality)
        {
            // Parented to the runner root rather than the head: the animator
            // spring-follows the skull so the ring lags, tilts and overshoots.
            Transform parent = anim.root != null ? anim.root : anim.transform;
            var halo = new GameObject("DA_Halo").transform;
            halo.SetParent(parent, false);
            halo.position = sk.HeadCentre + Vector3.up * (sk.height * 0.155f);

            float parentScale = Mathf.Abs(parent.lossyScale.x) > 1e-4f ? parent.lossyScale.x : 1f;
            rig.haloBaseScale = 1f / parentScale;
            halo.localScale = Vector3.one * rig.haloBaseScale;
            rig.halo = halo;
            rig.parts.Add(halo);

            // A levitating crown rather than a plain halo: a broken circlet carrying
            // seven spires of alternating height, lit from a core ring inside it. The
            // animator keeps it floating — it is never parented to the skull.
            float radius = sk.height * 0.098f;
            const int spires = 7;

            for (int arc = 0; arc < 3; arc++)
            {
                var band = new GameObject("DA_CrownBand" + arc);
                band.transform.SetParent(halo, false);
                band.transform.localRotation = Quaternion.Euler(0f, arc * 120f + 8f, 0f);
                band.AddComponent<MeshFilter>().sharedMesh =
                    DarkAngelMeshFactory.BuildHaloArc(radius, radius * 0.070f, 104f, 18, 6, "DA_CrownBand");
                var bandRenderer = band.AddComponent<MeshRenderer>();
                bandRenderer.sharedMaterial = DarkAngelSkinProfile.Machined;
                bandRenderer.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                rig.haloShards.Add(band.transform);
                rig.haloShardRest.Add(band.transform.localRotation);
            }

            // The core ring: thin, pure emission, the thing that actually glows.
            var core = new GameObject("DA_CrownCore");
            core.transform.SetParent(halo, false);
            core.AddComponent<MeshFilter>().sharedMesh =
                DarkAngelMeshFactory.BuildHaloArc(radius * 0.88f, radius * 0.032f, 358f, 40, 6, "DA_CrownCore");
            var coreRenderer = core.AddComponent<MeshRenderer>();
            coreRenderer.sharedMaterial = DarkAngelSkinProfile.Halo;
            coreRenderer.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            rig.emissiveAccents.Add(coreRenderer);

            for (int i = 0; i < spires; i++)
            {
                bool tall = i % 2 == 0;
                float angle = i * (360f / spires);
                var spire = new GameObject("DA_CrownSpire" + i);
                spire.transform.SetParent(halo, false);
                spire.transform.localRotation = Quaternion.Euler(0f, angle, 0f);

                var blade = new GameObject("DA_CrownSpireBlade" + i);
                blade.transform.SetParent(spire.transform, false);
                blade.transform.localPosition = new Vector3(0f, 0f, radius);
                // Leaned outward so the crown opens like a diadem rather than a fence.
                // No two spires the same: a ring of identical horns is jewellery from a
                // parametric modeller, a crown that was forged has variation in it.
                float spireJitter = 0.86f + Mathf.Abs(Mathf.Sin(i * 37.1f)) * 0.30f;
                float spireBend = 0.14f + Mathf.Abs(Mathf.Cos(i * 19.7f)) * 0.22f;
                blade.transform.localRotation = Quaternion.Euler(-76f + Mathf.Sin(i * 11.3f) * 6f,
                                                                 Mathf.Cos(i * 7.9f) * 5f, 0f);
                blade.AddComponent<MeshFilter>().sharedMesh = DarkAngelMeshFactory.BuildSpike(
                    sk.height * (tall ? 0.105f : 0.058f) * spireJitter,
                    radius * (tall ? 0.115f : 0.085f), spireBend, 5, "DA_CrownSpire");
                var spireRenderer = blade.AddComponent<MeshRenderer>();
                spireRenderer.sharedMaterial = DarkAngelSkinProfile.Machined;
                spireRenderer.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;

                // Each spire is edge-lit by its own filament.
                var filament = new GameObject("DA_CrownFilament" + i);
                filament.transform.SetParent(blade.transform, false);
                filament.transform.localPosition = new Vector3(0f, radius * 0.055f, 0f);
                filament.AddComponent<MeshFilter>().sharedMesh = DarkAngelMeshFactory.BuildSpike(
                    sk.height * (tall ? 0.092f : 0.050f), radius * 0.024f, 0.22f, 4, "DA_CrownFilament");
                var filamentRenderer = filament.AddComponent<MeshRenderer>();
                filamentRenderer.sharedMaterial = DarkAngelSkinProfile.Halo;
                filamentRenderer.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                rig.emissiveAccents.Add(filamentRenderer);

                rig.haloShards.Add(spire.transform);
                rig.haloShardRest.Add(spire.transform.localRotation);
            }

            if (quality >= 1)
            {
                var lightGo = new GameObject("DA_CrownLight");
                lightGo.transform.SetParent(halo, false);
                var light = lightGo.AddComponent<Light>();
                light.type = LightType.Point;
                light.color = DarkAngelSkinProfile.HaloGlow;
                light.range = 6f;
                light.intensity = 2.4f;
                light.shadows = LightShadows.None;
                rig.haloLight = light;
            }
        }

        // ── body treatment ───────────────────────────────────────────────────────

        /// <summary>
        /// Hides the kit details that would poke through the armour and re-materials
        /// the visible body — primitive rig or skinned photoreal mesh — to obsidian, so
        /// the athlete reads as one silhouette. Originals are kept for <see cref="Unbuild"/>.
        /// </summary>
        private static void Shroud(AthleteProceduralAnimation anim, DarkAngelSkinRig rig)
        {
            var hide = new HashSet<string>(HideParts);
            Transform scope = anim.root != null ? anim.root : anim.transform;
            foreach (var r in scope.GetComponentsInChildren<Renderer>(true))
            {
                if (r == null || r is ParticleSystemRenderer || r is TrailRenderer)
                {
                    continue;
                }
                if (r.name.StartsWith(DarkAngelSkinController.PartPrefix))
                {
                    continue;
                }
                if (rig.skinRoot != null && r.transform.IsChildOf(rig.skinRoot))
                {
                    continue;
                }
                if (rig.halo != null && r.transform.IsChildOf(rig.halo))
                {
                    continue;
                }

                bool facePart = false;
                string lower = r.name.ToLowerInvariant();
                foreach (var fragment in HideFragments)
                {
                    if (lower.Contains(fragment))
                    {
                        facePart = true;
                        break;
                    }
                }

                if (facePart || hide.Contains(r.name))
                {
                    if (r.enabled)
                    {
                        r.enabled = false;
                        rig.hiddenRenderers.Add(r);
                    }
                    continue;
                }

                // Photoreal bodies come with every primitive already switched off by
                // the rig builder — re-materialling those would be pure bookkeeping.
                if (!r.enabled)
                {
                    continue;
                }

                rig.shroudedRenderers.Add(
                    new KeyValuePair<Renderer, Material[]>(r, r.sharedMaterials));
                var swap = new Material[Mathf.Max(1, r.sharedMaterials.Length)];
                for (int i = 0; i < swap.Length; i++)
                {
                    swap[i] = DarkAngelSkinProfile.UnderSuit;
                }
                r.sharedMaterials = swap;
            }
        }

        // ── small helpers ────────────────────────────────────────────────────────

        /// <summary>
        /// Tints a plate by where it sits on the body. Two real effects, one property
        /// block: countershading — animals are dark along the back and warmer, paler
        /// underneath, which is most of why a uniformly coloured creature looks fake —
        /// and track dust, which collects the closer a plate is to the ground.
        /// </summary>
        private static MaterialPropertyBlock RegionTint(DarkAngelSkeleton sk, Vector3 worldPosition)
        {
            Vector3 fromHip = worldPosition - sk.hip.position;
            float height = Mathf.Max(0.5f, sk.height);

            // −1 fully behind the spine … +1 fully in front of it.
            float facing = Mathf.Clamp(Vector3.Dot(fromHip, sk.forward) / (height * 0.10f), -1f, 1f);
            float lift = Mathf.Clamp01(Vector3.Dot(fromHip, sk.up) / (height * 0.45f));

            Color back = new Color(0.78f, 0.80f, 0.94f);    // cold, dark: the dorsal side
            Color front = new Color(1.10f, 1.02f, 0.92f);   // warm, lighter: the ventral side
            Color tint = Color.Lerp(back, front, facing * 0.5f + 0.5f);

            // Shoulders and crown catch the sky; hips and legs sit in their own shade.
            tint *= Mathf.Lerp(0.86f, 1.06f, lift);

            float ground = Mathf.InverseLerp(sk.hip.position.y, sk.hip.position.y - height * 0.55f,
                                             worldPosition.y);
            tint = Color.Lerp(tint, new Color(0.74f, 0.70f, 0.63f), ground * 0.75f);

            // Plate-to-plate variation: armour is assembled from pieces that were
            // hardened and worn separately, never from one perfectly matched batch.
            float grain = Mathf.Sin(worldPosition.x * 97.3f + worldPosition.y * 41.7f
                                  + worldPosition.z * 63.1f) * 43758.5453f;
            tint *= 0.93f + (grain - Mathf.Floor(grain)) * 0.14f;

            var block = new MaterialPropertyBlock();
            block.SetColor("_BaseColor", tint);
            return block;
        }

        /// <summary>
        /// A horn, not a wire. Thin straight spikes read as stray hairs or render
        /// artefacts at any distance; real horns are thick at the base and curve.
        /// </summary>
        private static Mesh Spike(float length, float radius) =>
            DarkAngelMeshFactory.BuildSpike(length, radius * 1.55f, 0.30f, 7, "DA_Spike");

        private static Transform Piece(DarkAngelSkinRig rig, Transform bone, string name, Mesh mesh,
                                       Vector3 worldPosition, Quaternion worldRotation,
                                       Material material, bool accent = false)
        {
            var go = new GameObject(name);
            go.transform.SetPositionAndRotation(worldPosition, worldRotation);
            // Parent last, keeping the world pose: the piece was placed against the
            // character frame and must not inherit the bone's own scale or rest axes.
            go.transform.SetParent(bone, true);

            // Nothing on a worn suit is perfectly aligned or perfectly clean: a hair
            // of rotation and scale per piece, and the lower a plate sits the more
            // track dust it has picked up.
            go.transform.localRotation *= Quaternion.Euler(Random.Range(-1.1f, 1.1f),
                                                           Random.Range(-1.1f, 1.1f),
                                                           Random.Range(-1.1f, 1.1f));
            go.transform.localScale *= Random.Range(0.985f, 1.015f);

            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            var mr = go.AddComponent<MeshRenderer>();
            mr.sharedMaterial = material;

            if (!accent && rig.skeleton != null)
            {
                mr.SetPropertyBlock(RegionTint(rig.skeleton, worldPosition));
            }
            mr.shadowCastingMode = accent
                ? UnityEngine.Rendering.ShadowCastingMode.Off
                : UnityEngine.Rendering.ShadowCastingMode.On;
            if (accent)
            {
                rig.emissiveAccents.Add(mr);
            }
            rig.parts.Add(go.transform);
            return go.transform;
        }
    }
}
