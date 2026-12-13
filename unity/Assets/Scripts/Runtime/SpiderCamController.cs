using UnityEngine;

public class SpiderCamController : MonoBehaviour
{
    public Transform targetRunner;
    
    private Vector3[] _anchors = new Vector3[4];
    private LineRenderer[] _lines = new LineRenderer[4];
    private Transform _housing;
    private Material _wireMaterial;
    private Material _housingMaterial;

    private void Start()
    {
        // 1. Establish 4 suspension anchors on the stadium canopy roof
        _anchors[0] = new Vector3(-62f, 16.5f, 75f);
        _anchors[1] = new Vector3(62f, 16.5f, 75f);
        _anchors[2] = new Vector3(-62f, 16.5f, -75f);
        _anchors[3] = new Vector3(62f, 16.5f, -75f);

        // 2. Build procedural camera housing
        _housing = new GameObject("SpiderCam_Housing").transform;
        _housing.SetParent(transform, false);

        var casing = GameObject.CreatePrimitive(PrimitiveType.Cube);
        casing.name = "Casing";
        casing.transform.SetParent(_housing, false);
        casing.transform.localScale = new Vector3(0.48f, 0.32f, 0.48f);
        var casingCol = casing.GetComponent<Collider>();
        if (casingCol != null) SafeDestroy(casingCol);

        var lens = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        lens.name = "Lens";
        lens.transform.SetParent(_housing, false);
        lens.transform.localScale = new Vector3(0.18f, 0.16f, 0.18f);
        lens.transform.localPosition = new Vector3(0f, -0.16f, 0f);
        lens.transform.localRotation = Quaternion.identity;
        var lensCol = lens.GetComponent<Collider>();
        if (lensCol != null) SafeDestroy(lensCol);

        // Setup materials
        var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
        _housingMaterial = new Material(shader) { name = "SpiderCam_Housing_Mat" };
        _housingMaterial.SetColor("_BaseColor", new Color(0.15f, 0.16f, 0.18f));
        _housingMaterial.color = new Color(0.15f, 0.16f, 0.18f);
        _housingMaterial.SetFloat("_Smoothness", 0.6f);
        casing.GetComponent<Renderer>().sharedMaterial = _housingMaterial;
        lens.GetComponent<Renderer>().sharedMaterial = _housingMaterial;

        _wireMaterial = new Material(shader) { name = "SpiderCam_Wire_Mat" };
        _wireMaterial.SetColor("_BaseColor", new Color(0.24f, 0.25f, 0.28f));
        _wireMaterial.color = new Color(0.24f, 0.25f, 0.28f);

        // 3. Create LineRenderers for the 4 wires
        for (int i = 0; i < 4; i++)
        {
            var lineGO = new GameObject("Wire_" + i);
            lineGO.transform.SetParent(transform, false);
            var lr = lineGO.AddComponent<LineRenderer>();
            lr.positionCount = 2;
            lr.startWidth = 0.015f;
            lr.endWidth = 0.015f;
            lr.sharedMaterial = _wireMaterial;
            _lines[i] = lr;
        }

        // Set initial camera position high up above track
        _housing.localPosition = new Vector3(0f, 10.5f, 0f);
    }

    private void Update()
    {
        // If target runner is not set, try to find the active player runner in the scene
        if (targetRunner == null)
        {
            var playerGO = GameObject.Find("Athlete_Player") ?? GameObject.Find("AthleteMale") ?? GameObject.Find("AthleteFemale");
            if (playerGO != null) targetRunner = playerGO.transform;
        }

        Vector3 targetPos;
        if (targetRunner != null)
        {
            // Hover above and slightly ahead of the runner (offset dynamically)
            targetPos = targetRunner.position + new Vector3(-2.8f, 5.2f, 3.5f);
        }
        else
        {
            // Idle hover breathing sway
            targetPos = new Vector3(0f, 9.5f, Mathf.Sin(Time.time * 0.4f) * 12f);
        }

        // Smoothly interpolate to target position
        _housing.position = Vector3.Lerp(_housing.position, targetPos, 2.5f * Time.deltaTime);

        // Face the runner
        if (targetRunner != null)
        {
            Vector3 lookDir = targetRunner.position - _housing.position;
            if (lookDir.sqrMagnitude > 0.001f)
            {
                _housing.rotation = Quaternion.Slerp(_housing.rotation, Quaternion.LookRotation(lookDir, Vector3.up), 5f * Time.deltaTime);
            }
        }

        // Draw wires
        for (int i = 0; i < 4; i++)
        {
            if (_lines[i] != null)
            {
                _lines[i].SetPosition(0, _anchors[i]);
                _lines[i].SetPosition(1, _housing.position);
            }
        }
    }

    private void OnDestroy()
    {
        if (_wireMaterial != null) SafeDestroy(_wireMaterial);
        if (_housingMaterial != null) SafeDestroy(_housingMaterial);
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
