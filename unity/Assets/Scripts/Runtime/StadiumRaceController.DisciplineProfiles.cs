// Partial of StadiumRaceController: the static discipline data table.
//
// TrackDistance is the distance the athlete physically covers in the world and
// must equal the real race distance. It used to be compressed (a "100 m" was 58 m
// of track), which silently broke the simulation: RaceSimulationEngine derives
// peak speed as TrackDistance / BaseDuration, so a 10.20 s hundred peaked at
// 6.7 m/s — a jog — and its acceleration phases, which are written in real metres
// (drive to 25 m, max velocity to 65 m), no longer fitted inside the race.
//
// This is pure data with no behaviour and no dependency on instance state, so it was lifted out
// of the ~5k-line main file to start decomposing the god class. Adding a new event is now a
// localized edit here. The nested type stays private to the partial class, so its visibility and
// semantics are identical to before.
public partial class StadiumRaceController
{
    public enum DisciplineCategory
    {
        Sprints,
        Hurdles,
        Distance,
        Jumps,
        Throws
    }

    public class DisciplineProfile
    {
        public string Name;
        public string Label;
        public float DisplayDistance;
        public float TrackDistance;
        public float BaseDuration;
        public float StrideFrequency;
        public float StrideLength;
        public float LeanDegrees;
        public bool Hurdles;
        public int HurdleCount;
        public bool IsFieldEvent;
        public DisciplineCategory Category;
        public string Cue;
    }

