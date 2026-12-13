using UnityEngine;

namespace RunCyra.Track
{
    /// <summary>
    /// World Athletics "Type 400 Standard Track" geometry, in real metres.
    ///
    /// Reference figures (WA Track and Field Facilities Manual, section 2.1):
    ///   • two straights of 84.39 m,
    ///   • two semicircular bends of 36.50 m inside-kerb radius,
    ///   • lane 1 measured 0.30 m outside the kerb → measure radius 36.80 m,
    ///   • lane width 1.22 m, 8 lanes, 50 mm lane lines.
    ///
    /// Those numbers close the lap exactly:
    ///     2 × 84.39 + 2π × 36.80 = 168.78 + 231.22 = 400.00 m
    /// and each outer lane adds 2π × 1.22 = 7.6655 m, reproducing the official
    /// lane table (407.67 / 415.33 / … / 453.66 m) to the centimetre.
    ///
    /// Coordinate frame ("oval-local"): the track centre is the origin, the two
    /// straights run parallel to Z at x = ±r, the bend centres sit at
    /// (0, ±84.39/2). Athletes run counter-clockwise seen from above, which puts
    /// the home straight on the +X side running in +Z, so the infield lies to the
    /// −X side of it. The finish line is the +Z end of the home straight.
    ///
    /// Path parameter <c>s</c> is arc length along a lane's measure line with
    /// <c>s = 0</c> at the finish line and increasing in the running direction.
    /// A race that finishes on the line therefore starts at <c>s = −distance</c>.
    /// </summary>
    public static class TrackGeometry
    {
        // ── Standard track constants ─────────────────────────────────────────
        public const float KerbRadius        = 36.50f;
        public const float StraightLength    = 84.39f;
        public const float LaneWidth         = 1.22f;
        public const int   LaneCount         = 8;
        /// <summary>Lane 1's measure line sits 0.30 m outside the kerb.</summary>
        public const float Lane1MeasureOffset = 0.30f;
        /// <summary>Painted line width — 50 mm on every marking.</summary>
        public const float LineWidth         = 0.05f;

        /// <summary>Radius of lane 1's measure line: 36.80 m.</summary>
        public const float Lane1Radius = KerbRadius + Lane1MeasureOffset;

        /// <summary>
        /// The home straight is prolonged past the bend tangent so 100 m and
        /// 110 m hurdles can start on a straight surface, exactly as on a real
        /// track. 110 mH needs 110 − 84.39 = 25.61 m of extension; 30 m gives
        /// the usual few metres of standing room behind the blocks.
        /// </summary>
        public const float SprintStraightExtension = 30f;
        /// <summary>Run-off past the finish line before the surface ends.</summary>
        public const float FinishRunOff = 20f;

        // ── World placement ──────────────────────────────────────────────────
        // The scene's sprint straight was authored with the 8 lane centres
        // spanning x ∈ [−4.27, +4.27] and the finish at z = 92.6. Offsetting the
        // oval by these constants lands lane 1 and the finish line exactly on
        // those authored coordinates, so every prop already placed around the
        // start/finish keeps its position while the full oval unfolds to −X.
        public const float WorldOriginX = -(Lane1Radius + (LaneCount - 1) * 0.5f * LaneWidth); // −41.07
        public const float WorldOriginZ = 92.6f - StraightLength * 0.5f;                       // +50.405

        // ── Lane maths ───────────────────────────────────────────────────────

        /// <summary>Measure-line radius of <paramref name="lane"/> (1-based).</summary>
        public static float LaneRadius(int lane)
        {
            int n = Mathf.Clamp(lane, 1, LaneCount);
            return Lane1Radius + (n - 1) * LaneWidth;
        }

        /// <summary>Arc length of one bend (a semicircle) in this lane.</summary>
        public static float BendArc(int lane) => Mathf.PI * LaneRadius(lane);

        /// <summary>Full lap along this lane's measure line.</summary>
        public static float LapLength(int lane) => 2f * StraightLength + 2f * BendArc(lane);

