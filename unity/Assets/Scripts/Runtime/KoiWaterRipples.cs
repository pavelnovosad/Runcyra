using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Attached to Koi fish. Spawns expanding flat water ripples on the river surface
/// at periodic intervals to simulate aquatic movement.
/// </summary>
public class KoiWaterRipples : MonoBehaviour
{
    public float rippleInterval = 1.4f;
    private float _timer;
    private static Material _rippleMaterial;
    private static readonly int ColorPropertyId = Shader.PropertyToID("_Color");

    private class RippleInstance
    {
        public GameObject gameObject;
        public Renderer renderer;
        public MaterialPropertyBlock mpb;
        public float age;
        public float maxLifetime;
        public Vector3 startScale;
    }

    private readonly List<RippleInstance> _activeRipples = new List<RippleInstance>();

    private void Start()
    {
        _timer = Random.Range(0f, rippleInterval);
        if (_rippleMaterial == null)
        {
            _rippleMaterial = new Material(Shader.Find("Sprites/Default"));
        }
    }

    private void Update()
    {
        _timer += Time.deltaTime;
        if (_timer >= rippleInterval)
        {
            _timer = 0f;
            SpawnRipple();
        }

        // Update active ripples
        for (int i = _activeRipples.Count - 1; i >= 0; i--)
        {
            var ripple = _activeRipples[i];
            ripple.age += Time.deltaTime;
            float t = ripple.age / ripple.maxLifetime;

            if (t >= 1f)
            {
                Destroy(ripple.gameObject);
                _activeRipples.RemoveAt(i);
            }
            else
            {
                // Expand scale
                float scale = Mathf.Lerp(0.1f, 1.4f, t);
                ripple.gameObject.transform.localScale = new Vector3(scale, 0.002f, scale);

                // Fade alpha
                if (ripple.renderer != null)
                {
                    ripple.renderer.GetPropertyBlock(ripple.mpb);
                    Color col = new Color(0.85f, 0.95f, 1.0f, Mathf.Lerp(0.35f, 0f, t));
                    ripple.mpb.SetColor(ColorPropertyId, col);
                    ripple.renderer.SetPropertyBlock(ripple.mpb);
                }
            }
        }
    }

    private void SpawnRipple()
    {
        // Ripple position is at the water surface level (Y approx 0.05f to 0.15f)
        float waterY = 0.12f;
        Vector3 pos = new Vector3(transform.position.x, waterY, transform.position.z);

        var rGo = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        rGo.name = "KoiRipple";
        rGo.transform.position = pos;
        rGo.transform.localScale = new Vector3(0.1f, 0.002f, 0.1f);
        
        // Remove collider
        var col = rGo.GetComponent<Collider>();
        if (col != null) DestroyImmediate(col);

        var rend = rGo.GetComponent<Renderer>();
        rend.sharedMaterial = _rippleMaterial;

        var inst = new RippleInstance
        {
            gameObject = rGo,
            renderer = rend,
            mpb = new MaterialPropertyBlock(),
            age = 0f,
            maxLifetime = 1.3f,
            startScale = new Vector3(0.1f, 0.002f, 0.1f)
        };

        _activeRipples.Add(inst);
    }

    private void OnDestroy()
    {
        foreach (var r in _activeRipples)
        {
            if (r.gameObject != null)
            {
                Destroy(r.gameObject);
            }
        }
        _activeRipples.Clear();
    }
}
