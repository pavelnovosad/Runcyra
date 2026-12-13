using UnityEngine;

namespace RunCyra.Art
{
    /// <summary>
    /// Runtime procedural texture generation — no texture files required.
    ///
    /// All textures are created as Texture2D and cached in memory.
    /// Use for: tartan grain details, crowd placeholder sprites,
    ///          sponsor board backgrounds, UI gradients, number bibs.
    ///
    /// Textures are generated once (lazy) and reused.
    /// Call ProceduralTextureLibrary.Get* methods from any MonoBehaviour.
    /// </summary>
    public static class ProceduralTextureLibrary
    {
        // ── Cache ─────────────────────────────────────────────────────────────────
        private static Texture2D _tartanNormal;
        private static Texture2D _crowdPlaceholder;
        private static Texture2D _sponsorPlaceholder;
        private static Texture2D _numberBib;
        private static Texture2D _finishLineMask;
        private static Texture2D _laneMarkingsMask;
        private static Texture2D _runwaySurface;
        private static Texture2D _stadiumConcreteNormal;
        private static Texture2D _metalBrushed;
        private static Texture2D _logoPlaceholder;

        // ── Public accessors ──────────────────────────────────────────────────────
        // Unity-aware caching: runtime Texture2Ds are destroyed by editor scene
        // switches; `??=` cannot see that (fake null), handing out dead textures.
        private static Texture2D Cached(ref Texture2D slot, System.Func<Texture2D> make)
        {
            if (slot == null)
            {
                slot = make();
            }
            return slot;
        }

        public static Texture2D TartanNormal        => Cached(ref _tartanNormal, () => MakeTartanNormal(256));
        public static Texture2D CrowdPlaceholder    => Cached(ref _crowdPlaceholder, () => MakeCrowdAtlas(512, 256, 4, 8));
        public static Texture2D SponsorPlaceholder  => Cached(ref _sponsorPlaceholder, () => MakeSponsorPlate(512, 128));
        public static Texture2D NumberBib           => Cached(ref _numberBib, () => MakeNumberBib(128, 160));
        public static Texture2D FinishLineMask      => Cached(ref _finishLineMask, () => MakeFinishLine(512, 64));
        public static Texture2D LaneMarkingsMask    => Cached(ref _laneMarkingsMask, () => MakeLaneMarkings(512, 512));
        public static Texture2D RunwaySurface       => Cached(ref _runwaySurface, () => MakeRunwaySurface(256, 256));
        public static Texture2D StadiumConcreteNormal => Cached(ref _stadiumConcreteNormal, () => MakeConcreteNormal(256));
        public static Texture2D MetalBrushed        => Cached(ref _metalBrushed, () => MakeMetalBrushed(256, 256));
        public static Texture2D LogoPlaceholder     => Cached(ref _logoPlaceholder, () => MakeLogoPlaceholder(256, 128));
        public static Texture2D GrassSurface        => Cached(ref _grassSurface, () => MakeGrassSurface(256, 256));
        public static Texture2D ConcreteSurface     => Cached(ref _concreteSurface, () => MakeConcreteSurface(256, 256));

        private static Texture2D _grassSurface;
        private static Texture2D _concreteSurface;