        /// <summary>Half a lap — 200.00 m in lane 1.</summary>
        public static float HalfLapLength(int lane) => StraightLength + BendArc(lane);

        /// <summary>
        /// Stagger of <paramref name="lane"/> relative to lane 1 for a race of
        /// <paramref name="turns"/> full bends run in lane. One turn of stagger
        /// is π × 1.22 = 3.83 m per lane; a full lap is two turns.
        /// </summary>
        public static float Stagger(int lane, int turns)
        {
            int n = Mathf.Clamp(lane, 1, LaneCount);
            return turns * Mathf.PI * LaneWidth * (n - 1);
        }

        // ── Path sampling ────────────────────────────────────────────────────

        /// <summary>
        /// Samples the oval running path. <paramref name="s"/> is arc length from
        /// the finish line in the running direction and wraps over the lap, so
        /// negative values walk backwards from the finish through the home
        /// straight and on around the bend.
        /// </summary>
        public static void SampleOval(int lane, float s, out Vector3 position, out Vector3 forward)
            => SampleOffset(LaneRadius(lane), s, out position, out forward);

        /// <summary>
        /// Total length of the closed loop at an arbitrary offset from the spine.
        /// Everything concentric with the track — a lane, the kerb, the outer edge,
        /// a row of seats, the roof rim — shares this shape.
        /// </summary>
        public static float OffsetLoopLength(float radius)
            => 2f * StraightLength + 2f * Mathf.PI * Mathf.Max(0f, radius);

        /// <summary>
        /// Samples the closed loop at an arbitrary offset from the spine. This is
        /// the shape the whole venue is built from: offsetting the segment between
        /// the two bend centres gives two parallel straights capped by semicircles,
        /// which is a running track at 36.80 m and a row of seats at 60 m.
        /// </summary>
        public static void SampleOffset(float radius, float s, out Vector3 position, out Vector3 forward)
        {
            float r    = Mathf.Max(0.001f, radius);
            float bend = Mathf.PI * r;
            float lap  = 2f * StraightLength + 2f * bend;
            float half = StraightLength * 0.5f;

            // Wrap into [0, lap).
            float u = s % lap;
            if (u < 0f) u += lap;

            float x, z, fx, fz;

            if (u < bend)
            {
                // Bend 1 — the bend straight after the finish, centred at (0, +half).
                float theta = u / r;                       // 0 → π
                x  =  r * Mathf.Cos(theta);
                z  =  half + r * Mathf.Sin(theta);
                fx = -Mathf.Sin(theta);
                fz =  Mathf.Cos(theta);
            }
            else if (u < bend + StraightLength)
            {
                // Back straight — x = −r, running in −Z.
                float d = u - bend;
                x  = -r;
                z  =  half - d;
                fx =  0f;
                fz = -1f;
            }
            else if (u < 2f * bend + StraightLength)
            {
                // Bend 2 — centred at (0, −half).
                float theta = Mathf.PI + (u - bend - StraightLength) / r;   // π → 2π
                x  =  r * Mathf.Cos(theta);
                z  = -half + r * Mathf.Sin(theta);
                fx = -Mathf.Sin(theta);
                fz =  Mathf.Cos(theta);
            }
            else
            {
                // Home straight — x = +r, running in +Z, ending on the finish line.
                float d = u - 2f * bend - StraightLength;
                x  =  r;
                z  = -half + d;
                fx =  0f;
                fz =  1f;
            }

            position = new Vector3(x + WorldOriginX, 0f, z + WorldOriginZ);
            forward  = new Vector3(fx, 0f, fz);
        }

        /// <summary>
        /// Samples the sprint straight: the home straight prolonged backwards so
        /// 60 m / 100 m / 110 mH runners stand on a straight surface. Heading is
        /// always +Z and <c>s = 0</c> is the finish line.
        /// </summary>
        public static void SampleSprintStraight(int lane, float s, out Vector3 position, out Vector3 forward)
        {
            position = new Vector3(
                LaneRadius(lane) + WorldOriginX,
                0f,
                StraightLength * 0.5f + s + WorldOriginZ);
            forward = new Vector3(0f, 0f, 1f);
        }

