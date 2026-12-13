using UnityEngine;
using RunCyra.Athlete;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Builds a post-race victory podium with three skeletal-rig athletes:
    /// the winner celebrates on the top step, the minor medallists stand at
    /// ease. The player's step carries their kit colour so the moment reads
    /// instantly ("that's me on step 2").
    ///
    /// The podium is parented under the dynamic race actors root, so it is
    /// destroyed automatically when the next race rebuilds its actors.
    /// </summary>
    public static class PodiumCeremonyBuilder
    {
        public const string RootName = "PodiumCeremony";

        /// <summary>Step heights for places 1-3 (medal ceremony proportions).</summary>
        public static readonly float[] StepHeights = { 0.55f, 0.38f, 0.26f };

        /// <summary>Lateral step offsets for places 1-3 (winner centre).</summary>
        private static readonly float[] _stepX = { 0f, -1.05f, 1.05f };

        /// <summary>
        /// Builds (or returns the existing) podium.
        /// <paramref name="playerPlace"/> is 1-based; when 1-3 the matching
        /// athlete wears <paramref name="playerKit"/>, the rest cycle through
        /// <paramref name="rivalKits"/>.
        /// </summary>
        public static Transform Build(Transform parent, Vector3 localPosition,
            int playerPlace, Color playerKit, Color[] rivalKits)
        {
            if (parent == null)
            {
                return null;
            }

            var existing = parent.Find(RootName);
            if (existing != null)
            {
                return existing;
            }

            var root = new GameObject(RootName).transform;
            root.SetParent(parent, false);
            root.localPosition = localPosition;

            var slabMat = MakeMaterial("PodiumSlab", new Color(0.20f, 0.22f, 0.26f), 0f, 0.35f);
            var plateMat = MakeMaterial("PodiumPlate", new Color(0.94f, 0.95f, 0.97f), 0f, 0.45f);
            var goldMat = MakeMaterial("PodiumGold", new Color(0.94f, 0.72f, 0.20f), 0.35f, 0.62f);

            var state = WorldGameStateStore.Load();
            string podiumModel = "";
            if (state != null && state.inventory != null)
            {
                foreach (var entry in state.inventory)
                {
                    if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                    {
                        string equippedId = entry.itemId.Substring("item_equipped_".Length);
                        if (equippedId == "podium_neon") podiumModel = "Podium_Neon";
                        else if (equippedId == "podium_steam") podiumModel = "Podium_Steam";
                        else if (equippedId == "podium_gold") podiumModel = "Podium_Gold";
                    }
                }
            }

            GameObject customPrefab = null;
            if (!string.IsNullOrEmpty(podiumModel))
            {
                customPrefab = Resources.Load<GameObject>("Models/" + podiumModel);
            }

            if (customPrefab != null)
            {
                var inst = UnityEngine.Object.Instantiate(customPrefab, root, false);
                inst.name = "CustomPodiumInstance";
                inst.transform.localPosition = Vector3.zero;
                inst.transform.localRotation = Quaternion.identity;
                inst.transform.localScale = Vector3.one;
            }
            else
            {
                CreateBox(root, "PodiumBase", new Vector3(0f, 0.05f, 0f), new Vector3(3.6f, 0.10f, 1.6f), slabMat);
            }

            var rivalIndex = 0;
            for (var place = 1; place <= 3; place++)
            {
                var i = place - 1;
                var height = StepHeights[i];
                var stepRoot = new GameObject($"PodiumStep_{place}").transform;
                stepRoot.SetParent(root, false);
                stepRoot.localPosition = new Vector3(_stepX[i], 0f, 0f);

                if (customPrefab == null)
                {
                    CreateBox(stepRoot, "StepBlock", new Vector3(0f, height * 0.5f, 0f), new Vector3(1.0f, height, 1.1f), slabMat);
                    CreateBox(stepRoot, "StepPlate", new Vector3(0f, height * 0.55f, 0.56f), new Vector3(0.66f, height * 0.6f, 0.02f), plateMat);
                    for (var bar = 0; bar < place; bar++)
                    {
                        var barX = (bar - (place - 1) * 0.5f) * 0.14f;
                        CreateBox(stepRoot, "PlaceBar", new Vector3(barX, height * 0.55f, 0.58f), new Vector3(0.05f, height * 0.42f, 0.015f), place == 1 ? goldMat : slabMat);
                    }
                }

                var athleteRoot = new GameObject($"PodiumAthlete_{place}").transform;
                athleteRoot.SetParent(stepRoot, false);
                athleteRoot.localPosition = new Vector3(0f, height, 0f);
                var anim = AthleteRigBuilder.Build(athleteRoot);
                if (anim != null)
                {
                    anim.SetPostRaceReaction(place == 1 ? PostRaceReaction.Celebration : PostRaceReaction.Relief);

                    // Upper-body ceremony layer over the reaction: the winner waves to the crowd
                    // (legs keep the celebration bounce), the minor medallists applaud.
                    var ceremony = athleteRoot.gameObject.AddComponent<AthleteActionAnimator>();
                    ceremony.BindFrom(anim);
                    ceremony.Play(place == 1 ? AthleteAction.WaveToCrowd : AthleteAction.Applaud,
                        loop: true, delaySeconds: 1.2f + place * 0.6f);
                }

                var kitColor = place == playerPlace
                    ? playerKit
                    : rivalKits != null && rivalKits.Length > 0
                        ? rivalKits[rivalIndex++ % rivalKits.Length]
                        : new Color(0.72f, 0.10f, 0.08f, 1f);
                TintKit(athleteRoot, kitColor);
            }

            CreateConfetti(root);

            return root;
        }

        /// <summary>Slow multicolour confetti drifting down over the ceremony.</summary>
        private static void CreateConfetti(Transform root)
        {
            var go = new GameObject("PodiumConfetti");
            go.transform.SetParent(root, false);
            go.transform.localPosition = new Vector3(0f, 4.2f, 0f);
            go.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);

            var ps = go.AddComponent<ParticleSystem>();
            var main = ps.main;
            main.loop = true;
            main.startLifetime = 4.5f;
            main.startSpeed = 0.4f;
            main.startSize = new ParticleSystem.MinMaxCurve(0.04f, 0.09f);
            main.startRotation = new ParticleSystem.MinMaxCurve(0f, Mathf.PI * 2f);
            main.gravityModifier = 0.28f;
            main.maxParticles = 160;
            main.simulationSpace = ParticleSystemSimulationSpace.World;
            main.startColor = new ParticleSystem.MinMaxGradient(
                new Color(0.95f, 0.74f, 0.20f, 1f),
                new Color(0.20f, 0.80f, 0.98f, 1f));

            var emission = ps.emission;
            emission.rateOverTime = 26f;

            var shape = ps.shape;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale = new Vector3(4.2f, 2.0f, 0.1f);

            var rotation = ps.rotationOverLifetime;
            rotation.enabled = true;
            rotation.z = new ParticleSystem.MinMaxCurve(-3f, 3f);
        }

        /// <summary>Recolours the kit (jersey/shoulders/shorts) of a rigged athlete.</summary>
        private static void TintKit(Transform athlete, Color kitColor)
        {
            var kitMat = MakeMaterial("PodiumKit", kitColor, 0f, 0.5f);
            foreach (var partRenderer in athlete.GetComponentsInChildren<Renderer>(true))
            {
                var n = partRenderer.name;
                if (n.Contains("Torso") || n.Contains("Shoulder") || n.Contains("ShortLeg") || n.Contains("Hips") || n.Contains("ChestPanel"))
                {
                    partRenderer.sharedMaterial = kitMat;
                }
            }
        }

        private static GameObject CreateBox(Transform parent, string name, Vector3 localPosition, Vector3 localScale, Material material)
        {
            var go = GameObject.CreatePrimitive(PrimitiveType.Cube);
            go.name = name;
            go.transform.SetParent(parent, false);
            go.transform.localPosition = localPosition;
            go.transform.localScale = localScale;
            var boxRenderer = go.GetComponent<Renderer>();
            if (boxRenderer != null)
            {
                boxRenderer.sharedMaterial = material;
            }
            var collider = go.GetComponent<Collider>();
            if (collider != null)
            {
                if (Application.isPlaying)
                {
                    Object.Destroy(collider);
                }
                else
                {
                    Object.DestroyImmediate(collider);
                }
            }
            return go;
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
