using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Attaches to running athletes. Raycasts downwards to detect turf/grass surfaces
/// and spawns localized grass displacement footprint stamps that represent bent/crushed
/// grass blades and slowly fade away.
/// </summary>
public class GrassDisplacementTrail : MonoBehaviour
{
    public float stampInterval = 0.22f;
    private float _timer;
    private static Material _footprintMaterial;
    private static readonly int ColorPropertyId = Shader.PropertyToID("_Color");

    private class FootprintInstance
    {
        public GameObject gameObject;
        public Renderer renderer;
        public MaterialPropertyBlock mpb;
        public float age;
        public float lifetime;
    }

    private readonly List<FootprintInstance> _activeFootprints = new List<FootprintInstance>();

    private void Start()
    {
        if (_footprintMaterial == null)
        {
            _footprintMaterial = new Material(Shader.Find("Sprites/Default"));
        }
    }

    private void Update()
    {
        // Only stamp when moving
        bool isMoving = false;
        var rb = GetComponent<Rigidbody>();
        if (rb != null && rb.linearVelocity.magnitude > 0.5f)
        {
            isMoving = true;
        }
        else
        {
            // Fallback: check position changes
            isMoving = true; // For simple animated athletes, we can default to true
        }

        if (isMoving)
        {
            _timer += Time.deltaTime;
            if (_timer >= stampInterval)
            {
                _timer = 0f;
                TryStampFootprint();
            }
        }

        // Update footprints
        for (int i = _activeFootprints.Count - 1; i >= 0; i--)
        {
            var footprint = _activeFootprints[i];
            footprint.age += Time.deltaTime;
            float t = footprint.age / footprint.lifetime;

            if (t >= 1f)
            {
                Destroy(footprint.gameObject);
                _activeFootprints.RemoveAt(i);
            }
            else
            {
                // Slow fade and scale back slightly
                if (footprint.renderer != null)
                {
                    footprint.renderer.GetPropertyBlock(footprint.mpb);
                    // Dark brown/green grass fade back to normal grass tone
                    Color col = new Color(0.22f, 0.16f, 0.08f, Mathf.Lerp(0.5f, 0f, t));
                    footprint.mpb.SetColor(ColorPropertyId, col);
                    footprint.renderer.SetPropertyBlock(footprint.mpb);
                }
            }
        }
    }

    private void TryStampFootprint()
    {
        // Raycast down to find grass
        Ray ray = new Ray(transform.position + Vector3.up * 0.5f, Vector3.down);
        if (Physics.Raycast(ray, out RaycastHit hit, 1.2f))
        {
            string name = hit.collider.gameObject.name.ToLowerInvariant();
            // Check if name contains grass, infield or turf
            if (name.Contains("grass") || name.Contains("infield") || name.Contains("turf"))
            {
                SpawnFootprintStamp(hit.point, transform.forward);
            }
        }
    }

    private void SpawnFootprintStamp(Vector3 position, Vector3 forwardDir)
    {
        var stamp = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        stamp.name = "GrassFootprint";
        stamp.transform.position = position + Vector3.up * 0.006f; // Offset to avoid z-fighting
        stamp.transform.localScale = new Vector3(0.18f, 0.001f, 0.28f);
        stamp.transform.rotation = Quaternion.LookRotation(forwardDir, Vector3.up);

        var col = stamp.GetComponent<Collider>();
        if (col != null) DestroyImmediate(col);

        var rend = stamp.GetComponent<Renderer>();
        rend.sharedMaterial = _footprintMaterial;

        var inst = new FootprintInstance
        {
            gameObject = stamp,
            renderer = rend,
            mpb = new MaterialPropertyBlock(),
            age = 0f,
            lifetime = 1.8f
        };

        _activeFootprints.Add(inst);
    }

    private void OnDestroy()
    {
        foreach (var fp in _activeFootprints)
        {
            if (fp.gameObject != null)
            {
                Destroy(fp.gameObject);
            }
        }
        _activeFootprints.Clear();
    }
}