    public static readonly DisciplineProfile[] DisciplineProfiles =
    {
        // ── Sprints ─────────────────────────────────────────────────────────────
        new DisciplineProfile { Name = "60m", Label = "60m", DisplayDistance = 60f, TrackDistance = 60f, BaseDuration = 7.05f, StrideFrequency = 13.0f, StrideLength = 1.04f, LeanDegrees = 15f, Category = DisciplineCategory.Sprints, Cue = "Explosive drive" },
        new DisciplineProfile { Name = "100m", Label = "100m", DisplayDistance = 100f, TrackDistance = 100f, BaseDuration = 10.20f, StrideFrequency = 12.6f, StrideLength = 1.0f, LeanDegrees = 13f, Category = DisciplineCategory.Sprints, Cue = "Drive, lift, relax" },
        new DisciplineProfile { Name = "200m", Label = "200m", DisplayDistance = 200f, TrackDistance = 200f, BaseDuration = 20.7f, StrideFrequency = 11.8f, StrideLength = 0.94f, LeanDegrees = 11f, Category = DisciplineCategory.Sprints, Cue = "Bend then float" },
        new DisciplineProfile { Name = "300m", Label = "300m", DisplayDistance = 300f, TrackDistance = 300f, BaseDuration = 34.8f, StrideFrequency = 10.7f, StrideLength = 0.88f, LeanDegrees = 9f, Category = DisciplineCategory.Sprints, Cue = "Controlled speed" },
        new DisciplineProfile { Name = "400m", Label = "400m", DisplayDistance = 400f, TrackDistance = 400f, BaseDuration = 46.8f, StrideFrequency = 10.1f, StrideLength = 0.84f, LeanDegrees = 8f, Category = DisciplineCategory.Sprints, Cue = "Rhythm under fatigue" },
        new DisciplineProfile { Name = "4x100m Relay", Label = "4x100", DisplayDistance = 400f, TrackDistance = 400f, BaseDuration = 37.8f, StrideFrequency = 12.5f, StrideLength = 1.0f, LeanDegrees = 12f, Category = DisciplineCategory.Sprints, Cue = "Blind handoff & 30m zone timing" },

        // ── Middle & Long Distance ──────────────────────────────────────────────
        new DisciplineProfile { Name = "800m", Label = "800m", DisplayDistance = 800f, TrackDistance = 800f, BaseDuration = 104f, StrideFrequency = 8.8f, StrideLength = 0.74f, LeanDegrees = 6f, Category = DisciplineCategory.Distance, Cue = "Relaxed cadence" },
        new DisciplineProfile { Name = "1500m", Label = "1500m", DisplayDistance = 1500f, TrackDistance = 1500f, BaseDuration = 232f, StrideFrequency = 8.2f, StrideLength = 0.68f, LeanDegrees = 5f, Category = DisciplineCategory.Distance, Cue = "Economy and posture" },
        new DisciplineProfile { Name = "3000m Steeplechase", Label = "3000SC", DisplayDistance = 3000f, TrackDistance = 3000f, BaseDuration = 472.0f, StrideFrequency = 8.0f, StrideLength = 0.70f, LeanDegrees = 6f, Hurdles = true, HurdleCount = 35, Category = DisciplineCategory.Distance, Cue = "Water jump clearance & barrier step" },
        new DisciplineProfile { Name = "4x400m Relay", Label = "4x400", DisplayDistance = 1600f, TrackDistance = 1600f, BaseDuration = 178.0f, StrideFrequency = 10.0f, StrideLength = 0.85f, LeanDegrees = 8f, Category = DisciplineCategory.Distance, Cue = "Visual handoff & break-line tactics" },
        new DisciplineProfile { Name = "Mixed 4x400m Relay", Label = "4x400X", DisplayDistance = 1600f, TrackDistance = 1600f, BaseDuration = 190.0f, StrideFrequency = 10.2f, StrideLength = 0.86f, LeanDegrees = 8f, Category = DisciplineCategory.Distance, Cue = "2M/2W tactics, 100m breakline & box handoff" },
        new DisciplineProfile { Name = "20km Race Walk", Label = "20kW", DisplayDistance = 20000f, TrackDistance = 20000f, BaseDuration = 4600.0f, StrideFrequency = 9.2f, StrideLength = 0.55f, LeanDegrees = 4f, Category = DisciplineCategory.Distance, Cue = "Locked knee & continuous ground contact" },
        new DisciplineProfile { Name = "Half Marathon", Label = "21k", DisplayDistance = 21097.5f, TrackDistance = 21097.5f, BaseDuration = 3450.0f, StrideFrequency = 7.8f, StrideLength = 0.64f, LeanDegrees = 5f, Category = DisciplineCategory.Distance, Cue = "Threshold rhythm & drafting pack" },
        new DisciplineProfile { Name = "Marathon", Label = "42k", DisplayDistance = 42195f, TrackDistance = 42195f, BaseDuration = 7235.0f, StrideFrequency = 7.6f, StrideLength = 0.62f, LeanDegrees = 4f, Category = DisciplineCategory.Distance, Cue = "Energy conservation & 5km fueling" },

        // ── Hurdles ─────────────────────────────────────────────────────────────
        new DisciplineProfile { Name = "110m Hurdles", Label = "110H", DisplayDistance = 110f, TrackDistance = 110f, BaseDuration = 13.35f, StrideFrequency = 12.2f, StrideLength = 0.96f, LeanDegrees = 12f, Hurdles = true, HurdleCount = 10, Category = DisciplineCategory.Hurdles, Cue = "Lead leg snapdown" },
        new DisciplineProfile { Name = "300m Hurdles", Label = "300H", DisplayDistance = 300f, TrackDistance = 300f, BaseDuration = 37.8f, StrideFrequency = 10.0f, StrideLength = 0.84f, LeanDegrees = 8f, Hurdles = true, HurdleCount = 8, Category = DisciplineCategory.Hurdles, Cue = "Tall between hurdles" },
        new DisciplineProfile { Name = "100m Hurdles", Label = "100H", DisplayDistance = 100f, TrackDistance = 100f, BaseDuration = 12.70f, StrideFrequency = 12.4f, StrideLength = 0.95f, LeanDegrees = 12f, Hurdles = true, HurdleCount = 10, Category = DisciplineCategory.Hurdles, Cue = "Lead leg snapdown" },
        new DisciplineProfile { Name = "400m Hurdles", Label = "400H", DisplayDistance = 400f, TrackDistance = 400f, BaseDuration = 50.0f, StrideFrequency = 9.8f, StrideLength = 0.82f, LeanDegrees = 7f, Hurdles = true, HurdleCount = 10, Category = DisciplineCategory.Hurdles, Cue = "Stride pattern, attack" },

        // ── Horizontal & Vertical Jumps ─────────────────────────────────────────
        new DisciplineProfile { Name = "Long Jump", Label = "LJ", DisplayDistance = 45f, TrackDistance = 45f, BaseDuration = 5.50f, StrideFrequency = 13.5f, StrideLength = 1.05f, LeanDegrees = 14f, IsFieldEvent = true, Category = DisciplineCategory.Jumps, Cue = "Explosive approach" },
        new DisciplineProfile { Name = "Triple Jump", Label = "TJ", DisplayDistance = 50f, TrackDistance = 50f, BaseDuration = 5.80f, StrideFrequency = 13.2f, StrideLength = 1.05f, LeanDegrees = 13f, IsFieldEvent = true, Category = DisciplineCategory.Jumps, Cue = "Speed into the board" },
        new DisciplineProfile { Name = "High Jump", Label = "HJ", DisplayDistance = 22f, TrackDistance = 22f, BaseDuration = 4.20f, StrideFrequency = 11.5f, StrideLength = 0.95f, LeanDegrees = 16f, IsFieldEvent = true, Category = DisciplineCategory.Jumps, Cue = "Curve approach & Fosbury arch" },
        new DisciplineProfile { Name = "Pole Vault", Label = "PV", DisplayDistance = 42f, TrackDistance = 42f, BaseDuration = 5.20f, StrideFrequency = 13.0f, StrideLength = 1.00f, LeanDegrees = 13f, IsFieldEvent = true, Category = DisciplineCategory.Jumps, Cue = "Box plant & carbon catapult" },

        // ── Throws ──────────────────────────────────────────────────────────────
        new DisciplineProfile { Name = "Javelin Throw", Label = "JT", DisplayDistance = 30f, TrackDistance = 30f, BaseDuration = 4.50f, StrideFrequency = 12.0f, StrideLength = 0.95f, LeanDegrees = 12f, IsFieldEvent = true, Category = DisciplineCategory.Throws, Cue = "Cross-step, lever & 35° angle" },
        new DisciplineProfile { Name = "Shot Put", Label = "SP", DisplayDistance = 2.5f, TrackDistance = 2.5f, BaseDuration = 2.80f, StrideFrequency = 14.0f, StrideLength = 0.60f, LeanDegrees = 18f, IsFieldEvent = true, Category = DisciplineCategory.Throws, Cue = "Rotational torque & 38° push" },
        new DisciplineProfile { Name = "Discus Throw", Label = "DT", DisplayDistance = 2.5f, TrackDistance = 2.5f, BaseDuration = 3.20f, StrideFrequency = 13.0f, StrideLength = 0.70f, LeanDegrees = 16f, IsFieldEvent = true, Category = DisciplineCategory.Throws, Cue = "Centrifugal whip & 35° release" },
        new DisciplineProfile { Name = "Hammer Throw", Label = "HT", DisplayDistance = 2.135f, TrackDistance = 2.135f, BaseDuration = 3.50f, StrideFrequency = 15.0f, StrideLength = 0.50f, LeanDegrees = 20f, IsFieldEvent = true, Category = DisciplineCategory.Throws, Cue = "4-turn acceleration, heel-toe torque & 44° release" },
    };
}
