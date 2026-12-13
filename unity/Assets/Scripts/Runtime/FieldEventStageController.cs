using System;
using UnityEngine;
using RunCyra.Athlete;

/// <summary>
/// Ties the field-event systems into one playable sequence: it builds the apparatus, computes the
/// mark from the athlete's stats + execution, plays the throwing action, and flies the implement to
/// land exactly on the computed mark. Drop it on an empty GameObject, set <see cref="fieldEvent"/>,
/// call <see cref="BuildStage"/> once, then <see cref="PlayAttempt"/> per attempt.
///
/// Composes <see cref="FieldEventPerformanceService"/> (the mark), <see cref="ThrowTrajectoryAnimator"/>
/// + <see cref="ProjectileTrajectory"/> (the flight), <see cref="AthleteThrowAnimator"/> (the action)
/// and <see cref="ProceduralFieldApparatusBuilder"/> (the rig).
/// </summary>
public class FieldEventStageController : MonoBehaviour
{
    public FieldEventPerformanceService.FieldEvent fieldEvent = FieldEventPerformanceService.FieldEvent.ShotPut;

    [Tooltip("Optional: the athlete's throwing animator. If set, the implement launches on its release cue.")]
    public AthleteThrowAnimator athleteAnimator;

    public float wind;
    public float altitudeMetres;

    private GameObject _apparatus;
    private ThrowTrajectoryAnimator _implement;
    private bool _built;

    public bool IsBuilt => _built;
    public bool HasImplement => _implement != null;
    public GameObject Apparatus => _apparatus;

    public static bool IsThrow(FieldEventPerformanceService.FieldEvent ev) =>
        ev == FieldEventPerformanceService.FieldEvent.ShotPut ||
        ev == FieldEventPerformanceService.FieldEvent.Discus ||
        ev == FieldEventPerformanceService.FieldEvent.Javelin;

    public static bool IsBarJump(FieldEventPerformanceService.FieldEvent ev) =>
        ev == FieldEventPerformanceService.FieldEvent.HighJump ||
        ev == FieldEventPerformanceService.FieldEvent.PoleVault;

    /// <summary>Builds the stage for the configured event (idempotent): a flyable implement for the
    /// throws, or the bar apparatus rig for High Jump / Pole Vault.</summary>
    public void BuildStage()
    {
        if (_built)
        {
            return;
        }

        if (IsThrow(fieldEvent))
        {
            var go = new GameObject("Implement");
            go.transform.SetParent(transform, false);
            _implement = go.AddComponent<ThrowTrajectoryAnimator>();
            _implement.implement = fieldEvent switch
            {
                FieldEventPerformanceService.FieldEvent.Discus => ThrowTrajectoryAnimator.Implement.Discus,
                FieldEventPerformanceService.FieldEvent.Javelin => ThrowTrajectoryAnimator.Implement.Javelin,
                _ => ThrowTrajectoryAnimator.Implement.Shot,
            };
            _implement.BuildMesh();
        }
        else if (IsBarJump(fieldEvent))
        {
            _apparatus = fieldEvent == FieldEventPerformanceService.FieldEvent.HighJump
                ? ProceduralFieldApparatusBuilder.AssembleHighJump(2.0f)
                : ProceduralFieldApparatusBuilder.AssemblePoleVault(5.0f);
            _apparatus.transform.SetParent(transform, false);
        }

        _built = true;
    }

    /// <summary>
    /// Plays one attempt: computes the mark, runs the throwing action (if an athlete animator is
    /// assigned) and flies the implement to the mark. Returns the computed mark immediately;
    /// <paramref name="onLanded"/> fires once the implement (or attempt) settles.
    /// </summary>
    public FieldEventPerformanceService.FieldResult PlayAttempt(
        WorldGameState state, float inputQuality, Action<FieldEventPerformanceService.FieldResult> onLanded = null)
    {
        if (!_built)
        {
            BuildStage();
        }

        var mark = FieldEventPerformanceService.Compute(fieldEvent, state, inputQuality, wind, altitudeMetres);

        if (IsThrow(fieldEvent) && _implement != null && !mark.foul && mark.result > 0f)
        {
            void Fly() => _implement.Throw(mark.result, () => onLanded?.Invoke(mark));
            if (athleteAnimator != null)
            {
                athleteAnimator.Throw(onRelease: Fly);
            }
            else
            {
                Fly();
            }
        }
        else
        {
            // Bar jumps and fouls resolve immediately (no implement flight).
            onLanded?.Invoke(mark);
        }

        return mark;
    }
}
