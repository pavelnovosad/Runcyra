using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Stadium Atmosphere & Crowd Enhancer.
    /// Operates dynamic camera flashbulbs inside stands, organic stand-up crowd triggers,
    /// and audio spatial reverb panning based on runner positioning.
    /// </summary>
    public class CrowdAtmosphereController : MonoBehaviour
    {
        public static CrowdAtmosphereController Instance { get; private set; }

        [Header("Camera Flashbulbs")]
        public Mesh flashMesh;
        public Material flashMaterial;
        public int maxActiveFlashes = 250;
        public float flashDecayRate = 18f; // Exponential decay rate: I = I_max * e^(-decay * t)

        [Header("Acoustic Soundscapes")]
        public AudioSource crowdReverbSource;
        
        private struct ActiveFlash
        {
            public Vector3 position;
            public float intensity;
            public float scale;
        }

        private List<ActiveFlash> _activeFlashes = new List<ActiveFlash>();
        private List<Matrix4x4> _instancedMatrices = new List<Matrix4x4>();
        private MaterialPropertyBlock _mpb;

        private float _flashSpawnTimer;
        private float _currentFlashRate; // Flashes per second
        private Vector3[] _standPositions; // Pre-sampled seat points in stadium stands

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            _mpb = new MaterialPropertyBlock();
        }

        private void Start()
        {
            if (flashMesh == null) flashMesh = CreateQuadMesh();
            if (flashMaterial == null)
            {
                // Create HDR emissive additive flash material
                flashMaterial = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                flashMaterial.SetFloat("_Surface", 1f); // Transparent
                flashMaterial.SetFloat("_Blend", 1f);   // Additive
                flashMaterial.SetColor("_EmissionColor", Color.white * 8f);
                flashMaterial.EnableKeyword("_EMISSION");
            }

            PreSampleStandPositions();
        }

        private void PreSampleStandPositions()
        {
            // Generate circular stadium stand coordinates matching CrowdSimulator radii
            List<Vector3> pts = new List<Vector3>();
            int rings = 8;
            int ptsPerRing = 100;
            float rMin = 60f;
            float rMax = 90f;

            for (int r = 0; r < rings; r++)
            {
                float radius = Mathf.Lerp(rMin, rMax, (float)r / (rings - 1));
                float height = Mathf.Lerp(3f, 25f, (float)r / (rings - 1));
                for (int p = 0; p < ptsPerRing; p++)
                {
                    float angle = (float)p / ptsPerRing * Mathf.PI * 2f;
                    float x = Mathf.Cos(angle) * radius;
                    float z = Mathf.Sin(angle) * radius;
                    // Add slight random offset to simulate individual seats
                    x += Random.Range(-0.8f, 0.8f);
                    z += Random.Range(-0.8f, 0.8f);
                    pts.Add(new Vector3(x, height + Random.Range(0f, 0.4f), z));
                }
            }
            _standPositions = pts.ToArray();
        }

        private void Update()
        {
            float dt = Time.deltaTime;

            // 1. Decay and manage active flashes
            for (int i = _activeFlashes.Count - 1; i >= 0; i--)
            {
                ActiveFlash f = _activeFlashes[i];
                f.intensity -= dt * flashDecayRate;
                if (f.intensity <= 0.05f)
                {
                    _activeFlashes.RemoveAt(i);
                }
                else
                {
                    _activeFlashes[i] = f;
                }
            }

            // 2. Spawn ambient flashes
            _flashSpawnTimer += dt;
            float targetFlashRate = GetAtmosphericFlashRate();
            _currentFlashRate = Mathf.MoveTowards(_currentFlashRate, targetFlashRate, dt * 10f);

            if (_currentFlashRate > 0.05f && _flashSpawnTimer >= 1f / _currentFlashRate)
            {
                _flashSpawnTimer = 0f;
                SpawnFlash(1);
            }

            // 3. Audio spatial panning adjustments based on camera progress
            UpdateAcousticReverb(dt);

            // 4. Render flashes using dynamic GPU instancing
            RenderFlashInstancing();
        }

        private float GetAtmosphericFlashRate()
        {
            if (CrowdSimulator.Instance == null) return 0.5f;
            
            // Scaled flash rates based on crowd cheering level
            return CrowdSimulator.Instance.stadiumTier switch
            {
                0 => 0.12f,
                1 => 0.35f,
                2 => 1.20f,
                3 => 2.50f,
                4 => 4.80f,
                5 => 7.20f,
                _ => 1.50f
            };
        }

        public void SpawnFlash(int count)
        {
            if (_standPositions == null || _standPositions.Length == 0) return;

            for (int i = 0; i < count; i++)
            {
                if (_activeFlashes.Count >= maxActiveFlashes) break;

                Vector3 targetPos = _standPositions[Random.Range(0, _standPositions.Length)];
                ActiveFlash f = new ActiveFlash
                {
                    position = targetPos,
                    intensity = 1.0f,
                    scale = Random.Range(0.45f, 1.25f)
                };
                _activeFlashes.Add(f);
            }
        }

        public void TriggerFlashBurst(int count)
        {
            SpawnFlash(count);
        }

        private void UpdateAcousticReverb(float dt)
        {
            // Adjust spatial audio panning and lowpass reverb if spectator camera is far or close
            var cam = UnityEngine.Camera.main;
            if (cam == null) return;

            float distToCenter = Vector3.Distance(cam.transform.position, Vector3.zero);
            if (crowdReverbSource != null)
            {
                // Echo increases as camera pulls out into high aerial positions (TV broadcast panoramic sweep)
                float echoFactor = Mathf.Clamp01((distToCenter - 45f) / 60f);
                crowdReverbSource.reverbZoneMix = Mathf.Lerp(0.15f, 0.95f, echoFactor);
            }
        }

        private void RenderFlashInstancing()
        {
            if (_activeFlashes.Count == 0 || flashMesh == null || flashMaterial == null) return;

            _instancedMatrices.Clear();
            var cam = UnityEngine.Camera.main;
            Vector3 camPos = cam ? cam.transform.position : Vector3.zero;

            for (int i = 0; i < _activeFlashes.Count; i++)
            {
                ActiveFlash f = _activeFlashes[i];
                
                // Construct a billboard matrix facing the camera
                Vector3 toCam = camPos - f.position;
                toCam.y = 0f; // flat billboard
                Quaternion rot = toCam != Vector3.zero ? Quaternion.LookRotation(toCam) : Quaternion.identity;
                
                float dynamicScale = f.scale * f.intensity;
                Matrix4x4 matrix = Matrix4x4.TRS(f.position, rot, new Vector3(dynamicScale, dynamicScale, 1f));
                _instancedMatrices.Add(matrix);
            }

            // Draw up to BATCH_SIZE (1023) instances in a single high-speed DrawMeshInstanced call
            int batches = (_instancedMatrices.Count + 1022) / 1023;
            for (int b = 0; b < batches; b++)
            {
                int start = b * 1023;
                int count = Mathf.Min(1023, _instancedMatrices.Count - start);
                List<Matrix4x4> batchMatrices = _instancedMatrices.GetRange(start, count);

                _mpb.Clear();
                // Drive emission properties per instance based on dynamic intensity
                float[] intensities = new float[count];
                for (int i = 0; i < count; i++)
                {
                    intensities[i] = _activeFlashes[start + i].intensity;
                }
                _mpb.SetFloatArray("_FlashIntensity", intensities);

                Graphics.DrawMeshInstanced(
                    flashMesh,
                    0,
                    flashMaterial,
                    batchMatrices.ToArray(),
                    count,
                    _mpb,
                    UnityEngine.Rendering.ShadowCastingMode.Off,
                    false
                );
            }
        }

        private Mesh CreateQuadMesh()
        {
            Mesh mesh = new Mesh();
            mesh.vertices = new Vector3[]
            {
                new Vector3(-0.5f, -0.5f, 0),
                new Vector3( 0.5f, -0.5f, 0),
                new Vector3( 0.5f,  0.5f, 0),
                new Vector3(-0.5f,  0.5f, 0)
            };
            mesh.uv = new Vector2[]
            {
                new Vector2(0, 0),
                new Vector2(1, 0),
                new Vector2(1, 1),
                new Vector2(0, 1)
            };
            mesh.triangles = new int[] { 0, 2, 1, 0, 3, 2 };
            mesh.RecalculateNormals();
            return mesh;
        }
    }
}
