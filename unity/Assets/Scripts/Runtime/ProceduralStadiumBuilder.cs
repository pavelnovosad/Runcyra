using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace RunCyra.Stadium
{
    /// <summary>
    /// Procedurally builds a full athletics stadium from code.
    ///
    /// Architectural references:
    ///   – Hayward Field (SRG Partnership): asymmetric seating bowl (most seats at finish line),
    ///     torch tower (perforated metal flared upward), curved glulam-inspired roof trusses,
    ///     ETFE membrane canopy, 12 650 base / 25 000 expanded.
    ///   – Prince Moulay Abdellah (Populous): parametric triangular facade tiles with LED edges.
    ///   – Diamond League venues: 60 000+ seats, full light towers, giant LED ribbon, 4-tier seating.
    ///
    /// Components generated (all as children of this GameObject):
    ///   SeatingBowl/       ← concave ring extruded along bowl profile
    ///     LowerDeck        ← 0–10 m elevation, 25° rake
    ///     UpperDeck        ← 10–22 m elevation, 35° rake
    ///     FinishSector     ← extra seats behind finish line (Hayward asymmetry)
    ///   Facade             ← parametric outer wall (StadiumFacade shader)
    ///   RoofCanopy         ← curved canopy ring (StadiumGlass shader)
    ///   TorchTower         ← iconic tower at finish-line corner
    ///   FloodlightArray/   ← 4–8 light mast GameObjects with Lights
    ///   LEDRibbon          ← continuous ribbon mesh around bowl (LEDRibbon shader)
    ///   SponsorBoards/     ← flat planes at designated advertising positions
    ///   PressBox           ← rectangular glass box on upper deck
    /// </summary>
    public class ProceduralStadiumBuilder : MonoBehaviour
    {
        [Header("Stadium Tier")]
        public StadiumTierProfile tier = StadiumTierProfile.National;

        [Header("Manual Overrides (0 = use tier default)")]
        public int   seatCount        = 0;
        public float bowlRadiusInner  = 0;
        public float bowlRadiusOuter  = 0;

        [Header("Materials")]
        public Material concreteMat;    // seating bowl / structure
        public Material facadeMat;      // StadiumFacade shader
        public Material roofMat;        // StadiumGlass shader
        public Material ledRibbonMat;   // LEDRibbon shader
        public Material metalMat;       // masts / seats metal
        public Material glassMat;       // press box

        [Header("Lighting")]
        public bool   createLights     = true;
        public float  lightIntensity   = 80000f;   // lux for night games
        public Color  lightColorDay    = new Color(1.00f, 0.98f, 0.92f);
        public Color  lightColorNight  = new Color(0.92f, 0.96f, 1.00f);

        [Header("Build")]
        public bool buildOnAwake = true;

        // ── Tier presets ──────────────────────────────────────────────────────────
        [Serializable]
        public enum StadiumTierProfile
        {
            Local        = 0,   //  8 000 seats  single-tier
            National     = 1,   // 25 000 seats  two-tier
            Continental  = 2,   // 45 000 seats  two-tier + roof
            World        = 3,   // 65 000 seats  three-tier + full roof + torch
            Diamond      = 4,   // 80 000 seats  four-tier + LED mega-ribbon + pyro mounts
        }

        private struct TierData
        {
            public int    seats;
            public float  innerR;   // inner rim radius (from track centre)
            public float  outerR;   // outer facade radius
            public float  height;   // total bowl height
            public int    tiers;
            public bool   hasRoof;
            public bool   hasTorch;
            public int    mastCount;
            public float  ribbonH;  // LED ribbon height (m)
        }

        private static readonly TierData[] TierTable = new TierData[]
        {
            new TierData{ seats=8_000,  innerR=52, outerR=80,  height=14, tiers=1, hasRoof=false, hasTorch=false, mastCount=4, ribbonH=1.5f },
            new TierData{ seats=25_000, innerR=55, outerR=90,  height=22, tiers=2, hasRoof=false, hasTorch=true,  mastCount=4, ribbonH=2.0f },
            new TierData{ seats=45_000, innerR=58, outerR=100, height=30, tiers=2, hasRoof=true,  hasTorch=true,  mastCount=6, ribbonH=2.5f },
            new TierData{ seats=65_000, innerR=60, outerR=115, height=40, tiers=3, hasRoof=true,  hasTorch=true,  mastCount=8, ribbonH=3.0f },
            new TierData{ seats=80_000, innerR=62, outerR=130, height=50, tiers=4, hasRoof=true,  hasTorch=true,  mastCount=8, ribbonH=4.0f },
        };

        void Awake() { if (buildOnAwake) Build(); }

        // ── Public API ────────────────────────────────────────────────────────────
        public void Build()
        {
            // Clear previous build
            for (int i = transform.childCount - 1; i >= 0; i--)
                Destroy(transform.GetChild(i).gameObject);

            // Auto-assign photorealistic materials if Inspector slots are empty
            if (concreteMat   == null) concreteMat   = RealisticMaterialLibrary.StadiumConcrete();
            if (glassMat      == null) glassMat       = RealisticMaterialLibrary.ETFEGlass();
            if (metalMat      == null) metalMat       = RealisticMaterialLibrary.HotRolledSteel();
            if (ledRibbonMat  == null)
            {
                var ledSh = Shader.Find("RunCyra/LEDRibbon");
                if (ledSh != null)
                {
                    ledRibbonMat = new Material(ledSh) { name = "RunCyra_LEDRibbon" };
                    ledRibbonMat.SetColor("_ContentColor", new Color(0.06f, 0.78f, 0.98f, 1f)); // RunCyra cyan
                    ledRibbonMat.SetColor("_BgColor",      new Color(0.01f, 0.02f, 0.06f, 1f)); // near-black
                    ledRibbonMat.SetFloat("_Brightness",   3.5f);
                    ledRibbonMat.SetFloat("_ScrollSpeed",  0.035f);
                }
            }

            int idx = Mathf.Clamp((int)tier, 0, TierTable.Length - 1);
            TierData td = TierTable[idx];
            if (seatCount       > 0) td.seats   = seatCount;
            if (bowlRadiusInner > 0) td.innerR   = bowlRadiusInner;
            if (bowlRadiusOuter > 0) td.outerR   = bowlRadiusOuter;

            BuildSeatingBowl(td);
            BuildFacade(td);
            if (td.hasRoof)   BuildRoofCanopy(td);
            if (td.hasTorch)  BuildTorchTower(td);
            BuildFloodlightMasts(td);
            BuildLEDRibbon(td);
            BuildSponsorBoards(td);
            BuildPressBox(td);
            BuildOlympicTrack(td);
        }

        private void BuildOlympicTrack(TierData td)
        {
            var trackRoot = new GameObject("OlympicTartanTrack");
            trackRoot.transform.SetParent(transform, false);

            var go = new GameObject("TartanTrackSurface");
            go.transform.SetParent(trackRoot.transform, false);
            var mf = go.AddComponent<MeshFilter>();
            var mr = go.AddComponent<MeshRenderer>();

            var trackMat = RealisticMaterialLibrary.TartanTrack();
            var trackTex = Resources.Load<Texture2D>("Textures/Tartan_Track_Mondo_Red_Tex");
            if (trackTex != null && trackMat != null)
            {
                trackMat.mainTexture = trackTex;
                trackMat.SetTexture("_BaseMap", trackTex);
            }
            mr.sharedMaterial = trackMat;

            // Generate regulation 400m Oval Mesh (2 straights 84.39m, 2 semicircles R=36.5m to 46.26m)
            var verts = new List<Vector3>();
            var tris = new List<int>();
            var uvs = new List<Vector2>();

            float rInner = 36.50f;
            float rOuter = 36.50f + TotalTrackWidth();
            float halfStraight = 42.20f;
            int curveSegments = 32;

            void AddQuad(Vector3 p0, Vector3 p1, Vector3 p2, Vector3 p3, float u0, float u1)
            {
                int baseIdx = verts.Count;
                verts.Add(p0); verts.Add(p1); verts.Add(p2); verts.Add(p3);
                uvs.Add(new Vector2(u0, 0f)); uvs.Add(new Vector2(u1, 0f));
                uvs.Add(new Vector2(u1, 1f)); uvs.Add(new Vector2(u0, 1f));
                tris.Add(baseIdx); tris.Add(baseIdx + 1); tris.Add(baseIdx + 2);
                tris.Add(baseIdx); tris.Add(baseIdx + 2); tris.Add(baseIdx + 3);
            }

            // East Straightaway
            AddQuad(new Vector3(rInner, 0.05f, -halfStraight), new Vector3(rOuter, 0.05f, -halfStraight),
                    new Vector3(rOuter, 0.05f, halfStraight), new Vector3(rInner, 0.05f, halfStraight), 0f, 1f);

            // West Straightaway
            AddQuad(new Vector3(-rOuter, 0.05f, halfStraight), new Vector3(-rInner, 0.05f, halfStraight),
                    new Vector3(-rInner, 0.05f, -halfStraight), new Vector3(-rOuter, 0.05f, -halfStraight), 0f, 1f);

            // North Curve (Semicircle)
            for (int i = 0; i < curveSegments; i++)
            {
                float a0 = (float)i / curveSegments * Mathf.PI;
                float a1 = (float)(i + 1) / curveSegments * Mathf.PI;
                Vector3 p0 = new Vector3(Mathf.Cos(a0) * rInner, 0.05f, halfStraight + Mathf.Sin(a0) * rInner);
                Vector3 p1 = new Vector3(Mathf.Cos(a0) * rOuter, 0.05f, halfStraight + Mathf.Sin(a0) * rOuter);
                Vector3 p2 = new Vector3(Mathf.Cos(a1) * rOuter, 0.05f, halfStraight + Mathf.Sin(a1) * rOuter);
                Vector3 p3 = new Vector3(Mathf.Cos(a1) * rInner, 0.05f, halfStraight + Mathf.Sin(a1) * rInner);
                AddQuad(p0, p1, p2, p3, 0f, 1f);
            }

            // South Curve (Semicircle)
            for (int i = 0; i < curveSegments; i++)
            {
                float a0 = Mathf.PI + (float)i / curveSegments * Mathf.PI;
                float a1 = Mathf.PI + (float)(i + 1) / curveSegments * Mathf.PI;
                Vector3 p0 = new Vector3(Mathf.Cos(a0) * rInner, 0.05f, -halfStraight + Mathf.Sin(a0) * rInner);
                Vector3 p1 = new Vector3(Mathf.Cos(a0) * rOuter, 0.05f, -halfStraight + Mathf.Sin(a0) * rOuter);
                Vector3 p2 = new Vector3(Mathf.Cos(a1) * rOuter, 0.05f, -halfStraight + Mathf.Sin(a1) * rOuter);
                Vector3 p3 = new Vector3(Mathf.Cos(a1) * rInner, 0.05f, -halfStraight + Mathf.Sin(a1) * rInner);
                AddQuad(p0, p1, p2, p3, 0f, 1f);
            }

            var mesh = new Mesh { name = "OlympicTrackMesh" };
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateNormals();
            mesh.RecalculateBounds();
            mf.sharedMesh = mesh;
        }

        // ── Seating Bowl ──────────────────────────────────────────────────────────
        private void BuildSeatingBowl(TierData td)
        {
            var bowlRoot = new GameObject("SeatingBowl");
            bowlRoot.transform.SetParent(transform, false);

            float tierH = td.height / td.tiers;
            for (int t = 0; t < td.tiers; t++)
            {
                float yBot  = t * tierH;
                float yTop  = yBot + tierH;
                float rake  = 25f + t * 8f;                    // steeper higher up
                float rInner = td.innerR + t * 4f;
                float rOuter = Mathf.Lerp(td.innerR, td.outerR, (t + 1f) / td.tiers);

                var deck = BuildBowlTier($"Deck{t}", rInner, rOuter, yBot, yTop, rake, 80, concreteMat);
                deck.transform.SetParent(bowlRoot.transform, false);
            }

            // Hayward-style finish-line sector: extra seats behind finish (one end)
            if (td.tiers >= 2)
            {
                var finish = BuildFinishSector(td);
                finish.transform.SetParent(bowlRoot.transform, false);
            }
        }

        private GameObject BuildBowlTier(string name, float rIn, float rOut,
                                          float yBot, float yTop, float rakeDeg,
                                          int segments, Material mat)
        {
            var go   = new GameObject(name);
            var mf   = go.AddComponent<MeshFilter>();
            var mr   = go.AddComponent<MeshRenderer>();
            if (mat) mr.sharedMaterial = mat;

            var verts = new List<Vector3>();
            var tris  = new List<int>();
            var uvs   = new List<Vector2>();

            // Bowl profile: slanted inner face (seating rake angle)
            float rakeRad = rakeDeg * Mathf.Deg2Rad;
            float depth   = (rOut - rIn);
            float dY      = depth * Mathf.Tan(rakeRad);    // height rise toward outer

            for (int s = 0; s <= segments; s++)
            {
                float a  = Mathf.PI * 2 * s / segments;
                float cx = Mathf.Cos(a), cz = Mathf.Sin(a);
                float u  = (float)s / segments;

                // Inner bottom
                verts.Add(new Vector3(cx * rIn, yBot, cz * rIn));
                uvs.Add(new Vector2(0, u));
                // Outer top (raked)
                verts.Add(new Vector3(cx * rOut, yBot + dY, cz * rOut));
                uvs.Add(new Vector2(1, u));
            }

            int cols = 2;
            for (int s = 0; s < segments; s++)
            {
                int b = s * cols;
                tris.AddRange(new[]{ b, b+cols, b+1 });
                tris.AddRange(new[]{ b+1, b+cols, b+cols+1 });
            }

            var mesh = new Mesh { name = name, indexFormat = IndexFormat.UInt32 };
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateBounds();
            mesh.RecalculateNormals();
            mf.mesh = mesh;
            return go;
        }

        private GameObject BuildFinishSector(TierData td)
        {
            var go  = new GameObject("FinishSector");
            var mf  = go.AddComponent<MeshFilter>();
            var mr  = go.AddComponent<MeshRenderer>();
            if (concreteMat) mr.sharedMaterial = concreteMat;

            // A trapezoidal wedge of extra seating at the finish line end (+X axis)
            float w = 30f, d = 15f, h = 12f;
            float x = td.innerR + 2f;
            var verts = new Vector3[]
            {
                new Vector3(x,    0,  -w/2), new Vector3(x,    0,   w/2),
                new Vector3(x+d,  h,  -w/3), new Vector3(x+d,  h,   w/3),
                new Vector3(x+d*2, h*2, -w/4), new Vector3(x+d*2, h*2, w/4),
            };
            var tris = new int[] { 0,2,1, 1,2,3, 2,4,3, 3,4,5 };
            var uvs  = new Vector2[] { new(0,0),new(1,0),new(0,0.5f),new(1,0.5f),new(0,1),new(1,1) };
            var mesh = new Mesh { name = "FinishSector" };
            mesh.vertices  = verts;
            mesh.triangles = tris;
            mesh.uv        = uvs;
            mesh.RecalculateNormals();
            mf.mesh = mesh;
            return go;
        }

        // ── Facade ────────────────────────────────────────────────────────────────
        private void BuildFacade(TierData td)
        {
            var go = new GameObject("Facade");
            go.transform.SetParent(transform, false);
            var mf = go.AddComponent<MeshFilter>();
            var mr = go.AddComponent<MeshRenderer>();
            if (facadeMat) mr.sharedMaterial = facadeMat;

            int segs = 96;
            float r = td.outerR, h = td.height;
            var verts = new List<Vector3>();
            var tris  = new List<int>();
            var uvs   = new List<Vector2>();

            // Cylinder shell (outer facade wall)
            for (int s = 0; s <= segs; s++)
            {
                float a = Mathf.PI * 2 * s / segs;
                float x = Mathf.Cos(a) * r, z = Mathf.Sin(a) * r;
                float u = (float)s / segs;
                verts.Add(new Vector3(x, 0, z));  uvs.Add(new Vector2(u, 0));
                verts.Add(new Vector3(x, h, z));  uvs.Add(new Vector2(u, 1));
            }
            for (int s = 0; s < segs; s++)
            {
                int b = s * 2;
                tris.AddRange(new[]{ b, b+2, b+1, b+1, b+2, b+3 });
            }

            var mesh = new Mesh { name = "Facade", indexFormat = IndexFormat.UInt32 };
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateBounds();
            mesh.RecalculateNormals();
            mf.mesh = mesh;
        }

        // ── Roof Canopy (Hayward-style curved ring / ETFE panels) ─────────────────
        private void BuildRoofCanopy(TierData td)
        {
            var go = new GameObject("RoofCanopy");
            go.transform.SetParent(transform, false);
            var mf = go.AddComponent<MeshFilter>();
            var mr = go.AddComponent<MeshRenderer>();
            if (roofMat) mr.sharedMaterial = roofMat;

            int segs  = 80;
            float rIn = td.outerR - 18f;
            float rOut= td.outerR + 4f;
            float yBot= td.height - 6f;
            float yTop= td.height + 2f;
            float sagAmp = 3f;   // downward sag at midspan (catenary)

            var verts = new List<Vector3>();
            var tris  = new List<int>();
            var uvs   = new List<Vector2>();

            for (int s = 0; s <= segs; s++)
            {
                float a  = Mathf.PI * 2 * s / segs;
                float cx = Mathf.Cos(a), cz = Mathf.Sin(a);
                float u  = (float)s / segs;
                // Sag: catenary-like drop toward inner edge
                float sagFactor = Mathf.Sin(a * 2) * sagAmp;

                verts.Add(new Vector3(cx * rIn, yBot - sagFactor, cz * rIn));
                uvs.Add(new Vector2(0, u));
                verts.Add(new Vector3(cx * rOut, yTop, cz * rOut));
                uvs.Add(new Vector2(1, u));
            }
            for (int s = 0; s < segs; s++)
            {
                int b = s * 2;
                tris.AddRange(new[]{ b,b+1,b+2, b+1,b+3,b+2 });
                // Double-sided
                tris.AddRange(new[]{ b+2,b+1,b, b+2,b+3,b+1 });
            }

            var mesh = new Mesh { name = "RoofCanopy", indexFormat = IndexFormat.UInt32 };
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateBounds();
            mesh.RecalculateNormals();
            mf.mesh = mesh;
        }

        // ── Torch Tower (Hayward-inspired) ────────────────────────────────────────
        private void BuildTorchTower(TierData td)
        {
            var go = new GameObject("TorchTower");
            go.transform.SetParent(transform, false);
            // Position at finish-line corner
            go.transform.localPosition = new Vector3(td.outerR - 10f, 0, 0);

            // Base
            var baseCyl = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            baseCyl.name = "TowerBase";
            baseCyl.transform.SetParent(go.transform, false);
            baseCyl.transform.localPosition = new Vector3(0, 8f, 0);
            baseCyl.transform.localScale    = new Vector3(6f, 8f, 6f);
            if (concreteMat) baseCyl.GetComponent<MeshRenderer>().sharedMaterial = concreteMat;

            // Upper shaft (flared — scale X/Z increases with height)
            // Represented as stacked quads
            var shaft = new GameObject("TowerShaft");
            shaft.transform.SetParent(go.transform, false);
            var mf = shaft.AddComponent<MeshFilter>();
            var mr = shaft.AddComponent<MeshRenderer>();
            if (facadeMat) mr.sharedMaterial = facadeMat;

            int segs  = 24;
            float yBase = 16f, yTop = td.height * 1.4f;
            float rBase = 3f, rTop = 6f;   // flares outward = torch shape
            var verts = new List<Vector3>();
            var tris  = new List<int>();
            var uvs   = new List<Vector2>();

            int steps = 10;
            for (int i = 0; i <= steps; i++)
            {
                float t = (float)i / steps;
                float y = Mathf.Lerp(yBase, yTop, t);
                // Torch flare: radius grows faster near top (torch silhouette)
                float r = Mathf.Lerp(rBase, rTop, t * t);
                float v = t;
                for (int s = 0; s <= segs; s++)
                {
                    float a = Mathf.PI * 2 * s / segs;
                    verts.Add(new Vector3(Mathf.Cos(a)*r, y, Mathf.Sin(a)*r));
                    uvs.Add(new Vector2((float)s/segs, v));
                }
            }
            int rowV = segs + 1;
            for (int i = 0; i < steps; i++)
            for (int s = 0; s < segs; s++)
            {
                int b = i * rowV + s;
                tris.AddRange(new[]{ b, b+rowV, b+1, b+1, b+rowV, b+rowV+1 });
            }

            var mesh = new Mesh { name = "TorchShaft", indexFormat = IndexFormat.UInt32 };
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateBounds();
            mesh.RecalculateNormals();
            mf.mesh = mesh;

            // Flame light at top
            if (createLights)
            {
                var flameLightGO = new GameObject("TorchFlame");
                flameLightGO.transform.SetParent(go.transform, false);
                flameLightGO.transform.localPosition = new Vector3(0, yTop + 2f, 0);
                var fl = flameLightGO.AddComponent<Light>();
                fl.type      = LightType.Point;
                fl.color     = new Color(1f, 0.55f, 0.1f);
                fl.intensity = 3000f;
                fl.range     = 40f;
            }
        }

        // ── Floodlight Masts ──────────────────────────────────────────────────────
        private void BuildFloodlightMasts(TierData td)
        {
            var root = new GameObject("FloodlightArray");
            root.transform.SetParent(transform, false);

            int n = td.mastCount;
            for (int i = 0; i < n; i++)
            {
                float a  = Mathf.PI * 2 * i / n;
                float r  = td.outerR + 8f;
                float x  = Mathf.Cos(a) * r;
                float z  = Mathf.Sin(a) * r;
                float h  = td.height + 20f;

                var mast = new GameObject($"Mast_{i:00}");
                mast.transform.SetParent(root.transform, false);
                mast.transform.localPosition = new Vector3(x, 0, z);

                // Pole
                var pole = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                pole.name = "Pole";
                pole.transform.SetParent(mast.transform, false);
                pole.transform.localPosition = new Vector3(0, h * 0.5f, 0);
                pole.transform.localScale    = new Vector3(0.8f, h * 0.5f, 0.8f);
                if (metalMat) pole.GetComponent<MeshRenderer>().sharedMaterial = metalMat;

                if (!createLights) continue;

                // Flood head: 3 lights per mast angled toward track
                var head = new GameObject("LightHead");
                head.transform.SetParent(mast.transform, false);
                head.transform.localPosition = new Vector3(0, h, 0);

                for (int li = 0; li < 3; li++)
                {
                    float la    = a + Mathf.PI + (li - 1) * 0.25f;
                    float tiltX = 35f + li * 8f;
                    var lightGO = new GameObject($"Light_{li}");
                    lightGO.transform.SetParent(head.transform, false);
                    lightGO.transform.localEulerAngles = new Vector3(tiltX, la * Mathf.Rad2Deg, 0);

                    var l = lightGO.AddComponent<Light>();
                    l.type       = LightType.Spot;
                    l.color      = lightColorNight;
                    l.intensity  = lightIntensity / n / 3;
                    l.spotAngle  = 45f;
                    l.innerSpotAngle = 25f;
                    l.range      = h * 2.5f;
                    l.shadows    = LightShadows.None; // performance
                }
            }
        }

        // ── LED Ribbon ────────────────────────────────────────────────────────────
        private void BuildLEDRibbon(TierData td)
        {
            var go = new GameObject("LEDRibbon");
            go.transform.SetParent(transform, false);
            var mf = go.AddComponent<MeshFilter>();
            var mr = go.AddComponent<MeshRenderer>();
            if (ledRibbonMat) mr.sharedMaterial = ledRibbonMat;

            int segs  = 128;
            float r   = td.innerR + 1f;
            float y   = 2.0f;               // just above pitch level
            float h   = td.ribbonH;

            var verts = new List<Vector3>();
            var tris  = new List<int>();
            var uvs   = new List<Vector2>();

            for (int s = 0; s <= segs; s++)
            {
                float a = Mathf.PI * 2 * s / segs;
                float x = Mathf.Cos(a) * r, z = Mathf.Sin(a) * r;
                float u = (float)s / segs;
                verts.Add(new Vector3(x, y, z));        uvs.Add(new Vector2(u, 0));
                verts.Add(new Vector3(x, y + h, z));    uvs.Add(new Vector2(u, 1));
            }
            for (int s = 0; s < segs; s++)
            {
                int b = s * 2;
                tris.AddRange(new[]{ b, b+1, b+2, b+1, b+3, b+2 });
            }

            var mesh = new Mesh { name = "LEDRibbon", indexFormat = IndexFormat.UInt32 };
            mesh.SetVertices(verts);
            mesh.SetUVs(0, uvs);
            mesh.SetTriangles(tris, 0);
            mesh.RecalculateBounds();
            mesh.RecalculateNormals();
            mf.mesh = mesh;
        }

        // ── Sponsor Boards ────────────────────────────────────────────────────────
        private void BuildSponsorBoards(TierData td)
        {
            var root = new GameObject("SponsorBoards");
            root.transform.SetParent(transform, false);

            int count = Mathf.Clamp((int)tier * 2 + 4, 4, 12);
            for (int i = 0; i < count; i++)
            {
                float a = Mathf.PI * 2 * i / count;
                float r = td.innerR + TotalTrackWidth() + 2f;
                var board = GameObject.CreatePrimitive(PrimitiveType.Quad);
                board.name = $"SponsorBoard_{i:00}";
                board.transform.SetParent(root.transform, false);
                board.transform.localPosition = new Vector3(Mathf.Cos(a)*r, 1.2f, Mathf.Sin(a)*r);
                board.transform.localRotation = Quaternion.LookRotation(
                    new Vector3(Mathf.Cos(a), 0, Mathf.Sin(a)));
                board.transform.localScale    = new Vector3(8f, 2.4f, 1f);
            }
        }

        // ── Press Box ─────────────────────────────────────────────────────────────
        private void BuildPressBox(TierData td)
        {
            var go   = new GameObject("PressBox");
            go.transform.SetParent(transform, false);
            go.transform.localPosition = new Vector3(-td.outerR + 8f, td.height * 0.75f, 0);

            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.transform.SetParent(go.transform, false);
            cube.transform.localScale = new Vector3(28f, 5f, 8f);
            if (glassMat) cube.GetComponent<MeshRenderer>().sharedMaterial = glassMat;
        }

        private float TotalTrackWidth() => 8 * 1.22f;  // default 8 lanes

#if UNITY_EDITOR
        void OnDrawGizmos()
        {
            if (TierTable == null) return;
            int idx = Mathf.Clamp((int)tier, 0, TierTable.Length - 1);
            var td  = TierTable[idx];
            Gizmos.color = new Color(0.2f, 0.5f, 1f, 0.4f);
            Gizmos.DrawWireSphere(transform.position, td.innerR);
            Gizmos.DrawWireSphere(transform.position, td.outerR);
        }
#endif
    }
}