        /// <summary>
        /// Samples whichever path a race of this distance uses: sprints up to
        /// 110 m run the straight, everything longer runs the oval.
        /// </summary>
        public static void Sample(int lane, float s, bool straightEvent, out Vector3 position, out Vector3 forward)
        {
            if (straightEvent) SampleSprintStraight(lane, s, out position, out forward);
            else               SampleOval(lane, s, out position, out forward);
        }

        public static Vector3 Position(int lane, float s, bool straightEvent)
        {
            Sample(lane, s, straightEvent, out var p, out _);
            return p;
        }

        public static Vector3 Forward(int lane, float s, bool straightEvent)
        {
            Sample(lane, s, straightEvent, out _, out var f);
            return f;
        }

        /// <summary>
        /// True when a race of this distance is run entirely on the home straight
        /// (and therefore never leans into a bend).
        /// </summary>
        public static bool IsStraightEvent(float distanceMetres)
            => distanceMetres <= StraightLength + SprintStraightExtension + 0.001f && distanceMetres <= 120f;

        /// <summary>
        /// Signed curvature of the path at <paramref name="s"/>: 0 on the
        /// straights, 1/r on the bends. Runners always turn left, so this is the
        /// magnitude used for centripetal lean.
        /// </summary>
        public static float Curvature(int lane, float s, bool straightEvent)
        {
            if (straightEvent) return 0f;

            float r    = LaneRadius(lane);
            float bend = Mathf.PI * r;
            float lap  = 2f * StraightLength + 2f * bend;

            float u = s % lap;
            if (u < 0f) u += lap;

            bool onBend = u < bend || (u >= bend + StraightLength && u < 2f * bend + StraightLength);
            return onBend ? 1f / r : 0f;
        }

        // ── Where athletes actually run ──────────────────────────────────────

        /// <summary>
        /// Lateral distance from a lane's measure line to the middle of the lane.
        /// The measure line sits 0.30 m inside a 1.22 m lane, so the centre is
        /// 0.31 m further out.
        /// </summary>
        public const float MeasureLineToLaneCentre = LaneWidth * 0.5f - Lane1MeasureOffset;

        /// <summary>Metres over which the running line eases between the lane
        /// centre and the measure line at a bend entry or exit.</summary>
        private const float RunningLineBlend = 7f;

        /// <summary>
        /// How straight the path is at <paramref name="s"/>: 1 on a straight,
        /// 0 mid-bend, easing between the two across the transition.
        /// </summary>
        public static float Straightness(int lane, float s, bool straightEvent)
        {
            if (straightEvent) return 1f;
            const int samples = 9;
            int straightHits = 0;
            for (int i = 0; i < samples; i++)
            {
                float t = Mathf.Lerp(-RunningLineBlend, RunningLineBlend, i / (float)(samples - 1));
                if (Curvature(lane, s + t, false) <= 0f) straightHits++;
            }
            return straightHits / (float)samples;
        }

        /// <summary>
        /// Where an athlete's feet actually fall, as opposed to where the lap is
        /// measured. Down a straight a runner uses the middle of the lane; round
        /// a bend they drift onto the measure line, hugging the inside, which is
        /// both what real runners do and what makes the painted lane read as
        /// occupied rather than skirted.
        ///
        /// The offset is purely lateral and the straights are parallel, so this
        /// never changes the distance covered.
        /// </summary>
        public static void SampleRunningLine(int lane, float s, bool straightEvent,
                                             out Vector3 position, out Vector3 forward)
        {
            Sample(lane, s, straightEvent, out position, out forward);
            float outward = MeasureLineToLaneCentre * Straightness(lane, s, straightEvent);
            if (outward <= 0f) return;
            position += Vector3.Cross(Vector3.up, forward).normalized * outward;
        }

        // ── Races that leave their lane ──────────────────────────────────────

