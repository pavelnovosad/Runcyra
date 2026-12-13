using UnityEngine;

public class WeatherFlagAnimator : MonoBehaviour
{
    public float baseSpeed = 2f;
    public float baseAmplitude = 0.08f;
    public float updateInterval = 0.05f;

    private Vector3 _clothOrigin;
    private Quaternion _clothOriginRot;
    private Transform _clothTransform;
    private float _phase;
    private float _nextUpdateTime;
    private float _windSpeed = 1.0f;
    private bool _initialized = false;

    private void Start()
    {
        Initialize();
    }

    private void Initialize()
    {
        if (_initialized) return;

        // Try to find the cloth child
        _clothTransform = transform.Find("Cloth");
        if (_clothTransform == null)
        {
            // Fallback: look for any child named Cloth or the first child
            for (int i = 0; i < transform.childCount; i++)
            {
                var child = transform.GetChild(i);
                if (child.name.Contains("Cloth"))
                {
                    _clothTransform = child;
                    break;
                }
            }
            if (_clothTransform == null && transform.childCount > 1)
            {
                _clothTransform = transform.GetChild(1); // Usually child 0 is Pole, child 1 is Cloth
            }
        }

        if (_clothTransform != null)
        {
            _clothOrigin = _clothTransform.localPosition;
            _clothOriginRot = _clothTransform.localRotation;
        }

        _phase = Random.value * Mathf.PI * 2f;
        _nextUpdateTime = Time.time + Random.value * updateInterval;

        // Fetch wind speed from game state
        var state = WorldGameStateStore.Load();
        if (state != null)
        {
            _windSpeed = state.currentWind;
        }
        else
        {
            _windSpeed = 1.5f; // default breeze
        }

        // Apply wind-direction orientation to the cloth
        if (_clothTransform != null)
        {
            // If wind is zero, default to a slight positive breeze
            float effectiveWind = _windSpeed;
            if (Mathf.Abs(effectiveWind) < 0.01f)
            {
                effectiveWind = 0.2f;
            }

            // Wind along Z axis: +Z if wind > 0, -Z if wind < 0
            // Default cloth is aligned along +X.
            // Rotated -90 around Y points to +Z; rotated +90 around Y points to -Z.
            float windAngle = effectiveWind > 0f ? -90f : 90f;

            // Apply orientation around the pole (at 0,0,0) by rotating the cloth pivot
            _clothTransform.localRotation = Quaternion.Euler(0f, windAngle, 0f);
            
            // Adjust position so it stays attached to the pole at (0, y, 0)
            float clothOffset = _clothOrigin.x; // default X offset from pole
            float angleRad = windAngle * Mathf.Deg2Rad;
            _clothTransform.localPosition = new Vector3(
                clothOffset * Mathf.Cos(angleRad),
                _clothOrigin.y,
                -clothOffset * Mathf.Sin(angleRad)
            );

            // Save this as the wind-aligned origin/rotation
            _clothOrigin = _clothTransform.localPosition;
            _clothOriginRot = _clothTransform.localRotation;
        }

        _initialized = true;
    }

    private void Update()
    {
        if (!_initialized)
        {
            Initialize();
        }

        if (_clothTransform == null) return;

        if (Time.time < _nextUpdateTime) return;
        _nextUpdateTime = Time.time + updateInterval;

        float absWind = Mathf.Abs(_windSpeed);
        // Modulate waving speed and amplitude by wind speed
        float waveSpeed = baseSpeed + absWind * 1.5f;
        float waveAmp = Mathf.Clamp(baseAmplitude * (0.3f + absWind * 0.7f), 0.01f, 0.25f);

        float wave = Mathf.Sin(Time.time * waveSpeed + _phase);

        // Apply flutter wiggle (perpendicular to wind direction)
        // Since cloth is rotated along Z, the perpendicular direction in local space is local X/Z.
        // Let's apply a small rotation wiggle around Y and position wiggle.
        float rotWiggle = wave * waveAmp * 35f; // degrees of rotation wiggle
        _clothTransform.localRotation = _clothOriginRot * Quaternion.Euler(0f, rotWiggle, wave * waveAmp * 15f);

        // Slight position waving
        Vector3 posOffset = new Vector3(0f, wave * waveAmp * 0.1f, wave * waveAmp * 0.2f);
        _clothTransform.localPosition = _clothOrigin + _clothTransform.localRotation * posOffset;
    }
}
