using UnityEngine;
using UnityEngine.UI;

namespace RunCyra.UI
{
    /// <summary>
    /// Procedural hexagonal stat radar chart rendered via Unity UI Mesh.
    ///
    /// 6 attributes at 60° intervals:
    ///   Speed, Endurance, Reaction, Strength, Technique, Mental
    ///
    /// Renders:
    ///   – Background spider web grid (3 concentric hexagons)
    ///   – Filled attribute polygon (translucent fill)
    ///   – Outline of attribute polygon
    ///   – Dot at each attribute apex
    ///   – Comparison polygon (e.g. rival athlete, previous season)
    ///
    /// Usage:
    ///   radar.SetValues(new float[]{ 0.8f, 0.6f, 0.9f, 0.5f, 0.7f, 0.75f });
    ///   radar.SetComparisonValues(rival.Stats); // optional
    /// </summary>
    [RequireComponent(typeof(CanvasRenderer))]
    public class RadarChartRenderer : Graphic
    {
        [Header("Data")]
        [Range(0,1)] public float speedStat      = 0.8f;
        [Range(0,1)] public float enduranceStat  = 0.6f;
        [Range(0,1)] public float reactionStat   = 0.75f;
        [Range(0,1)] public float strengthStat   = 0.55f;
        [Range(0,1)] public float techniqueStat  = 0.70f;
        [Range(0,1)] public float mentalStat     = 0.65f;

        [Header("Comparison (optional)")]
        public bool   showComparison;
        [Range(0,1)] public float cSpeedStat     = 0.7f;
        [Range(0,1)] public float cEnduranceStat = 0.75f;
        [Range(0,1)] public float cReactionStat  = 0.68f;
        [Range(0,1)] public float cStrengthStat  = 0.80f;
        [Range(0,1)] public float cTechniqueStat = 0.60f;
        [Range(0,1)] public float cMentalStat    = 0.70f;

        [Header("Appearance")]
        public Color  fillColor        = new Color(0.00f, 0.82f, 0.98f, 0.25f);
        public Color  outlineColor     = new Color(0.00f, 0.82f, 0.98f, 1.00f);
        public Color  gridColor        = new Color(1f, 1f, 1f, 0.12f);
        public Color  dotColor         = new Color(0.00f, 0.82f, 0.98f, 1.00f);
        public Color  compFillColor    = new Color(1f, 0.84f, 0f, 0.15f);
        public Color  compOutlineColor = new Color(1f, 0.84f, 0f, 0.8f);
        public float  outlineThickness = 2f;
        public float  dotRadius        = 6f;
        public int    gridRings        = 3;

        // ── Public API ────────────────────────────────────────────────────────────
        public void SetValues(float speed, float endurance, float reaction,
                              float strength, float technique, float mental)
        {
            speedStat     = speed;
            enduranceStat = endurance;
            reactionStat  = reaction;
            strengthStat  = strength;
            techniqueStat = technique;
            mentalStat    = mental;
            SetVerticesDirty();
        }

        public void SetComparisonValues(float speed, float endurance, float reaction,
                                         float strength, float technique, float mental)
        {
            cSpeedStat     = speed;
            cEnduranceStat = endurance;
            cReactionStat  = reaction;
            cStrengthStat  = strength;
            cTechniqueStat = technique;
            cMentalStat    = mental;
            showComparison = true;
            SetVerticesDirty();
        }

        public void HideComparison()
        {
            showComparison = false;
            SetVerticesDirty();
        }

        // ── Rendering ─────────────────────────────────────────────────────────────
        protected override void OnPopulateMesh(VertexHelper vh)
        {
            vh.Clear();
            float radius = rectTransform.rect.width * 0.5f * 0.85f;
            Vector2 centre = Vector2.zero;

            float[] values = {
                speedStat, enduranceStat, reactionStat,
                strengthStat, techniqueStat, mentalStat,
            };
            float[] cValues = {
                cSpeedStat, cEnduranceStat, cReactionStat,
                cStrengthStat, cTechniqueStat, cMentalStat,
            };

            // Grid rings
            for (int ring = 1; ring <= gridRings; ring++)
            {
                float r = radius * ring / gridRings;
                DrawHexOutline(vh, centre, r, gridColor, outlineThickness * 0.5f);
            }

            // Grid spokes
            for (int i = 0; i < 6; i++)
            {
                float angle = (90f + i * 60f) * Mathf.Deg2Rad;
                Vector2 tip = new Vector2(Mathf.Cos(angle), Mathf.Sin(angle)) * radius;
                DrawLine(vh, centre, tip, gridColor, outlineThickness * 0.5f);
            }

            // Comparison fill (behind main)
            if (showComparison)
            {
                DrawPolygonFill(vh, centre, radius, cValues, compFillColor);
                DrawPolygonOutline(vh, centre, radius, cValues, compOutlineColor, outlineThickness);
            }

            // Main fill
            DrawPolygonFill(vh, centre, radius, values, fillColor);

            // Main outline
            DrawPolygonOutline(vh, centre, radius, values, outlineColor, outlineThickness);

            // Dots at each apex
            for (int i = 0; i < 6; i++)
            {
                float angle = (90f + i * 60f) * Mathf.Deg2Rad;
                Vector2 pt  = new Vector2(Mathf.Cos(angle), Mathf.Sin(angle)) * radius * values[i];
                DrawDot(vh, pt, dotRadius, dotColor);
            }
        }