        /// <summary>
        /// Metres over which an athlete angles from their lane to the inside at
        /// the break — about the first half of the back straight, which is what
        /// an 800 m field takes to reach the kerb.
        ///
        /// Cutting across costs real distance: from lane 8 the diagonal is 1.2 m
        /// longer than the straight it crosses. That is one of the reasons the
        /// outside lane is not a good draw, and the model does not charge the
        /// athlete for it — nor does a real 800 m, which is measured on the lane,
        /// not on the line anyone actually runs.
        /// </summary>
        public const float BreakCutIn = 30f;

        /// <summary>Metres over which a waterfall-started field converges onto
        /// the inside. Longer than a break, because the field strings out down
        /// the first straight rather than all diving at once.</summary>
        public const float WaterfallConverge = 60f;

        /// <summary>
        /// How far into a race the athletes leave their lanes, measured from the
        /// gun. Infinity for a race run in lanes throughout, zero for one that is
        /// never run in lanes at all.
        ///
        /// Everything up to 400 m — the 400 m hurdles included — is run in lanes
        /// the whole way. The 800 m starts on a one-turn stagger and breaks at
        /// the entry to the back straight. From 1500 m up there are no lanes: the
        /// field starts on a waterfall line and races for the kerb from the gun.
        ///
        /// The break for the 800 m is one lane-1 bend, and that is not a choice.
        /// It is the only distance that puts the break line at the back-straight
        /// entry AND leaves a whole number of lane-1 laps to the finish, which is
        /// what makes the race 800 m for every lane.
        /// </summary>
        public static float BreakDistance(float raceDistance)
        {
            if (raceDistance <= 400f + 0.001f) return float.PositiveInfinity;
            if (Mathf.Abs(raceDistance - 800f) < 0.001f) return BendArc(1);
            return 0f;
        }

        /// <summary>True when a race is run in lanes from gun to tape.</summary>
        public static bool IsLaneRace(float raceDistance)
            => float.IsPositiveInfinity(BreakDistance(raceDistance));

        /// <summary>
        /// Where an athlete drawn in <paramref name="lane"/> is after covering
        /// <paramref name="run"/> metres of a <paramref name="raceDistance"/>
        /// race — the whole race, including leaving the lane.
        ///
        /// Sprints stay where they were put. An 800 m runner covers one lane-1
        /// bend's worth of their own lane, which is longer the further out they
        /// are drawn and is exactly why their start is further round the turn,
        /// then cuts to the inside for the rest. A 1500 m runner is on the inside
        /// from the gun, converging from a waterfall line.
        ///
        /// The cut across the track adds a few tenths of a metre that the
        /// athlete is not charged for — a diagonal is longer than the straight it
        /// crosses. Real races are not measured on the diagonal either.
        /// </summary>
        public static void SampleRace(int lane, float run, float raceDistance,
                                      out Vector3 position, out Vector3 forward)
        {
            float breakAt = BreakDistance(raceDistance);
            float s = run - raceDistance;

            if (float.IsPositiveInfinity(breakAt))
            {
                SampleRunningLine(lane, s, IsStraightEvent(raceDistance), out position, out forward);
                return;
            }

            if (run < breakAt)
            {
                // Still in lane, running the bend that ends at the break line.
                float u = BendArc(lane) - (breakAt - run);
                SampleOffset(LaneRadius(lane), u, out position, out forward);
                return;
            }

            // On the inside for the rest of the race. Sampling lane 1 by s is what
            // lands every athlete on the finish line at their own race distance.
            SampleRunningLine(1, s, false, out position, out forward);

            float converge = breakAt > 0f ? BreakCutIn : WaterfallConverge;
            float crossed  = Mathf.InverseLerp(0f, converge, run - breakAt);
            if (crossed >= 1f) return;

            float outward = (LaneRadius(lane) - Lane1Radius) * (1f - crossed);
            if (outward <= 0f) return;
            position += Vector3.Cross(Vector3.up, forward).normalized * outward;
        }

        /// <summary>Heading at that point of the race.</summary>
        public static Vector3 RaceForward(int lane, float run, float raceDistance)
        {
            SampleRace(lane, run, raceDistance, out _, out var f);
            return f;
        }

