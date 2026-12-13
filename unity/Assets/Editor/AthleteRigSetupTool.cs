using UnityEditor;
using UnityEngine;

namespace RunCyra.Editor
{
    /// <summary>
    /// Sets up the athlete Transform rig for ProceduralAnimation.
    ///
    /// Menu: Tools > RunCyra > Setup Athlete Rig
    ///
    /// Expects a selected GameObject as the athlete root.
    /// Creates the bone hierarchy:
    ///
    ///   Root (athlete)
    ///     Hips
    ///       Spine
    ///         Chest
    ///           Head
    ///           ShoulderL / ShoulderR
    ///             UpperArmL / UpperArmR
    ///               ForearmL / ForearmR
    ///       ThighL / ThighR
    ///         ShinL / ShinR
    ///           FootL / FootR
    ///
    /// After creation, wires the Transform references into
    /// AthleteProceduralAnimation component on the root.
    ///
    /// Also attaches:
    ///   - MeshRenderer placeholder (white capsule) per limb segment
    ///   - KitMaterialApplicator (body renderer reference)
    ///   - SpeedTrail TrailRenderer on feet
    /// </summary>
    public static class AthleteRigSetupTool
    {
        [MenuItem("Tools/RunCyra/Setup Athlete Rig")]
        public static void SetupRig()
        {
            var root = Selection.activeGameObject;
            if (root == null)
            {
                EditorUtility.DisplayDialog("RunCyra — Athlete Rig",
                    "Select the athlete root GameObject first.", "OK");
                return;
            }

            Undo.RegisterCompleteObjectUndo(root, "Setup Athlete Rig");

            // ── Build bone hierarchy ───────────────────────────────────────────────
            var hips      = GetOrCreate(root,     "Hips",       new Vector3(0, 0.95f, 0));
            var spine     = GetOrCreate(hips,     "Spine",      new Vector3(0, 0.13f, 0));
            var chest     = GetOrCreate(spine,    "Chest",      new Vector3(0, 0.14f, 0));
            var head      = GetOrCreate(chest,    "Head",       new Vector3(0, 0.24f, 0));

            var shoulderL = GetOrCreate(chest,    "ShoulderL",  new Vector3(-0.08f, 0.18f, 0));
            var upperArmL = GetOrCreate(shoulderL,"UpperArmL",  new Vector3(-0.16f, 0, 0));
            var forearmL  = GetOrCreate(upperArmL,"ForearmL",   new Vector3(-0.26f, 0, 0));

            var shoulderR = GetOrCreate(chest,    "ShoulderR",  new Vector3(0.08f, 0.18f, 0));
            var upperArmR = GetOrCreate(shoulderR,"UpperArmR",  new Vector3(0.16f, 0, 0));
            var forearmR  = GetOrCreate(upperArmR,"ForearmR",   new Vector3(0.26f, 0, 0));

            var thighL    = GetOrCreate(hips,     "ThighL",     new Vector3(-0.10f, -0.05f, 0));
            var shinL     = GetOrCreate(thighL,   "ShinL",      new Vector3(0, -0.42f, 0));
            var footL     = GetOrCreate(shinL,    "FootL",      new Vector3(0, -0.40f, 0.06f));

            var thighR    = GetOrCreate(hips,     "ThighR",     new Vector3(0.10f, -0.05f, 0));
            var shinR     = GetOrCreate(thighR,   "ShinR",      new Vector3(0, -0.42f, 0));
            var footR     = GetOrCreate(shinR,    "FootR",      new Vector3(0, -0.40f, 0.06f));

            // ── Placeholder capsule renderers ─────────────────────────────────────
            AddCapsule(hips,      0.16f, 0.28f, "Body");
            AddCapsule(head,      0.12f, 0.20f, "Head");
            AddCapsule(upperArmL, 0.04f, 0.24f, "ArmL");
            AddCapsule(forearmL,  0.035f,0.22f, "ForearmL");
            AddCapsule(upperArmR, 0.04f, 0.24f, "ArmR");
            AddCapsule(forearmR,  0.035f,0.22f, "ForearmR");
            AddCapsule(thighL,    0.07f, 0.40f, "ThighL");
            AddCapsule(shinL,     0.055f,0.38f, "ShinL");
            AddCapsule(thighR,    0.07f, 0.40f, "ThighR");
            AddCapsule(shinR,     0.055f,0.38f, "ShinR");

            // ── Wire ProceduralAnimation ──────────────────────────────────────────
            var anim = root.GetComponent<RunCyra.Athlete.AthleteProceduralAnimation>()
                    ?? root.AddComponent<RunCyra.Athlete.AthleteProceduralAnimation>();

            anim.hip           = hips.transform;
            anim.torso         = spine.transform;
            anim.neck          = chest.transform;
            anim.head          = head.transform;
            anim.thighL        = thighL.transform;
            anim.shinL         = shinL.transform;
            anim.thighR        = thighR.transform;
            anim.shinR         = shinR.transform;
            anim.upperArmL     = upperArmL.transform;
            anim.foreArmL      = forearmL.transform;
            anim.upperArmR     = upperArmR.transform;
            anim.foreArmR      = forearmR.transform;
            EditorUtility.SetDirty(anim);

            // ── Wire KitMaterialApplicator ────────────────────────────────────────
            var kitApplicator = root.GetComponent<RunCyra.Athlete.KitMaterialApplicator>()
                             ?? root.AddComponent<RunCyra.Athlete.KitMaterialApplicator>();
            // Body renderer is the capsule on hips
            var bodyRend = hips.GetComponentInChildren<SkinnedMeshRenderer>();
            if (bodyRend) kitApplicator.bodyRenderer = bodyRend;
            EditorUtility.SetDirty(kitApplicator);

            // ── Speed trail on both feet ──────────────────────────────────────────
            AddSpeedTrail(footL);
            AddSpeedTrail(footR);

            // ── KitMaterialApplicator starting blocks reference ───────────────────
            var blocks = root.GetComponentInChildren<RunCyra.Track.ProceduralStartingBlocks>();
            // (will be null if blocks not yet in scene — that's fine)

            Debug.Log($"[RunCyra] Athlete rig setup complete on '{root.name}'. " +
                      $"Bones created, ProceduralAnimation wired.");
            Selection.activeGameObject = root;
        }

