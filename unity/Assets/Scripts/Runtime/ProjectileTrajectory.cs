using UnityEngine;

/// <summary>
/// Closed-form projectile flight math for the throwing events. Given a target landing distance,
/// a release angle and a release height, it back-solves the launch speed and produces the arc —
/// so the visual implement (built by <see cref="FieldImplementMeshFactory"/>) lands exactly at the
/// mark the <see cref="FieldEventPerformanceService"/> computed.
///
/// Coordinates are in the throw plane: x = horizontal distance from the release point, y = height
/// above the ground. Pure, deterministic, testable.
/// </summary>
public static class ProjectileTrajectory
{
    public const float DefaultGravity = 9.81f;

    /// <summary>
    /// Launch speed (m/s) needed to land <paramref name="distance"/> away when released at
    /// <paramref name="angleDeg"/> above horizontal from <paramref name="releaseHeight"/>.
    /// </summary>
    public static float LaunchSpeed(float distance, float angleDeg, float releaseHeight, float gravity = DefaultGravity)
    {
        float a = Mathf.Deg2Rad * Mathf.Clamp(angleDeg, 1f, 89f);
        float cos = Mathf.Cos(a);
        float denom = 2f * cos * cos * (releaseHeight + distance * Mathf.Tan(a));
        if (denom <= 0.0001f)
        {
            return 0f;
        }
        return Mathf.Sqrt(gravity * distance * distance / denom);
    }

    /// <summary>Total time of flight from release to landing (y returns to ground).</summary>
    public static float FlightTime(float distance, float angleDeg, float releaseHeight, float gravity = DefaultGravity)
    {
        float a = Mathf.Deg2Rad * Mathf.Clamp(angleDeg, 1f, 89f);
        float v = LaunchSpeed(distance, angleDeg, releaseHeight, gravity);
        float horizontal = v * Mathf.Cos(a);
        return horizontal > 0.0001f ? distance / horizontal : 0f;
    }

    /// <summary>Position in the throw plane (x forward, y up) at absolute time <paramref name="t"/>.</summary>
    public static Vector2 PointAtTime(float distance, float angleDeg, float releaseHeight, float t, float gravity = DefaultGravity)
    {
        float a = Mathf.Deg2Rad * Mathf.Clamp(angleDeg, 1f, 89f);
        float v = LaunchSpeed(distance, angleDeg, releaseHeight, gravity);
        float x = v * Mathf.Cos(a) * t;
        float y = releaseHeight + v * Mathf.Sin(a) * t - 0.5f * gravity * t * t;
        return new Vector2(x, y);
    }

    /// <summary>Position along the arc parameterised 0 (release) → 1 (landing).</summary>
    public static Vector2 PointAt01(float distance, float angleDeg, float releaseHeight, float t01, float gravity = DefaultGravity)
    {
        float t = Mathf.Clamp01(t01) * FlightTime(distance, angleDeg, releaseHeight, gravity);
        return PointAtTime(distance, angleDeg, releaseHeight, t, gravity);
    }

    /// <summary>Peak height of the arc above the ground.</summary>
    public static float ApexHeight(float distance, float angleDeg, float releaseHeight, float gravity = DefaultGravity)
    {
        float a = Mathf.Deg2Rad * Mathf.Clamp(angleDeg, 1f, 89f);
        float v = LaunchSpeed(distance, angleDeg, releaseHeight, gravity);
        float vy = v * Mathf.Sin(a);
        return releaseHeight + vy * vy / (2f * gravity);
    }
}
