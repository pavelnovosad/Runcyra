using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Physics-informed Sand Pit Heightmap Deformation & Particles Splash Controller.
    /// Procedurally generates a dynamic 3D sand mesh and deforms it dynamically upon athlete's
    /// heel/body impact, creating realistic indentations and displacement mounds.
    /// </summary>
    [RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
    public class SandDeformationController : MonoBehaviour
    {
        public static SandDeformationController Instance { get; private set; }

        [Header("Sand Pit Dimensions")]
        public float pitWidth = 3.0f;
        public float pitLength = 8.0f;
        public int gridWidth = 64;   // Resolution along X
        public int gridLength = 128; // Resolution along Z

        [Header("Deformation Physics")]
        public float volumeConservationFactor = 0.65f; // how much sand pushes up around heels
        public float sandGrainRoughness = 0.05f;

        [Header("Splash Effects")]
        public ParticleSystem sandSplashParticles;

        private Mesh _sandMesh;
        private Vector3[] _vertices;
        private float[,] _heights;
        private MeshFilter _meshFilter;

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            _meshFilter = GetComponent<MeshFilter>();
        }

        private void Start()
        {
            GenerateProceduralSandMesh();
            SetupDynamicSplashParticles();
        }

        private void GenerateProceduralSandMesh()
        {
            _sandMesh = new Mesh();
            _sandMesh.name = "TV_Dynamic_Sand_Pit";

            int totalVerts = gridWidth * gridLength;
            _vertices = new Vector3[totalVerts];
            Vector2[] uvs = new Vector2[totalVerts];
            _heights = new float[gridWidth, gridLength];

            float dx = pitWidth / (gridWidth - 1);
            float dz = pitLength / (gridLength - 1);

            // 1. Generate grid vertices and UV coordinates
            for (int z = 0; z < gridLength; z++)
            {
                for (int x = 0; x < gridWidth; x++)
                {
                    int idx = z * gridWidth + x;
                    float px = -pitWidth * 0.5f + x * dx;
                    float pz = -pitLength * 0.5f + z * dz;
                    
                    // Add micro grain noise for realistic organic sand texture
                    float grain = Random.Range(-sandGrainRoughness * 0.05f, sandGrainRoughness * 0.05f);
                    _vertices[idx] = new Vector3(px, grain, pz);
                    _heights[x, z] = grain;
                    uvs[idx] = new Vector2((float)x / (gridWidth - 1), (float)z / (gridLength - 1));
                }
            }

            // 2. Generate grid triangles
            int numTriangles = (gridWidth - 1) * (gridLength - 1) * 6;
            int[] triangles = new int[numTriangles];
            int tIdx = 0;

            for (int z = 0; z < gridLength - 1; z++)
            {
                for (int x = 0; x < gridWidth - 1; x++)
                {
                    int row1 = z * gridWidth + x;
                    int row2 = (z + 1) * gridWidth + x;

                    triangles[tIdx++] = row1;
                    triangles[tIdx++] = row2;
                    triangles[tIdx++] = row1 + 1;

                    triangles[tIdx++] = row1 + 1;
                    triangles[tIdx++] = row2;
                    triangles[tIdx++] = row2 + 1;
                }
            }

            _sandMesh.vertices = _vertices;
            _sandMesh.uv = uvs;
            _sandMesh.triangles = triangles;
            _sandMesh.RecalculateNormals();
            _sandMesh.RecalculateBounds();

            _meshFilter.mesh = _sandMesh;
        }

        private void SetupDynamicSplashParticles()
        {
            if (sandSplashParticles != null) return;

            // Instantiate a lightweight high-speed custom sand particle burst
            var particleGo = new GameObject("TV_Sand_Splash_Particles");
            particleGo.transform.SetParent(transform, false);
            particleGo.transform.localPosition = new Vector3(0f, 0.05f, 0f);

            sandSplashParticles = particleGo.AddComponent<ParticleSystem>();
            var main = sandSplashParticles.main;
            main.duration = 1.0f;
            main.loop = false;
            main.startSpeed = new ParticleSystem.MinMaxCurve(2.0f, 5.0f);
            main.startSize = new ParticleSystem.MinMaxCurve(0.04f, 0.12f);
            main.gravityModifier = 2.0f; // sand falls back quickly
            main.maxParticles = 500;
            
            // Set sand organic yellow-grey color
            main.startColor = new Color(0.85f, 0.81f, 0.72f);

            var emission = sandSplashParticles.emission;
            emission.enabled = false;

            var shape = sandSplashParticles.shape;
            shape.shapeType = ParticleSystemShapeType.Cone;
            shape.angle = 35f;
            shape.radius = 0.25f;

            // Setup renderer
            var renderer = particleGo.GetComponent<ParticleSystemRenderer>();
            renderer.renderMode = ParticleSystemRenderMode.Billboard;
            renderer.material = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            renderer.material.color = new Color(0.85f, 0.81f, 0.72f);
        }

        /// <summary>
        /// Deform the 3D Sand Heightmap based on heel/body impact point.
        /// Conserves total sand volume by pushing up mounds around the impact center.
        /// </summary>
        public void DeformSand(Vector3 impactWorldPos, float radius, float maxDepth)
        {
            Vector3 localPos = transform.InverseTransformPoint(impactWorldPos);
            float impactX = localPos.x;
            float impactZ = localPos.z;

            float dx = pitWidth / (gridWidth - 1);
            float dz = pitLength / (gridLength - 1);

            bool modified = false;

            for (int z = 0; z < gridLength; z++)
            {
                float pz = -pitLength * 0.5f + z * dz;
                float distZ = pz - impactZ;
                if (Mathf.Abs(distZ) > radius * 1.5f) continue;

                for (int x = 0; x < gridWidth; x++)
                {
                    float px = -pitWidth * 0.5f + x * dx;
                    float distX = px - impactX;
                    float distance = Mathf.Sqrt(distX * distX + distZ * distZ);

                    if (distance < radius)
                    {
                        // Impact center: depress sand heightmap (compression indentation)
                        float factor = (radius - distance) / radius;
                        float delta = factor * maxDepth;
                        _heights[x, z] -= delta;
                        modified = true;
                    }
                    else if (distance < radius * 1.5f)
                    {
                        // Outer ring: elevate sand heightmap (volume conservation displacement)
                        float outerFactor = (radius * 1.5f - distance) / (radius * 0.5f);
                        float moundDelta = outerFactor * maxDepth * volumeConservationFactor;
                        _heights[x, z] += moundDelta;
                        modified = true;
                    }
                }
            }

            if (modified)
            {
                // Update vertex positions based on new height profile
                for (int z = 0; z < gridLength; z++)
                {
                    for (int x = 0; x < gridWidth; x++)
                    {
                        int idx = z * gridWidth + x;
                        Vector3 v = _vertices[idx];
                        v.y = _heights[x, z];
                        _vertices[idx] = v;
                    }
                }

                _sandMesh.vertices = _vertices;
                _sandMesh.RecalculateNormals();
                _sandMesh.RecalculateBounds();

                // Trigger dynamic particle burst
                TriggerSplashEffect(impactWorldPos);
            }
        }

        private void TriggerSplashEffect(Vector3 worldPos)
        {
            if (sandSplashParticles == null) return;

            // Trigger burst of 120 sand particles
            var emitParams = new ParticleSystem.EmitParams();
            emitParams.position = worldPos;
            sandSplashParticles.Emit(emitParams, 120);
        }
    }
}
