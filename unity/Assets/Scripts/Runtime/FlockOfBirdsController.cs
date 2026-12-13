using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Environment
{
    /// <summary>
    /// Animates realistic soaring and perched birds across the stadium sky and campus trees.
    /// Uses the newly imported 3D Bird models with organic circling kinematics.
    /// </summary>
    public class FlockOfBirdsController : MonoBehaviour
    {
        [Header("Flock Settings")]
        public int soaringBirdCount = 5;
        public float skyAltitude = 48f;
        public float circleRadius = 55f;
        public float flightSpeed = 12f;

        private class BirdInstance
        {
            public Transform transform;
            public float baseRadius;
            public float baseAltitude;
            public float angularSpeed;
            public float currentAngle;
            public float waveOffset;
        }

        private readonly List<BirdInstance> _birds = new List<BirdInstance>();

        private void Start()
        {
            SpawnSoaringFlock();
            SpawnPerchedBirds();
        }

        private void SpawnSoaringFlock()
        {
            var birdPrefabs = new List<GameObject>();
            var b1 = Resources.Load<GameObject>("Models/Environment/MOD_Bird_V1_HighRes");
            var b2 = Resources.Load<GameObject>("Models/Environment/MOD_Bird_V1_MidRes");
            var b3 = Resources.Load<GameObject>("Models/Environment/MOD_Bird_Soaring");
            var b4 = Resources.Load<GameObject>("Models/Environment/MOD_Bird_Perched");
            if (b1 != null) birdPrefabs.Add(b1);
            if (b2 != null) birdPrefabs.Add(b2);
            if (b3 != null) birdPrefabs.Add(b3);
            if (b4 != null) birdPrefabs.Add(b4);

            if (birdPrefabs.Count == 0) return;

            var flockRoot = new GameObject("SoaringFlock").transform;
            flockRoot.SetParent(transform, false);

            for (int i = 0; i < soaringBirdCount; i++)
            {
                var prefab = birdPrefabs[i % birdPrefabs.Count];
                var birdGO = Instantiate(prefab, flockRoot, false);
                birdGO.name = $"SoaringBird_{i}_{prefab.name}";
                float r = circleRadius + Random.Range(-12f, 15f);
                float alt = skyAltitude + Random.Range(-5f, 14f);
                float ang = (i / (float)soaringBirdCount) * 360f + Random.Range(-20f, 20f);
                float spd = (flightSpeed + Random.Range(-2.5f, 3.5f)) / r;

                float scale = (prefab == b1 || prefab == b2) ? Random.Range(0.025f, 0.035f) : Random.Range(0.85f, 1.25f);
                birdGO.transform.localScale = Vector3.one * scale;

                ConfigureBirdMaterial(birdGO);

                _birds.Add(new BirdInstance
                {
                    transform = birdGO.transform,
                    baseRadius = r,
                    baseAltitude = alt,
                    angularSpeed = spd,
                    currentAngle = ang * Mathf.Deg2Rad,
                    waveOffset = Random.Range(0f, 10f)
                });
            }
        }

        private void SpawnPerchedBirds()
        {
            var birdPrefabs = new List<GameObject>();
            var b1 = Resources.Load<GameObject>("Models/Environment/MOD_Bird_V1_HighRes");
            var b2 = Resources.Load<GameObject>("Models/Environment/MOD_Bird_V1_MidRes");
            var b4 = Resources.Load<GameObject>("Models/Environment/MOD_Bird_Perched");
            if (b1 != null) birdPrefabs.Add(b1);
            if (b2 != null) birdPrefabs.Add(b2);
            if (b4 != null) birdPrefabs.Add(b4);

            if (birdPrefabs.Count == 0) return;

            var perchedRoot = new GameObject("PerchedBirds").transform;
            perchedRoot.SetParent(transform, false);

            // Perch locations on stadium floodlight towers, scoreboard gantry, and outer trees
            Vector3[] perches = new[]
            {
                new Vector3(-32f, 22.5f, -12f),
                new Vector3(32f, 22.5f, -12f),
                new Vector3(-32f, 22.5f, 45f),
                new Vector3(32f, 22.5f, 45f),
                new Vector3(0f, 24.5f, -33f),
                new Vector3(-22f, 4.2f, -8f),
                new Vector3(22f, 4.2f, -8f)
            };

            for (int i = 0; i < perches.Length; i++)
            {
                var prefab = birdPrefabs[i % birdPrefabs.Count];
                var birdGO = Instantiate(prefab, perchedRoot, false);
                birdGO.name = $"PerchedBird_{i}_{prefab.name}";
                birdGO.transform.localPosition = perches[i];
                birdGO.transform.localRotation = Quaternion.Euler(0f, Random.Range(0f, 360f), 0f);
                
                float scale = (prefab == b1 || prefab == b2) ? Random.Range(0.025f, 0.035f) : Random.Range(0.85f, 1.15f);
                birdGO.transform.localScale = Vector3.one * scale;

                ConfigureBirdMaterial(birdGO);
            }
        }

        private static void ConfigureBirdMaterial(GameObject birdGO)
        {
            if (birdGO == null) return;
            var renderers = birdGO.GetComponentsInChildren<Renderer>();
            if (renderers == null || renderers.Length == 0) return;

            var diffTex = Resources.Load<Texture2D>("Textures/12248_Bird_v1_diff") 
                       ?? Resources.Load<Texture2D>("Textures/12214_Bird_diffuse")
                       ?? Resources.Load<Texture2D>("Textures/Bird_Diff_Tex")
                       ?? Resources.Load<Texture2D>("Textures/Bird_Soaring_Diff_Tex");
            var bumpTex = Resources.Load<Texture2D>("Textures/Map__7_Normal Bump");
            var urpShader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");

            foreach (var rend in renderers)
            {
                if (rend == null) continue;
                var mat = new Material(urpShader);
                if (diffTex != null)
                {
                    mat.mainTexture = diffTex;
                    mat.SetTexture("_BaseMap", diffTex);
                }
                if (bumpTex != null)
                {
                    mat.SetTexture("_BumpMap", bumpTex);
                    mat.EnableKeyword("_NORMALMAP");
                }
                rend.sharedMaterial = mat;
            }
        }

        private void Update()
        {
            float dt = Time.deltaTime;
            float time = Time.time;

            for (int i = 0; i < _birds.Count; i++)
            {
                var bird = _birds[i];
                if (bird.transform == null) continue;

                bird.currentAngle += bird.angularSpeed * dt;
                float x = Mathf.Cos(bird.currentAngle) * bird.baseRadius;
                float z = Mathf.Sin(bird.currentAngle) * bird.baseRadius;
                float y = bird.baseAltitude + Mathf.Sin(time * 0.8f + bird.waveOffset) * 2.5f;

                Vector3 targetPos = new Vector3(x, y, z);
                // Compute tangent forward direction
                Vector3 tangent = new Vector3(-Mathf.Sin(bird.currentAngle), Mathf.Cos(time * 0.8f + bird.waveOffset) * 0.12f, Mathf.Cos(bird.currentAngle));

                bird.transform.localPosition = targetPos;
                if (tangent.sqrMagnitude > 0.001f)
                {
                    bird.transform.localRotation = Quaternion.LookRotation(tangent, Vector3.up);
                }
            }
        }
    }
}
