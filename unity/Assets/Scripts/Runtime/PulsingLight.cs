using UnityEngine;

public class PulsingLight : MonoBehaviour
{
    public Color pulseColor = new Color(0.08f, 0.82f, 0.98f);
    public float pulseSpeed = 2.5f;

    private Material _material;

    private void Start()
    {
        var r = GetComponent<Renderer>();
        if (r != null)
        {
            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            _material = new Material(shader) { name = "PulsingLight_Mat" };
            _material.EnableKeyword("_EMISSION");
            r.sharedMaterial = _material;
        }
    }

    private void Update()
    {
        if (_material != null)
        {
            float glow = 0.2f + Mathf.PingPong(Time.time * pulseSpeed, 0.8f);
            Color activeColor = pulseColor * glow;
            _material.SetColor("_BaseColor", activeColor);
            _material.color = activeColor;
            _material.SetColor("_EmissionColor", activeColor);
        }
    }

    private void OnDestroy()
    {
        if (_material != null) Destroy(_material);
    }
}
