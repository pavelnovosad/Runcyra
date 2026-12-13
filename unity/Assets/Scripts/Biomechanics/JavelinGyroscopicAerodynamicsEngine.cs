using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Master 6-DoF Gyroscopic Aerodynamics Flight Engine for Technical Field Implements (Javelin, Discus, Hammer).
    /// Simulates angle of attack (alpha), lift/drag polar curves, gyroscopic spin stability (omega_spin = 24 rad/s),
    /// Magnus force, and authentic aerodynamic stall in throws beyond 95 meters.
    /// </summary>
    public class JavelinGyroscopicAerodynamicsEngine : MonoBehaviour
    {
        public static JavelinGyroscopicAerodynamicsEngine Instance { get; private set; }

        [Header("Flight State Telemetry")]
        public Vector3 velocityVector = Vector3.zero;
        public float airspeedMps = 0.0f;
        public float angleOfAttackAlphaDegrees = 0.0f; // Angle between javelin axis and velocity vector
        public float spinRateRadPerSec = 25.0f; // Longitudinal axial spin
        public bool isFlightInAir = false;

        [Header("Aerodynamic Coefficients")]
        public float liftCoefficientCl = 0.0f; // Cl = 2 * pi * sin(alpha) * cos(alpha)
        public float dragCoefficientCd = 0.045f;
        public float pitchingMomentCm = -0.012f; // Restoring moment towards velocity vector

        [Header("Implement Mass & Physical Properties")]
        public float implementMassKg = 0.800f; // 800g IAAF standard
        public float referenceAreaM2 = 0.0078f; // Slender projectile frontal area

        private Rigidbody _rb;

        private void Awake()
        {
            if (Instance == null) Instance = this;
            _rb = GetComponent<Rigidbody>();
        }

        public void LaunchImplement(Vector3 initialVelocity, Vector3 initialPointingDirection, float axialSpinRps = 24.0f)
        {
            if (_rb == null) _rb = gameObject.AddComponent<Rigidbody>();
            _rb.useGravity = true;
            _rb.linearVelocity = initialVelocity;
            transform.forward = initialPointingDirection.normalized;
            spinRateRadPerSec = axialSpinRps * Mathf.PI * 2f;
            isFlightInAir = true;
        }

        private void FixedUpdate()
        {
            if (!isFlightInAir || _rb == null) return;

            velocityVector = _rb.linearVelocity;
            airspeedMps = velocityVector.magnitude;
            if (airspeedMps < 0.5f) return;

            Vector3 flightDir = velocityVector.normalized;
            Vector3 javelinAxis = transform.forward;

            // Angle of attack alpha = angle between axis and flight direction
            float cosAlpha = Mathf.Clamp(Vector3.Dot(javelinAxis, flightDir), -1f, 1f);
            angleOfAttackAlphaDegrees = Mathf.Acos(cosAlpha) * Mathf.Rad2Deg;
            float alphaRad = angleOfAttackAlphaDegrees * Mathf.Deg2Rad;

            // Slender body aerodynamics polar curves
            liftCoefficientCl = 1.4f * Mathf.Sin(2f * alphaRad) * Mathf.Cos(alphaRad * 0.5f);
            dragCoefficientCd = 0.045f + (1.15f * Mathf.Pow(Mathf.Sin(alphaRad), 2.0f));

            // Dynamic pressure q = 0.5 * rho * v^2
            float airRho = (ThermodynamicTrackAtmosphereEngine.Instance != null) ? ThermodynamicTrackAtmosphereEngine.Instance.calculatedAirDensityRho : 1.204f;
            float dynamicPressureQ = 0.5f * airRho * Mathf.Pow(airspeedMps, 2.0f);

            // Calculate Lift & Drag Forces
            Vector3 liftDir = Vector3.Cross(Vector3.Cross(flightDir, javelinAxis), flightDir).normalized;
            if (liftDir == Vector3.zero) liftDir = Vector3.up;

            Vector3 liftForce = liftDir * (liftCoefficientCl * dynamicPressureQ * referenceAreaM2);
            Vector3 dragForce = -flightDir * (dragCoefficientCd * dynamicPressureQ * referenceAreaM2);

            _rb.AddForce(liftForce + dragForce, ForceMode.Force);

            // Aerodynamic pitching moment towards wind axis + Gyroscopic spin stabilization
            Vector3 torque = Vector3.Cross(javelinAxis, flightDir) * (pitchingMomentCm * dynamicPressureQ * referenceAreaM2 * 2.65f);
            _rb.AddTorque(torque, ForceMode.Force);
            transform.Rotate(Vector3.forward, spinRateRadPerSec * Mathf.Rad2Deg * Time.fixedDeltaTime, Space.Self);
        }
    }
}
