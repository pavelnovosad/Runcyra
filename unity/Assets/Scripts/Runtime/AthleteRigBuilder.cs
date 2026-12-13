using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Builds a fully hierarchical, anatomically proportioned 3D athlete rig at runtime
    /// and binds it to <see cref="AthleteProceduralAnimation"/> so the biomechanical
    /// gait engine can drive real joint chains (hip → knee → ankle → toe, shoulder →
    /// elbow → wrist) instead of a flat collection of primitives.
    ///
    /// Design rules:
    ///   – Bone nodes (Rig_*) are empty transforms whose pivot sits exactly at the
    ///     anatomical joint. They start at identity rotation (rest pose).
    ///   – Visible geometry hangs as children of its bone, offset so limbs rotate
    ///     around the joint, never around the mesh centre.
    ///   – The rig is authored facing local −Z (the convention the gait equations in
    ///     AthleteProceduralAnimation assume). The "AthleteRig" container is rotated
    ///     180° on Y so the athlete visually faces +Z exactly like the legacy model.
    ///   – Geometry keeps the legacy part names ("Torso", "LeftShoe", "Ponytail" …)
    ///     so kit colouring, hair styling and bib logic keep working unmodified.
    ///   – Mirrored left/right: left limbs at +X in rig space (= −X in world after
    ///     the 180° flip, matching the legacy layout).
    /// </summary>
    public static class AthleteRigBuilder
    {
        public const string RigRootName = "AthleteRig";

        /// <summary>
        /// Resources/Models body the next rig build should render with, chosen by the
        /// equipped Avatar store item (set from WorldGameState before building).
        /// "AthleteBody" = native procedural body; empty/other = external skinned
        /// avatar (e.g. "CustomAthleteBody"). See EquipmentStatService.GetEquippedAvatarAsset.
        /// </summary>
        public static string PreferredBodyResource = "";

        /// <summary>Základní tělo z Blender pipeline (kůže + vlasy + oči, bez oblečení).
        /// Oblečení se na něj navléká zvlášť podle <see cref="PreferredWardrobe"/>.</summary>
        public const string BaseBodyResource = "Athlete/Athlete_Base_Body";

        /// <summary>Oblečení pro příští stavbu rigu: meshKey → textureKey.
        /// Naplní se z herního stavu (viz AthleteWardrobeService.BuildRenderLoadout).</summary>
        public static List<KeyValuePair<string, string>> PreferredWardrobe;

        /// <summary>
        /// Nastaví vzhled atleta podle herního stavu: tělo (avatar) i oblečení.
        /// Volá se před stavbou rigu — jedno místo místo tří rozházených přiřazení.
        /// </summary>
        /// <summary>
        /// Brings an already-built rig up to date with the components the current
        /// code expects, and makes sure its skinned body is bound to the driver.
        ///
        /// A rig that was built and saved into a scene is not rebuilt on load —
        /// EnsureRunner returns early when it finds one — so it keeps exactly the
        /// components it had on the day it was saved. The athlete in
        /// StadiumScene.unity predates the foot plant solver and had none, which is
        /// why they ran along a few centimetres above the tartan while every test
        /// on a freshly built rig passed.
        ///
        /// Called on rest pose: the retargeter captures rest offsets when it binds.
        /// </summary>
        public static void EnsureRigComponents(Transform runner)
        {
            if (runner == null) return;
            var anim = runner.GetComponentInChildren<AthleteProceduralAnimation>(true);
            if (anim == null) return;

            var plant = anim.GetComponent<AthleteFootPlantIK>();
            if (plant == null)
            {
                plant = anim.gameObject.AddComponent<AthleteFootPlantIK>();
                plant.groundY = GroundPlaneY;
                plant.CalibrateFromBindPose(runner);
            }

            foreach (var retarget in runner.GetComponentsInChildren<SkinnedBodyRetargeter>(true))
            {
                retarget.EnsureBound();
            }
        }

        /// <summary>
        /// Clears the wardrobe selection back to a bare rig.
        ///
        /// <see cref="ApplyStateAppearance"/> writes static fields that the next
        /// Build reads, so whoever calls it last decides what every athlete built
        /// afterwards is wearing. That is what the game wants and what a test
        /// suite does not: a fixture that builds a plain rig would otherwise
        /// inherit the kit some earlier test chose, and fail on a measurement it
        /// never asked about.
        /// </summary>
        public static void ResetAppearanceState()
        {
            PreferredBodyResource = "";
            PreferredWardrobe = null;
        }

        public static void ApplyStateAppearance(WorldGameState state)
        {
            // Pozor: GetEquippedAvatarAsset vrací výchozí tělo i když hráč
            // žádný avatar nemá — pak by se šatník nikdy nenavlekl.
            var avatarItem = RunCyra.Career.EquipmentStatService.GetEquippedAvatarItem(state);
            string avatar = avatarItem != null ? avatarItem.assetKey : "";
            bool hasLegacyAvatar = !string.IsNullOrEmpty(avatar) &&
                                   Resources.Load<GameObject>("Models/" + avatar) != null;
            PreferredBodyResource = hasLegacyAvatar ? avatar : BaseBodyResource;
            PreferredWardrobe = hasLegacyAvatar
                ? null   // starší avatary mají oblečení zapečené v modelu
                : RunCyra.Career.AthleteWardrobeService.BuildRenderLoadout(state);
        }

        /// <summary>Hip-joint height in the rig's authoring proportions.</summary>
        public const float HipHeight = 0.92f;

        /// <summary>
        /// Real-world scale: the rig is authored ~2.66 m tall for animation
        /// convenience; this factor brings the standing athlete to 1.86 m —
        /// a real sprinter's stature — while keeping every joint ratio intact.
        /// </summary>
        public const float RigScale = 0.70f;

        /// <summary>Ground line of the shoe soles in runner-root space (legacy
        /// scene anchoring — the track surface sits 0.46 under the root).</summary>
        public const float SoleY = -0.46f;

        /// <summary>
        /// Distance from an athlete's root transform down to the underside of the
        /// shoe, measured on the rig that was actually built.
        ///
        /// SoleY above is the value the rig was authored against, but the body
        /// that ends up on screen has been through stature normalisation, an ankle
        /// calibration and a wardrobe, and the number no longer matches: on the
        /// shipped rig the sole sits about 0.27 m under the root, not 0.46 m.
        /// Placing athletes by the authored constant buried them in the track, so
        /// this measures instead of assuming.
        /// </summary>
        public static float MeasureSoleDrop(Transform runner)
        {
            if (runner == null) return -SoleY;
            float lowest = float.MaxValue;
            foreach (var r in runner.GetComponentsInChildren<Renderer>(true))
            {
                if (!r.enabled || !r.gameObject.activeInHierarchy) continue;
                lowest = Mathf.Min(lowest, r.bounds.min.y);
            }
            if (lowest == float.MaxValue) return -SoleY;
            return runner.position.y - lowest;
        }

        /// <summary>
        /// Lifts an athlete so the soles rest on <paramref name="groundY"/>,
        /// keeping their horizontal position. Call after the rig and its wardrobe
        /// are built, while the body is still in the bind pose.
        /// </summary>
        public static void SeatOnGround(Transform runner, float groundY)
        {
            if (runner == null) return;
            float drop = MeasureSoleDrop(runner);
            var local = runner.localPosition;
            float worldToLocal = runner.position.y - local.y;
            runner.localPosition = new Vector3(local.x, groundY + drop - worldToLocal, local.z);
        }

        private static Material _skin;
        private static Material _kit;
        private static Material _shorts;
        private static Material _white;
        private static Material _dark;
        private static Material _metal;
        private static Material _gold;

        /// <summary>Names of the legacy flat-hierarchy body parts that must be removed
        /// before the skeletal rig is built (scene-authored runners still carry them).</summary>
        private static readonly string[] _legacyPartNames =
        {
            "Torso", "ChestPanel", "LeftKitStripe", "RightKitStripe", "RaceBib",
            "BibNumberBarA", "BibNumberBarB", "Neck", "Head", "Hair", "HairBack",
            "Ponytail", "HairBand", "LeftEye", "RightEye", "Mouth", "Hips", "WaistBand",
            "LeftShortLeg", "RightShortLeg", "LeftShoulder", "RightShoulder",
            "LeftArm", "RightArm", "LeftElbow", "RightElbow",
            "LeftArmDefinition", "RightArmDefinition", "LeftForearm", "RightForearm",
            "LeftWristband", "RightWristband", "LeftHand", "RightHand",
            "LeftKnee", "RightKnee", "LeftLeg", "RightLeg", "LeftShin", "RightShin",
            "LeftQuadHighlight", "RightQuadHighlight", "LeftCalfHighlight", "RightCalfHighlight",
            "LeftShoe", "RightShoe", "LeftSpikePlate", "RightSpikePlate",
            "LeftShoeLace", "RightShoeLace", "LeftToeSpike", "RightToeSpike",
            "LeftAnkle", "RightAnkle", "RuntimeRigMarker",
        };

        /// <summary>
        /// Builds (or returns the existing) skeletal rig under <paramref name="runner"/>
        /// and returns the bound animation component.
        /// </summary>
        public static AthleteProceduralAnimation Build(Transform runner)
        {
            if (runner == null)
            {
                return null;
            }

            var existing = runner.Find(RigRootName);
            if (existing != null)
            {
                return existing.GetComponent<AthleteProceduralAnimation>();
            }

            EnsureMaterials();
            PurgeLegacyParts(runner);

            var rigRoot = new GameObject(RigRootName).transform;
            rigRoot.SetParent(runner, false);
            // Scale to real stature and re-anchor so the soles stay on the same
            // ground line: sole offset from the rig node is −(HipHeight − SoleY)
            // before scaling, so the node must sit at SoleY + that distance × scale.
            rigRoot.localScale = Vector3.one * RigScale;
            rigRoot.localPosition = new Vector3(0f, SoleY + (HipHeight - SoleY) * RigScale, 0f);
            rigRoot.localRotation = Quaternion.Euler(0f, 180f, 0f);

            // ── Spine chain ────────────────────────────────────────────────────
            var hip    = Bone(rigRoot, "Rig_Hip",    Vector3.zero);
            var pelvis = Bone(hip,     "Rig_Pelvis", Vector3.zero);
            var torso  = Bone(hip,     "Rig_Torso",  new Vector3(0f, 0.05f, 0f));
            var chest  = Bone(torso,   "Rig_Chest",  new Vector3(0f, 0.42f, 0f));
            var neck   = Bone(chest,   "Rig_Neck",   new Vector3(0f, 0.30f, 0f));
            var head   = Bone(neck,    "Rig_Head",   new Vector3(0f, 0.13f, 0f));
            var jaw    = Bone(head,    "Rig_Jaw",    new Vector3(0f, 0.06f, -0.05f));

            BuildPelvisGeometry(pelvis);
            BuildTorsoGeometry(torso);
            BuildHeadGeometry(neck, head, jaw);

            // ── Arms ───────────────────────────────────────────────────────────
            var armL = BuildArm(chest, left: true);
            var armR = BuildArm(chest, left: false);

            // ── Legs ───────────────────────────────────────────────────────────
            var legL = BuildLeg(hip, left: true);
            var legR = BuildLeg(hip, left: false);

            // ── Bind the biomechanical animation engine ───────────────────────
            var anim = rigRoot.gameObject.AddComponent<AthleteProceduralAnimation>();
            anim.root      = runner;
            anim.hip       = hip;
            anim.pelvis    = pelvis;
            anim.torso     = torso;
            anim.chest     = chest;
            anim.neck      = neck;
            anim.head      = head;
            anim.jaw       = jaw;

            anim.shoulderL = armL.shoulder;
            anim.shoulderR = armR.shoulder;
            anim.upperArmL = armL.upperArm;
            anim.upperArmR = armR.upperArm;
            anim.foreArmL  = armL.foreArm;
            anim.foreArmR  = armR.foreArm;
            anim.handL     = armL.hand;
            anim.handR     = armR.hand;

            anim.thighL = legL.thigh;
            anim.thighR = legR.thigh;
            anim.shinL  = legL.shin;
            anim.shinR  = legR.shin;
            anim.footL  = legL.foot;
            anim.footR  = legR.foot;
            anim.toeL   = legL.toe;
            anim.toeR   = legR.toe;

            anim.eyeL = FindDeep(head, "LeftEye");
            anim.eyeR = FindDeep(head, "RightEye");
            anim.ponytailBone = FindDeep(head, "Ponytail");
            // HairBack is a fitted hair volume, not a loose strand — binding it to
            // the strand-sway physics makes it stick out of the skull like a board,
            // so it stays rigidly parented to the head instead.

            // Keep the feet on the track. The gait alone lifts a sprinting athlete
            // clear of the surface, so every rig gets the plant solver.
            var plant = rigRoot.gameObject.AddComponent<AthleteFootPlantIK>();
            plant.groundY = GroundPlaneY;

            AttachSkinnedBody(rigRoot, anim);
            // Calibrate the sole offsets now, while the body is still in its bind
            // pose with both feet flat — that is the only moment the distance from
            // ankle to shoe sole can be read directly.
            plant.CalibrateFromBindPose(runner);

            return anim;
        }

        /// <summary>
        /// Height of the surface athletes stand on. Athletics is played on one
        /// flat plane, so a constant is both correct and far cheaper than a
        /// raycast per foot per frame on a mobile budget.
        /// </summary>
        public static float GroundPlaneY = 0.072f;

        /// <summary>
        /// Continuous Blender-skinned body: replaces the visible skin-coloured
        /// limb segments with one smooth deforming mesh, retargeted from the
        /// primitive driver rig every frame. The driver parts stay in the
        /// hierarchy (tests, colour logic, animation) but their renderers are
        /// hidden where the skinned body covers them.
        /// </summary>
        private static void AttachSkinnedBody(Transform rigRoot, AthleteProceduralAnimation anim)
        {
            // Asset-pipeline hook: prefer a user-supplied character (drop a rigged
            // humanoid FBX at Resources/Models/CustomAthleteBody — native, Mixamo or
            // any Humanoid rig; the retargeter binds it via its bone-name aliases).
            // Falls back to the built-in procedural body.
            // Which body to render is chosen by the equipped Avatar store item
            // (set into PreferredBodyResource before the rig is built). "AthleteBody"
            // = the native procedural body (kit overlays); anything else is treated
            // as an external skinned avatar.
            string preferred = string.IsNullOrEmpty(PreferredBodyResource) ? BaseBodyResource : PreferredBodyResource;
            GameObject prefab = null;
            bool isCustom = false;
            bool isBaseBody = false;

            // Nové základní tělo: skutečná kůže bez oblečení, oděv se navléká zvlášť.
            if (preferred == BaseBodyResource || preferred == "AthleteBase")
            {
                prefab = Resources.Load<GameObject>("Models/" + BaseBodyResource);
                isBaseBody = prefab != null;
            }
            if (prefab == null && preferred != "AthleteBody_Clothed" && preferred != "AthleteBody")
            {
                prefab = Resources.Load<GameObject>("Models/" + preferred);
                isCustom = prefab != null;
            }
            if (prefab == null)
            {
                // Fallback řetěz: nové tělo → starý oblečený model → starý holý model.
                prefab = Resources.Load<GameObject>("Models/" + BaseBodyResource);
                isBaseBody = prefab != null;
                if (prefab == null)
                {
                    prefab = Resources.Load<GameObject>("Models/AthleteBody_Clothed");
                    if (prefab == null) prefab = Resources.Load<GameObject>("Models/AthleteBody");
                }
                isCustom = false;
            }
            if (prefab == null || prefab.GetComponentInChildren<SkinnedMeshRenderer>() == null)
            {
                return;
            }

            var instance = Object.Instantiate(prefab, rigRoot);
            instance.name = "SkinnedBody";
            // The FBX import adds an Animator that re-samples the default pose
            // on editor renders, silently undoing the retargeter's writes.
            var importedAnimator = instance.GetComponent<Animator>();
            if (importedAnimator != null)
            {
                SafeDestroy(importedAnimator);
            }

            if (isBaseBody)
            {
                ApplyBaseBodyMaterials(instance);
                // Blender pipeline: model je už v reálném měřítku a stojí
                // podrážkami na z = 0, takže stačí zrušit zmenšení rigu a posadit
                // chodidla na linii SoleY.
                instance.transform.localScale = Vector3.one / RigScale;
                instance.transform.localPosition = new Vector3(0f, -(HipHeight - SoleY), 0f);
                instance.transform.localRotation = Quaternion.identity;

                // Data-driven stature normalization: base-body exports drift (the
                // current one measures ~2.00 m, not the 1.853 m the old constants
                // assumed). The game's calibrated athlete stands 1.86 m, so measure
                // the instantiated height and correct the uniform scale; the
                // retargeter's ankle-line calibration reseats the feet afterwards.
                var statureRenderers = instance.GetComponentsInChildren<Renderer>(true);
                if (statureRenderers.Length > 0)
                {
                    var statureBounds = statureRenderers[0].bounds;
                    foreach (var r in statureRenderers)
                    {
                        statureBounds.Encapsulate(r.bounds);
                    }
                    const float targetStature = 1.86f;
                    float measured = statureBounds.size.y;
                    if (measured > 0.5f && Mathf.Abs(measured - targetStature) > 0.02f)
                    {
                        instance.transform.localScale *= targetStature / measured;
                    }
                }
            }
            else if (!isCustom)
            {
                // Native body: authored at ~2.0288m height; normalize to standard 1.85m human stature
                // and compensate for the -0.0844m mesh sole offset so the shoe soles land precisely at SoleY (-0.46m).
                const float standardHumanHeight = 1.85f;
                const float rawAthleteMeshHeight = 2.02885628f;
                float meshScaleFactor = standardHumanHeight / rawAthleteMeshHeight; // ~0.9118437f
                float soleCorrection = 0.0844297f * meshScaleFactor;

                instance.transform.localScale = (Vector3.one / RigScale) * meshScaleFactor;
                instance.transform.localPosition = new Vector3(0f, -(HipHeight - SoleY) + (soleCorrection / RigScale), 0f);
                instance.transform.localRotation = Quaternion.identity;
            }
            else
            {
                // External rig (arbitrary scale/orient/rest pose): auto-fit so it
                // reads at athlete stature, then align its pelvis to the driver hip
                // before binding so the retargeter's root-follow lands the body.
                instance.transform.localScale = Vector3.one;
                instance.transform.localPosition = Vector3.zero;
                instance.transform.localRotation = Quaternion.Euler(0f, 180f, 0f);
                FitExternalBody(instance.transform, anim);
            }

            // Staré avatary z Meshy měly texturu zapečenou v jednom souboru.
            // Nové tělo má vlastní vypečenou kůži i vlasy, tenhle blok by ho
            // přemaloval šachovnicí z legacy textury.
            if (isBaseBody)
            {
                if (PreferredWardrobe != null && PreferredWardrobe.Count > 0)
                {
                    AthleteGarmentBinder.ApplyLoadout(instance.transform, PreferredWardrobe);
                }
                // The base body needs the same retargeter as every other skinned
                // avatar — without it the mesh stays frozen in its bind pose while the
                // driver rig runs underneath it. Only the legacy texture block below
                // is meant to be skipped here.
                foreach (var skinnedRenderer in instance.GetComponentsInChildren<SkinnedMeshRenderer>(true))
                {
                    // Re-skin every frame: the retargeter writes bone poses after the
                    // renderer's own bounds/matrix update, so without this the mesh
                    // lags a frame behind the armour and the accessories bound to it.
                    skinnedRenderer.updateWhenOffscreen = true;
                    skinnedRenderer.forceMatrixRecalculationPerRender = true;
                }
                var baseRetarget = rigRoot.gameObject.AddComponent<SkinnedBodyRetargeter>();
                baseRetarget.Bind(anim, instance.transform, false);
                baseRetarget.Apply();
                HideDriverGeometry(rigRoot);
                return;
            }

            // PBR Texture setup for photoreal Olympic championship models
            string texName = "Athlete_Meshy_Tex_0";
            if (preferred == "Avatar_Solar") texName = "Athlete_On_Orange_Tex";
            else if (preferred == "Avatar_Void") texName = "Athlete_Nike_Black_Tex";
            else if (preferred == "Avatar_Cyber") texName = "Athlete_Puma_Blue_Tex";
            else if (preferred == "Avatar_Veteran") texName = "Athlete_Hoka_Mustache_Tex";
            else if (preferred == "Avatar_Emerald") texName = "Athlete_On_Mint_Tex";
            else if (preferred == "Avatar_Dragon") texName = "Athlete_Adidas_Purple_Tex";
            else if (preferred == "Avatar_Quantum") texName = "Athlete_NB_Volt_Tex";
            else if (preferred == "Avatar_Frost") texName = "Athlete_Hoka_Teal_Tex";
            else if (preferred == "Avatar_Gold") texName = "Athlete_Adidas_Volt_Tex";
            else if (preferred == "Athlete_Nike_Pro") texName = "Athlete_Nike_Pro_Tex";

            Texture2D albedoTex = Resources.Load<Texture2D>("Textures/" + texName);
            if (albedoTex == null)
            {
                string texPath = System.IO.Path.Combine(Application.dataPath, "Resources/Textures/" + texName + ".png");
                if (System.IO.File.Exists(texPath))
                {
                    albedoTex = new Texture2D(2048, 2048, TextureFormat.RGBA32, true);
                    albedoTex.LoadImage(System.IO.File.ReadAllBytes(texPath));
                    albedoTex.Apply(true, false);
                }
            }

            Material meshyMat = null;
            if (albedoTex != null)
            {
                meshyMat = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"))
                {
                    name = "Meshy_Athlete_Material"
                };
                meshyMat.SetTexture("_BaseMap", albedoTex);
                meshyMat.SetTexture("_MainTex", albedoTex);
                meshyMat.SetColor("_BaseColor", Color.white);
                meshyMat.color = Color.white;

                Texture2D normTex = Resources.Load<Texture2D>("Textures/Athlete_Meshy_Tex_2");
                if (normTex == null)
                {
                    string normPath = System.IO.Path.Combine(Application.dataPath, "Resources/Textures/Athlete_Meshy_Tex_2.png");
                    if (System.IO.File.Exists(normPath))
                    {
                        normTex = new Texture2D(2048, 2048, TextureFormat.RGBA32, true);
                        normTex.LoadImage(System.IO.File.ReadAllBytes(normPath));
                        normTex.Apply(true, false);
                    }
                }
                if (normTex != null)
                {
                    meshyMat.SetTexture("_BumpMap", normTex);
                    meshyMat.SetFloat("_BumpScale", 0.25f);
                    meshyMat.EnableKeyword("_NORMALMAP");
                }

                meshyMat.SetFloat("_Metallic", 0.0f);
                meshyMat.SetFloat("_Smoothness", 0.12f);
                meshyMat.DisableKeyword("_METALLICSPECGLOSSMAP");
            }

            foreach (var skinnedRenderer in instance.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                if (meshyMat != null)
                {
                    skinnedRenderer.sharedMaterial = meshyMat;
                }
                else
                {
                    skinnedRenderer.sharedMaterial = _skin;
                }
                skinnedRenderer.updateWhenOffscreen = true;
                skinnedRenderer.forceMatrixRecalculationPerRender = true;
                GameLog.Log($"[SkinnedBody] SMR bones={skinnedRenderer.bones.Length} " +
                    $"weights={(skinnedRenderer.sharedMesh != null ? skinnedRenderer.sharedMesh.boneWeights.Length : -1)} " +
                    $"binds={(skinnedRenderer.sharedMesh != null ? skinnedRenderer.sharedMesh.bindposes.Length : -1)} " +
                    $"rootBone={(skinnedRenderer.rootBone != null ? skinnedRenderer.rootBone.name : "null")}");
            }

            var retarget = rigRoot.gameObject.AddComponent<SkinnedBodyRetargeter>();
            retarget.Bind(anim, instance.transform, false);
            retarget.Apply();

            // Hide ALL driver primitive geometry (skin boxes, floating waistbands, bib bars,
            // detached eyes/spikes, shoe boxes) — keep ONLY the clean continuous skinned character mesh.
            Transform rootTransform = rigRoot.parent != null ? rigRoot.parent : rigRoot;
            foreach (var r in rootTransform.GetComponentsInChildren<Renderer>(true))
            {
                if (r is SkinnedMeshRenderer) continue;
                r.enabled = false;
            }

        }

        /// <summary>Skryje pomocnou geometrii řídicího rigu (kostky kloubů apod.).</summary>
        private static void HideDriverGeometry(Transform rigRoot)
        {
            Transform rootTransform = rigRoot.parent != null ? rigRoot.parent : rigRoot;
            foreach (var renderer in rootTransform.GetComponentsInChildren<Renderer>(true))
            {
                if (renderer is SkinnedMeshRenderer) continue;
                renderer.enabled = false;
            }
        }

        /// <summary>
        /// Auto-fits an external rig: scales it to athlete stature (measured from the
        /// skinned bounds) and slides it so its pelvis sits on the driver hip, so the
        /// retargeter's hip-follow lands the body on the track at the right size.
        /// </summary>
        /// <summary>
        /// Materiály nového těla: vypečená kůže (opálení, AO a mikroreliéf jsou
        /// už v textuře), vlasy a oči si nesou vlastní materiál z modelu.
        /// </summary>
        private static void ApplyBaseBodyMaterials(GameObject instance)
        {
            var skin = GetSkinMaterial();
            var hair = GetHairMaterial();
            foreach (var renderer in instance.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                string name = renderer.name;
                if (skin != null && name.IndexOf("Body", System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    renderer.sharedMaterial = skin;
                }
                else if (hair != null &&
                         (name.IndexOf("HairCards", System.StringComparison.OrdinalIgnoreCase) >= 0 ||
                          name.IndexOf("Brows", System.StringComparison.OrdinalIgnoreCase) >= 0 ||
                          name.IndexOf("Lashes", System.StringComparison.OrdinalIgnoreCase) >= 0))
                {
                    // Prameny jsou karty s alfa maskou — bez alpha clipu by se
                    // z účesu staly neprůhledné placky.
                    renderer.sharedMaterial = hair;
                }
                else if (name.IndexOf("EyeWet", System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    // Slzný film je čistě pro Cycles render — v URP z něj vzniká
                    // jen bílá koule přes oko, takže se v enginu nevykresluje.
                    renderer.enabled = false;
                }
                else if (name.IndexOf("SimpleEyeball", System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    renderer.sharedMaterial = FlatMaterial("Athlete_Sclera",
                        new Color(0.86f, 0.85f, 0.83f), 0.35f);
                }
                else if (name.IndexOf("SimpleIris", System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    renderer.sharedMaterial = FlatMaterial("Athlete_Iris",
                        new Color(0.22f, 0.14f, 0.07f), 0.55f);
                }
                else if (name.IndexOf("SimplePupil", System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    renderer.sharedMaterial = FlatMaterial("Athlete_Pupil",
                        new Color(0.02f, 0.02f, 0.02f), 0.7f);
                }
                else if (name.IndexOf("Eyes", System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    // Oči z MakeHumanu jsou pro Cycles; v URP jejich UV nesedí,
                    // takže se v enginu kreslí jednoduchá sada (Simple*).
                    renderer.enabled = false;
                }
                else if (name.IndexOf("Hair", System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    // Spodní čepička — tmavý neprůhledný podklad pod prameny.
                    renderer.sharedMaterial = GetHairCapMaterial();
                }
            }
        }

        private static readonly Dictionary<string, Material> _flatMaterials =
            new Dictionary<string, Material>();

        private static Material FlatMaterial(string name, Color color, float smoothness)
        {
            if (_flatMaterials.TryGetValue(name, out var cached) && cached != null) return cached;
            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            var material = new Material(shader) { name = name };
            material.SetColor("_BaseColor", color);
            material.color = color;
            material.SetFloat("_Metallic", 0f);
            material.SetFloat("_Smoothness", smoothness);
            _flatMaterials[name] = material;
            return material;
        }

        private static Material _eyeWetMaterial;

        private static Material GetEyeWetMaterial()
        {
            if (_eyeWetMaterial != null) return _eyeWetMaterial;
            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            _eyeWetMaterial = new Material(shader) { name = "Athlete_EyeWet" };
            _eyeWetMaterial.SetFloat("_Surface", 1f);              // Transparent
            _eyeWetMaterial.SetFloat("_Blend", 0f);                // Alpha
            _eyeWetMaterial.SetFloat("_SrcBlend", (float)UnityEngine.Rendering.BlendMode.SrcAlpha);
            _eyeWetMaterial.SetFloat("_DstBlend", (float)UnityEngine.Rendering.BlendMode.OneMinusSrcAlpha);
            _eyeWetMaterial.SetFloat("_ZWrite", 0f);
            _eyeWetMaterial.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            _eyeWetMaterial.DisableKeyword("_ALPHATEST_ON");
            _eyeWetMaterial.renderQueue = 3000;
            _eyeWetMaterial.SetColor("_BaseColor", new Color(1f, 1f, 1f, 0.10f));
            _eyeWetMaterial.color = new Color(1f, 1f, 1f, 0.10f);
            _eyeWetMaterial.SetFloat("_Metallic", 0f);
            _eyeWetMaterial.SetFloat("_Smoothness", 0.96f);
            return _eyeWetMaterial;
        }

        private static Material _eyeMaterial;

        private static Material GetEyeMaterial()
        {
            if (_eyeMaterial != null) return _eyeMaterial;
            // Vypečená varianta sedí na UV, které vyveze FBX; původní sdílená
            // textura MakeHumana po exportu padne mimo duhovku.
            // FBX obrací svislou osu UV, takže se používá svisle převrácená
            // varianta vypečené textury (jinak oko sampluje černé pozadí).
            var texture = Resources.Load<Texture2D>("Textures/Athlete/Athlete_Eye_BakedFlip")
                          ?? Resources.Load<Texture2D>("Textures/Athlete/Athlete_Eye_Baked")
                          ?? Resources.Load<Texture2D>("Textures/Athlete/Athlete_Eye");
            if (texture == null) return null;
            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            _eyeMaterial = new Material(shader) { name = "Athlete_Eye" };
            _eyeMaterial.SetTexture("_BaseMap", texture);
            _eyeMaterial.SetTexture("_MainTex", texture);
            _eyeMaterial.SetColor("_BaseColor", Color.white);

            _eyeMaterial.SetFloat("_Metallic", 0f);
            _eyeMaterial.SetFloat("_Smoothness", 0.58f);
            return _eyeMaterial;
        }

        private static Material _hairCapMaterial;

        private static Material GetHairCapMaterial()
        {
            if (_hairCapMaterial != null) return _hairCapMaterial;
            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            _hairCapMaterial = new Material(shader) { name = "Athlete_HairCap" };
            _hairCapMaterial.SetColor("_BaseColor", new Color(0.075f, 0.048f, 0.030f, 1f));
            _hairCapMaterial.color = new Color(0.075f, 0.048f, 0.030f, 1f);
            _hairCapMaterial.SetFloat("_Metallic", 0f);
            _hairCapMaterial.SetFloat("_Smoothness", 0.12f);
            return _hairCapMaterial;
        }

        private static Material _hairMaterial;

        private static Material GetHairMaterial()
        {
            if (_hairMaterial != null) return _hairMaterial;
            var strands = Resources.Load<Texture2D>("Textures/Athlete/Athlete_Hair_Strands");
            if (strands == null) return null;

            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            _hairMaterial = new Material(shader) { name = "Athlete_Hair" };
            _hairMaterial.SetTexture("_BaseMap", strands);
            _hairMaterial.SetTexture("_MainTex", strands);
            // Textura pramenů nese jen variaci kolem 1,0 — barvu vlasů dává
            // tahle hodnota (drží se tintu v Blenderu, aby render a engine
            // nevypadaly jinak).
            _hairMaterial.SetColor("_BaseColor", new Color(0.355f, 0.238f, 0.148f, 1f));
            _hairMaterial.SetFloat("_Surface", 0f);          // Opaque + alpha clip
            _hairMaterial.SetFloat("_AlphaClip", 1f);
            _hairMaterial.SetFloat("_Cutoff", 0.04f);
            _hairMaterial.EnableKeyword("_ALPHATEST_ON");
            _hairMaterial.SetFloat("_Metallic", 0f);
            // Ploché karty + vysoká hladkost = lesklé šupiny (stejná past jako
            // anizotropie v Cycles).  Lesk nesou světlejší konečky v textuře.
            _hairMaterial.SetFloat("_Smoothness", 0.14f);
            _hairMaterial.renderQueue = 2450;
            return _hairMaterial;
        }

        private static Material _skinMaterial;

        private static Material GetSkinMaterial()
        {
            if (_skinMaterial != null) return _skinMaterial;
            var albedo = Resources.Load<Texture2D>("Textures/Athlete/Athlete_Skin_Albedo");
            if (albedo == null) return null;

            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            _skinMaterial = new Material(shader) { name = "Athlete_Skin" };
            _skinMaterial.SetTexture("_BaseMap", albedo);
            _skinMaterial.SetTexture("_MainTex", albedo);
            _skinMaterial.SetColor("_BaseColor", Color.white);

            var normal = Resources.Load<Texture2D>("Textures/Athlete/Athlete_Skin_Normal");
            if (normal != null)
            {
                _skinMaterial.SetTexture("_BumpMap", normal);
                _skinMaterial.SetFloat("_BumpScale", 1.35f);
                _skinMaterial.EnableKeyword("_NORMALMAP");
            }
            _skinMaterial.SetFloat("_Metallic", 0f);
            _skinMaterial.SetFloat("_Smoothness", 0.34f);
            return _skinMaterial;
        }

        private static void FitExternalBody(Transform instance, AthleteProceduralAnimation anim)
        {
            var smr = instance.GetComponentInChildren<SkinnedMeshRenderer>();
            if (smr == null) return;

            instance.localScale = Vector3.one;

            var pelvis = FindFirstNamed(instance,
                "Bip01 Pelvis", "mixamorig:Hips", "Hips", "pelvis", "Bip01_Pelvis");
            if (pelvis != null && anim != null && anim.hip != null)
            {
                instance.position += anim.hip.position - pelvis.position;
            }
        }

        /// <summary>
        /// Pins a race bib (white plate + dark number bars) to the external body's
        /// chest bone so a photoreal athlete still reads as a competitor. Rides the
        /// armature chest, faces the body front (+Z visual). Idempotent.
        /// </summary>
        private static void AttachChestBib(Transform instance, AthleteProceduralAnimation anim)
        {
            var chest = FindFirstNamed(instance, "Bip01 Spine2", "Chest", "mixamorig:Spine2",
                "mixamorig:Spine1", "spine_03", "Bip01_Spine2");
            if (chest == null) return;
            if (chest.Find("RaceBibCustom") != null) return;

            EnsureMaterials();
            var bib = new GameObject("RaceBibCustom");
            bib.transform.SetParent(chest, false);
            // The driver faces +Z visually; place the bib clear of the chest surface
            // on the upper-chest front so it reads from the broadcast camera.
            Vector3 front = Vector3.forward;
            bib.transform.position = chest.position + front * 0.20f + Vector3.up * 0.04f;
            bib.transform.rotation = Quaternion.LookRotation(front, Vector3.up);

            var plate = GameObject.CreatePrimitive(PrimitiveType.Cube);
            SafeDestroy(plate.GetComponent<Collider>());
            plate.name = "BibPlate";
            plate.transform.SetParent(bib.transform, false);
            plate.transform.localScale = new Vector3(0.26f, 0.19f, 0.02f);
            plate.GetComponent<Renderer>().sharedMaterial = _white;

            // Chest sponsor logo (fictional brand) on the bib front — gives the athlete
            // a real "branded kit" read. Falls back to plain number bars if the brand
            // materials haven't been built.
            var brand = Resources.Load<Material>("Materials/Brand_APEX");
            if (brand != null)
            {
                var logo = GameObject.CreatePrimitive(PrimitiveType.Cube);
                SafeDestroy(logo.GetComponent<Collider>());
                logo.name = "BibSponsorLogo";
                logo.transform.SetParent(bib.transform, false);
                logo.transform.localPosition = new Vector3(0f, 0f, 0.016f);
                logo.transform.localScale = new Vector3(0.24f, 0.13f, 0.01f);
                logo.GetComponent<Renderer>().sharedMaterial = brand;
            }
            else
            {
                for (int i = 0; i < 2; i++)
                {
                    var bar = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    SafeDestroy(bar.GetComponent<Collider>());
                    bar.name = "BibBar" + i;
                    bar.transform.SetParent(bib.transform, false);
                    bar.transform.localPosition = new Vector3(-0.05f + i * 0.10f, 0f, 0.015f);
                    bar.transform.localScale = new Vector3(0.026f, 0.12f, 0.012f);
                    bar.GetComponent<Renderer>().sharedMaterial = _dark;
                }
            }
        }

        /// <summary>FindDeep over several candidate names; first hit wins.</summary>
        private static Transform FindFirstNamed(Transform root, params string[] names)
        {
            foreach (var n in names)
            {
                var t = FindDeep(root, n);
                if (t != null) return t;
            }
            return null;
        }

        /// <summary>
        /// Puts a relay baton into the athlete's right hand (or removes it when
        /// <paramref name="attached"/> is false). Idempotent.
        /// </summary>
        public static GameObject AttachBaton(Transform athlete, bool attached = true, Color? color = null)
        {
            if (athlete == null)
            {
                return null;
            }

            var hand = FindDeep(athlete, "Rig_HandR");
            if (hand == null)
            {
                return null;
            }

            var existing = hand.Find("RelayBaton");
            if (!attached)
            {
                if (existing != null)
                {
                    SafeDestroy(existing.gameObject);
                }
                return null;
            }
            if (existing != null)
            {
                return existing.gameObject;
            }

            EnsureMaterials();
            var baton = new GameObject("RelayBaton");
            baton.transform.SetParent(hand, false);
            // Gripped across the palm: slight forward pitch so it reads in profile.
            baton.transform.localPosition = new Vector3(0f, -0.05f, -0.03f);
            baton.transform.localRotation = Quaternion.Euler(78f, 0f, 0f);

            var state = WorldGameStateStore.Load();
            string batonModel = "";
            if (state != null && state.inventory != null)
            {
                foreach (var entry in state.inventory)
                {
                    if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                    {
                        string equippedId = entry.itemId.Substring("item_equipped_".Length);
                        if (equippedId == "baton_neon") batonModel = "Baton_Neon";
                        else if (equippedId == "baton_steam") batonModel = "Baton_Steam";
                        else if (equippedId == "baton_gold") batonModel = "Baton_Gold";
                        else if (equippedId == "baton_dragon") batonModel = "Baton_Dragon";
                        else if (equippedId == "baton_valkyrie") batonModel = "Baton_Valkyrie";
                        else if (equippedId == "baton_solar") batonModel = "Baton_Solar";
                        else if (equippedId == "baton_void") batonModel = "Baton_Void";
                        else if (equippedId == "baton_emerald") batonModel = "Baton_Emerald";
                    }
                }
            }

            GameObject customPrefab = null;
            if (!string.IsNullOrEmpty(batonModel))
            {
                customPrefab = Resources.Load<GameObject>("Models/" + batonModel);
            }

            if (customPrefab != null)
            {
                var inst = UnityEngine.Object.Instantiate(customPrefab, baton.transform, false);
                inst.name = "CustomBatonInstance";
                inst.transform.localPosition = Vector3.zero;
                inst.transform.localRotation = Quaternion.identity;
                inst.transform.localScale = Vector3.one;
            }
            else
            {
                var filter = baton.AddComponent<MeshFilter>();
                filter.sharedMesh = FieldImplementMeshFactory.BuildBaton();
                var batonRenderer = baton.AddComponent<MeshRenderer>();
                batonRenderer.sharedMaterial = MakeMaterial("RigBaton", color ?? new Color(0.93f, 0.30f, 0.12f), 0.25f, 0.6f);
            }
            return baton;
        }

        /// <summary>Finds a transform anywhere below <paramref name="parent"/> by exact name.</summary>
        public static Transform FindDeep(Transform parent, string name)
        {
            if (parent == null)
            {
                return null;
            }
            if (parent.name == name)
            {
                return parent;
            }
            for (var i = 0; i < parent.childCount; i++)
            {
                var found = FindDeep(parent.GetChild(i), name);
                if (found != null)
                {
                    return found;
                }
            }
            return null;
        }

        // ── Body section builders ──────────────────────────────────────────────

        private static void BuildPelvisGeometry(Transform pelvis)
        {
            Part(pelvis, PrimitiveType.Cylinder, "Hips",          new Vector3(0f, -0.06f, 0f),          new Vector3(0.40f, 0.13f, 0.31f), _shorts);
            Part(pelvis, PrimitiveType.Sphere,   "HipsVolume",    new Vector3(0f, -0.10f, 0.07f),       new Vector3(0.36f, 0.22f, 0.26f), _shorts);
            Part(pelvis, PrimitiveType.Cube,     "WaistBand",     new Vector3(0f, 0.06f, 0f),           new Vector3(0.405f, 0.035f, 0.29f), _white);
            // Fitted lycra shorts live on the thigh bones (see BuildLeg) so they
            // move with the legs like real sprint kit — no boxy pelvis blocks.
        }

        private static void BuildTorsoGeometry(Transform torso)
        {
            // One smooth Blender-sculpted jersey (shoulders→chest→waist taper);
            // stacked primitives as the fallback.
            if (MeshPart(torso, "Torso", "Models/TorsoJersey", Vector3.zero, _kit) == null)
            {
                Part(torso, PrimitiveType.Capsule, "Torso",      new Vector3(0f, 0.40f, 0f),  new Vector3(0.42f, 0.40f, 0.30f), _kit);
                Part(torso, PrimitiveType.Sphere,  "TorsoUpper", new Vector3(0f, 0.62f, 0f),  new Vector3(0.46f, 0.34f, 0.31f), _kit);
                Part(torso, PrimitiveType.Sphere,  "TorsoCore",  new Vector3(0f, 0.16f, 0f),  new Vector3(0.36f, 0.26f, 0.26f), _kit);
            }

            Part(torso, PrimitiveType.Cube, "ChestPanel",     new Vector3(0f, 0.52f, -0.165f),      new Vector3(0.36f, 0.42f, 0.035f), _kit);
            Part(torso, PrimitiveType.Cube, "LeftKitStripe",  new Vector3(0.205f, 0.45f, -0.155f),  new Vector3(0.035f, 0.55f, 0.03f), _white);
            Part(torso, PrimitiveType.Cube, "RightKitStripe", new Vector3(-0.205f, 0.45f, -0.155f), new Vector3(0.035f, 0.55f, 0.03f), _white);
            Part(torso, PrimitiveType.Cube, "RaceBib",        new Vector3(0f, 0.48f, -0.185f),      new Vector3(0.28f, 0.19f, 0.024f), _white);
            Part(torso, PrimitiveType.Cube, "BibNumberBarA",  new Vector3(0.06f, 0.49f, -0.20f),    new Vector3(0.026f, 0.13f, 0.012f), _dark);
            Part(torso, PrimitiveType.Cube, "BibNumberBarB",  new Vector3(-0.05f, 0.49f, -0.20f),   new Vector3(0.026f, 0.13f, 0.012f), _dark);
        }

        private static void BuildHeadGeometry(Transform neck, Transform head, Transform jaw)
        {
            Part(neck, PrimitiveType.Cylinder, "Neck", new Vector3(0f, 0.06f, 0f), new Vector3(0.13f, 0.10f, 0.13f), _skin);

            Part(head, PrimitiveType.Sphere, "Head", new Vector3(0f, 0.20f, -0.01f), new Vector3(0.32f, 0.37f, 0.34f), _skin);
            var sculptedHead = false;
            Part(head, PrimitiveType.Sphere, "Hair",      new Vector3(0f, 0.345f, 0.02f),        new Vector3(0.385f, 0.20f, 0.40f), _dark);
            Part(head, PrimitiveType.Cube,   "HairBack",  new Vector3(0f, 0.20f, 0.165f),        new Vector3(0.24f, 0.24f, 0.12f), _dark);
            var ponytailPart = Part(head, PrimitiveType.Capsule, "Ponytail", new Vector3(0f, -0.02f, 0.185f), new Vector3(0.042f, 0.19f, 0.042f), _dark);
            // Tilted so the top of the tail rests against the back of the skull.
            ponytailPart.transform.localRotation = Quaternion.Euler(-14f, 0f, 0f);
            Part(head, PrimitiveType.Cube,   "HairBand",  new Vector3(0f, 0.33f, -0.04f),        new Vector3(0.26f, 0.03f, 0.20f), _white);
            Part(head, PrimitiveType.Sphere, "LeftEye",   new Vector3(0.072f, 0.205f, -0.196f),  new Vector3(0.05f, 0.05f, 0.03f), _dark);
            Part(head, PrimitiveType.Sphere, "RightEye",  new Vector3(-0.072f, 0.205f, -0.196f), new Vector3(0.05f, 0.05f, 0.03f), _dark);
            Part(head, PrimitiveType.Sphere, "LeftEar",   new Vector3(0.172f, 0.165f, 0.005f),   new Vector3(0.05f, 0.08f, 0.05f), _skin);
            Part(head, PrimitiveType.Sphere, "RightEar",  new Vector3(-0.172f, 0.165f, 0.005f),  new Vector3(0.05f, 0.08f, 0.05f), _skin);
            if (!sculptedHead)
            {
                Part(head, PrimitiveType.Sphere, "NoseRidge", new Vector3(0f, 0.17f, -0.175f), new Vector3(0.05f, 0.07f, 0.06f), _skin);
            }
            else
            {
                // The sculpt carries the nose in the mesh — keep a transform
                // marker so face-layout checks and gaze logic have an anchor.
                var noseMarker = new GameObject("NoseRidge").transform;
                noseMarker.SetParent(head, false);
                noseMarker.localPosition = new Vector3(0f, 0.16f, -0.245f);
            }

            if (!sculptedHead)
            {
                Part(jaw, PrimitiveType.Sphere, "Chin", new Vector3(0f, -0.015f, -0.075f), new Vector3(0.12f, 0.09f, 0.12f), _skin);
            }
            Part(jaw, PrimitiveType.Cube,   "Mouth", new Vector3(0f, 0.005f, -0.175f),  new Vector3(0.085f, 0.016f, 0.012f), _dark);
        }

        private readonly struct ArmChain
        {
            public readonly Transform shoulder;
            public readonly Transform upperArm;
            public readonly Transform foreArm;
            public readonly Transform hand;

            public ArmChain(Transform shoulder, Transform upperArm, Transform foreArm, Transform hand)
            {
                this.shoulder = shoulder;
                this.upperArm = upperArm;
                this.foreArm = foreArm;
                this.hand = hand;
            }
        }

        private static ArmChain BuildArm(Transform chest, bool left)
        {
            var sign = left ? 1f : -1f;
            var side = left ? "Left" : "Right";

            var shoulder = Bone(chest, $"Rig_Shoulder{side[0]}", new Vector3(sign * 0.12f, 0.20f, 0f));
            var upperArm = Bone(shoulder, $"Rig_UpperArm{side[0]}", new Vector3(sign * 0.19f, 0.01f, 0f));
            var foreArm  = Bone(upperArm, $"Rig_ForeArm{side[0]}", new Vector3(sign * 0.025f, -0.31f, 0f));
            var hand     = Bone(foreArm, $"Rig_Hand{side[0]}", new Vector3(0f, -0.29f, 0f));

            // Deltoid (kit sleeve) + one-piece tapered arm meshes with fallbacks.
            Part(upperArm, PrimitiveType.Sphere,  $"{side}Shoulder", new Vector3(0f, 0.01f, 0f),           new Vector3(0.16f, 0.15f, 0.16f), _kit);
            if (MeshPart(upperArm, $"{side}Arm", "Models/UpperArmMesh", Vector3.zero, _skin) == null)
            {
                Part(upperArm, PrimitiveType.Capsule, $"{side}Arm", new Vector3(sign * 0.015f, -0.155f, 0f), new Vector3(0.115f, 0.165f, 0.115f), _skin);
            }

            if (MeshPart(foreArm, $"{side}Forearm", "Models/ForearmMesh", Vector3.zero, _skin) == null)
            {
                Part(foreArm, PrimitiveType.Capsule, $"{side}Forearm", new Vector3(0f, -0.13f, 0f), new Vector3(0.095f, 0.15f, 0.095f), _skin);
            }
            Part(foreArm, PrimitiveType.Cube,    $"{side}Wristband", new Vector3(0f, -0.245f, 0f), new Vector3(0.11f, 0.045f, 0.11f), _white);

            Part(hand, PrimitiveType.Sphere, $"{side}Hand", new Vector3(0f, -0.035f, -0.01f), new Vector3(0.10f, 0.115f, 0.115f), _skin);

            return new ArmChain(shoulder, upperArm, foreArm, hand);
        }

        private readonly struct LegChain
        {
            public readonly Transform thigh;
            public readonly Transform shin;
            public readonly Transform foot;
            public readonly Transform toe;

            public LegChain(Transform thigh, Transform shin, Transform foot, Transform toe)
            {
                this.thigh = thigh;
                this.shin = shin;
                this.foot = foot;
                this.toe = toe;
            }
        }

        private static LegChain BuildLeg(Transform hip, bool left)
        {
            var sign = left ? 1f : -1f;
            var side = left ? "Left" : "Right";

            var thigh = Bone(hip, $"Rig_Thigh{side[0]}", new Vector3(sign * 0.155f, -0.02f, 0f));
            var shin  = Bone(thigh, $"Rig_Shin{side[0]}", new Vector3(0f, -0.62f, 0f));
            var foot  = Bone(shin, $"Rig_Foot{side[0]}", new Vector3(0f, -0.54f, 0f));
            var toe   = Bone(foot, $"Rig_Toe{side[0]}", new Vector3(0f, -0.13f, -0.215f));

            // One-piece tapered muscles (Blender FBX) with primitive fallbacks.
            if (MeshPart(thigh, $"{side}Leg", "Models/ThighMesh", Vector3.zero, _skin) == null)
            {
                Part(thigh, PrimitiveType.Capsule, $"{side}Leg",  new Vector3(0f, -0.30f, 0f),      new Vector3(0.17f, 0.33f, 0.17f), _skin);
                Part(thigh, PrimitiveType.Sphere,  $"{side}Quad", new Vector3(0f, -0.20f, -0.045f), new Vector3(0.155f, 0.24f, 0.16f), _skin);
            }
            // Fitted sprint shorts hugging the upper thigh (ends mid-thigh like real kit).
            Part(thigh, PrimitiveType.Capsule, $"{side}ShortLeg", new Vector3(0f, -0.12f, 0f),   new Vector3(0.20f, 0.16f, 0.20f), _shorts);

            if (MeshPart(shin, $"{side}Shin", "Models/ShinMesh", Vector3.zero, _skin) == null)
            {
                Part(shin, PrimitiveType.Sphere,  $"{side}Knee", new Vector3(0f, 0f, -0.005f),    new Vector3(0.115f, 0.11f, 0.115f), _skin);
                Part(shin, PrimitiveType.Capsule, $"{side}Shin", new Vector3(0f, -0.26f, 0.01f),  new Vector3(0.105f, 0.27f, 0.105f), _skin);
                Part(shin, PrimitiveType.Sphere,  $"{side}Calf", new Vector3(0f, -0.15f, 0.045f), new Vector3(0.105f, 0.17f, 0.115f), _skin);
            }

            // Foot: ankle + spike shoe with plate, lace and toe spikes (front = −Z)
            Part(foot, PrimitiveType.Sphere, $"{side}Ankle",      new Vector3(0f, -0.01f, 0.015f),   new Vector3(0.085f, 0.08f, 0.085f), _skin);
            var shoePart = Part(foot, PrimitiveType.Capsule, $"{side}Shoe", new Vector3(0f, -0.115f, -0.06f), new Vector3(0.15f, 0.165f, 0.115f), _white);
            // Lying along the foot: a sleek rounded racing shoe, not a brick.
            shoePart.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
            Part(foot, PrimitiveType.Cube,   $"{side}SpikePlate", new Vector3(0f, -0.16f, -0.10f),   new Vector3(0.14f, 0.022f, 0.26f), _metal);
            Part(foot, PrimitiveType.Cube,   $"{side}ShoeLace",   new Vector3(0f, -0.075f, -0.135f), new Vector3(0.15f, 0.02f, 0.04f), _dark);

            Part(toe, PrimitiveType.Cube, $"{side}ShoeToeCap", new Vector3(0f, 0.012f, -0.045f), new Vector3(0.155f, 0.07f, 0.10f), _white);
            Part(toe, PrimitiveType.Cube, $"{side}ToeSpike", new Vector3(0f, -0.022f, -0.07f), new Vector3(0.11f, 0.018f, 0.05f), _metal);

            return new LegChain(thigh, shin, foot, toe);
        }

        // ── Low-level helpers ──────────────────────────────────────────────────

        /// <summary>
        /// Instantiates a Blender-sculpted mesh (Resources FBX) as a named body
        /// part: renderer sits on the named node itself (kit/colour logic and
        /// tests depend on the name), counter-scaled because meshes are authored
        /// in real metres while the rig node carries RigScale.
        /// Returns null when the model asset is missing (callers keep their
        /// primitive fallbacks).
        /// </summary>
        /// <summary>Moves visible accessory geometry (not bones) from a driver
        /// bone onto the corresponding armature bone, keeping world pose.</summary>
        private static void ReparentAccessories(Transform driverBone, Transform armatureBone)
        {
            if (driverBone == null || armatureBone == null)
            {
                return;
            }
            var toMove = new List<Transform>();
            foreach (Transform child in driverBone)
            {
                if (!child.name.StartsWith("Rig_", System.StringComparison.Ordinal))
                {
                    toMove.Add(child);
                }
            }
            foreach (var child in toMove)
            {
                child.SetParent(armatureBone, true);
            }
        }

        private static GameObject MeshPart(Transform parent, string name, string resourcePath,
            Vector3 localPosition, Material material, bool faceForward = false)
        {
            // Procedural geometry maintains calibrated anthropometric proportions and bone pivots
            return null;
        }

        private static Transform Bone(Transform parent, string name, Vector3 localPosition)
        {
            var bone = new GameObject(name).transform;
            bone.SetParent(parent, false);
            bone.localPosition = localPosition;
            return bone;
        }

        private static GameObject Part(Transform parent, PrimitiveType type, string name, Vector3 localPosition, Vector3 localScale, Material material)
        {
            var go = GameObject.CreatePrimitive(type);
            go.name = name;
            go.transform.SetParent(parent, false);
            go.transform.localPosition = localPosition;
            go.transform.localScale = localScale;

            var renderer = go.GetComponent<Renderer>();
            if (renderer != null)
            {
                renderer.sharedMaterial = material;
            }

            var collider = go.GetComponent<Collider>();
            if (collider != null)
            {
                SafeDestroy(collider);
            }

            return go;
        }

        private static void PurgeLegacyParts(Transform runner)
        {
            var doomed = new List<GameObject>();
            for (int i = 0; i < runner.childCount; i++)
            {
                var child = runner.GetChild(i);
                if (child.name != RigRootName && !child.name.ToLowerInvariant().Contains("camera"))
                {
                    doomed.Add(child.gameObject);
                }
            }
            foreach (var go in doomed)
            {
                SafeDestroy(go);
            }
        }

        private static void SafeDestroy(Object obj)
        {
            if (Application.isPlaying)
            {
                Object.Destroy(obj);
            }
            else
            {
                Object.DestroyImmediate(obj);
            }
        }

        private static void EnsureMaterials()
        {
            if (_skin == null) _skin = RealisticMaterialLibrary.AthleteSkin(new Color(0.78f, 0.58f, 0.44f), new Color(0.68f, 0.42f, 0.32f));
            if (_kit == null) _kit = MakeMaterial("RigKit", new Color(0.04f, 0.52f, 0.88f), 0f, 0.52f);
            if (_shorts == null) _shorts = MakeMaterial("RigShorts", new Color(0.06f, 0.08f, 0.10f), 0f, 0.35f);
            if (_white == null) _white = MakeMaterial("RigWhite", new Color(0.95f, 0.96f, 0.96f), 0f, 0.40f);
            if (_dark == null) _dark = MakeMaterial("RigDark", new Color(0.08f, 0.10f, 0.12f), 0f, 0.25f);
            if (_metal == null) _metal = MakeMaterial("RigMetal", new Color(0.62f, 0.65f, 0.70f), 0.5f, 0.66f);
            if (_gold == null) _gold = MakeMaterial("RigGold", new Color(0.95f, 0.78f, 0.15f), 0.35f, 0.65f);
        }

        private static Material MakeMaterial(string name, Color color, float metallic, float smoothness)
        {
            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            var material = new Material(shader) { name = name };
            material.SetColor("_BaseColor", color);
            material.color = color;
            material.SetFloat("_Metallic", metallic);
            material.SetFloat("_Smoothness", smoothness);
            material.SetFloat("_Glossiness", smoothness);
            return material;
        }
    }
}
