using UnityEngine;

public class NPCRiverKoi : MonoBehaviour
{
    public float swimRadius = 3f;
    public float swimSpeed = 0.5f;
    public float tailWagSpeed = 10f;
    public float tailWagAmplitude = 22f;

    private Vector3 _center;
    private float _angle;
    private Transform _tail;
    private Material _material;

    public void Initialize(Vector3 center, float startAngle, Color baseColor)
    {
        _center = center;
        _angle = startAngle;

        // Build procedural fish representation
        // Torso / Head
        var body = GameObject.CreatePrimitive(PrimitiveType.Capsule);
        body.name = "Koi_Body";
        body.transform.SetParent(transform, false);
        body.transform.localScale = new Vector3(0.15f, 0.09f, 0.4f);
        body.transform.localRotation = Quaternion.Euler(0f, 90f, 0f); // align along forward
        var bodyCol = body.GetComponent<Collider>();
        if (bodyCol != null) SafeDestroy(bodyCol);

        // Tail segment
        var tailGO = new GameObject("Koi_Tail_Pivot");
        tailGO.transform.SetParent(transform, false);
        tailGO.transform.localPosition = new Vector3(0f, 0f, -0.2f);
        _tail = tailGO.transform;

        var tailFin = GameObject.CreatePrimitive(PrimitiveType.Cube);
        tailFin.name = "Koi_Fin";
        tailFin.transform.SetParent(_tail, false);
        tailFin.transform.localScale = new Vector3(0.02f, 0.1f, 0.15f);
        tailFin.transform.localPosition = new Vector3(0f, 0f, -0.08f);

        var finCol = tailFin.GetComponent<Collider>();
        if (finCol != null) SafeDestroy(finCol);

        // Apply colors
        var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
        _material = new Material(shader) { name = "Koi_Material" };
        _material.SetColor("_BaseColor", baseColor);
        _material.color = baseColor;
        _material.SetFloat("_Smoothness", 0.7f);

        var bodyRenderer = body.GetComponent<Renderer>();
        if (bodyRenderer != null) bodyRenderer.sharedMaterial = _material;
        
        var finRenderer = tailFin.GetComponent<Renderer>();
        if (finRenderer != null) finRenderer.sharedMaterial = _material;

        // Attach ripple spawner
        gameObject.AddComponent<KoiWaterRipples>();
    }

    private void Update()
    {
        // Move in a circle
        _angle += swimSpeed * Time.deltaTime;
        Vector3 offset = new Vector3(Mathf.Cos(_angle) * swimRadius, 0f, Mathf.Sin(_angle) * swimRadius);
        transform.localPosition = _center + offset;

        // Face forward along tangent
        Vector3 tangent = new Vector3(-Mathf.Sin(_angle), 0f, Mathf.Cos(_angle));
        if (tangent.sqrMagnitude > 0.001f)
        {
            transform.localRotation = Quaternion.LookRotation(tangent, Vector3.up);
        }

        // Tail wag animation
        if (_tail != null)
        {
            float wag = Mathf.Sin(Time.time * tailWagSpeed) * tailWagAmplitude;
            _tail.localRotation = Quaternion.Euler(0f, wag, 0f);
        }
    }

    private void OnDestroy()
    {
        if (_material != null)
        {
            SafeDestroy(_material);
        }
    }

    private void SafeDestroy(Object obj)
    {
        if (obj == null) return;
        if (Application.isPlaying)
        {
            Destroy(obj);
        }
        else
        {
            DestroyImmediate(obj);
        }
    }
}
