using UnityEngine;

/// <summary>
/// Spawns a floating holographic athletic shoe made of procedural glowing elements,
/// rotates/bobs it, and surrounds it with a rotating hologram cage.
/// </summary>
[ExecuteAlways]
public class HoloShoeShowroom : MonoBehaviour
{
    public Material holoMaterial;
    
    private GameObject _holoShoe;
    private GameObject _holoCage;
    private float _timeAccumulator;

    private void Start()
    {
        BuildHologram();
    }

    private void BuildHologram()
    {
        // Clean up old if any
        foreach (Transform child in transform)
        {
            if (child.name.StartsWith("Holo"))
            {
                if (Application.isPlaying)
                    Destroy(child.gameObject);
                else
                    DestroyImmediate(child.gameObject);
            }
        }

        // Use default Sprites/Default or cyan material if holoMaterial not assigned
        if (holoMaterial == null)
        {
            holoMaterial = new Material(Shader.Find("Sprites/Default"));
            holoMaterial.color = new Color(0f, 0.95f, 1f, 0.4f);
        }

        // 1. Create Floating Shoe Group
        _holoShoe = new GameObject("HoloShoe");
        _holoShoe.transform.SetParent(transform, false);
        _holoShoe.transform.localPosition = new Vector3(0f, 1.2f, 0f);

        // Build procedural spike shoe
        // Sole
        var sole = GameObject.CreatePrimitive(PrimitiveType.Cube);
        sole.name = "HoloSole";
        sole.transform.SetParent(_holoShoe.transform, false);
        sole.transform.localPosition = new Vector3(0f, -0.08f, 0f);
        sole.transform.localScale = new Vector3(0.35f, 0.05f, 0.9f);
        sole.GetComponent<Renderer>().sharedMaterial = holoMaterial;
        DestroyColliders(sole);

        // Upper body
        var upper = GameObject.CreatePrimitive(PrimitiveType.Capsule);
        upper.name = "HoloUpper";
        upper.transform.SetParent(_holoShoe.transform, false);
        upper.transform.localPosition = new Vector3(0f, 0.05f, -0.05f);
        upper.transform.localScale = new Vector3(0.32f, 0.22f, 0.45f);
        upper.transform.localRotation = Quaternion.Euler(65f, 0f, 0f);
        upper.GetComponent<Renderer>().sharedMaterial = holoMaterial;
        DestroyColliders(upper);

        // Heel
        var heel = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        heel.name = "HoloHeel";
        heel.transform.SetParent(_holoShoe.transform, false);
        heel.transform.localPosition = new Vector3(0f, 0.06f, -0.34f);
        heel.transform.localScale = new Vector3(0.3f, 0.22f, 0.3f);
        heel.GetComponent<Renderer>().sharedMaterial = holoMaterial;
        DestroyColliders(heel);

        // Spikes under the sole
        for (int i = 0; i < 4; i++)
        {
            var spike = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            spike.name = "HoloSpike";
            spike.transform.SetParent(_holoShoe.transform, false);
            spike.transform.localPosition = new Vector3((i % 2 == 0 ? -0.1f : 0.1f), -0.16f, 0.15f + (i / 2) * 0.2f);
            spike.transform.localScale = new Vector3(0.04f, 0.08f, 0.04f);
            spike.GetComponent<Renderer>().sharedMaterial = holoMaterial;
            DestroyColliders(spike);
        }

        // 2. Create Rotating Holo Cage
        _holoCage = new GameObject("HoloCage");
        _holoCage.transform.SetParent(transform, false);
        _holoCage.transform.localPosition = new Vector3(0f, 1.2f, 0f);

        // Outer rotating ring
        var ring = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        ring.name = "HoloCageRing";
        ring.transform.SetParent(_holoCage.transform, false);
        ring.transform.localPosition = Vector3.zero;
        ring.transform.localScale = new Vector3(1.2f, 0.015f, 1.2f);
        ring.GetComponent<Renderer>().sharedMaterial = holoMaterial;
        DestroyColliders(ring);

        // 4 corner lasers (vertical tubes)
        for (int i = 0; i < 4; i++)
        {
            float angle = i * 90f * Mathf.Deg2Rad;
            var beam = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            beam.name = "HoloCageBeam";
            beam.transform.SetParent(_holoCage.transform, false);
            beam.transform.localPosition = new Vector3(Mathf.Cos(angle) * 0.55f, 0f, Mathf.Sin(angle) * 0.55f);
            beam.transform.localScale = new Vector3(0.02f, 0.65f, 0.02f);
            beam.GetComponent<Renderer>().sharedMaterial = holoMaterial;
            DestroyColliders(beam);
        }
    }

    private void DestroyColliders(GameObject go)
    {
        var col = go.GetComponent<Collider>();
        if (col != null)
        {
            if (Application.isPlaying) Destroy(col);
            else DestroyImmediate(col);
        }
    }

    private float _manualRotationY;

    /// <summary>
    /// Dynamically changes holographic aura color based on item rarity (common, rare, epic, championship).
    /// </summary>
    public void SetShowroomRarity(string rarity)
    {
        Color rarityColor;
        switch (rarity.ToLower())
        {
            case "championship":
                rarityColor = new Color(0.96f, 0.62f, 0.04f, 0.85f); // Gold
                break;
            case "epic":
                rarityColor = new Color(0.58f, 0.20f, 0.92f, 0.85f); // Purple
                break;
            case "rare":
                rarityColor = new Color(0.15f, 0.39f, 0.92f, 0.85f); // Blue
                break;
            default: // common
                rarityColor = new Color(0.0f, 0.95f, 1.0f, 0.65f); // Cyan
                break;
        }

        if (holoMaterial != null)
        {
            holoMaterial.color = rarityColor;
        }
    }

    /// <summary>
    /// Allows the user to rotate the displayed 3D shop item manually via mouse/touch drag.
    /// </summary>
    public void OnDragRotate(float deltaX)
    {
        _manualRotationY -= deltaX * 0.4f;
    }

    private void Update()
    {
        _timeAccumulator += Time.deltaTime;

        // Rotate shoe and cage
        if (_holoShoe != null)
        {
            if (Input.GetMouseButton(0))
            {
                float mouseDelta = Input.GetAxis("Mouse X");
                OnDragRotate(mouseDelta * 10.0f);
            }
            else
            {
                _manualRotationY += 30f * Time.deltaTime;
            }

            _holoShoe.transform.localRotation = Quaternion.Euler(12.0f, _manualRotationY, 0f);
            
            // Bobbing effect
            float yBob = 1.15f + Mathf.Sin(_timeAccumulator * 2.0f) * 0.08f;
            var pos = _holoShoe.transform.localPosition;
            pos.y = yBob;
            _holoShoe.transform.localPosition = pos;
        }

        if (_holoCage != null)
        {
            _holoCage.transform.Rotate(Vector3.up, -15f * Time.deltaTime, Space.Self);
        }
    }
}