        // ── Draw helpers ──────────────────────────────────────────────────────────
        private Vector2 HexPoint(Vector2 centre, float radius, float[] values, int i)
        {
            float angle = (90f + i * 60f) * Mathf.Deg2Rad;
            return centre + new Vector2(Mathf.Cos(angle), Mathf.Sin(angle)) * radius * values[i];
        }

        private Vector2 RawHexPoint(Vector2 centre, float radius, int i)
        {
            float angle = (90f + i * 60f) * Mathf.Deg2Rad;
            return centre + new Vector2(Mathf.Cos(angle), Mathf.Sin(angle)) * radius;
        }

        private void DrawPolygonFill(VertexHelper vh, Vector2 centre, float radius,
                                      float[] values, Color col)
        {
            int startIdx = vh.currentVertCount;
            AddVert(vh, centre, col);   // centre vertex
            for (int i = 0; i < 6; i++)
                AddVert(vh, HexPoint(centre, radius, values, i), col);
            for (int i = 0; i < 6; i++)
                vh.AddTriangle(startIdx, startIdx + 1 + i, startIdx + 1 + (i + 1) % 6);
        }

        private void DrawPolygonOutline(VertexHelper vh, Vector2 centre, float radius,
                                         float[] values, Color col, float thickness)
        {
            for (int i = 0; i < 6; i++)
            {
                Vector2 a = HexPoint(centre, radius, values, i);
                Vector2 b = HexPoint(centre, radius, values, (i + 1) % 6);
                DrawLine(vh, a, b, col, thickness);
            }
        }

        private void DrawHexOutline(VertexHelper vh, Vector2 centre, float radius, Color col, float thickness)
        {
            for (int i = 0; i < 6; i++)
            {
                Vector2 a = RawHexPoint(centre, radius, i);
                Vector2 b = RawHexPoint(centre, radius, (i + 1) % 6);
                DrawLine(vh, a, b, col, thickness);
            }
        }

        private void DrawLine(VertexHelper vh, Vector2 a, Vector2 b, Color col, float thickness)
        {
            Vector2 dir  = (b - a).normalized;
            Vector2 perp = new Vector2(-dir.y, dir.x) * (thickness * 0.5f);
            int idx = vh.currentVertCount;
            AddVert(vh, a - perp, col);
            AddVert(vh, a + perp, col);
            AddVert(vh, b + perp, col);
            AddVert(vh, b - perp, col);
            vh.AddTriangle(idx, idx+1, idx+2);
            vh.AddTriangle(idx, idx+2, idx+3);
        }

        private void DrawDot(VertexHelper vh, Vector2 centre, float r, Color col)
        {
            int segs   = 8;
            int startI = vh.currentVertCount;
            AddVert(vh, centre, col);
            for (int i = 0; i < segs; i++)
            {
                float a = Mathf.PI * 2 * i / segs;
                AddVert(vh, centre + new Vector2(Mathf.Cos(a), Mathf.Sin(a)) * r, col);
            }
            for (int i = 0; i < segs; i++)
                vh.AddTriangle(startI, startI + 1 + i, startI + 1 + (i + 1) % segs);
        }

        private static void AddVert(VertexHelper vh, Vector2 pos, Color col)
        {
            vh.AddVert(new Vector3(pos.x, pos.y, 0), col, Vector2.zero);
        }

#if UNITY_EDITOR
        protected override void OnValidate()
        {
            base.OnValidate();
            SetVerticesDirty();
        }
#endif
    }
}
