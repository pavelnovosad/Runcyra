using UnityEngine;

namespace RunCyra.Audio
{
    /// <summary>
    /// Phase 19: Procedural Doppler Audio Engine.
    /// Dynamically shifts the pitch of footstep and breathing audio sources based on relative velocity to the listener (camera/player).
    /// </summary>
    [RequireComponent(typeof(AudioSource))]
    public sealed class AcousticDopplerSource : MonoBehaviour
    {
        [Header("Doppler Settings")]
        [Tooltip("The audio listener or target camera to compute relative velocity against.")]
        public Transform listenerTransform;
        
        [Tooltip("Speed of sound in m/s under standard stadium conditions (approx. 343 m/s).")]
        public float speedOfSound = 343f;
        
        [Tooltip("Scale factor to amplify or dampen the pitch shift effect.")]
        public float dopplerIntensity = 1.0f;

        [Tooltip("Base pitch of the audio source.")]
        public float basePitch = 1.0f;

        private AudioSource _audioSource;
        private Rigidbody _rigidbody;
        private Vector3 _lastPosition;
        private Vector3 _velocity;

        // Cached listener Rigidbody. Resolved only when listenerTransform changes, instead of
        // calling GetComponent every frame (the listener is usually the camera, which has none).
        private Transform _cachedListener;
        private Rigidbody _cachedListenerRb;

        private void Awake()
        {
            _audioSource = GetComponent<AudioSource>();
            _audioSource.spatialBlend = 1.0f; // Force 3D spatial sound
            _audioSource.dopplerLevel = 0f;    // Bypasses Unity's basic Doppler to calculate a higher precision one
            _rigidbody = GetComponent<Rigidbody>();
            _lastPosition = transform.position;
        }

        private void Start()
        {
            if (listenerTransform == null && UnityEngine.Camera.main != null)
            {
                listenerTransform = UnityEngine.Camera.main.transform;
            }
        }

        private void FixedUpdate()
        {
            if (_rigidbody != null)
            {
                _velocity = _rigidbody.linearVelocity;
            }
            else
            {
                // Fallback velocity estimation if no Rigidbody is attached
                _velocity = (transform.position - _lastPosition) / Time.fixedDeltaTime;
                _lastPosition = transform.position;
            }
        }

        private void Update()
        {
            if (listenerTransform == null) return;

            // 1. Calculate relative speed along the line of sight
            Vector3 directionToListener = (listenerTransform.position - transform.position).normalized;

            // Estimate listener velocity (if it has a Rigidbody or fallback)
            Vector3 listenerVelocity = Vector3.zero;
            if (!ReferenceEquals(_cachedListener, listenerTransform))
            {
                _cachedListener = listenerTransform;
                _cachedListenerRb = listenerTransform.GetComponent<Rigidbody>();
            }
            if (_cachedListenerRb != null)
            {
                listenerVelocity = _cachedListenerRb.linearVelocity;
            }

            // Project velocities onto the line of sight vector
            float vSource = Vector3.Dot(_velocity, directionToListener);
            float vListener = Vector3.Dot(listenerVelocity, directionToListener);

            // 2. Classic Doppler frequency equation:
            // f' = f * (v_sound + v_listener) / (v_sound - v_source)
            float numerator = speedOfSound + vListener;
            float denominator = speedOfSound - vSource;

            if (denominator > 0.1f) // Prevent divide-by-zero or supersonic artifacts
            {
                float dopplerFactor = numerator / denominator;
                
                // Clamp and apply intensity scaling
                float targetFactor = 1.0f + (dopplerFactor - 1.0f) * dopplerIntensity;
                _audioSource.pitch = Mathf.Clamp(basePitch * targetFactor, 0.4f, 2.2f);
            }
        }
    }
}
