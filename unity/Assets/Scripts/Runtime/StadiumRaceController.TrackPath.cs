using UnityEngine;
using RunCyra.Track;

/// <summary>
/// Partial of <see cref="StadiumRaceController"/>: places athletes on the real
/// 400 m oval instead of sliding them down a straight line.
///
/// Before this, every race ran along +Z for a compressed <c>TrackDistance</c>
/// — a "100 m" covered 58 m of world, which forced the simulation's derived peak
/// speed down to 6.7 m/s (a jog) and left the athlete stopping 42 m short of the
/// painted finish line. Positions now come from <see cref="TrackGeometry"/>, so a
/// 100 m race covers 100 m, a 400 m runs a staggered lap, and the athlete arrives
/// on the line that is actually painted on the track.
///
/// Races that are not run in lanes throughout go through the same call: an
/// 800 m breaks to the inside at the back straight, and a 1500 m converges onto
/// the kerb from its waterfall start, instead of everyone running two or four
/// laps down eight parallel lanes.
/// </summary>
public partial class StadiumRaceController
{
    /// <summary>Lane the player is racing in, 1-based. 4 is the default draw.</summary>
    private int _playerLane = 4;

    /// <summary>True when the whole race is run on the home straight.</summary>
    private bool _straightEvent = true;

    /// <summary>
    /// Field events keep the legacy straight runway: their "distance" is an
    /// approach run, not a lap, and the pit lives beside the track.
    /// </summary>
    private bool _usesLegacyStraightRunway;

    private void ConfigureTrackPath(int lane, float raceDistance, bool approachRunEvent)
    {
        _playerLane = Mathf.Clamp(lane, 1, TrackGeometry.LaneCount);
        _usesLegacyStraightRunway = approachRunEvent;
        _straightEvent = approachRunEvent || TrackGeometry.IsStraightEvent(raceDistance);
    }

    /// <summary>
    /// Where an athlete in <paramref name="lane"/> stands after covering
    /// <paramref name="distanceRun"/> metres of a <paramref name="raceDistance"/>
    /// race. Y is supplied by the caller so the rig's calibrated sole line and any
    /// stride bob survive untouched.
    /// </summary>
    private Vector3 TrackPathPosition(int lane, float distanceRun, float raceDistance, float y)
    {
        if (_usesLegacyStraightRunway)
        {
            // Approach runs keep the authored runway: straight, lane-offset by hand.
            return new Vector3(
                (lane - _playerLane) * TrackGeometry.LaneWidth + _runnerStartLocalPosition.x,
                y,
                _runnerStartLocalPosition.z + distanceRun);
        }

        TrackGeometry.SampleRace(lane, distanceRun, raceDistance, out var p, out _);
        return new Vector3(p.x, y, p.z);
    }

    /// <summary>Heading of the lane at this point of the race.</summary>
    private Vector3 TrackPathForward(int lane, float distanceRun, float raceDistance)
    {
        if (_usesLegacyStraightRunway) return Vector3.forward;
        return TrackGeometry.RaceForward(lane, distanceRun, raceDistance);
    }

    /// <summary>
    /// Lean into the bend. A runner on a curve balances the centripetal force by
    /// tipping the whole body toward the inside: tan θ = v² / (g r). At 10 m/s in
    /// lane 2 that is 15°, which is exactly the angle that reads as "running a
    /// bend" rather than "running straight along a curved line".
    /// </summary>
    private float BendLeanDegrees(int lane, float distanceRun, float raceDistance, float speed)
    {
        if (_usesLegacyStraightRunway || _straightEvent) return 0f;
        return TrackGeometry.RaceBendLean(lane, distanceRun, raceDistance, speed);
    }

    /// <summary>
    /// Full orientation for a running athlete: face along the lane, lean forward
    /// by the discipline's drive angle, roll into the bend, and carry the small
    /// stride-frequency sway.
    /// </summary>
    // The lean models live in TrackGeometry, next to each other: forward lean
    // from acceleration, bend lean from curvature, and the share of each that the
    // trunk carries rather than the body as a whole.
    private const float TorsoBankShare      = TrackGeometry.TrunkBankShare;
    private const float TrunkForwardShare   = TrackGeometry.TrunkForwardShare;
    private const float UprightPostureDeg   = TrackGeometry.UprightPostureDeg;

    private static float ForwardLeanDegrees(float accelMs2)
        => TrackGeometry.ForwardLeanDegrees(accelMs2);

    /// <summary>Bend lean the trunk should carry at this point of the race.</summary>
    private float TorsoCurveLean(int lane, float distanceRun, float raceDistance, float speed)
    {
        if (_usesLegacyStraightRunway || _straightEvent) return 0f;
        return TrackGeometry.RaceBendLean(lane, distanceRun, raceDistance, speed)
             * TorsoBankShare;
    }

    private Quaternion TrackPathRotation(int lane, float distanceRun, float raceDistance,
                                         float speed, float forwardLeanDeg, float strideRollDeg)
    {
        if (_usesLegacyStraightRunway)
        {
            return Quaternion.LookRotation(Vector3.forward, Vector3.up)
                 * Quaternion.Euler(forwardLeanDeg, 0f, strideRollDeg);
        }
        return TrackGeometry.RaceRotation(lane, distanceRun, raceDistance,
                                          speed, forwardLeanDeg, strideRollDeg,
                                          1f - TorsoBankShare);
    }

    /// <summary>
    /// Distance from the finish line, for HUD and camera work: 0 on the line,
    /// positive while the athlete still has ground to cover.
    /// </summary>
    private float DistanceToFinish(float distanceRun, float raceDistance)
        => Mathf.Max(0f, raceDistance - distanceRun);
}