        /// <summary>
        /// Full orientation at that point of the race: facing along the path,
        /// leaning forward by the discipline's drive angle, banked into whatever
        /// bend the athlete is actually on, and carrying the stride's roll.
        /// </summary>
        /// <param name="bankFraction">
        /// Share of the bend lean carried by the body as a whole. The rest is left
        /// to the trunk, which leans relative to it — the two together have to add
        /// up to the physical angle, or the athlete leans twice.
        /// </param>
        public static Quaternion RaceRotation(int lane, float run, float raceDistance,
                                              float speedMs, float forwardLeanDeg,
                                              float strideRollDeg, float bankFraction = 1f,
                                              float maxBankDeg = 22f)
        {
            var forward = RaceForward(lane, run, raceDistance);
            float bank  = RaceBendLean(lane, run, raceDistance, speedMs, maxBankDeg) * bankFraction;
            return Quaternion.LookRotation(forward, Vector3.up)
                 * Quaternion.Euler(forwardLeanDeg, 0f, strideRollDeg)
                 * Quaternion.AngleAxis(bank, Vector3.forward);
        }

        /// <summary>
        /// Bend lean at that point of the race, taken from the radius the athlete
        /// is on rather than the lane they were drawn in — an 800 m runner banks
        /// into lane 1's tighter bend once they have cut in.
        /// </summary>
        public static float RaceBendLean(int lane, float run, float raceDistance,
                                         float speedMs, float maxBankDeg = 22f)
        {
            if (IsStraightEvent(raceDistance)) return 0f;
            int on = RunningLane(lane, run, raceDistance);
            return BendLeanAt(on, run - raceDistance, false, speedMs, maxBankDeg);
        }

        /// <summary>
        /// The lane whose bend the athlete is actually running at this point —
        /// their own until the break, lane 1 after it. The bend lean has to come
        /// from the radius they are on, not the one they were drawn in.
        /// </summary>
        public static int RunningLane(int lane, float run, float raceDistance)
            => run < BreakDistance(raceDistance) ? lane : 1;

        // ── Start lines ──────────────────────────────────────────────────────

        /// <summary>
        /// Path parameter of the start for a race of <paramref name="distance"/>
        /// metres in <paramref name="lane"/>. Because <c>s = 0</c> is the finish
        /// and every track race ends on that line, this is simply −distance —
        /// the stagger falls out of each lane having its own longer path.
        /// </summary>
        public static float StartS(float distance, int lane) => -distance;

        /// <summary>
        /// World position of the start line for a race of this distance in this
        /// lane — i.e. where the athlete's leading foot sits at the gun.
        /// </summary>
        public static Vector3 StartPosition(float distance, int lane)
            => Position(lane, StartS(distance, lane), IsStraightEvent(distance));

        /// <summary>
        /// The break line for two-turn-stagger races (800 m): the point on the
        /// path where lanes merge, at the exit of the first bend.
        /// </summary>
        public static float BreakLineS(int lane) => BendArc(lane);

        /// <summary>
        /// Distance of a world point from the track's spine, measured the way the
        /// track itself is built: across on the straights, radially on the bends.
        /// Below <see cref="KerbRadius"/> is the infield; above
        /// <see cref="OuterEdgeRadius"/> is off the track.
        /// </summary>
        public static float DistanceFromSpine(Vector3 worldPoint)
        {
            float x = worldPoint.x - WorldOriginX;
            float z = worldPoint.z - WorldOriginZ;
            float half = StraightLength * 0.5f;
            float dz = Mathf.Max(0f, Mathf.Abs(z) - half);
            return Mathf.Sqrt(x * x + dz * dz);
        }

        /// <summary>True when a world point lies inside the kerb.</summary>
        public static bool IsOnInfield(Vector3 worldPoint)
            => DistanceFromSpine(worldPoint) < KerbRadius;

