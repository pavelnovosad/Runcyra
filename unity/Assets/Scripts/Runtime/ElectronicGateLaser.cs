using UnityEngine;

/// <summary>
/// Controls an electronic start/finish gate on the track.
/// Spawns support posts and draws a neon laser beam line.
/// Flashes green when athletes/runners cross it.
/// </summary>
public class ElectronicGateLaser : MonoBehaviour
{
    private LineRenderer _laserLine;
    private float _flashTimer = 0f;
    private Color _laserColor = new Color(1f, 0f, 0.2f, 0.8f);
    private static Material _laserMaterial;

    private void Start()
    {
        // Create posts
        var postL = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        postL.name = "LaserPostLeft";
        postL.transform.SetParent(transform, false);
        postL.transform.localPosition = new Vector3(-2.6f, 0.6f, 0f);
        postL.transform.localScale = new Vector3(0.12f, 1.2f, 0.12f);
        DestroyColliders(postL);

        var postR = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        postR.name = "LaserPostRight";
        postR.transform.SetParent(transform, false);
        postR.transform.localPosition = new Vector3(2.6f, 0.6f, 0f);
        postR.transform.localScale = new Vector3(0.12f, 1.2f, 0.12f);
        DestroyColliders(postR);

        // Add LineRenderer
        _laserLine = gameObject.GetComponent<LineRenderer>();
        if (_laserLine == null)
        {
            _laserLine = gameObject.AddComponent<LineRenderer>();
        }
        _laserLine.useWorldSpace = false;
        _laserLine.positionCount = 2;
        _laserLine.SetPosition(0, new Vector3(-2.6f, 0.7f, 0f));
        _laserLine.SetPosition(1, new Vector3(2.6f, 0.7f, 0f));
        _laserLine.startWidth = 0.035f;
        _laserLine.endWidth = 0.035f;

        if (_laserMaterial == null)
        {
            _laserMaterial = new Material(Shader.Find("Sprites/Default"));
        }
        _laserLine.sharedMaterial = _laserMaterial;
        _laserLine.startColor = _laserColor;
        _laserLine.endColor = _laserColor;

        // Trigger collider setup
        var box = gameObject.GetComponent<BoxCollider>();
        if (box == null)
        {
            box = gameObject.AddComponent<BoxCollider>();
        }
        box.isTrigger = true;
        box.center = new Vector3(0f, 0.7f, 0f);
        box.size = new Vector3(5.2f, 1.2f, 0.4f);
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

    private void OnTriggerEnter(Collider other)
    {
        if (other.name.ToLowerInvariant().Contains("athlete") || other.name.ToLowerInvariant().Contains("runner"))
        {
            TriggerFlash();
        }
    }

    public void TriggerFlash()
    {
        _flashTimer = 0.6f;
        if (_laserLine != null)
        {
            _laserLine.startColor = Color.green;
            _laserLine.endColor = Color.green;
        }
    }

    private void Update()
    {
        if (_flashTimer > 0f)
        {
            _flashTimer -= Time.deltaTime;
            if (_flashTimer <= 0f && _laserLine != null)
            {
                _laserLine.startColor = _laserColor;
                _laserLine.endColor = _laserColor;
            }
        }
    }
}