        [MenuItem("Tools/RunCyra/Setup Athlete Rig", true)]
        private static bool SetupRigValidate() => Selection.activeGameObject != null;

        // ── Helpers ───────────────────────────────────────────────────────────────
        private static GameObject GetOrCreate(GameObject parent, string name, Vector3 localPos)
        {
            var t = parent.transform.Find(name);
            if (t != null) return t.gameObject;

            var go = new GameObject(name);
            go.transform.SetParent(parent.transform, false);
            go.transform.localPosition = localPos;
            go.transform.localRotation = Quaternion.identity;
            go.transform.localScale    = Vector3.one;
            Undo.RegisterCreatedObjectUndo(go, $"Create {name}");
            return go;
        }

        private static void AddCapsule(GameObject parent, float radius, float height, string meshName)
        {
            // Skip if already has renderer
            if (parent.GetComponentInChildren<MeshRenderer>() != null) return;

            var go = GameObject.CreatePrimitive(PrimitiveType.Capsule);
            go.name = meshName + "_Mesh";
            go.transform.SetParent(parent.transform, false);
            go.transform.localPosition = new Vector3(0, height * 0.5f, 0);
            go.transform.localScale    = new Vector3(radius * 2f, height * 0.5f, radius * 2f);

            // Remove collider — we don't need physics collision on limb meshes
            var col = go.GetComponent<Collider>();
            if (col) Object.DestroyImmediate(col);

            // Assign default skin material
            var rend = go.GetComponent<MeshRenderer>();
            if (rend)
            {
                var mat = AssetDatabase.LoadAssetAtPath<Material>("Assets/Materials/M_AthleteKit.mat");
                if (mat) rend.sharedMaterial = mat;
            }

            Undo.RegisterCreatedObjectUndo(go, $"Create capsule {meshName}");
        }

        private static void AddSpeedTrail(GameObject foot)
        {
            if (foot.GetComponent<TrailRenderer>() != null) return;

            var trail = foot.AddComponent<TrailRenderer>();
            trail.time             = 0.15f;
            trail.startWidth       = 0.06f;
            trail.endWidth         = 0.00f;
            trail.minVertexDistance= 0.01f;
            trail.autodestruct     = false;
            trail.emitting         = false;  // enabled at runtime by speed threshold

            var mat = AssetDatabase.LoadAssetAtPath<Material>("Assets/Materials/M_SpeedTrail.mat");
            if (mat) trail.sharedMaterial = mat;

            EditorUtility.SetDirty(trail);
        }
    }
}
