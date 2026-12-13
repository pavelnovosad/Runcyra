using UnityEngine;
using RunCyra.Athlete;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Procedural Aerodynamic Wind Tunnel & Verlet Cloth Flutter Solver.
    /// Calculates relative wind flow (stadium wind minus runner speed),
    /// solves a 4-point Verlet physics chain simulating the jersey tail deformation under drag and Perlin noise,
    /// and feeds wrinkle blending shaders and ponytail spring-dampers.
    /// </summary>
    [RequireComponent(typeof(AthleteProceduralAnimation))]
    public class ClothFlutterSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct VerletParticle
        {
            public Vector3 position;
            public Vector3 prevPosition;
            public Vector3 restOffset; // offset relative to athlete transform
            public bool isFixed;
        }

        [Header("Aerodynamics Settings")]
        public float dragCoefficient = 0.85f;
        public float gravity = 9.81f;
        [Range(0.01f, 1f)] public float noiseStrength = 0.45f;
        [Range(1f, 25f)] public float noiseFrequency = 12f;

        [Header("Verlet Grid Physics")]
        public float constraintLength = 0.35f;
        public int relaxationIterations = 4;
        public VerletParticle[] particles = new VerletParticle[4];

        [Header("Visual Feedback Output")]
        public float currentWindShear;
        public float currentFlutterIntensity;

        // ── Private Cache ────────────────────────────────────────────────────────
        private AthleteProceduralAnimation _animationRig;
        private AthleteSkinShaderManager _skinManager;
        private KitMaterialApplicator _kitApplicator;
        private MaterialPropertyBlock _mpb;
        private SkinnedMeshRenderer _bodyRenderer;

        private float _timeAccumulator;
        private static readonly int WindShearId = Shader.PropertyToID("_WindShear");
        private static readonly int WrinkleFactorId = Shader.PropertyToID("_WrinkleFactor");

        private void Awake()
        {
            _animationRig = GetComponent<AthleteProceduralAnimation>();
            _skinManager = GetComponent<AthleteSkinShaderManager>();
            _kitApplicator = GetComponent<KitMaterialApplicator>();
            _mpb = new MaterialPropertyBlock();

            InitializeVerletParticles();
        }

        private void Start()
        {
            if (_kitApplicator != null && _kitApplicator.bodyRenderer != null)
            {
                _bodyRenderer = _kitApplicator.bodyRenderer;
            }
        }

        private void InitializeVerletParticles()
        {
            // Set up a simplified 4-point line representation of a shirt flap
            // Particle 0 & 1: Fixed to lower torso (left and right back hips)
            // Particle 2 & 3: Free trailing edge of the jersey
            
            particles[0] = new VerletParticle { restOffset = new Vector3(-0.18f, 0.95f, -0.1f), isFixed = true };
            particles[1] = new VerletParticle { restOffset = new Vector3(0.18f, 0.95f, -0.1f), isFixed = true };
            particles[2] = new VerletParticle { restOffset = new Vector3(-0.18f, 0.65f, -0.18f), isFixed = false };
            particles[3] = new VerletParticle { restOffset = new Vector3(0.18f, 0.65f, -0.18f), isFixed = false };

            for (int i = 0; i < particles.Length; i++)
            {
                Vector3 worldPos = transform.TransformPoint(particles[i].restOffset);
                particles[i].position = worldPos;
                particles[i].prevPosition = worldPos;
            }
        }

        private void Update()
        {
            _timeAccumulator += Time.deltaTime;

            // 1. Calculate relative wind vector: stadium wind (parallel to track forward) minus runner velocity
            float runnerSpeed = _animationRig != null ? _animationRig.speed : 0f;
            Vector3 runnerVelocity = transform.forward * runnerSpeed;

            // Wind in stadium is along the track (relative wind calculation)
            float stadiumWindSpeed = StadiumRaceController.Instance != null ? StadiumRaceController.Instance.WindMetersPerSecond : 0f;
            Vector3 stadiumWind = transform.forward * stadiumWindSpeed;
            Vector3 relativeWind = stadiumWind - runnerVelocity;

            float relativeSpeed = relativeWind.magnitude;
            currentWindShear = Mathf.Clamp01(relativeSpeed / 15f);

            // 2. Solve Verlet physical simulation
            UpdateVerletPhysics(relativeWind, Time.deltaTime);

            // 3. Drive procedural hair ponytail physics directly via calculated relative wind
            if (_skinManager != null)
            {
                // Align hair wind system with active aerodynamic vector
                _skinManager.localWindDirection = transform.InverseTransformDirection(relativeWind.normalized);
            }

            // 4. Calculate high-frequency flutter intensity from trailing particles deviation
            float displacement = 0f;
            if (!particles[2].isFixed && !particles[3].isFixed)
            {
                Vector3 target0 = transform.TransformPoint(particles[2].restOffset);
                Vector3 target1 = transform.TransformPoint(particles[3].restOffset);
                displacement = Vector3.Distance(particles[2].position, target0) + Vector3.Distance(particles[3].position, target1);
            }

            currentFlutterIntensity = Mathf.Clamp(displacement * 2.5f, 0f, 1f) * (0.3f + currentWindShear * 0.7f);

            // 5. Inject wind parameters into SkinnedMeshRenderer MaterialPropertyBlock for GPU-based vertex wrinkles
            if (_bodyRenderer != null)
            {
                _bodyRenderer.GetPropertyBlock(_mpb);
                _mpb.SetFloat(WindShearId, currentWindShear);
                _mpb.SetFloat(WrinkleFactorId, currentFlutterIntensity);
                _bodyRenderer.SetPropertyBlock(_mpb);
            }
        }

        private void UpdateVerletPhysics(Vector3 relativeWind, float dt)
        {
            if (dt <= 0f) return;
            dt = Mathf.Min(dt, 0.033f); // Clamp dt to prevent physical instability at stuttering frames

            Vector3 relativeWindDir = relativeWind.normalized;
            float relativeSpeed = relativeWind.magnitude;

            // 1. Integration phase: update positions using inertia + forces
            for (int i = 0; i < particles.Length; i++)
            {
                if (particles[i].isFixed)
                {
                    particles[i].position = transform.TransformPoint(particles[i].restOffset);
                    particles[i].prevPosition = particles[i].position;
                    continue;
                }

                Vector3 currentPos = particles[i].position;
                Vector3 velocity = (currentPos - particles[i].prevPosition) / dt;
                
                // Add aerodynamic drag + gravity
                Vector3 dragForce = 0.5f * dragCoefficient * relativeWindDir * (relativeSpeed * relativeSpeed);
                Vector3 gravityForce = Vector3.down * gravity;

                // Dynamic wind flutter turbulence using Perlin noise
                float noiseX = Mathf.PerlinNoise(particles[i].restOffset.x * 5f, _timeAccumulator * noiseFrequency) * 2f - 1f;
                float noiseY = Mathf.PerlinNoise(particles[i].restOffset.y * 5f + 12f, _timeAccumulator * noiseFrequency) * 2f - 1f;
                Vector3 turbulentWind = new Vector3(noiseX, noiseY, 0f) * noiseStrength * relativeSpeed;

                Vector3 totalAcceleration = dragForce + gravityForce + turbulentWind;

                // Verlet step
                particles[i].position = currentPos + (currentPos - particles[i].prevPosition) + totalAcceleration * (dt * dt);
                particles[i].prevPosition = currentPos;
            }

            // 2. Constraints relaxation phase (solve distance limits)
            for (int iter = 0; iter < relaxationIterations; iter++)
            {
                // Structural vertical springs
                ApplyConstraint(0, 2);
                ApplyConstraint(1, 3);
                // Shear horizontal springs
                ApplyConstraint(0, 1);
                ApplyConstraint(2, 3);
            }
        }

        private void ApplyConstraint(int indexA, int indexB)
        {
            Vector3 delta = particles[indexB].position - particles[indexA].position;
            float currentDist = delta.magnitude;
            if (currentDist <= 0.001f) return;

            float diff = constraintLength - currentDist;
            float percent = (diff / currentDist) * 0.5f;
            Vector3 offset = delta * percent;

            if (!particles[indexA].isFixed) particles[indexA].position -= offset;
            if (!particles[indexB].isFixed) particles[indexB].position += offset;
        }

        /// <summary>
        /// Unit-test helper to check that wind displacement scales with wind speed.
        /// </summary>
        public float GetTotalDisplacementForTest()
        {
            float total = 0f;
            for (int i = 0; i < particles.Length; i++)
            {
                Vector3 target = transform.TransformPoint(particles[i].restOffset);
                total += Vector3.Distance(particles[i].position, target);
            }
            return total;
        }
    }
}
