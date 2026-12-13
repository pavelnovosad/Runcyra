using UnityEngine;

namespace RunCyra.Track
{
    /// <summary>
    /// The dimensions of the seating bowl, in real metres, shared by everything
    /// that needs to know where a seat is: the terrace geometry, the crowd
    /// simulator that fills it, and the camera work that frames it.
    ///
    /// One spec rather than three sets of magic numbers is the point. The crowd
    /// used to be laid out on a circle from its own radii while the terraces —
    /// where there were any — used different ones, so the spectators were never
    /// actually sitting on the steps.
    ///
    /// Proportions follow ordinary stadium practice: a 0.80 m tread and 0.45 m
    /// riser give a 29° rake, which is the shallowest angle that still lets a row
    /// see over the one in front.
    /// </summary>
    public sealed class StadiumBowlSpec
    {
        /// <summary>
        /// Offset of the first seat row from the track's spine. Lane 8's outer edge
        /// is at 46.26 m; 52 m leaves the 2 m apron plus a photographers' moat.
        /// </summary>
        public float FirstRowRadius = 52f;
        /// <summary>Height of the first row above the running surface.</summary>
        public float FirstRowHeight = 1.60f;

        public int   LowerRows  = 24;
        public float Tread      = 0.80f;
        public float Riser      = 0.45f;

        /// <summary>Flat concourse between the decks.</summary>
        public float ConcourseDepth = 3.5f;
        /// <summary>How far the upper deck is lifted above the lower deck's back.</summary>
        public float UpperSetback   = 5.5f;

        public bool  HasUpperTier = true;
        public int   UpperRows    = 20;
        public float UpperTread   = 0.85f;
        public float UpperRiser   = 0.52f;

        public bool  HasRoof      = true;
        /// <summary>How far the canopy reaches back in over the seats.</summary>
        public float RoofOverhang = 14f;
        public float RoofClearance = 5.5f;

        public int TotalRows => LowerRows + (HasUpperTier ? UpperRows : 0);

        /// <summary>Offset from the spine of the tread of row <paramref name="row"/>.</summary>
        public float RowRadius(int row)
        {
            if (row < LowerRows) return FirstRowRadius + row * Tread;
            int upper = row - LowerRows;
            return FirstRowRadius + LowerRows * Tread + ConcourseDepth + upper * UpperTread;
        }

        /// <summary>Height above the track of the tread of row <paramref name="row"/>.</summary>
        public float RowHeight(int row)
        {
            if (row < LowerRows) return FirstRowHeight + row * Riser;
            int upper = row - LowerRows;
            return FirstRowHeight + LowerRows * Riser + UpperSetback + upper * UpperRiser;
        }

        public float BackRadius => RowRadius(Mathf.Max(0, TotalRows - 1)) + Tread;
        public float TopHeight  => RowHeight(Mathf.Max(0, TotalRows - 1)) + Riser;

        /// <summary>
        /// Seats a bowl of this size can hold, at the 0.50 m seat width stadiums
        /// are laid out to. This is a consequence of the geometry, not a target:
        /// the crowd simulator asks for it rather than inventing a capacity.
        /// </summary>
        public int SeatCapacity(float seatWidth = 0.50f)
        {
            int total = 0;
            for (int row = 0; row < TotalRows; row++)
            {
                float circumference = TrackGeometry.OffsetLoopLength(RowRadius(row));
                // Roughly one aisle every 20 seats eats into the row.
                total += Mathf.RoundToInt(circumference / seatWidth * 0.92f);
            }
            return total;
        }

        /// <summary>
        /// The bowl a venue of this tier gets. Bigger meetings add rows, a second
        /// deck and a roof — they do not move the front row, which is fixed by the
        /// track it wraps.
        /// </summary>
        public static StadiumBowlSpec ForTier(int stadiumTier)
        {
            int tier = Mathf.Clamp(stadiumTier, 0, 5);
            return new StadiumBowlSpec
            {
                LowerRows    = Mathf.RoundToInt(Mathf.Lerp(14f, 28f, tier / 5f)),
                HasUpperTier = tier >= 1,
                UpperRows    = Mathf.RoundToInt(Mathf.Lerp(10f, 26f, Mathf.InverseLerp(1f, 5f, tier))),
                HasRoof      = tier >= 1,
            };
        }
    }
}