        /// <summary>Natural pitch grass: two-tone noise with subtle mowing bands.</summary>
        private static Texture2D MakeGrassSurface(int w, int h)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, true);
            var rng = new System.Random(73);
            var dark = new Color(0.10f, 0.34f, 0.12f);
            var light = new Color(0.16f, 0.46f, 0.17f);
            for (int y = 0; y < h; y++)
            {
                // Mowing bands every 32 px, alternating brightness.
                float band = (y / 32) % 2 == 0 ? 0f : 0.55f;
                for (int x = 0; x < w; x++)
                {
                    float n = (float)rng.NextDouble();
                    var c = Color.Lerp(dark, light, Mathf.Clamp01(band * 0.6f + n * 0.55f));
                    tex.SetPixel(x, y, c);
                }
            }
            tex.Apply();
            tex.wrapMode = TextureWrapMode.Repeat;
            return tex;
        }

        /// <summary>Weathered concrete: grey base with patchy tonal variation.</summary>
        private static Texture2D MakeConcreteSurface(int w, int h)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, true);
            var rng = new System.Random(41);
            var baseCol = new Color(0.56f, 0.57f, 0.58f);
            for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                float n = (float)(rng.NextDouble() - 0.5) * 0.10f;
                float patch = Mathf.PerlinNoise(x * 0.035f, y * 0.035f) * 0.12f - 0.06f;
                var v = Mathf.Clamp01(baseCol.r + n + patch);
                tex.SetPixel(x, y, new Color(v, v + 0.005f, v + 0.012f));
            }
            tex.Apply();
            tex.wrapMode = TextureWrapMode.Repeat;
            return tex;
        }

        /// <summary>Creates a gradient texture (for UI backgrounds, HUD elements).</summary>
        public static Texture2D MakeGradient(int w, int h, Color a, Color b, bool vertical = true)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, false);
            for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                float t = vertical ? (float)y / (h - 1) : (float)x / (w - 1);
                tex.SetPixel(x, y, Color.Lerp(a, b, t));
            }
            tex.Apply();
            return tex;
        }

        /// <summary>Creates a single-colour solid texture.</summary>
        public static Texture2D MakeSolid(int size, Color color)
        {
            var tex = new Texture2D(size, size, TextureFormat.RGBA32, false);
            for (int i = 0; i < size * size; i++)
                tex.SetPixel(i % size, i / size, color);
            tex.Apply();
            return tex;
        }

        // ── Generators ────────────────────────────────────────────────────────────

        private static Texture2D MakeTartanNormal(int size)
        {
            var tex = new Texture2D(size, size, TextureFormat.RGBA32, true);
            float scale = 8f;
            for (int y = 0; y < size; y++)
            for (int x = 0; x < size; x++)
            {
                float u = (float)x / size * scale;
                float v = (float)y / size * scale;
                // Two-direction grain (warp and weft)
                float nx = Mathf.Sin(u * 6.28f) * 0.5f + 0.5f;
                float ny = Mathf.Cos(v * 6.28f) * 0.5f + 0.5f;
                float nz = 0.5f + Mathf.Sqrt(Mathf.Max(0, 1f - (nx-0.5f)*(nx-0.5f)*4 - (ny-0.5f)*(ny-0.5f)*4)) * 0.5f;
                tex.SetPixel(x, y, new Color(nx, ny, nz, 1f));
            }
            tex.Apply();
            tex.filterMode = FilterMode.Trilinear;
            return tex;
        }

        private static Texture2D MakeCrowdAtlas(int w, int h, int rows, int cols)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, false);
            int cw = w / cols, ch = h / rows;
            var rng = new System.Random(7);

            Color[] bodyColors = {
                new Color(0.18f,0.23f,0.34f),  new Color(0.24f,0.26f,0.30f),
                new Color(0.78f,0.78f,0.76f),  new Color(0.58f,0.52f,0.44f),
                new Color(0.52f,0.18f,0.20f),  new Color(0.22f,0.36f,0.48f),
                new Color(0.28f,0.32f,0.26f),  new Color(0.36f,0.36f,0.39f),
            };

            for (int row = 0; row < rows; row++)
            for (int col = 0; col < cols; col++)
            {
                Color body  = bodyColors[rng.Next(bodyColors.Length)];
                Color skin  = new Color(
                    Mathf.Lerp(0.55f, 0.95f, (float)rng.NextDouble()),
                    Mathf.Lerp(0.40f, 0.80f, (float)rng.NextDouble()),
                    Mathf.Lerp(0.30f, 0.65f, (float)rng.NextDouble()));

                int x0 = col * cw, y0 = row * ch;
                for (int py = 0; py < ch; py++)
                for (int px = 0; px < cw; px++)
                {
                    float u = (float)px / cw, v = (float)py / ch;
                    Color c = Color.clear;

                    // Head. It used to be an ellipse a full card wide, which read
                    // as a floating disc with a small body under it rather than a
                    // person; a head is about a fifth of a seated figure's width.
                    float headU = (u - 0.5f) / 0.17f;
                    float headV = (v - 0.84f) / 0.13f;
                    if (headU * headU + headV * headV < 1f) c = skin;
                    // Shoulders and torso, narrowing toward the neck.
                    else if (v < 0.72f && v > 0.06f)
                    {
                        float halfWidth = Mathf.Lerp(0.34f, 0.22f, Mathf.InverseLerp(0.06f, 0.72f, v));
                        if (Mathf.Abs(u - 0.5f) < halfWidth) c = body;
                    }

                    tex.SetPixel(x0 + px, y0 + py, c);
                }
            }
            tex.Apply();
            return tex;
        }

        private static Texture2D MakeSponsorPlate(int w, int h)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, false);
            Color bg  = new Color(0.05f, 0.05f, 0.1f);
            Color rim = RunCyraDesignSystem.BroadcastPrimary;

            for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                float u = (float)x / w, v = (float)y / h;
                bool isRim = u < 0.02f || u > 0.98f || v < 0.04f || v > 0.96f;
                // Diagonal gradient brand mark
                float diag = (u + v) * 0.5f;
                Color c = isRim ? rim : Color.Lerp(bg, rim * 0.3f, diag);
                tex.SetPixel(x, y, c);
            }
            tex.Apply();
            return tex;
        }

        private static Texture2D MakeNumberBib(int w, int h)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, false);
            Color bg  = Color.white;
            Color bdr = RunCyraDesignSystem.BroadcastPrimary;

            for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                float u = (float)x / w, v = (float)y / h;
                bool border = u < 0.04f || u > 0.96f || v < 0.03f || v > 0.97f;
                tex.SetPixel(x, y, border ? bdr : bg);
            }
            tex.Apply();
            return tex;
        }

        private static Texture2D MakeFinishLine(int w, int h)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, false);
            for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                // Alternating black/white checkerboard stripes
                int stripeX = x / (w / 16);
                Color c = (stripeX % 2 == 0) ? Color.white : Color.black;
                tex.SetPixel(x, y, c);
            }
            tex.Apply();
            return tex;
        }

        private static Texture2D MakeLaneMarkings(int w, int h)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, false);
            int lanes = 8;
            int laneW = w / lanes;
            for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                int lx = x % laneW;
                bool isLine = lx < 3 || lx > laneW - 4;
                tex.SetPixel(x, y, isLine ? Color.white : Color.clear);
            }
            tex.Apply();
            return tex;
        }

        private static Texture2D MakeRunwaySurface(int w, int h)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, true);
            var rng = new System.Random(12);
            Color baseCol = new Color(0.72f, 0.18f, 0.10f);
            for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                float n = (float)(rng.NextDouble() - 0.5) * 0.08f;
                tex.SetPixel(x, y, new Color(
                    Mathf.Clamp01(baseCol.r + n),
                    Mathf.Clamp01(baseCol.g + n * 0.5f),
                    Mathf.Clamp01(baseCol.b + n * 0.3f)));
            }
            tex.Apply();
            return tex;
        }

        private static Texture2D MakeConcreteNormal(int size)
        {
            var tex = new Texture2D(size, size, TextureFormat.RGBA32, true);
            var rng = new System.Random(21);
            for (int y = 0; y < size; y++)
            for (int x = 0; x < size; x++)
            {
                float nx = 0.5f + (float)(rng.NextDouble() - 0.5) * 0.15f;
                float ny = 0.5f + (float)(rng.NextDouble() - 0.5) * 0.15f;
                tex.SetPixel(x, y, new Color(nx, ny, 1f));
            }
            tex.Apply();
            return tex;
        }

        private static Texture2D MakeMetalBrushed(int w, int h)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, true);
            for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                float stripe = Mathf.Sin(x * 0.8f) * 0.5f + 0.5f;
                float v = Mathf.Lerp(0.72f, 0.88f, stripe);
                tex.SetPixel(x, y, new Color(v, v, v * 0.98f));
            }
            tex.Apply();
            return tex;
        }

        private static Texture2D MakeLogoPlaceholder(int w, int h)
        {
            var tex = new Texture2D(w, h, TextureFormat.RGBA32, false);
            Color bg  = new Color(0.02f, 0.02f, 0.06f);
            Color logo= RunCyraDesignSystem.BroadcastPrimary;
            for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                float u = (float)x/w - 0.5f, v = (float)y/h - 0.5f;
                float circle = Mathf.Sqrt(u*u + v*v*2.5f);
                bool inLogo  = circle < 0.25f;
                tex.SetPixel(x, y, inLogo ? logo : bg);
            }
            tex.Apply();
            return tex;
        }
    }
}
