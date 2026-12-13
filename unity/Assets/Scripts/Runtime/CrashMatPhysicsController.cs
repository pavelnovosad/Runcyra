using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Dynamic Crash Mat Compression & Recovery Controller.
    /// Procedurally deforms the High Jump/Pole Vault foam landing mat upon runner landing,
    /// and performs a memory foam elastic recovery back to standard rest shape.
    /// </summary>
    [RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
    public class CrashMatPhysicsController : MonoBehaviour
    {
        public static CrashMatPhysicsController Instance { get; private set; }

        [Header("Mat Dimensions")]
        public float matWidth = 4.5f;
        public float matLength = 6.0f;
        public float matHeight = 0.8f;
        public int gridWidth = 32;
        public int gridLength = 48;

        [Header("Memory Foam Physics")]
        public float matElasticStiffness = 3.5f; // spring stiffness
        public float foamMemoryDecay = 1.2f;    // foam recovery rate

        private Mesh _matMesh;
        private Vector3[] _vertices;
        private float[,] _deformations;
        private MeshFilter _meshFilter;

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            _meshFilter = GetComponent<MeshFilter>();
        }

        private void Start()
        {
            GenerateProceduralCrashMat();
        }

        private void GenerateProceduralCrashMat()
        {
            _matMesh = new Mesh();
            _matMesh.name = "TV_Memory_Foam_Crash_Mat";

            int totalVerts = gridWidth * gridLength;
            _vertices = new Vector3[totalVerts];
            Vector2[] uvs = new Vector2[totalVerts];
            _deformations = new float[gridWidth, gridLength];

            float dx = matWidth / (gridWidth - 1);
            float dz = matLength / (gridLength - 1);

            for (int z = 0; z < gridLength; z++)
            {
                for (int x = 0; x < gridWidth; x++)
                {
                    int idx = z * gridWidth + x;
                    float px = -matWidth * 0.5f + x * dx;
                    float pz = -matLength * 0.5f + z * dz;
                    
                    _vertices[idx] = new Vector3(px, matHeight, pz);
                    _deformations[x, z] = 0f;
                    uvs[idx] = new Vector2((float)x / (gridWidth - 1), (float)z / (gridLength - 1));
                }
            }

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

            _matMesh.vertices = _vertices;
            _matMesh.uv = uvs;
            _matMesh.triangles = triangles;
            _matMesh.RecalculateNormals();
            _matMesh.RecalculateBounds();

            _meshFilter.mesh = _matMesh;
        }

        private void Update()
        {
            float dt = Time.deltaTime;
            bool modified = false;

            // Perform foam elastic recovery back to resting state (compression decay)
            for (int z = 0; z < gridLength; z++)
            {
                for (int x = 0; x < gridWidth; x++)
                {
                    if (_deformations[x, z] > 0.001f)
                    {
                        _deformations[x, z] = Mathf.MoveTowards(_deformations[x, z], 0f, dt * foamMemoryDecay);
                        modified = true;
                    }
                }
            }

            if (modified)
            {
                UpdateMeshVertices();
            }
        }

        private void UpdateMeshVertices()
        {
            for (int z = 0; z < gridLength; z++)
            {
                for (int x = 0; x < gridWidth; x++)
                {
                    int idx = z * gridWidth + x;
                    Vector3 v = _vertices[idx];
                    v.y = matHeight - _deformations[x, z]; // compress downward
                    _vertices[idx] = v;
                }
            }

            _matMesh.vertices = _vertices;
            _matMesh.RecalculateNormals();
            _matMesh.RecalculateBounds();
        }

        /// <summary>
        /// Trigger procedural indentation when the athlete lands on the crash mat.
        /// </summary>
        public void CompressMat(Vector3 impactWorldPos, float radius, float depth)
        {
            Vector3 localPos = transform.InverseTransformPoint(impactWorldPos);
            float impactX = localPos.x;
            float impactZ = localPos.z;

            float dx = matWidth / (gridWidth - 1);
            float dz = matLength / (gridLength - 1);

            for (int z = 0; z < gridLength; z++)
            {
                float pz = -matLength * 0.5f + z * dz;
                float distZ = pz - impactZ;
                if (Mathf.Abs(distZ) > radius) continue;

                for (int x = 0; x < gridWidth; x++)
                {
                    float px = -matWidth * 0.5f + x * dx;
                    float distX = px - impactX;
                    float distance = Mathf.Sqrt(distX * distX + distZ * distZ);

                    if (distance < radius)
                    {
                        float factor = (radius - distance) / radius;
                        float compressAmt = factor * depth;
                        // Accumulate deformation
                        _deformations[x, z] = Mathf.Max(_deformations[x, z], compressAmt);
                    }
                }
            }

            UpdateMeshVertices();
        }
    }
}