        /// <summary>
        /// True when a world point is on paved running surface.
        ///
        /// This is not just the oval. The home straight is prolonged past the bend
        /// tangent so the sprints can start on straight tartan, and that extension
        /// is deliberately outside the oval's capsule — a 110 m hurdles start sits
        /// 25 m beyond it. Testing the capsule alone reports the whole sprint
        /// approach as "off the track".
        /// </summary>
        public static bool IsOnRunningSurface(Vector3 worldPoint, float tolerance = 0.01f)
        {
            float d = DistanceFromSpine(worldPoint);
            if (d >= KerbRadius - tolerance && d <= OuterEdgeRadius + tolerance) return true;

            // The sprint straight and its run-off: a rectangle off the +X side.
            float x = worldPoint.x - WorldOriginX;
            float z = worldPoint.z - WorldOriginZ;
            float half = StraightLength * 0.5f;
            bool acrossTheLanes = x >= KerbRadius - tolerance && x <= OuterEdgeRadius + tolerance;
            bool alongTheStraight = z >= -half - SprintStraightExtension - tolerance
                                 && z <= half + FinishRunOff + tolerance;
            return acrossTheLanes && alongTheStraight;
        }

        /// <summary>
        /// The point at <paramref name="metresFromSpine"/> in the same direction
        /// from the spine as <paramref name="worldPoint"/> — used to push things
        /// out of the infield without losing where round the stadium they were.
        /// </summary>
        public static Vector3 PushOutFromSpine(Vector3 worldPoint, float metresFromSpine)
        {
            float x = worldPoint.x - WorldOriginX;
            float z = worldPoint.z - WorldOriginZ;
            float half = StraightLength * 0.5f;
            float clampedZ = Mathf.Clamp(z, -half, half);
            var spinePoint = new Vector2(0f, clampedZ);
            var outward = new Vector2(x - spinePoint.x, z - spinePoint.y);
            if (outward.sqrMagnitude < 1e-6f) outward = Vector2.right;
            outward.Normalize();
            return new Vector3(
                WorldOriginX + spinePoint.x + outward.x * metresFromSpine,
                worldPoint.y,
                WorldOriginZ + spinePoint.y + outward.y * metresFromSpine);
        }

        // ── Running a bend ───────────────────────────────────────────────────

        public const float Gravity = 9.80665f;

        /// <summary>
        /// Trunk inclination a runner carries at constant speed, in degrees. Even
        /// with nothing to accelerate against, a sprinter is not standing upright.
        /// </summary>
        public const float UprightPostureDeg = 6f;

        /// <summary>
        /// Share of a lean carried by the trunk rather than by the body as a whole.
        ///
        /// Two thirds of the forward lean, because pitching the root swings the
        /// feet forward and back and the foot plant then has to undo it, and a
        /// quarter of the bend lean, because banking a turn is mostly done as one
        /// piece from the ankle up. Both splits are measured on the rig by the
        /// track probe rather than chosen.
        /// </summary>
        public const float TrunkForwardShare = 0.65f;
        public const float TrunkBankShare    = 0.25f;

        /// <summary>
        /// How far forward an athlete leans while accelerating at
        /// <paramref name="accelMs2"/>, in degrees from upright.
        ///
        /// Lean is a property of acceleration, not of speed: the runner tips
        /// forward far enough that the ground reaction passes through their centre
        /// of mass, which is tan θ = a/g — the same shape as the bend's
        /// tan θ = v²/gr below. Out of the blocks at 9 m/s² that is 42 degrees plus
        /// posture; at maximum velocity, where acceleration is nearly zero, it is
        /// the posture and nothing else. Decelerating does not lean anyone
        /// backwards, so the floor is upright.
        /// </summary>
        public static float ForwardLeanDegrees(float accelMs2)
        {
            float fromAcceleration = accelMs2 <= 0f
                ? 0f
                : Mathf.Atan2(accelMs2, Gravity) * Mathf.Rad2Deg;
            return Mathf.Clamp(UprightPostureDeg + fromAcceleration, 0f, 55f);
        }

