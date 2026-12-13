using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Field Disciplines Physics Solver.
    /// Simulates realistic aerodynamics for javelin and discus (including wind vectors, lift,
    /// drag and gyroscopic stabilization), and flexible cantilever pole vault bending physics.
    /// </summary>
    public class FieldDisciplinePhysicsSolver : MonoBehaviour
    {
        public static FieldDisciplinePhysicsSolver Instance { get; private set; }

        [Header("Aerodynamic Constants")]
        public float airDensity = 1.225f; // kg/m^3 standard sea level
        public float gravity = 9.81f;

        [Header("Javelin Parameters")]
        public float javelinArea = 0.012f; // cross sectional/surface area m^2
        public float javelinMass = 0.800f; // 800g standard male javelin
        public float javelinSpinRate = 15f; // gyroscopic spin rate rad/s

        [Header("Discus Parameters")]
        public float discusArea = 0.045f;
        public float discusMass = 2.0f; // 2kg standard male discus

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        // ── 1. Aerodynamic Javelin/Discus Flight Simulation ───────────────────────
        /// <summary>
        /// Update javelin position, velocity, and orientation over a single physics frame.
        /// Accounts for gravity, tailwind/headwind, attack angle lift, and drag.
        /// </summary>
        public void SolveJavelinAerodynamics(
            ref Vector3 position,
            ref Vector3 velocity,
            ref float pitchAngleDeg,
            float windVelocity,
            float dt)
        {
            // Relative velocity including wind vector (horizontal tailwind/headwind)
            Vector3 relVelocity = velocity - new Vector3(0f, 0f, windVelocity);
            float relSpeed = relVelocity.magnitude;
            if (relSpeed < 0.05f) return;

            // Calculate flight trajectory angle (angle of velocity vector)
            float flightAngleRad = Mathf.Atan2(relVelocity.y, relVelocity.z);
            float flightAngleDeg = flightAngleRad * Mathf.Rad2Deg;

            // Attack angle (difference between pitch angle of javelin and velocity vector)
            float attackAngleDeg = pitchAngleDeg - flightAngleDeg;
            float attackAngleRad = attackAngleDeg * Mathf.Deg2Rad;

            // Lift coefficient: C_L = 2 * PI * sin(alpha) (IAAF aerodynamic study model)
            float cl = 2f * Mathf.PI * Mathf.Sin(attackAngleRad);
            // Drag coefficient: C_D = C_D0 + k * cl^2
            float cd = 0.08f + 0.15f * cl * cl;

            // Force vectors
            float dynamicPressure = 0.5f * airDensity * relSpeed * relSpeed;
            float liftForceMag = cl * dynamicPressure * javelinArea;
            float dragForceMag = cd * dynamicPressure * javelinArea;

            // Directions
            Vector3 liftDir = new Vector3(0f, relVelocity.z, -relVelocity.y).normalized; // perpendicular to velocity
            Vector3 dragDir = -relVelocity.normalized;

            Vector3 totalAeroForce = (liftDir * liftForceMag) + (dragDir * dragForceMag);

            // Gravity force
            Vector3 gravityForce = Vector3.down * javelinMass * gravity;

            // Integrate acceleration to velocity
            Vector3 acceleration = (totalAeroForce + gravityForce) / javelinMass;
            velocity += acceleration * dt;
            position += velocity * dt;

            // Aerodynamic torque turns the javelin's nose into the wind (pitch tracking)
            // Center of pressure is behind center of gravity in a stable javelin
            float restoringTorque = -0.6f * dynamicPressure * javelinArea * Mathf.Sin(attackAngleRad);
            
            // Gyroscopic spin dampens excessive pitching oscillations
            float gyroscopicDamping = javelinSpinRate * 0.08f;
            
            float pitchVelocity = restoringTorque / (0.5f * javelinMass) - gyroscopicDamping;
            pitchAngleDeg += pitchVelocity * Mathf.Rad2Deg * dt;
        }

        /// <summary>
        /// Similar solver for Hod Diskem (Discus). Discus acts as a high-lift glider.
        /// </summary>
        public void SolveDiscusAerodynamics(
            ref Vector3 position,
            ref Vector3 velocity,
            ref float pitchAngleDeg,
            float windVelocity,
            float dt)
        {
            Vector3 relVelocity = velocity - new Vector3(0f, 0f, windVelocity);
            float relSpeed = relVelocity.magnitude;
            if (relSpeed < 0.05f) return;

            float flightAngleRad = Mathf.Atan2(relVelocity.y, relVelocity.z);
            float flightAngleDeg = flightAngleRad * Mathf.Rad2Deg;

            float attackAngleDeg = pitchAngleDeg - flightAngleDeg;
            float attackAngleRad = attackAngleDeg * Mathf.Deg2Rad;

            // cl & cd for circular discus airfoil
            float cl = 1.6f * Mathf.Sin(2f * attackAngleRad);
            float cd = 0.12f + 0.95f * cl * cl;

            float dynamicPressure = 0.5f * airDensity * relSpeed * relSpeed;
            float liftForceMag = cl * dynamicPressure * discusArea;
            float dragForceMag = cd * dynamicPressure * discusArea;

            Vector3 liftDir = new Vector3(0f, relVelocity.z, -relVelocity.y).normalized;
            Vector3 dragDir = -relVelocity.normalized;

            Vector3 totalAeroForce = (liftDir * liftForceMag) + (dragDir * dragForceMag);
            Vector3 gravityForce = Vector3.down * discusMass * gravity;

            Vector3 acceleration = (totalAeroForce + gravityForce) / discusMass;
            velocity += acceleration * dt;
            position += velocity * dt;

            // Pitch tracks flight path smoothly
            pitchAngleDeg = Mathf.Lerp(pitchAngleDeg, flightAngleDeg, dt * 1.5f);
        }

        // ── 2. Flexible Cantilever Pole Bending Physics ──────────────────────────
        /// <summary>
        /// Bends the Pole Vault fiberglass pole procedurally based on athlete energy.
        /// Returns dynamic vertical/forward propulsion force upon pole recovery.
        /// </summary>
        public Vector3 CalculatePoleVaultFlexForce(
            float athleteMass,
            float approachSpeed,
            float flexProgress, // 0 to 1
            Transform poleBone)
        {
            if (poleBone == null) return Vector3.zero;

            // Stiffness of fiberglass cantilever beam (spring rate k)
            float poleStiffnessK = 3500f; // N/m standard competition pole
            
            // Maximum elastic deflection (ohyb)
            float maxBendingDeflection = Mathf.Min(approachSpeed * 0.18f, 1.65f); // meters

            float currentDeflection = maxBendingDeflection * Mathf.Sin(flexProgress * Mathf.PI);

            // Bending visual curve (apply rotational arc to pole joints)
            float bendingAngle = currentDeflection * 32f; // degrees of flex
            poleBone.localRotation = Quaternion.Euler(bendingAngle, 0f, 0f);

            // Elastic potential energy: E = 0.5 * k * x^2
            float elasticEnergy = 0.5f * poleStiffnessK * currentDeflection * currentDeflection;

            // Return vector: propulsion force directed upward and forward
            if (flexProgress > 0.5f)
            {
                // Force translates into upward vault lift
                float pushForce = Mathf.Sqrt(2f * elasticEnergy / athleteMass) * (1f - flexProgress);
                return new Vector3(0f, pushForce * 1.4f, pushForce * 0.7f);
            }

            return Vector3.zero;
        }
    }
}
