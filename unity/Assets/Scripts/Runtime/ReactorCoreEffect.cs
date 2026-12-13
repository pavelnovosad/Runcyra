using UnityEngine;

/// <summary>
/// Animates the Science Center reactor core, rotating structural bands,
/// pulsing the emissive core color, and breathing/scaling the cap.
/// </summary>
[ExecuteAlways]
public class ReactorCoreEffect : MonoBehaviour
{
    private Transform _bandA;
    private Transform _bandB;
    private Transform _cap;
    private Renderer _coreRenderer;
    private MaterialPropertyBlock _mpb;

    private float _timeAccumulator;
    private static readonly int EmissiveColorId = Shader.PropertyToID("_EmissionColor");

    private void Start()
    {
        _bandA = transform.Find("AnalyticsBandA");
        _bandB = transform.Find("AnalyticsBandB");
        _cap = transform.Find("AnalyticsCap");
        _coreRenderer = GetComponent<Renderer>();
        _mpb = new MaterialPropertyBlock();
    }

    private void Update()
    {
        _timeAccumulator += Time.deltaTime;

        // Rotate bands in opposite directions
        if (_bandA != null)
        {
            _bandA.Rotate(Vector3.up, 45f * Time.deltaTime, Space.Self);
        }
        if (_bandB != null)
        {
            _bandB.Rotate(Vector3.forward, -60f * Time.deltaTime, Space.Self);
        }

        // Breathe the cap scale slightly
        if (_cap != null)
        {
            float capPulse = 0.82f + 0.05f * Mathf.Sin(_timeAccumulator * 2.5f);
            _cap.localScale = new Vector3(capPulse, capPulse, capPulse);
        }

        // Pulse emissive core
        if (_coreRenderer != null && Application.isPlaying)
        {
            _coreRenderer.GetPropertyBlock(_mpb);
            float pulse = 0.5f + 0.5f * Mathf.Sin(_timeAccumulator * 3f);
            Color pulseColor = Color.cyan * (0.8f + pulse * 1.2f);
            _mpb.SetColor(EmissiveColorId, pulseColor);
            _coreRenderer.SetPropertyBlock(_mpb);
        }
    }
}