        /// <summary>
        /// How far a runner leans into a bend, in degrees from upright.
        ///
        /// On a curve the ground reaction has to supply the centripetal force as
        /// well as carry the body, so the runner tips inward until the resultant
        /// runs through their base of support: tan θ = v² / (g r). At 10 m/s in
        /// lane 2 that is 15°, which is the difference between running a bend and
        /// running straight along a curved line.
        /// </summary>
        public static float BendLeanDegrees(float speedMs, float radius)
        {
            if (radius <= 0f || speedMs <= 0f) return 0f;
            return Mathf.Atan2(speedMs * speedMs, Gravity * radius) * Mathf.Rad2Deg;
        }

        /// <summary>
        /// Lean for an athlete at a point on the track, eased out across the bend
        /// transition so nobody snaps upright the instant they reach the straight.
        /// </summary>
        public static float BendLeanAt(int lane, float s, bool straightEvent, float speedMs,
                                       float maxDegrees = 22f)
        {
            if (straightEvent) return 0f;
            float curvature = Curvature(lane, s, straightEvent);
            if (curvature <= 0f) return 0f;
            float lean = BendLeanDegrees(speedMs, 1f / curvature);
            return Mathf.Clamp(lean, 0f, maxDegrees) * (1f - Straightness(lane, s, straightEvent));
        }

        /// <summary>
        /// Full orientation for an athlete running a lane: facing along the path,
        /// leaning forward by the discipline's drive angle, and banked into the
        /// bend. Positive bank rolls the athlete onto their left — the inside of
        /// every counter-clockwise bend.
        /// </summary>
        public static Quaternion RunningRotation(int lane, float s, bool straightEvent,
                                                 float speedMs, float forwardLeanDeg,
                                                 float strideRollDeg, float maxBankDeg = 22f)
        {
            var forward = Forward(lane, s, straightEvent);
            float bank = BendLeanAt(lane, s, straightEvent, speedMs, maxBankDeg);
            return Quaternion.LookRotation(forward, Vector3.up)
                 * Quaternion.Euler(forwardLeanDeg, 0f, strideRollDeg)
                 * Quaternion.AngleAxis(bank, Vector3.forward);
        }

        // ── Event layouts ────────────────────────────────────────────────────

        /// <summary>Where the flights of hurdles stand in a hurdle race.</summary>
        public struct HurdleLayout
        {
            /// <summary>Race distance in metres.</summary>
            public float Distance;
            /// <summary>Distance from the start line to the first hurdle.</summary>
            public float First;
            /// <summary>Distance between consecutive hurdles.</summary>
            public float Spacing;
            /// <summary>Number of flights.</summary>
            public int Count;
            /// <summary>Barrier height in metres.</summary>
            public float Height;

            /// <summary>Distance from the last hurdle to the finish.</summary>
            public float RunIn => Distance - First - (Count - 1) * Spacing;

            /// <summary>Distance from the start to hurdle <paramref name="index"/> (0-based).</summary>
            public float DistanceToHurdle(int index) => First + index * Spacing;
        }

        /// <summary>
        /// The certified hurdle layouts. Each one is checked by the fact that it
        /// closes its race distance: 13.72 + 9 × 9.14 + 14.02 = 110.00 exactly.
        /// </summary>
        public static readonly HurdleLayout[] HurdleLayouts =
        {
            new HurdleLayout { Distance = 110f, First = 13.72f, Spacing =  9.14f, Count = 10, Height = 1.067f },
            new HurdleLayout { Distance = 100f, First = 13.00f, Spacing =  8.50f, Count = 10, Height = 0.838f },
            new HurdleLayout { Distance = 400f, First = 45.00f, Spacing = 35.00f, Count = 10, Height = 0.914f },
            new HurdleLayout { Distance = 300f, First = 45.00f, Spacing = 35.00f, Count =  8, Height = 0.838f },
        };

        /// <summary>
        /// Distance before the barrier at which a hurdler leaves the ground.
        /// Elite men take off 2.0-2.2 m out of a 1.067 m hurdle and women much
        /// the same out of a 0.838 m one — the distance is set by the speed they
        /// are running at, not by how high the barrier is.
        /// </summary>
        public const float HurdleTakeOff = 2.05f;

