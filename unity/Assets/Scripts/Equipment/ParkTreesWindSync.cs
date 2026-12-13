using UnityEngine;

public class ParkTreesWindSync : MonoBehaviour
{
    [Header("Propojení se stadionovým větrem")]
    public StadiumWeatherAndTournamentRules stadiumWeather;

    [Header("Stromy v parku kolem stadionu")]
    public Transform[] parkTrees;

    [Tooltip("Maximální úhel náklonu koruny stromu při silném poryvu větru")]
    public float maxTreeSwayDegrees = 6.5f;

    private Quaternion[] _initialRotations;

    public Quaternion[] InitialRotations => _initialRotations;

    private void Start()
    {
        InitializeRotations();
    }

    public void InitializeRotations()
    {
        if (parkTrees == null) return;
        _initialRotations = new Quaternion[parkTrees.Length];
        for (int i = 0; i < parkTrees.Length; i++)
        {
            if (parkTrees[i] != null)
                _initialRotations[i] = parkTrees[i].localRotation;
        }
    }

    private void Update()
    {
        ApplyWindSway();
    }

    public void ApplyWindSway()
    {
        if (parkTrees == null || stadiumWeather == null) return;
        if (_initialRotations == null || _initialRotations.Length != parkTrees.Length)
            InitializeRotations();

        Vector3 wind = stadiumWeather.currentWindVector;
        float windMagnitude = wind.magnitude;
        if (windMagnitude < 0.001f) return;

        Vector3 swayAxis = Vector3.Cross(Vector3.up, wind.normalized);
        if (swayAxis.sqrMagnitude < 0.0001f)
            swayAxis = Vector3.right;
        else
            swayAxis.Normalize();

        float time = Time.time;

        for (int i = 0; i < parkTrees.Length; i++)
        {
            Transform tree = parkTrees[i];
            if (tree == null) continue;

            // Každý strom má mírně posunutou fázi podle své pozice v parku, takže větrem prochází vlna
            Vector3 pos = tree.position;
            float gustWave = Mathf.Sin(time * 2.1f + pos.x * 0.25f + pos.z * 0.25f) * 0.35f + 0.65f;
            float bendAngle = Mathf.Clamp(windMagnitude * 1.4f * gustWave, 0f, maxTreeSwayDegrees);

            tree.localRotation = _initialRotations[i] * Quaternion.AngleAxis(bendAngle, swayAxis);
        }
    }
}
