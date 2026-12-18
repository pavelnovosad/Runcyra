using UnityEngine;

[RequireComponent(typeof(MeshFilter))]
public class RealTimeSandPitDeformer : MonoBehaviour
{
    [Header("Parametry pískového doskočiště")]
    [Tooltip("Poloměr stopy v písku kolem bodu dopadu (v metrech)")]
    public float craterRadius = 0.42f;

    [Tooltip("Maximální hloubka promáčknutí písku (v metrech)")]
    public float maxCraterDepth = 0.11f;

    [Tooltip("Výška nahrnutého valu písku po obvodu stopy")]
    public float rimHeapHeight = 0.045f;

    private Mesh _sandMesh;
    private Vector3[] _originalVertices;
    private Vector3[] _deformedVertices;

    public void InitializeIfNeeded()
    {
        if (_sandMesh == null)
        {
            var mf = GetComponent<MeshFilter>();
            if (mf != null)
            {
                if (mf.sharedMesh != null && mf.mesh == null)
                    _sandMesh = Instantiate(mf.sharedMesh);
                else
                    _sandMesh = mf.mesh;

                if (_sandMesh != null)
                {
                    _originalVertices = _sandMesh.vertices;
                    _deformedVertices = (Vector3[])_originalVertices.Clone();
                }
            }
        }
    }

    private void Awake()
    {
        InitializeIfNeeded();
    }

    /// <summary>
    /// Vytvoří v pískovém doskočišti 3D stopu dopadu (pro paty, hýždě i skluz těla v písku).
    /// </summary>
    /// <param name="worldImpactPoint">Bod dopadu ve světových souřadnicích</param>
    /// <param name="slideForwardDir">Směr skluzu skokana v písku</param>
    public void ImprintLandingCrater(Vector3 worldImpactPoint, Vector3 slideForwardDir)
    {
        InitializeIfNeeded();
        if (_sandMesh == null || _deformedVertices == null) return;

        Vector3 localImpact = transform.InverseTransformPoint(worldImpactPoint);

        for (int i = 0; i < _deformedVertices.Length; i++)
        {
            Vector3 v = _deformedVertices[i];
            float dx = v.x - localImpact.x;
            float dz = v.z - localImpact.z;

            // Protáhlejší elipsa ve směru skluzu skokana v písku
            float dist = Mathf.Sqrt(dx * dx * 1.6f + dz * dz * 0.65f);

            if (dist < craterRadius)
            {
                // Vnitřek kráteru (promáčknutí písku dolů)
                float normalizedDist = dist / craterRadius;
                float depression = Mathf.Cos(normalizedDist * Mathf.PI * 0.5f) * maxCraterDepth;
                v.y = Mathf.Min(v.y, _originalVertices[i].y - depression);
            }
            else if (dist < craterRadius * 1.45f)
            {
                // Vyhrnutý val písku po okrajích dopadu
                float rimT = (dist - craterRadius) / (craterRadius * 0.45f);
                float heap = Mathf.Sin(rimT * Mathf.PI) * rimHeapHeight;
                v.y = Mathf.Max(v.y, _originalVertices[i].y + heap);
            }

            _deformedVertices[i] = v;
        }

        _sandMesh.vertices = _deformedVertices;
        _sandMesh.RecalculateNormals();
    }

    /// <summary>
    /// Uhrabe pískové doskočiště zpět do hladké roviny před dalším skokem.
    /// </summary>
    public void RakeSandSmooth()
    {
        InitializeIfNeeded();
        if (_sandMesh == null || _originalVertices == null || _deformedVertices == null) return;

        System.Array.Copy(_originalVertices, _deformedVertices, _originalVertices.Length);
        _sandMesh.vertices = _deformedVertices;
        _sandMesh.RecalculateNormals();
    }

    public Vector3[] GetCurrentVertices() => _deformedVertices;
    public Vector3[] GetOriginalVertices() => _originalVertices;
}