        /// <summary>
        /// Distance past the barrier at which the lead foot lands. Barely half
        /// the take-off distance: the athlete rises gradually and snaps down, and
        /// getting back on the ground quickly is what makes the three strides to
        /// the next hurdle possible.
        /// </summary>
        public const float HurdleLanding = 1.15f;

        /// <summary>
        /// How far the centre of mass rises above running height, as a fraction
        /// of the barrier's height — 0.22 m over a 1.067 m hurdle. A hurdler runs
        /// over the barrier rather than jumping it; the whole event is about not
        /// leaving the ground any more than the height forces you to.
        /// </summary>
        public const float HurdleRiseFraction = 0.21f;

        /// <summary>
        /// The arc over a hurdle. <paramref name="metresPastBarrier"/> is signed:
        /// negative on the approach, zero at the barrier, positive after it.
        /// Returns the clearance phase — 0 at take-off, 0.5 crossing the barrier,
        /// 1 at touchdown — or -1 when the athlete is running normally, and puts
        /// the rise of the centre of mass in <paramref name="lift"/>.
        ///
        /// Phase is deliberately 0.5 at the barrier even though take-off and
        /// landing are not equidistant, so the pose that reads it stays keyed to
        /// the crossing. What falls out is that the second half of the flight
        /// covers half the ground of the first, and so happens in half the time:
        /// the snap-down that lets the athlete take three strides to the next one.
        ///
        /// The arc it replaces was symmetric — 2.25 m either side of every
        /// barrier and 0.58 m high — which is not a hurdle stride but a jump, and
        /// left the athlete airborne 2.25 m past a hurdle they should have landed
        /// 1.15 m beyond.
        /// </summary>
        public static float HurdleClearance(float metresPastBarrier, float hurdleHeight,
                                            out float lift)
        {
            lift = 0f;
            float d = metresPastBarrier;
            if (d <= -HurdleTakeOff || d >= HurdleLanding) return -1f;

            float phase = d < 0f
                ? 0.5f * Mathf.InverseLerp(-HurdleTakeOff, 0f, d)
                : 0.5f + 0.5f * Mathf.InverseLerp(0f, HurdleLanding, d);

            lift = Mathf.Sin(phase * Mathf.PI) * HurdleRiseFraction * Mathf.Max(0.5f, hurdleHeight);
            return phase;
        }

        /// <summary>Layout for a named event, or false if it is not a hurdle race.</summary>
        public static bool TryGetHurdleLayout(string eventName, out HurdleLayout layout)
        {
            layout = default(HurdleLayout);
            if (string.IsNullOrEmpty(eventName)) return false;
            float distance =
                eventName.StartsWith("110", System.StringComparison.Ordinal) ? 110f :
                eventName.StartsWith("100", System.StringComparison.Ordinal) ? 100f :
                eventName.StartsWith("400", System.StringComparison.Ordinal) ? 400f :
                eventName.StartsWith("300", System.StringComparison.Ordinal) ? 300f : 0f;
            if (distance <= 0f) return false;
            if (eventName.IndexOf("hurdle", System.StringComparison.OrdinalIgnoreCase) < 0) return false;

            foreach (var candidate in HurdleLayouts)
            {
                if (Mathf.Approximately(candidate.Distance, distance)) { layout = candidate; return true; }
            }
            return false;
        }

        /// <summary>
        /// Length of a relay take-over zone. Since 2018 it is 30 m for the 4×100 m.
        /// </summary>
        public const float RelayZoneLength = 30f;

        /// <summary>Stage distances of a 4×100 m relay.</summary>
        public static readonly float[] Relay4x100Stages = { 100f, 200f, 300f };

        // ── Surface extents ──────────────────────────────────────────────────

        /// <summary>Radius of the outside edge of lane 8 on the bends.</summary>
        public static float OuterEdgeRadius => KerbRadius + LaneCount * LaneWidth;   // 46.26 m

        /// <summary>
        /// Half-width of the infield measured from the track centre — everything
        /// inside the kerb. A standard track encloses a 68 m × 105 m football
        /// pitch plus the two D-shaped ends.
        /// </summary>
        public static float InfieldHalfWidth => KerbRadius;
    }
}
