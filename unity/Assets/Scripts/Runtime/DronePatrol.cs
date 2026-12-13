using UnityEngine;

/// <summary>
/// Animates a security drone, patrolling in a circle around its starting location,
/// bobbing up and down, banking/tilting in the direction of movement,
/// spinning its 4 micro rotors, and casting a downward spotlight.
/// </summary>
[ExecuteAlways]
public class DronePatrol : MonoBehaviour
{
    public float hoverHeight = 4.2f;
    public float patrolRadius = 3.2f;
    public float patrolSpeed = 0.8f;
    public float bobbingSpeed = 1.5f;
    public float bobbingAmp = 0.35f;

    private Vector3 _startPosition;
    private float _angle;
    private float _timeAccumulator;

    private Transform _rotor1;
    private Transform _rotor2;
    private Transform _rotor3;
    private Transform _rotor4;

    private Light _spotlight;

    private void Start()
    {
        _startPosition = transform.position;
        
        // Find rotors
        _rotor1 = transform.Find("Rotor_0");
        _rotor2 = transform.Find("Rotor_1");
        _rotor3 = transform.Find("Rotor_2");
        _rotor4 = transform.Find("Rotor_3");

        // Spawn downward spotlight
        var lightGo = transform.Find("DroneSpotlight")?.gameObject;
        if (lightGo == null)
        {
            lightGo = new GameObject("DroneSpotlight");
            lightGo.transform.SetParent(transform, false);
            lightGo.transform.localPosition = Vector3.down * 0.1f;
            lightGo.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
            
            _spotlight = lightGo.AddComponent<Light>();
            _spotlight.type = LightType.Spot;
            _spotlight.range = 8.5f;
            _spotlight.spotAngle = 38f;
            _spotlight.color = Color.cyan;
            _spotlight.intensity = 2.5f;
        }
        else
        {
            _spotlight = lightGo.GetComponent<Light>();
        }
    }

    private void Update()
    {
        _timeAccumulator += Time.deltaTime;

        if (Application.isPlaying)
        {
            // Calculate circular patrol path
            _angle += patrolSpeed * Time.deltaTime;
            
            float xOffset = Mathf.Cos(_angle) * patrolRadius;
            float zOffset = Mathf.Sin(_angle) * patrolRadius;
            float yOffset = hoverHeight + Mathf.Sin(_timeAccumulator * bobbingSpeed) * bobbingAmp;

            Vector3 targetPos = _startPosition + new Vector3(xOffset, yOffset, zOffset);
            
            // Bank/tilt calculation
            Vector3 direction = (targetPos - transform.position).normalized;
            if (direction != Vector3.zero)
            {
                Quaternion targetRot = Quaternion.LookRotation(direction, Vector3.up);
                // Add banking tilt based on speed/angle
                float bankAngle = -patrolSpeed * 15f;
                targetRot *= Quaternion.Euler(5f, 0f, bankAngle);
                
                transform.rotation = Quaternion.Slerp(transform.rotation, targetRot, 8f * Time.deltaTime);
            }
            
            transform.position = targetPos;
        }
        else
        {
            // In editor mode, just bob in place
            float yOffset = hoverHeight + Mathf.Sin(_timeAccumulator * bobbingSpeed) * bobbingAmp;
            transform.position = _startPosition + Vector3.up * yOffset;
        }

        // Spin rotors
        float rotorSpinSpeed = 1200f * Time.deltaTime;
        if (_rotor1 != null) _rotor1.Rotate(Vector3.up, rotorSpinSpeed, Space.Self);
        if (_rotor2 != null) _rotor2.Rotate(Vector3.up, -rotorSpinSpeed, Space.Self);
        if (_rotor3 != null) _rotor3.Rotate(Vector3.up, rotorSpinSpeed, Space.Self);
        if (_rotor4 != null) _rotor4.Rotate(Vector3.up, -rotorSpinSpeed, Space.Self);
    }
}
