using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class DisciplineWaypointAnchor
    {
        public string disciplineId;
        public string displayName;
        public string iconEmoji;
        public Vector3 localPosition;
        public Color neonColor;
        [TextArea]
        public string description;
    }

    /// <summary>
    /// Master 3D Stadium Discipline Waypoint & Spatial Selection Director.
    /// Creates and manages universal 3D glowing holographic billboards floating
    /// directly above the exact starting and competition locations across the arena.
    /// </summary>
    public class StadiumDisciplineWaypointDirector : MonoBehaviour
    {
        [Header("Discipline Waypoint Anchors")]
        public List<DisciplineWaypointAnchor> waypoints = new List<DisciplineWaypointAnchor>();

        [Header("Visual Styling")]
        public float floatBobSpeed = 2.4f;
        public float floatBobHeight = 0.35f;
        public float waypointBaseElevation = 3.2f;

        private GameObject _waypointsRoot;
        private List<GameObject> _spawnedWaypointObjects = new List<GameObject>();

        private void Awake()
        {
            InitializeDefaultWaypoints();
            Spawn3DWaypoints();
        }

        public void InitializeDefaultWaypoints()
        {
            waypoints.Clear();
            waypoints.Add(new DisciplineWaypointAnchor { disciplineId = "sprint_100m", displayName = "100m Sprint Final", iconEmoji = "🏃", localPosition = new Vector3(0f, waypointBaseElevation, -38f), neonColor = new Color(1.0f, 0.85f, 0.2f), description = "The ultimate Olympic sprint test. Explode from blocks and achieve maximum velocity." });
            waypoints.Add(new DisciplineWaypointAnchor { disciplineId = "sprint_200m", displayName = "200m Sprint", iconEmoji = "⚡", localPosition = new Vector3(45f, waypointBaseElevation, 30f), neonColor = new Color(0.2f, 0.9f, 1.0f), description = "Curve running mechanics and speed endurance." });
            waypoints.Add(new DisciplineWaypointAnchor { disciplineId = "hurdles_110m", displayName = "110m Hurdles", iconEmoji = "🚧", localPosition = new Vector3(-3.5f, waypointBaseElevation, -38f), neonColor = new Color(1.0f, 0.35f, 0.2f), description = "10 hurdles at 1.067m height with 3-stride rhythm." });
            waypoints.Add(new DisciplineWaypointAnchor { disciplineId = "high_jump", displayName = "High Jump (Fosbury Flop)", iconEmoji = "🪜", localPosition = new Vector3(18f, waypointBaseElevation, 12f), neonColor = new Color(0.85f, 0.2f, 1.0f), description = "J-curve approach and back arch over the 2.40m crossbar." });
            waypoints.Add(new DisciplineWaypointAnchor { disciplineId = "pole_vault", displayName = "Pole Vault", iconEmoji = "🎪", localPosition = new Vector3(-18f, waypointBaseElevation, -12f), neonColor = new Color(0.2f, 1.0f, 0.45f), description = "Elastic pole bending and vertical catapult inversion to 6.25m." });
            waypoints.Add(new DisciplineWaypointAnchor { disciplineId = "long_jump", displayName = "Long Jump", iconEmoji = "🦘", localPosition = new Vector3(-24f, waypointBaseElevation, 0f), neonColor = new Color(1.0f, 0.95f, 0.2f), description = "Takeoff board impulse conversion and hitch-kick into sand pit." });
            waypoints.Add(new DisciplineWaypointAnchor { disciplineId = "shot_put", displayName = "Shot Put & Discus", iconEmoji = "☄️", localPosition = new Vector3(22f, waypointBaseElevation, -16f), neonColor = new Color(1.0f, 0.5f, 0.1f), description = "Rotational spin torque inside the safety throwing cage." });
            waypoints.Add(new DisciplineWaypointAnchor { disciplineId = "steeplechase", displayName = "3000m Steeplechase", iconEmoji = "🌊", localPosition = new Vector3(22f, waypointBaseElevation, -16f), neonColor = new Color(0.1f, 0.75f, 1.0f), description = "Water jump barrier clearance and splash landing." });
        }

        public void Spawn3DWaypoints()
        {
            if (_waypointsRoot != null) DestroyImmediate(_waypointsRoot);

            _waypointsRoot = new GameObject("=== 3D_DISCIPLINE_WAYPOINTS_ROOT ===");
            _waypointsRoot.transform.SetParent(transform, false);
            _spawnedWaypointObjects.Clear();

            foreach (var wp in waypoints)
            {
                var wpObj = new GameObject($"Waypoint_{wp.disciplineId}");
                wpObj.transform.SetParent(_waypointsRoot.transform, false);
                wpObj.transform.localPosition = wp.localPosition;

                // Add 3D Glowing Sphere/Marker
                var marker = GameObject.CreatePrimitive(PrimitiveType.Sphere);
                marker.name = "GlowingPylon";
                marker.transform.SetParent(wpObj.transform, false);
                marker.transform.localScale = Vector3.one * 0.85f;

                var markerMat = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
                markerMat.EnableKeyword("_EMISSION");
                markerMat.SetColor("_BaseColor", wp.neonColor);
                markerMat.SetColor("_EmissionColor", wp.neonColor * 2.5f);
                marker.GetComponent<Renderer>().sharedMaterial = markerMat;

                // Add 3D Text Mesh
                var textObj = new GameObject("TextLabel");
                textObj.transform.SetParent(wpObj.transform, false);
                textObj.transform.localPosition = new Vector3(0f, 1.15f, 0f);
                var textMesh = textObj.AddComponent<TextMesh>();
                textMesh.text = $"{wp.iconEmoji} {wp.displayName}";
                textMesh.fontSize = 32;
                textMesh.characterSize = 0.08f;
                textMesh.anchor = TextAnchor.MiddleCenter;
                textMesh.alignment = TextAlignment.Center;
                textMesh.color = Color.white;

                // Add Click Handler
                var clickCollider = wpObj.AddComponent<SphereCollider>();
                clickCollider.radius = 1.6f;
                clickCollider.isTrigger = true;

                _spawnedWaypointObjects.Add(wpObj);
            }
        }

        private void Update()
        {
            // Floating bobbing motion & billboard rotation toward camera
            var cam = UnityEngine.Camera.main;
            if (cam == null) return;

            float time = Time.time;
            for (int i = 0; i < waypoints.Count && i < _spawnedWaypointObjects.Count; i++)
            {
                var obj = _spawnedWaypointObjects[i];
                if (obj == null) continue;

                // Bob up and down
                float bobY = Mathf.Sin(time * floatBobSpeed + i) * floatBobHeight;
                obj.transform.localPosition = waypoints[i].localPosition + new Vector3(0f, bobY, 0f);

                // Billboard rotation to face camera
                obj.transform.LookAt(obj.transform.position + cam.transform.rotation * Vector3.forward, cam.transform.rotation * Vector3.up);
            }
        }

        public void ShowAllDisciplineWaypoints(bool visible)
        {
            if (_waypointsRoot != null)
            {
                _waypointsRoot.SetActive(visible);
            }
        }

        public void LaunchDiscipline(string disciplineId)
        {
            Debug.Log($"[DisciplineDirector] 🚀 Launching Discipline: {disciplineId}!");
            var masterDirector = FindAnyObjectByType<Runtime.MasterAthleticsGameDirector>();
            if (masterDirector != null)
            {
                // Trigger race sequence
                ShowAllDisciplineWaypoints(false);
            }
        }
    }
}
