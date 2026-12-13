using UnityEngine;

public sealed class RaceReplayPlaybackService
{
    private readonly RaceReplayRecorder _recorder;
    private readonly Transform _ghostRoot;

    private float _elapsed;
    private bool _playing;

    public RaceReplayPlaybackService(RaceReplayRecorder recorder, Transform ghostRoot)
    {
        _recorder = recorder;
        _ghostRoot = ghostRoot;
    }

    public bool Playing => _playing;
    public Vector3 VisualOffset { get; set; } = new Vector3(0.52f, 0f, 0f);
    public float PulseScaleAmplitude { get; set; } = 0.035f;
    public bool DeactivateOnStop { get; set; } = true;

    public void Start(float leadInSeconds = 2.8f)
    {
        if (_recorder == null || _ghostRoot == null || _recorder.Samples.Count == 0)
        {
            _playing = false;
            return;
        }

        _playing = true;
        _elapsed = Mathf.Max(0f, _recorder.Duration - leadInSeconds);
        _ghostRoot.gameObject.SetActive(true);
    }

    public bool Tick(float dt)
    {
        if (!_playing || _recorder == null || _ghostRoot == null)
        {
            return false;
        }

        _elapsed += dt * 0.72f;
        if (!_recorder.TryEvaluate(_elapsed, out var sample))
        {
            Stop();
            return false;
        }

        _ghostRoot.localPosition = sample.LocalPosition + VisualOffset;
        _ghostRoot.localRotation = sample.LocalRotation;
        
        // Drive procedural animations
        var anim = _ghostRoot.GetComponentInChildren<RunCyra.Athlete.AthleteProceduralAnimation>(true);
        if (anim != null)
        {
            anim.SetSpeed(sample.Speed);
            // The same last three metres the live race dips over, not the last
            // three per cent — which is 45 m of a 1500 m.
            float distance  = _recorder.RaceDistanceMetres;
            float toTheLine = distance > 0f
                ? (1f - sample.Progress) * distance
                : (1f - sample.Progress) * 100f;
            anim.finishLineDip =
                toTheLine <= RunCyra.Athlete.AthleteProceduralAnimation.FinishDipMetres;
            anim.inBlocks = false;
        }

        var pulse = 1f + Mathf.Sin(Time.time * 12f) * PulseScaleAmplitude;
        _ghostRoot.localScale = Vector3.one * pulse;
        return true;
    }

    public void Stop()
    {
        _playing = false;
        if (_ghostRoot != null && DeactivateOnStop)
        {
            _ghostRoot.gameObject.SetActive(false);
        }
    }
}
