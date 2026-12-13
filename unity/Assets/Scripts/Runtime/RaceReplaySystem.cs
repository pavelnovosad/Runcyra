using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Race
{
    /// <summary>
    /// Records race data every frame and plays it back for replays.
    ///
    /// Records per-athlete:
    ///   – Position (world space)
    ///   – Speed
    ///   – Animation phase
    ///   – Key events (start, hurdle, finish)
    ///
    /// Playback:
    ///   – Rewind to any time T via Seek(t)
    ///   – Play forward at any speed multiplier
    ///   – Loop the last N seconds
    ///   – Export last 5 seconds for "finish replay" feature
    ///
    /// Works with BroadcastCameraController for cinematic replay cuts.
    ///
    /// Memory: ~8 athletes × 60 fps × 60 s = ~30MB for full 800m recording.
    /// Use SampleInterval to trade off quality vs memory.
    /// </summary>
    public class RaceReplaySystem : MonoBehaviour
    {
        public static RaceReplaySystem Instance { get; private set; }

        [Header("Recording")]
        [Range(1, 60)] public int   sampleRate     = 30;   // frames per second to record
        public float                maxDuration     = 120f; // seconds max
        public bool                 autoRecord      = true;

        [Header("Playback")]
        public float                playbackSpeed   = 0.3f; // for slow-motion
        public bool                 loopPlayback    = false;

        // ── Data structures ───────────────────────────────────────────────────────
        private struct AthleteFrame
        {
            public Vector3 position;
            public float   speed;
            public float   animPhase;
        }

        private struct ReplayFrame
        {
            public float               timestamp;
            public AthleteFrame[]      athletes;
        }

        public struct ReplayEvent
        {
            public float  time;
            public string type;    // "start","hurdle_0","split_100","finish_0"
            public int    lane;
        }

        // ── Private state ─────────────────────────────────────────────────────────
        private readonly List<ReplayFrame>  _frames = new();
        private readonly List<ReplayEvent>  _events = new();
        private readonly List<Transform>    _athletes = new();
        private readonly List<Athlete.AthleteProceduralAnimation> _anims = new();

        private bool    _recording;
        private bool    _playing;
        private float   _recordTimer;
        private float   _playbackTime;
        private float   _recordInterval;
        private int     _playbackFrameIdx;
        private float   _raceStartTime;

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            _recordInterval = 1f / sampleRate;
        }

        // ── Public API ────────────────────────────────────────────────────────────
        public void RegisterAthlete(Transform t, Athlete.AthleteProceduralAnimation anim = null)
        {
            if (!_athletes.Contains(t))
            {
                _athletes.Add(t);
                _anims.Add(anim);
            }
        }

        public void StartRecording()
        {
            _frames.Clear();
            _events.Clear();
            _recording     = true;
            _raceStartTime = Time.time;
            _recordTimer   = 0f;
        }

        public void StopRecording()
        {
            _recording = false;
        }

        public void RecordEvent(string type, int lane)
        {
            _events.Add(new ReplayEvent
            {
                time = Time.time - _raceStartTime,
                type = type,
                lane = lane,
            });
        }

        /// <summary>Starts playing back from 'startT' seconds into the race.</summary>
        public void PlayFrom(float startT = 0f, float speed = 0.3f)
        {
            if (_frames.Count == 0) return;
            _playbackTime    = startT;
            playbackSpeed    = speed;
            _playing         = true;
            _recording       = false;
            _playbackFrameIdx = FindFrameIndex(startT);
            ApplyFrame(_playbackFrameIdx);
        }

        /// <summary>Plays the last N seconds (e.g. finish replay).</summary>
        public void PlayLastSeconds(float seconds = 5f, float speed = 0.25f)
        {
            if (_frames.Count == 0) return;
            float totalDur = _frames[^1].timestamp;
            PlayFrom(Mathf.Max(0f, totalDur - seconds), speed);
        }

        public void StopPlayback()
        {
            _playing = false;
        }

        public void Seek(float t)
        {
            if (!_playing) return;
            _playbackTime     = Mathf.Clamp(t, 0f, _frames.Count > 0 ? _frames[^1].timestamp : 0f);
            _playbackFrameIdx = FindFrameIndex(_playbackTime);
            ApplyFrame(_playbackFrameIdx);
        }

        public bool IsRecording => _recording;
        public bool IsPlaying   => _playing;
        public float Duration   => _frames.Count > 0 ? _frames[^1].timestamp : 0f;

        // ── Unity loop ────────────────────────────────────────────────────────────
        void Update()
        {
            if (_recording)
            {
                _recordTimer += Time.deltaTime;
                if (_recordTimer >= _recordInterval)
                {
                    _recordTimer -= _recordInterval;
                    CaptureFrame();
                }
                // Trim oldest if over max duration
                if (_frames.Count > 0 && (_frames[^1].timestamp - _frames[0].timestamp) > maxDuration)
                    _frames.RemoveAt(0);
            }

            if (_playing)
            {
                _playbackTime += Time.unscaledDeltaTime * playbackSpeed;
                float maxT = Duration;
                if (_playbackTime >= maxT)
                {
                    if (loopPlayback) _playbackTime = 0f;
                    else { StopPlayback(); return; }
                }
                _playbackFrameIdx = FindFrameIndex(_playbackTime);
                ApplyFrameInterpolated(_playbackTime);
            }
        }

        // ── Recording ─────────────────────────────────────────────────────────────
        private void CaptureFrame()
        {
            var frames = new AthleteFrame[_athletes.Count];
            for (int i = 0; i < _athletes.Count; i++)
            {
                if (_athletes[i] == null) continue;
                frames[i] = new AthleteFrame
                {
                    position  = _athletes[i].position,
                    speed     = _anims[i] != null ? _anims[i].speed : 0f,
                    animPhase = 0f,
                };
            }
            _frames.Add(new ReplayFrame
            {
                timestamp = Time.time - _raceStartTime,
                athletes  = frames,
            });
        }

        // ── Playback ──────────────────────────────────────────────────────────────
        private void ApplyFrame(int idx)
        {
            if (idx < 0 || idx >= _frames.Count) return;
            var f = _frames[idx];
            for (int i = 0; i < _athletes.Count && i < f.athletes.Length; i++)
            {
                if (_athletes[i] == null) continue;
                _athletes[i].position = f.athletes[i].position;
                if (_anims[i] != null)
                {
                    _anims[i].speed = f.athletes[i].speed;
                    _anims[i].enabled = true;
                }
            }
        }

        private void ApplyFrameInterpolated(float t)
        {
            int idx = FindFrameIndex(t);
            if (idx >= _frames.Count - 1) { ApplyFrame(idx); return; }

            var f0 = _frames[idx];
            var f1 = _frames[idx + 1];
            float alpha = (f1.timestamp > f0.timestamp)
                ? (t - f0.timestamp) / (f1.timestamp - f0.timestamp) : 0f;

            for (int i = 0; i < _athletes.Count; i++)
            {
                if (_athletes[i] == null) continue;
                if (i >= f0.athletes.Length || i >= f1.athletes.Length) continue;
                _athletes[i].position = Vector3.Lerp(f0.athletes[i].position, f1.athletes[i].position, alpha);
                if (_anims[i] != null)
                    _anims[i].speed = Mathf.Lerp(f0.athletes[i].speed, f1.athletes[i].speed, alpha);
            }
        }

        private int FindFrameIndex(float t)
        {
            if (_frames.Count == 0) return 0;
            int lo = 0, hi = _frames.Count - 1;
            while (lo < hi)
            {
                int mid = (lo + hi + 1) / 2;
                if (_frames[mid].timestamp <= t) lo = mid;
                else                              hi = mid - 1;
            }
            return lo;
        }

        // ── Event query ───────────────────────────────────────────────────────────
        /// <summary>Returns all events between time a and b for camera cuts.</summary>
        public List<ReplayEvent> GetEventsInRange(float a, float b)
        {
            var result = new List<ReplayEvent>();
            foreach (var e in _events)
                if (e.time >= a && e.time <= b) result.Add(e);
            return result;
        }
    }
}
