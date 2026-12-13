using System;

namespace RunCyra.Bridge
{
    // ── Inbound (Flutter → Unity) ────────────────────────────────────────────────────────────

    [Serializable]
    public class CombinedEventStartRequest
    {
        public bool heptathlon;
        public int seed;
        public int rivalCount = 7;
        public int targetScore = 8000;
    }

    [Serializable]
    public class CombinedEventTrackRequest
    {
        public float seconds;   // a track-event finish time
    }

    [Serializable]
    public class CombinedEventFieldRequest
    {
        public string fieldEvent;     // FieldEventPerformanceService.FieldEvent name
        public float inputQuality;    // 0..1 minigame execution
        public float wind;
        public float altitude;
    }

    // ── Outbound (Unity → Flutter) ───────────────────────────────────────────────────────────

    [Serializable]
    public class CombinedStandingDto
    {
        public string name;
        public bool isPlayer;
        public int points;
        public int rank;
    }

    [Serializable]
    public class CombinedEventUpdate
    {
        public string type = "combined_event_update";
        public bool active;
        public bool complete;
        public bool heptathlon;
        public string eventLabel;
        public string measure;        // TrackSeconds | JumpCentimetres | ThrowMetres
        public int eventIndex;
        public int eventCount;
        public int total;
        public int projected;
        public int rank;
        public int lastPoints;        // points awarded by the most recent submission
        public float lastMark;        // metres mark for the most recent field attempt (0 for track)
        public CombinedStandingDto[] standings;
    }
}
