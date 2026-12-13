using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Procedural PBR maps for the Dark Angel skin.
    ///
    /// Flat materials are the single loudest "this is a 3D model" tell: a plate with
    /// one metallic value and one smoothness value reads as plastic no matter how good
    /// the geometry is. Real armour has brushed streaks, micro-scratches that break the
    /// specular into bands, dust settled into the crevices and edges rubbed back to
    /// bare metal. All of that lives in these maps.
    ///
    /// Everything is generated once and cached — a few hundred kilobytes total, no
    /// texture assets, and it survives whatever body the athlete is wearing.
    ///
    /// URP channel packing: <c>_MetallicGlossMap</c> takes metallic in R and smoothness
    /// in A, <c>_OcclusionMap</c> takes occlusion in G, so one texture feeds both.
    /// Normal maps are written as (x, y, z, 1): the DXT5nm unpack path multiplies R by
    /// A, and A = 1 makes that a no-op, so the same bytes read correctly either way.
    /// </summary>
    public static class DarkAngelTextureLab
    {
        private static Texture2D _plateAlbedo, _plateNormal, _plateMaos;
        private static Texture2D _suitNormal, _suitMaos;
        private static Texture2D _scaleAlbedo, _scaleNormal, _scaleMaos;
        private static Texture2D _membraneAlbedo, _membraneNormal, _membraneEmission;
        private static Texture2D _clothAlbedo, _clothNormal, _clothMaos;

        private const int PlateSize = 512;

        // ── armour ───────────────────────────────────────────────────────────────

        public static Texture2D PlateAlbedo
        {
            get
            {
                if (_plateAlbedo != null) return _plateAlbedo;
                _plateAlbedo = New(PlateSize, "DA_PlateAlbedo", TextureWrapMode.Repeat);
                var basis = DarkAngelSkinProfile.Obsidian;
                for (int y = 0; y < PlateSize; y++)
                {
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)PlateSize, v = y / (float)PlateSize;
                        float mottle = Fbm(u * 5f, v * 5f, 4, 11.3f);
                        float grime = Mathf.Pow(Fbm(u * 2.5f, v * 2.5f, 3, 57.1f), 2.6f);
                        float wear = EdgeWear(u, v);

                        // Base coat, dusted with grime and rubbed back to bare metal
                        // along the wear streaks. Metal albedo carries the tint, so it
                        // sits higher than a dielectric black would.
                        Color c = basis * 2.6f * (0.80f + mottle * 0.45f);
                        c = Color.Lerp(c, new Color(0.048f, 0.044f, 0.058f), grime * 0.40f);
                        c = Color.Lerp(c, new Color(0.230f, 0.220f, 0.270f), wear * 0.55f);
                        _plateAlbedo.SetPixel(x, y, new Color(c.r, c.g, c.b, 1f));
                    }
                }
                _plateAlbedo.Apply(true, false);
                return _plateAlbedo;
            }
        }

        public static Texture2D PlateNormal
        {
            get
            {
                if (_plateNormal != null) return _plateNormal;
                _plateNormal = NormalFromHeight(PlateSize, "DA_PlateNormal", 0.85f, (u, v) =>
                {
                    // Frequencies matter more than amplitude here: crank them and the
                    // plate turns to sandpaper under mip-mapping. Keep the brushing
                    // readable, the grain barely there, and let the panel grooves and
                    // a few deep scratches carry the detail.
                    float brush = Fbm(u * 46f, v * 3.5f, 2, 3.7f) * 0.30f;
                    float grain = Fbm(u * 18f, v * 18f, 3, 21.9f) * 0.14f;
                    float scratch = Scratches(u, v, 5f, 0.982f) * 0.75f;
                    float panel = Panels(u, v, 3f) * 0.85f;
                    return brush + grain - scratch - panel;
                });
                return _plateNormal;
            }
        }

        public static Texture2D PlateMaos
        {
            get
            {
                if (_plateMaos != null) return _plateMaos;
                _plateMaos = New(PlateSize, "DA_PlateMaos", TextureWrapMode.Repeat);
                for (int y = 0; y < PlateSize; y++)
                {
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)PlateSize, v = y / (float)PlateSize;
                        float grime = Mathf.Pow(Fbm(u * 2.5f, v * 2.5f, 3, 57.1f), 2.6f);
                        float scratch = Scratches(u, v, 5f, 0.982f);
                        float brush = Fbm(u * 46f, v * 3.5f, 2, 3.7f);
                        float panel = Panels(u, v, 3f);

                        // Grime kills both metallic and gloss; scratches only gloss.
                        // The gloss floor stays high so the plate keeps a lacquered
                        // sheen and reads as armour rather than cast iron.
                        float metallic = Mathf.Clamp01(0.92f - grime * 0.30f - scratch * 0.18f);
                        float smooth = Mathf.Clamp01(0.90f - grime * 0.26f - scratch * 0.30f
                                                   + (brush - 0.5f) * 0.14f);
                        float ao = Mathf.Clamp01(1f - panel * 0.45f - grime * 0.18f);
                        _plateMaos.SetPixel(x, y, new Color(metallic, ao, 0f, smooth));
                    }
                }
                _plateMaos.Apply(true, false);
                return _plateMaos;
            }
        }

        // ── under-suit ───────────────────────────────────────────────────────────

        public static Texture2D SuitNormal
        {
            get
            {
                if (_suitNormal != null) return _suitNormal;
                _suitNormal = NormalFromHeight(PlateSize, "DA_SuitNormal", 1.5f, (u, v) =>
                {
                    // A tight technical weave plus the wrinkles that gather on fabric.
                    float weave = (Mathf.Sin(u * 150f) * Mathf.Sin(v * 150f)) * 0.5f + 0.5f;
                    float wrinkle = Fbm(u * 9f, v * 9f, 4, 71.7f);
                    return weave * 0.35f + wrinkle * 0.65f;
                });
                return _suitNormal;
            }
        }

        public static Texture2D SuitMaos
        {
            get
            {
                if (_suitMaos != null) return _suitMaos;
                _suitMaos = New(PlateSize, "DA_SuitMaos", TextureWrapMode.Repeat);
                for (int y = 0; y < PlateSize; y++)
                {
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)PlateSize, v = y / (float)PlateSize;
                        float wrinkle = Fbm(u * 9f, v * 9f, 4, 71.7f);
                        float sheen = Fbm(u * 30f, v * 30f, 2, 5.5f);
                        float smooth = Mathf.Clamp01(0.20f + sheen * 0.22f + wrinkle * 0.10f);
                        float ao = Mathf.Clamp01(0.82f + wrinkle * 0.18f);
                        _suitMaos.SetPixel(x, y, new Color(0.02f, ao, 0f, smooth));
                    }
                }
                _suitMaos.Apply(true, false);
                return _suitMaos;
            }
        }

        // ── ground ───────────────────────────────────────────────────────────────

        private static Texture2D _groundAlbedo, _groundNormal, _groundMaos;

        /// <summary>Worn concrete: aggregate, hairline cracks, old stains.</summary>
        public static Texture2D GroundAlbedo
        {
            get
            {
                if (_groundAlbedo != null) return _groundAlbedo;
                _groundAlbedo = New(PlateSize, "DA_GroundAlbedo", TextureWrapMode.Repeat);
                for (int y = 0; y < PlateSize; y++)
                {
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)PlateSize, v = y / (float)PlateSize;
                        float grit = Fbm(u * 60f, v * 60f, 3, 91.1f);
                        float stain = Fbm(u * 3f, v * 3f, 4, 12.3f);
                        float crack = Mathf.SmoothStep(0.94f, 1f,
                            Mathf.Abs(Mathf.Repeat(Fbm(u * 2.2f, v * 2.2f, 3, 51.3f) * 7f, 1f) - 0.5f) * 2f);
                        Color c = Color.Lerp(new Color(0.052f, 0.052f, 0.056f),
                                             new Color(0.098f, 0.096f, 0.092f), grit);
                        c = Color.Lerp(c, new Color(0.038f, 0.038f, 0.042f), stain * 0.55f);
                        c = Color.Lerp(c, new Color(0.020f, 0.020f, 0.022f), crack);
                        _groundAlbedo.SetPixel(x, y, new Color(c.r, c.g, c.b, 1f));
                    }
                }
                _groundAlbedo.Apply(true, false);
                return _groundAlbedo;
            }
        }

        public static Texture2D GroundNormal
        {
            get
            {
                if (_groundNormal != null) return _groundNormal;
                // Concrete, not open water: the long swell was turning the floor into
                // a lake, and standing water lies in shallow patches, not in waves.
                _groundNormal = NormalFromHeight(PlateSize, "DA_GroundNormal", 0.20f, (u, v) =>
                {
                    float grit = Fbm(u * 55f, v * 55f, 3, 91.1f) * 0.70f;
                    float swell = Fbm(u * 6f, v * 6f, 3, 27.7f) * 0.30f;
                    return grit + swell;
                });
                return _groundNormal;
            }
        }

        /// <summary>
        /// Puddles. Standing water is the cheapest realism there is: it turns a flat
        /// plane into a mirror in patches, and those reflections tell the eye that the
        /// figure is standing in a place rather than floating on a backdrop.
        /// </summary>
        public static Texture2D GroundMaos
        {
            get
            {
                if (_groundMaos != null) return _groundMaos;
                _groundMaos = New(PlateSize, "DA_GroundMaos", TextureWrapMode.Repeat);
                for (int y = 0; y < PlateSize; y++)
                {
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)PlateSize, v = y / (float)PlateSize;
                        float water = Mathf.SmoothStep(0.54f, 0.70f, Fbm(u * 2.6f, v * 2.6f, 4, 5.9f));
                        float grit = Fbm(u * 45f, v * 45f, 3, 91.1f);
                        float smooth = Mathf.Clamp01(0.16f + water * 0.78f - grit * 0.08f);
                        float ao = Mathf.Clamp01(0.80f + grit * 0.20f);
                        _groundMaos.SetPixel(x, y, new Color(0.02f, ao, 0f, smooth));
                    }
                }
                _groundMaos.Apply(true, false);
                return _groundMaos;
            }
        }

        // ── mantle cloth ─────────────────────────────────────────────────────────

        /// <summary>
        /// Heavy weave, sun-bleached along the folds, shredded at the hem. The alpha
        /// carries the tearing: strips torn to different lengths, some still hanging by
        /// a thread. V runs from the shoulders (0) to the hem (1).
        /// </summary>
        public static Texture2D ClothAlbedo
        {
            get
            {
                if (_clothAlbedo != null) return _clothAlbedo;
                _clothAlbedo = New(PlateSize, "DA_ClothAlbedo", TextureWrapMode.Clamp);
                for (int y = 0; y < PlateSize; y++)
                {
                    float v = y / (float)(PlateSize - 1);
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)(PlateSize - 1);
                        float weave = Weave(u, v);
                        float dirt = Fbm(u * 3.4f, v * 3.4f, 4, 77.3f);

                        // Weave is a whisper on a heavy cloak, not a lattice: at this
                        // scale a strong warp/weft pattern reads as beadwork.
                        Color c = new Color(0.034f, 0.031f, 0.038f) * (0.94f + weave * 0.08f);
                        c = Color.Lerp(c, new Color(0.086f, 0.074f, 0.070f), dirt * 0.5f);
                        // Bleached at the hem, where the cloth has taken the most weather.
                        c = Color.Lerp(c, new Color(0.105f, 0.098f, 0.100f), Mathf.Pow(v, 2.4f) * 0.35f);

                        // Vertical tears: each strip ends at its own height, and the
                        // rip edges are frayed rather than cut.
                        // Fewer, wider strips with softer edges — a fine comb of tears
                        // aliases into horizontal banding at any distance.
                        // A worn hem, not a curtain of ribbons: most of the cloth is
                        // whole and only the last fifth is torn into a few tongues.
                        float strip = Mathf.Floor(u * 9f + Fbm(u * 3f, v * 2f, 2, 4.1f) * 1.2f);
                        float tearAt = 0.82f + Hash(strip * 7.7f) * 0.20f;
                        float fray = Fbm(u * 18f, v * 9f, 3, 31.9f) * 0.10f;
                        float alpha = v < tearAt - fray ? 1f : 0f;
                        if (Hash(strip * 3.3f + 11f) > 0.86f && v < tearAt + 0.14f)
                        {
                            alpha = 1f;
                        }
                        alpha *= Mathf.SmoothStep(0f, 1f, (0.995f - Mathf.Abs(u - 0.5f) * 2f) * 12f);

                        _clothAlbedo.SetPixel(x, y, new Color(c.r, c.g, c.b, alpha));
                    }
                }
                _clothAlbedo.Apply(true, false);
                return _clothAlbedo;
            }
        }

        public static Texture2D ClothNormal
        {
            get
            {
                if (_clothNormal != null) return _clothNormal;
                _clothNormal = NormalFromHeight(PlateSize, "DA_ClothNormal", 1.15f, (u, v) =>
                {
                    // No woven pattern in the height field at all. At cloak scale the
                    // warp and weft resolved into a beaded mesh; heavy cloth reads
                    // through its folds, not through its threads.
                    float folds = Fbm(u * 4.5f, v * 1.6f, 4, 44.1f) * 0.74f
                                + Fbm(u * 11f, v * 3f, 3, 8.3f) * 0.26f;
                    return folds;
                }, TextureWrapMode.Clamp);
                return _clothNormal;
            }
        }

        public static Texture2D ClothMaos
        {
            get
            {
                if (_clothMaos != null) return _clothMaos;
                _clothMaos = New(PlateSize, "DA_ClothMaos", TextureWrapMode.Clamp);
                for (int y = 0; y < PlateSize; y++)
                {
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)PlateSize, v = y / (float)PlateSize;
                        float folds = Fbm(u * 7f, v * 2.2f, 4, 44.1f);
                        float sheen = Weave(u, v);
                        // Cloth is almost entirely diffuse; only the raised weave and
                        // the worn hem pick up any sheen at all.
                        // The gloss carried the weave pattern too: at cloak scale that
                        // turned every thread crossing into a specular bead.
                        float smooth = Mathf.Clamp01(0.05f + sheen * 0.02f + Mathf.Pow(v, 3f) * 0.08f);
                        float ao = Mathf.Clamp01(0.70f + folds * 0.30f);
                        _clothMaos.SetPixel(x, y, new Color(0f, ao, 0f, smooth));
                    }
                }
                _clothMaos.Apply(true, false);
                return _clothMaos;
            }
        }

        /// <summary>Warp and weft of a coarse weave.</summary>
        private static float Weave(float u, float v)
        {
            // Well below Nyquist for this map size: a weave at 420 cycles across 512
            // pixels resolves as moiré banding, not as cloth.
            float warp = Mathf.Abs(Mathf.Sin(u * 110f));
            float weft = Mathf.Abs(Mathf.Sin(v * 110f));
            float slub = Fbm(u * 40f, v * 40f, 2, 12.7f);
            return Mathf.Clamp01((warp * 0.5f + weft * 0.5f) * (0.7f + slub * 0.6f));
        }

        // ── dragon hide ──────────────────────────────────────────────────────────

        /// <summary>
        /// Overlapping keratin scales in offset rows. The armour reads as hide rather
        /// than sheet metal because the scales break every highlight into hundreds of
        /// small curved ones, and because no two scales are quite the same shade.
        /// </summary>
        public static Texture2D ScaleAlbedo
        {
            get
            {
                if (_scaleAlbedo != null) return _scaleAlbedo;
                _scaleAlbedo = New(PlateSize, "DA_ScaleAlbedo", TextureWrapMode.Repeat);
                var basis = DarkAngelSkinProfile.Obsidian;
                for (int y = 0; y < PlateSize; y++)
                {
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)PlateSize, v = y / (float)PlateSize;
                        ScaleField(u, v, out float body, out float rim, out float cellId);

                        // Per-scale tint variation plus a keratin sheen toward the tip.
                        // Gentle per-scale variation: crank the contrast and the hide
                        // turns into beadwork or chain mail.
                        // Tighter spread: high per-scale contrast turns the hide into a
                        // mosaic of tiles instead of a continuous skin.
                        float shade = 0.86f + Hash(cellId) * 0.26f;
                        float tipward = Mathf.Clamp01(body);
                        // Charcoal, not pure black: an albedo this dark reads as a
                        // silhouette with no detail the moment the athlete steps into
                        // stadium daylight. And hide is never one colour — low-frequency
                        // banding drifts between a cold green-black and a warm
                        // violet-brown, which is what stops it looking like painted resin.
                        float band = Fbm(u * 1.7f, v * 1.3f, 3, 88.2f);
                        // Coal, not soot. Below about 0.05 albedo a surface stops
                        // showing its own shading and turns into a hole in the picture.
                        Color hide = Color.Lerp(new Color(0.085f, 0.098f, 0.088f),
                                                new Color(0.130f, 0.088f, 0.112f),
                                                Mathf.SmoothStep(0.35f, 0.75f, band));
                        // The hide keeps its own colour instead of inheriting the
                        // skin's violet: when every material is tinted the same hue the
                        // whole character collapses into one shaded mass.
                        Color c = Color.Lerp(basis * 4.6f, hide, 0.90f) * shade * (0.70f + tipward * 0.55f);
                        c = Color.Lerp(c, new Color(0.118f, 0.126f, 0.104f), rim * 0.34f);
                        // Dust in the seams between scales.
                        c = Color.Lerp(c, new Color(0.052f, 0.046f, 0.060f), (1f - body) * 0.45f);
                        _scaleAlbedo.SetPixel(x, y, new Color(c.r, c.g, c.b, 1f));
                    }
                }
                _scaleAlbedo.Apply(true, false);
                return _scaleAlbedo;
            }
        }

        public static Texture2D ScaleNormal
        {
            get
            {
                if (_scaleNormal != null) return _scaleNormal;
                _scaleNormal = NormalFromHeight(PlateSize, "DA_ScaleNormal", 0.38f, (u, v) =>
                {
                    ScaleField(u, v, out float body, out float rim, out _);
                    float grain = Fbm(u * 34f, v * 34f, 3, 47.3f) * 0.14f;
                    // Each scale lifts gently from its seam and lips at the free edge;
                    // the seam itself carries most of the shading, not the dome.
                    return body * 0.42f - rim * 0.30f + grain;
                });
                return _scaleNormal;
            }
        }

        public static Texture2D ScaleMaos
        {
            get
            {
                if (_scaleMaos != null) return _scaleMaos;
                _scaleMaos = New(PlateSize, "DA_ScaleMaos", TextureWrapMode.Repeat);
                for (int y = 0; y < PlateSize; y++)
                {
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)PlateSize, v = y / (float)PlateSize;
                        ScaleField(u, v, out float body, out float rim, out float cellId);
                        float wetness = 0.45f + Hash(cellId * 1.7f) * 0.35f;

                        // Keratin is a dielectric: low metallic, glossy crowns, matte
                        // seams. That contrast is what separates hide from painted steel.
                        // A tight gloss range: wide swings put a white pinpoint on every
                        // single scale and the hide turns into perforated sheet.
                        float metallic = Mathf.Clamp01(0.16f + Hash(cellId * 3.1f) * 0.14f);
                        // Hide is matte with glossy scale crowns, not wet latex. High
                        // gloss over a whole body is the single most plastic-looking
                        // mistake a material can make.
                        float smooth = Mathf.Clamp01(0.18f + body * wetness * 0.30f - rim * 0.06f);
                        float ao = Mathf.Clamp01(0.35f + body * 0.65f);
                        _scaleMaos.SetPixel(x, y, new Color(metallic, ao, 0f, smooth));
                    }
                }
                _scaleMaos.Apply(true, false);
                return _scaleMaos;
            }
        }

        // ── wing membrane ────────────────────────────────────────────────────────

        /// <summary>Leathery skin stretched over the wing fingers, veins showing through.</summary>
        public static Texture2D MembraneAlbedo
        {
            get
            {
                if (_membraneAlbedo != null) return _membraneAlbedo;
                _membraneAlbedo = New(PlateSize, "DA_MembraneAlbedo", TextureWrapMode.Repeat);
                for (int y = 0; y < PlateSize; y++)
                {
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)PlateSize, v = y / (float)PlateSize;
                        float vein = Veins(u, v);
                        // Stretch marks run with the pull, not in blobs: the membrane is
                        // loaded between the spars, so the creases stretch out along the
                        // span and bunch across it.
                        // Loosely aligned with the pull, not combed into a fan: the
                        // regular radiating pattern was reading as an umbrella.
                        float creases = Fbm(u * 17f, v * 4.5f, 4, 29.3f) * 0.5f
                                      + Fbm(u * 5f + v * 7f, v * 3f, 3, 61.7f) * 0.3f
                                      + Fbm(u * 40f, v * 30f, 2, 7.7f) * 0.2f;
                        // Thicker, darker skin where it wraps the spars at either edge.
                        float rib = Mathf.Pow(Mathf.Abs(u - 0.5f) * 2f, 3f);
                        // Dark hide, not backlit parchment: the veins run darker than
                        // the skin around them, the way they do on a real wing seen
                        // from the front.
                        Color c = new Color(0.052f, 0.048f, 0.056f) * (0.55f + creases * 0.85f);
                        c = Color.Lerp(c, new Color(0.008f, 0.007f, 0.010f), vein * 0.70f);
                        c = Color.Lerp(c, new Color(0.006f, 0.005f, 0.007f), rib * 0.75f);

                        // Membrane thins toward the free edge: warmer and lighter there,
                        // where a real wing lets light through, opaque back at the spars.
                        float thin = Mathf.Pow(Mathf.Clamp01(v), 2.2f);
                        c = Color.Lerp(c, new Color(0.155f, 0.072f, 0.078f), thin * 0.45f);
                        _membraneAlbedo.SetPixel(x, y, new Color(c.r, c.g, c.b, 1f));
                    }
                }
                _membraneAlbedo.Apply(true, false);
                return _membraneAlbedo;
            }
        }

        public static Texture2D MembraneNormal
        {
            get
            {
                if (_membraneNormal != null) return _membraneNormal;
                _membraneNormal = NormalFromHeight(PlateSize, "DA_MembraneNormal", 2.4f, (u, v) =>
                {
                    float vein = Veins(u, v);
                    float stretch = Fbm(u * 17f, v * 4.5f, 4, 29.3f) * 0.5f
                                  + Fbm(u * 5f + v * 7f, v * 3f, 3, 61.7f) * 0.3f
                                  + Fbm(u * 40f, v * 30f, 2, 7.7f) * 0.2f;
                    return vein * 0.50f + stretch * 0.50f;
                });
                return _membraneNormal;
            }
        }

        /// <summary>Only the veins glow — the skin between them stays dead black.</summary>
        public static Texture2D MembraneEmission
        {
            get
            {
                if (_membraneEmission != null) return _membraneEmission;
                _membraneEmission = New(PlateSize, "DA_MembraneEmission", TextureWrapMode.Repeat);
                for (int y = 0; y < PlateSize; y++)
                {
                    for (int x = 0; x < PlateSize; x++)
                    {
                        float u = x / (float)PlateSize, v = y / (float)PlateSize;
                        float vein = Mathf.Pow(Veins(u, v), 1.6f);
                        float hot = Mathf.Pow(vein, 2.4f);
                        Color c = Color.Lerp(DarkAngelSkinProfile.Void, DarkAngelSkinProfile.VoidCore, hot);
                        _membraneEmission.SetPixel(x, y, new Color(c.r * hot, c.g * hot, c.b * hot, hot));
                    }
                }
                _membraneEmission.Apply(true, false);
                return _membraneEmission;
            }
        }

        /// <summary>
        /// Scale field: <paramref name="body"/> is the domed crown of a scale (0 at the
        /// seam, 1 at the centre), <paramref name="rim"/> its free lip, and
        /// <paramref name="cellId"/> a stable per-scale number for tint variation.
        /// Rows are offset by half a scale, as they are on a real reptile.
        /// </summary>
        private static void ScaleField(float u, float v, out float body, out float rim, out float cellId)
        {
            // Big enough to read as scales at arm's length; any finer and the hide
            // turns into mesh netting under a mip chain.
            const float cols = 9f, rows = 12f;
            // Warp the lattice hard: a straight grid of identical scales is a texture,
            // a wandering one with mismatched cells is hide.
            float wu = u + Fbm(u * 2.4f, v * 2.4f, 3, 6.7f) * 0.045f;
            float wv = v + Fbm(u * 2.4f, v * 2.4f, 3, 13.1f) * 0.038f;

            float rowF = wv * rows;
            int row = Mathf.FloorToInt(rowF);
            float fv = rowF - row;
            float colF = wu * cols + (row % 2 == 0 ? 0f : 0.5f);
            int col = Mathf.FloorToInt(colF);
            float fu = colF - col;

            // Teardrop: round at the top, tapering into the row below.
            float dx = (fu - 0.5f) * 2f;
            float dy = fv * 2f - 1f;
            float sizeJitter = 0.82f + Hash(row * 131.7f + col * 17.3f + 5.5f) * 0.36f;
            float widthAt = Mathf.Lerp(1.05f, 0.72f, Mathf.Clamp01(fv)) * sizeJitter;
            float d = Mathf.Sqrt(dx * dx / (widthAt * widthAt) + dy * dy * 0.55f);

            body = Mathf.Clamp01(1f - d);
            // Flatter crowns with per-scale height variation: a uniform dome per cell
            // reads as bubble wrap, which is worse than no scales at all.
            float rise = 0.82f + Hash(row * 131.7f + col * 17.3f) * 0.32f;
            body = Mathf.Pow(body, 1.25f) * rise;
            rim = Mathf.SmoothStep(0.55f, 1f, d) * Mathf.SmoothStep(1.25f, 0.9f, d);
            cellId = row * 131.7f + col * 17.3f;
        }

        /// <summary>Branching vein network for the wing membrane.</summary>
        private static float Veins(float u, float v)
        {
            float trunk = 0f;
            for (int i = 0; i < 4; i++)
            {
                float phase = i * 0.27f;
                float path = v * (0.55f + i * 0.18f) + Fbm(u * 2.2f + phase, v * 2.2f, 3, 7.3f + i * 4f) * 0.55f;
                float line = Mathf.Abs(Mathf.Repeat(u * (2.2f + i * 1.7f) - path, 1f) - 0.5f) * 2f;
                trunk = Mathf.Max(trunk, Mathf.SmoothStep(0.90f + i * 0.015f, 1f, line));
            }
            float capillaries = Mathf.SmoothStep(0.86f, 1f,
                Mathf.Abs(Mathf.Repeat(Fbm(u * 9f, v * 9f, 3, 51.1f) * 6f, 1f) - 0.5f) * 2f);
            return Mathf.Clamp01(trunk + capillaries * 0.35f);
        }

        private static float Hash(float n)
        {
            float s = Mathf.Sin(n * 12.9898f) * 43758.5453f;
            return s - Mathf.Floor(s);
        }

        // ── noise kit ────────────────────────────────────────────────────────────

        private static float Fbm(float x, float y, int octaves, float seed)
        {
            float sum = 0f, amp = 0.5f, freq = 1f, norm = 0f;
            for (int i = 0; i < octaves; i++)
            {
                sum += Mathf.PerlinNoise(x * freq + seed, y * freq + seed * 1.7f) * amp;
                norm += amp;
                amp *= 0.5f;
                freq *= 2.03f;
            }
            return norm > 0f ? sum / norm : 0f;
        }

        /// <summary>Thin bright streaks running mostly along one axis — tool marks.</summary>
        private static float Scratches(float u, float v, float density, float threshold)
        {
            float warped = u + Fbm(u * 3f, v * 3f, 2, 5.1f) * 0.08f;
            float lanes = Mathf.PerlinNoise(warped * density * 14f, v * density * 0.35f);
            float streak = Mathf.SmoothStep(threshold, 1f, lanes);
            return streak * (0.4f + Fbm(u * 40f, v * 6f, 2, 33.3f) * 0.6f);
        }

        /// <summary>Shallow grooves splitting the plate into panels.</summary>
        private static float Panels(float u, float v, float cells)
        {
            float gu = Mathf.Abs(Mathf.Repeat(u * cells, 1f) - 0.5f) * 2f;
            float gv = Mathf.Abs(Mathf.Repeat(v * cells * 1.4f, 1f) - 0.5f) * 2f;
            float line = Mathf.Max(Mathf.SmoothStep(0.92f, 1f, gu), Mathf.SmoothStep(0.94f, 1f, gv));
            return line;
        }

        /// <summary>Edges and high spots rubbed back to bare metal.</summary>
        private static float EdgeWear(float u, float v)
        {
            float ridge = 1f - Mathf.Abs(Fbm(u * 4f, v * 4f, 3, 3.3f) * 2f - 1f);
            return Mathf.SmoothStep(0.72f, 1f, ridge);
        }

        // ── plumbing ─────────────────────────────────────────────────────────────

        private static Texture2D New(int size, string name, TextureWrapMode wrap) =>
            new Texture2D(size, size, TextureFormat.RGBA32, true)
            {
                name = name,
                wrapMode = wrap,
                filterMode = FilterMode.Trilinear,
                anisoLevel = 4,
            };

        private static Texture2D NormalFromHeight(int size, string name, float strength,
                                                  System.Func<float, float, float> height,
                                                  TextureWrapMode wrap = TextureWrapMode.Repeat)
        {
            var tex = New(size, name, wrap);
            float step = 1f / size;
            for (int y = 0; y < size; y++)
            {
                float v = y / (float)size;
                for (int x = 0; x < size; x++)
                {
                    float u = x / (float)size;
                    // Central differences on the height field give the slope; the
                    // normal is the cross product of the two tangents, normalised.
                    float dhdu = (height(u + step, v) - height(u - step, v)) * strength;
                    float dhdv = (height(u, v + step) - height(u, v - step)) * strength;
                    Vector3 n = new Vector3(-dhdu, -dhdv, step * 2f).normalized;
                    tex.SetPixel(x, y, new Color(n.x * 0.5f + 0.5f, n.y * 0.5f + 0.5f, n.z * 0.5f + 0.5f, 1f));
                }
            }
            tex.Apply(true, false);
            return tex;
        }
    }
}
