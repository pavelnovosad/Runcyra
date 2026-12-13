using System;
using System.Collections;
using UnityEngine;

/// <summary>
/// Spawns a procedurally-built throwing implement (<see cref="FieldImplementMeshFactory"/>) and
/// animates it along the closed-form flight arc (<see cref="ProjectileTrajectory"/>) so it lands
/// exactly at the distance the gameplay layer computed, with a realistic spin. Drop this on an
/// empty GameObject and call <see cref="Throw"/>.
/// </summary>
[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
public class ThrowTrajectoryAnimator : MonoBehaviour
{
    public enum Implement { Shot, Discus, Javelin, Hammer }

    [Header("Implement")]
    public Implement implement = Implement.Javelin;

    [Header("Release")]
    [Range(20f, 45f)] public float releaseAngleDeg = 37f;
    public float releaseHeight = 2.0f;
    public float spinRevolutionsPerSecond = 5f;

    private MeshFilter _meshFilter;
    private bool _flying;

    private void Awake()
    {
        _meshFilter = GetComponent<MeshFilter>();
        BuildMesh();
        LoadCustomModel();
    }

    private void LoadCustomModel()
    {
        var old = transform.Find("CustomModelInstance");
        if (old != null)
        {
            Destroy(old.gameObject);
        }

        var state = WorldGameStateStore.Load();
        if (state == null || state.inventory == null) return;

        string modelName = "";
        foreach (var entry in state.inventory)
        {
            if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
            {
                string equippedId = entry.itemId.Substring("item_equipped_".Length);
                if (implement == Implement.Javelin)
                {
                    if (equippedId == "javelin_neon") modelName = "Javelin_Neon";
                    else if (equippedId == "javelin_steam") modelName = "Javelin_Steam";
                    else if (equippedId == "javelin_gold") modelName = "Javelin_Gold";
                }
                else if (implement == Implement.Discus)
                {
                    if (equippedId == "discus_neon") modelName = "Discus_Neon";
                    else if (equippedId == "discus_steam") modelName = "Discus_Steam";
                    else if (equippedId == "discus_gold") modelName = "Discus_Gold";
                }
                else if (implement == Implement.Shot)
                {
                    if (equippedId == "shot_neon") modelName = "ShotPut_Neon";
                    else if (equippedId == "shot_steam") modelName = "ShotPut_Steam";
                    else if (equippedId == "shot_gold") modelName = "ShotPut_Gold";
                }
            }
        }

        if (!string.IsNullOrEmpty(modelName))
        {
            var prefab = Resources.Load<GameObject>("Models/" + modelName);
            if (prefab != null)
            {
                var inst = Instantiate(prefab, transform, false);
                inst.name = "CustomModelInstance";
                inst.transform.localPosition = Vector3.zero;
                inst.transform.localRotation = Quaternion.identity;
                inst.transform.localScale = Vector3.one;

                var r = GetComponent<MeshRenderer>();
                if (r != null)
                {
                    r.enabled = false;
                }
            }
        }
    }

    /// <summary>(Re)builds the implement mesh. Safe to call from the editor or tests.</summary>
    public void BuildMesh()
    {
        if (_meshFilter == null)
        {
            _meshFilter = GetComponent<MeshFilter>();
        }
        _meshFilter.sharedMesh = implement switch
        {
            Implement.Shot => FieldImplementMeshFactory.BuildShot(),
            Implement.Discus => FieldImplementMeshFactory.BuildDiscus(),
            Implement.Hammer => FieldImplementMeshFactory.BuildHammer(),
            _ => FieldImplementMeshFactory.BuildJavelin(),
        };
    }

    /// <summary>
    /// Throws the implement <paramref name="distanceMeters"/> forward (along this object's current
    /// +Z) over its physical flight time, then invokes <paramref name="onLanded"/>.
    /// </summary>
    public void Throw(float distanceMeters, Action onLanded = null)
    {
        if (_flying || distanceMeters <= 0f)
        {
            onLanded?.Invoke();
            return;
        }
        StartCoroutine(FlyArc(distanceMeters, onLanded));
    }

    private IEnumerator FlyArc(float distance, Action onLanded)
    {
        _flying = true;

        Vector3 origin = transform.position;
        Vector3 forward = transform.forward;
        forward.y = 0f;
        forward = forward.sqrMagnitude > 0.0001f ? forward.normalized : Vector3.forward;

        float flightTime = ProjectileTrajectory.FlightTime(distance, releaseAngleDeg, releaseHeight);
        if (flightTime <= 0f)
        {
            _flying = false;
            onLanded?.Invoke();
            yield break;
        }

        // Spin axis: javelin spins about its long axis, shot/discus tumble about the side axis.
        Vector3 spinAxis = implement == Implement.Javelin ? forward : Vector3.Cross(forward, Vector3.up);
        float elapsed = 0f;

        while (elapsed < flightTime)
        {
            float t01 = elapsed / flightTime;
            Vector2 p = ProjectileTrajectory.PointAt01(distance, releaseAngleDeg, releaseHeight, t01);
            transform.position = origin + forward * p.x + Vector3.up * (p.y - releaseHeight);

            // Orient the javelin tangent to the arc; tumble the others.
            if (implement == Implement.Javelin)
            {
                Vector2 ahead = ProjectileTrajectory.PointAt01(distance, releaseAngleDeg, releaseHeight, Mathf.Min(1f, t01 + 0.02f));
                Vector3 tangent = (forward * (ahead.x - p.x) + Vector3.up * (ahead.y - p.y));
                if (tangent.sqrMagnitude > 0.0001f)
                {
                    transform.rotation = Quaternion.LookRotation(tangent.normalized, Vector3.up);
                }
            }
            transform.Rotate(spinAxis, spinRevolutionsPerSecond * 360f * Time.deltaTime, Space.World);

            elapsed += Time.deltaTime;
            yield return null;
        }

        transform.position = origin + forward * distance;
        _flying = false;
        onLanded?.Invoke();
    }
}
