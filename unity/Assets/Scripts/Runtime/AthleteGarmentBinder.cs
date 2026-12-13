using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Navléká oděvní meshe na kostru atleta.
    ///
    /// Oblečení je exportované ze stejného Blender rigu jako tělo, takže stačí
    /// přemapovat pole <c>SkinnedMeshRenderer.bones</c> podle jmen kostí na
    /// kostru, která už na scéně je — klasický „modular character" postup.
    /// Vlastní kostru z prefabu oděvu pak zahodíme; kus látky se od té chvíle
    /// deformuje přesně s tělem, včetně biomechanické animace běhu.
    /// </summary>
    public static class AthleteGarmentBinder
    {
        public const string GarmentRootName = "Garments";
        private const string ModelPath = "Models/Athlete/";
        private const string TexturePath = "Textures/AthleteKit/";

        private static readonly Dictionary<string, Material> _materialCache =
            new Dictionary<string, Material>();

        /// <summary>
        /// Najde kostru atleta.  Nehledá konkrétní jméno kosti — rigy se liší
        /// (MakeHuman `pelvis`, Mixamo `mixamorig:Hips`, vlastní `Hips`) — ale
        /// vezme kosti přímo z naskinovaného těla, což platí vždycky.
        /// </summary>
        public static Transform FindArmature(Transform athleteRoot)
        {
            if (athleteRoot == null) return null;
            foreach (var renderer in athleteRoot.GetComponentsInChildren<SkinnedMeshRenderer>(true))
            {
                if (renderer.rootBone != null) return renderer.rootBone;
                if (renderer.bones != null && renderer.bones.Length > 0 && renderer.bones[0] != null)
                {
                    var bone = renderer.bones[0];
                    return bone.parent != null ? bone.parent : bone;
                }
            }
            foreach (var child in athleteRoot.GetComponentsInChildren<Transform>(true))
            {
                if (child.name == "Hips" || child.name == "pelvis" || child.name == "Root")
                {
                    return child.parent != null ? child.parent : child;
                }
            }
            return null;
        }

        /// <summary>Obleče na atleta seznam kusů (meshKey → textureKey).</summary>
        public static int ApplyLoadout(Transform athleteRoot,
                                       IEnumerable<KeyValuePair<string, string>> pieces)
        {
            if (athleteRoot == null) return 0;

            var existing = athleteRoot.Find(GarmentRootName);
            if (existing != null) SafeDestroy(existing.gameObject);

            var armature = FindArmature(athleteRoot);
            if (armature == null)
            {
                GameLog.Warn("[Garment] kostra atleta nenalezena, oblečení se nenavleklo");
                return 0;
            }

            // Mapa kostí se sbírá od kořene kostry, ne od atleta — kdyby se
            // hledalo v celé hierarchii, chytly by se i kosti z prefabu oděvu.
            var root = armature;
            while (root.parent != null && root.parent.GetComponentInChildren<SkinnedMeshRenderer>(true) != null
                   && root.parent.name != athleteRoot.name)
            {
                root = root.parent;
            }
            var bones = CollectBones(root);
            var garmentRoot = new GameObject(GarmentRootName).transform;
            garmentRoot.SetParent(athleteRoot, false);

            int attached = 0;
            foreach (var piece in pieces)
            {
                if (Attach(garmentRoot, bones, armature, piece.Key, piece.Value)) attached++;
            }
            return attached;
        }

        private static bool Attach(Transform garmentRoot, Dictionary<string, Transform> bones,
                                   Transform armature, string meshKey, string textureKey)
        {
            if (string.IsNullOrEmpty(meshKey)) return false;
            var prefab = Resources.Load<GameObject>(ModelPath + meshKey);
            if (prefab == null)
            {
                GameLog.Warn($"[Garment] chybí mesh {ModelPath}{meshKey}");
                return false;
            }

            var instance = Object.Instantiate(prefab, garmentRoot);
            instance.name = meshKey;
            // Importovaný Animator by při každém snímku přepsal pózu zpět na rest.
            var animator = instance.GetComponent<Animator>();
            if (animator != null) SafeDestroy(animator);

            var material = GetMaterial(textureKey, meshKey);
            var renderers = instance.GetComponentsInChildren<SkinnedMeshRenderer>(true);
            if (renderers.Length == 0)
            {
                SafeDestroy(instance);
                return false;
            }

            foreach (var renderer in renderers)
            {
                var source = renderer.bones;
                var mapped = new Transform[source.Length];
                bool complete = true;
                for (int i = 0; i < source.Length; i++)
                {
                    if (source[i] != null)
                        mapped[i] = ResolveSafeGarmentBone(meshKey, source[i].name, bones, armature);
                    else
                        complete = false;
                }
                if (!complete)
                {
                    GameLog.Warn($"[Garment] {meshKey}: kostru se nepodařilo napárovat celou");
                }
                renderer.bones = mapped;
                if (renderer.rootBone != null && bones.TryGetValue(renderer.rootBone.name, out var rootBone))
                    renderer.rootBone = rootBone;
                else
                    renderer.rootBone = armature;

                renderer.transform.SetParent(garmentRoot, false);
                renderer.transform.localPosition = Vector3.zero;
                renderer.transform.localRotation = Quaternion.identity;
                renderer.transform.localScale = Vector3.one;
                renderer.updateWhenOffscreen = false;
                renderer.localBounds = new Bounds(new Vector3(0f, 0.9f, 0f), new Vector3(1.4f, 2.2f, 1.4f));
                if (material != null) renderer.sharedMaterial = material;

                SetUpCloth(renderer, meshKey, bones);
            }

            // Zbytek prefabu (vlastní kostra, prázdné uzly) už není potřeba.
            SafeDestroy(instance);
            return true;
        }

        private static Transform ResolveSafeGarmentBone(
            string meshKey,
            string boneName,
            Dictionary<string, Transform> bones,
            Transform armature)
        {
            bool isLowerGarment = meshKey != null &&
                (meshKey.IndexOf("shorts", System.StringComparison.OrdinalIgnoreCase) >= 0 ||
                 meshKey.IndexOf("socks", System.StringComparison.OrdinalIgnoreCase) >= 0 ||
                 meshKey.IndexOf("shoe", System.StringComparison.OrdinalIgnoreCase) >= 0);
            bool isTorsoGarment = meshKey != null &&
                (meshKey.IndexOf("singlet", System.StringComparison.OrdinalIgnoreCase) >= 0 ||
                 meshKey.IndexOf("bib", System.StringComparison.OrdinalIgnoreCase) >= 0) &&
                meshKey.IndexOf("aero", System.StringComparison.OrdinalIgnoreCase) < 0;

            string lower = boneName.ToLowerInvariant();
            if (isLowerGarment &&
                (lower.Contains("arm") || lower.Contains("hand") || lower.Contains("clavicle") ||
                 lower.Contains("thumb") || lower.Contains("index") || lower.Contains("middle") ||
                 lower.Contains("ring") || lower.Contains("pinky") || lower.Contains("neck") ||
                 lower.Contains("head")))
            {
                if (bones.TryGetValue("pelvis", out var pelvis)) return pelvis;
                if (bones.TryGetValue("Hips", out var hips)) return hips;
                return armature;
            }

            if (isTorsoGarment &&
                (lower.Contains("lowerarm") || lower.Contains("hand") || lower.Contains("thumb") ||
                 lower.Contains("index") || lower.Contains("middle") || lower.Contains("ring") ||
                 lower.Contains("pinky") || lower.Contains("calf") || lower.Contains("foot") ||
                 lower.Contains("ball") || lower.Contains("toe")))
            {
                if (bones.TryGetValue("spine_02", out var spine2)) return spine2;
                if (bones.TryGetValue("spine_01", out var spine1)) return spine1;
                if (bones.TryGetValue("pelvis", out var pelvis)) return pelvis;
                return armature;
            }

            if (bones.TryGetValue(boneName, out var exact))
            {
                return exact;
            }
            return armature;
        }

        /// <summary>Kusy, které se mají chovat jako látka (lem se hýbe za pohybu).</summary>
        private static readonly Dictionary<string, float> ClothPieces =
            new Dictionary<string, float>
            {
                { "singlet", 0.018f },   // závodní dres je přiléhavý, hraje jen lem
                { "shorts", 0.026f },    // nohavice se rozevlají víc
                { "bib", 0.038f },       // startovní číslo plandá nejvíc
            };

        /// <summary>
        /// Zapne simulaci látky na volných kusech oděvu.
        ///
        /// Dres přišitý ke kůži vypadá jako lakovaná skořepina.  Unity Cloth
        /// nechá horní část ukotvenou v kostře a lem se rozhýbe podle pohybu —
        /// každý vrchol dostane povolenou vzdálenost podle výšky.
        /// </summary>
        /// <summary>
        /// Zapne látku i mimo herní režim. Ve hře zůstává vypnutá, protože bez
        /// krokované fyziky Cloth nahradí síť nesimulovanými vrcholy a v dresu
        /// jsou pak na editorových snímcích díry. Testy a nástroje, které mají
        /// ověřit koeficienty, si ji ale vyžádat musí — jinak by se nastavení
        /// látky nedalo zkontrolovat vůbec.
        /// </summary>
        public static bool SimulateClothOutsidePlayMode;

        private static void SetUpCloth(SkinnedMeshRenderer renderer, string meshKey,
                                       Dictionary<string, Transform> bones)
        {
            float slack = 0f;
            foreach (var piece in ClothPieces)
            {
                if (meshKey != null && meshKey.IndexOf(piece.Key,
                        System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    slack = piece.Value;
                    break;
                }
            }
            if (slack <= 0f) return;

            // Mimo herní režim se fyzika nekrokuje: komponenta Cloth nahradí
            // síť svými nesimulovanými vrcholy a v editorových snímcích jsou
            // pak v dresu díry.  Látku proto zapínáme jen za běhu hry — a testy
            // i nástroje, které chtějí ověřit její nastavení, si ji vyžádají
            // přes SimulateClothOutsidePlayMode.
            if (!Application.isPlaying && !SimulateClothOutsidePlayMode) return;

            var mesh = renderer.sharedMesh;
            if (mesh == null || !mesh.isReadable)
            {
                GameLog.Warn($"[Garment] {meshKey}: mesh není čitelný, látka se nesimuluje");
                return;
            }

            var cloth = renderer.gameObject.GetComponent<Cloth>();
            if (cloth == null) cloth = renderer.gameObject.AddComponent<Cloth>();

            var vertices = cloth.vertices;
            if (vertices == null || vertices.Length == 0) return;

            float low = float.MaxValue, high = float.MinValue;
            foreach (var vertex in vertices)
            {
                if (vertex.y < low) low = vertex.y;
                if (vertex.y > high) high = vertex.y;
            }
            float span = Mathf.Max(high - low, 1e-4f);

            var coefficients = new ClothSkinningCoefficient[vertices.Length];
            for (int i = 0; i < vertices.Length; i++)
            {
                // 0 nahoře (ramínka, guma v pase) → plná volnost dole u lemu
                float t = Mathf.Clamp01((high - vertices[i].y) / span);
                float freedom = slack * t * t;
                coefficients[i].maxDistance = freedom;
                coefficients[i].collisionSphereDistance = freedom * 0.5f;
            }
            cloth.coefficients = coefficients;

            cloth.stretchingStiffness = 0.85f;
            cloth.bendingStiffness = 0.65f;
            cloth.damping = 0.35f;
            cloth.friction = 0.5f;
            cloth.worldVelocityScale = 0.45f;
            cloth.worldAccelerationScale = 0.22f;
            cloth.useGravity = true;
            cloth.clothSolverFrequency = 120f;
            // Bez náhodného zrychlení látka při rovnoměrném běhu „zamrzne";
            // tohle jí dá jemné chvění, jaké má skutečná tkanina v protivětru.
            cloth.randomAcceleration = new Vector3(0.6f, 0.25f, 0.6f);
            cloth.externalAcceleration = new Vector3(0f, 0f, -0.8f);
            cloth.sleepThreshold = 0.08f;

            cloth.capsuleColliders = BuildBodyColliders(bones);
        }

        /// <summary>Kapsle na trupu a stehnech, aby látka neprošla tělem.</summary>
        private static CapsuleCollider[] BuildBodyColliders(Dictionary<string, Transform> bones)
        {
            var colliders = new List<CapsuleCollider>();
            string[][] segments =
            {
                new[] { "spine01", "spine_01", "spine", "Spine" },
                new[] { "pelvis", "Hips", "hips" },
                new[] { "upperleg01.L", "thigh_l", "LeftUpLeg" },
                new[] { "upperleg01.R", "thigh_r", "RightUpLeg" },
            };
            float[] radii = { 0.145f, 0.150f, 0.085f, 0.085f };

            for (int i = 0; i < segments.Length; i++)
            {
                Transform bone = null;
                foreach (var name in segments[i])
                {
                    if (bones.TryGetValue(name, out bone) && bone != null) break;
                }
                if (bone == null) continue;

                var collider = bone.GetComponent<CapsuleCollider>();
                if (collider == null)
                {
                    collider = bone.gameObject.AddComponent<CapsuleCollider>();
                    collider.isTrigger = true;
                }
                collider.radius = radii[i];
                collider.height = radii[i] * 3.2f;
                collider.direction = 1;                 // podél kosti (Y)
                colliders.Add(collider);
            }
            return colliders.ToArray();
        }

        private static Dictionary<string, Transform> CollectBones(Transform armature)
        {
            var map = new Dictionary<string, Transform>();
            foreach (var bone in armature.GetComponentsInChildren<Transform>(true))
            {
                if (!map.ContainsKey(bone.name)) map[bone.name] = bone;
            }
            return map;
        }

        /// <summary>Mikroreliéf tkaniny — bez něj vypadá dres jako natřený plast.</summary>
        private static Texture2D LoadFabricNormal(string meshKey)
        {
            if (string.IsNullOrEmpty(meshKey)) return null;
            // meshKey je "Kit_singlet_racer" → normálová mapa "Kit_singlet_racer_Normal"
            return Resources.Load<Texture2D>(TexturePath + meshKey + "_Normal");
        }

        private static Material GetMaterial(string textureKey, string meshKey = null)
        {
            if (string.IsNullOrEmpty(textureKey)) return null;
            if (_materialCache.TryGetValue(textureKey, out var cached) && cached != null)
                return cached;

            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            var material = new Material(shader) { name = "Kit_" + textureKey };
            var texture = Resources.Load<Texture2D>(TexturePath + textureKey);
            if (texture != null)
            {
                material.SetTexture("_BaseMap", texture);
                material.SetTexture("_MainTex", texture);
            }
            material.SetColor("_BaseColor", Color.white);

            var fabricNormal = LoadFabricNormal(meshKey);
            if (fabricNormal != null)
            {
                material.SetTexture("_BumpMap", fabricNormal);
                material.SetFloat("_BumpScale", 0.45f);
                material.EnableKeyword("_NORMALMAP");
            }
            material.SetFloat("_Metallic", 0f);
            material.SetFloat("_Smoothness", 0.18f);
            _materialCache[textureKey] = material;
            return material;
        }

        private static void SafeDestroy(Object target)
        {
            if (target == null) return;
            if (Application.isPlaying) Object.Destroy(target);
            else Object.DestroyImmediate(target);
        }
    }
}
