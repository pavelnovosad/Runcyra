using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Look definition of the Dark Angel mythic skin: palette, shared materials and
    /// the procedural textures that give the feathers and the void aura their
    /// gradient. Everything is created lazily and cached statically — one athlete or
    /// eight lane rivals wearing the skin share the same material instances, which
    /// keeps the SRP batcher happy.
    /// </summary>
    public static class DarkAngelSkinProfile
    {
        /// <summary>Store id that equips this skin.</summary>
        public const string ItemId = "avatar_dark_angel";

        // ── palette ──────────────────────────────────────────────────────────────
        public static readonly Color Obsidian   = new Color(0.026f, 0.024f, 0.034f);
        public static readonly Color PlateSheen = new Color(0.082f, 0.084f, 0.080f);
        public static readonly Color FeatherBase= new Color(0.022f, 0.019f, 0.032f);
        public static readonly Color Void       = new Color(0.487f, 0.271f, 0.945f);
        public static readonly Color VoidCore   = new Color(0.855f, 0.792f, 1.000f);
        public static readonly Color HaloGlow   = new Color(0.706f, 0.549f, 1.000f);

        /// <summary>Emission strength multipliers per quality preset (0 low … 2 high).</summary>
        public static float EmissionScale(int qualityPreset) =>
            qualityPreset <= 0 ? 2.2f : qualityPreset == 1 ? 3.4f : 4.6f;

        private static Material _plate, _plateFine, _plateCoarse;
        private static Material _membrane;
        private static Material _cloth;
        private static Material _machined;
        private static Material _sigil;
        private static Texture2D _sigilGlyph;
        private static Material _underSuit;
        private static Material _glow;
        private static Material _halo;
        private static Material _sheer;
        private static Texture2D _wispSprite;

        /// <summary>
        /// Dragon hide: overlapping keratin scales over a dark base. Dielectric rather
        /// than metal, with glossy scale crowns and matte seams, so it catches light in
        /// hundreds of small curved highlights instead of one sheet-metal sweep.
        /// </summary>
        public static Material Plate
        {
            get
            {
                if (_plate == null)
                {
                    _plate = Lit("DarkAngel_Hide", Color.white, metallic: 1f, smoothness: 1f);
                    _plate.SetColor("_SpecColor", PlateSheen);
                    Surface(_plate, DarkAngelTextureLab.ScaleAlbedo,
                            DarkAngelTextureLab.ScaleNormal, DarkAngelTextureLab.ScaleMaos,
                            tiling: 1.05f, bumpScale: 0.66f);
                }
                return _plate;
            }
        }

        /// <summary>
        /// Finer scales for the head, hands and other small forms. Scale size does not
        /// stay constant across a real animal — holding one tiling everywhere is a
        /// giveaway that the whole body shares one texture.
        /// </summary>
        public static Material PlateFine
        {
            get
            {
                if (_plateFine == null)
                {
                    _plateFine = new Material(Plate) { name = "DarkAngel_HideFine" };
                    ScaleTiling(_plateFine, 3.4f);
                }
                return _plateFine;
            }
        }

        /// <summary>Coarser scales for the legs and the big back plates.</summary>
        public static Material PlateCoarse
        {
            get
            {
                if (_plateCoarse == null)
                {
                    _plateCoarse = new Material(Plate) { name = "DarkAngel_HideCoarse" };
                    ScaleTiling(_plateCoarse, 0.55f);
                }
                return _plateCoarse;
            }
        }

        private static void ScaleTiling(Material m, float tiling)
        {
            var scale = new Vector2(tiling, tiling);
            m.SetTextureScale("_BaseMap", scale);
            m.SetTextureScale("_MainTex", scale);
            m.SetTextureScale("_BumpMap", scale);
            m.SetTextureScale("_MetallicGlossMap", scale);
            m.SetTextureScale("_OcclusionMap", scale);
        }

        /// <summary>
        /// The mantle: heavy, matte, torn along the hem. Cloth is the one material on
        /// the character that is allowed to look soft, and the alpha-clipped fraying is
        /// what keeps its silhouette from being a clean geometric edge.
        /// </summary>
        public static Material Cloth
        {
            get
            {
                if (_cloth == null)
                {
                    _cloth = Lit("DarkAngel_Cloth", Color.white, metallic: 0f, smoothness: 1f);
                    Surface(_cloth, DarkAngelTextureLab.ClothAlbedo,
                            DarkAngelTextureLab.ClothNormal, DarkAngelTextureLab.ClothMaos,
                            tiling: 1f, bumpScale: 1.1f);
                    _cloth.EnableKeyword("_ALPHATEST_ON");
                    _cloth.SetFloat("_AlphaClip", 1f);
                    _cloth.SetFloat("_Cutoff", 0.45f);
                    _cloth.SetFloat("_Cull", (float)UnityEngine.Rendering.CullMode.Off);
                    _cloth.SetOverrideTag("RenderType", "TransparentCutout");
                    _cloth.renderQueue = (int)UnityEngine.Rendering.RenderQueue.AlphaTest;
                }
                return _cloth;
            }
        }

        /// <summary>Machined metal for the wing spars, actuators and joint housings.</summary>
        public static Material Machined
        {
            get
            {
                if (_machined == null)
                {
                    // Deliberately lighter and glossier than the hide: three materials
                    // that share one value range is what makes a character read as a
                    // single lump of shaded geometry.
                    // Calmer than the hide but not a white line: at distance the bright
                    // borders were aliasing into a striped pattern across the body.
                    _machined = Lit("DarkAngel_Machined", new Color(0.72f, 0.74f, 0.84f),
                                    metallic: 1f, smoothness: 1f);
                    Surface(_machined, DarkAngelTextureLab.PlateAlbedo,
                            DarkAngelTextureLab.PlateNormal, DarkAngelTextureLab.PlateMaos,
                            tiling: 3.2f, bumpScale: 0.9f);
                }
                return _machined;
            }
        }

        /// <summary>Wing membrane: thin leather, veins glowing through from behind.</summary>
        public static Material Membrane
        {
            get
            {
                if (_membrane == null)
                {
                    // Darker than the plates, not brighter: with a real environment in
                    // the scene the membrane was the lightest thing in frame, which is
                    // backwards — wing skin is the shadow the armour sits against.
                    _membrane = Lit("DarkAngel_Membrane", new Color(0.088f, 0.084f, 0.092f),
                                     metallic: 0.03f, smoothness: 0.17f);
                    Surface(_membrane, DarkAngelTextureLab.MembraneAlbedo,
                            DarkAngelTextureLab.MembraneNormal, null, tiling: 1.6f, bumpScale: 1.6f);
                    _membrane.SetFloat("_Cull", (float)UnityEngine.Rendering.CullMode.Off);
                    _membrane.EnableKeyword("_EMISSION");
                    // Only the veins glow, and faintly: a membrane lit like a lamp
                    // reads as paper, and paper is exactly what we are avoiding.
                    _membrane.SetColor("_EmissionColor", Color.Lerp(Void, VoidCore, 0.10f) * 0.07f);
                    _membrane.SetTexture("_EmissionMap", DarkAngelTextureLab.MembraneEmission);
                    _membrane.SetTextureScale("_EmissionMap", Vector2.one);
                }
                return _membrane;
            }
        }

        /// <summary>
        /// The body under the armour: matte technical fabric, not wet latex. Kept dark
        /// enough to vanish into the silhouette while still catching a violet rim.
        /// </summary>
        public static Material UnderSuit
        {
            get
            {
                if (_underSuit == null)
                {
                    _underSuit = Lit("DarkAngel_UnderSuit", new Color(0.030f, 0.028f, 0.040f),
                                     metallic: 0.02f, smoothness: 1f);
                    // Fine scales, not fabric: the skin showing between plates belongs
                    // to the same creature as the hide on top of them.
                    Surface(_underSuit, null, DarkAngelTextureLab.ScaleNormal,
                            DarkAngelTextureLab.SuitMaos, tiling: 4.5f, bumpScale: 0.55f);
                    // No emission on the hide itself — the glow belongs to the sigils
                    // and the crown, not to every square centimetre of the body.
                    _underSuit.DisableKeyword("_EMISSION");
                }
                return _underSuit;
            }
        }

        /// <summary>Pure emissive violet used for veins, sigils and the wing-tip cores.</summary>
        public static Material Glow => _glow != null
            ? _glow
            : _glow = Emissive("DarkAngel_Glow", Void, VoidCore, 0.85f);

        /// <summary>The halo: brighter, whiter core so it blooms hardest.</summary>
        public static Material Halo => _halo != null
            ? _halo
            : _halo = Emissive("DarkAngel_Halo", HaloGlow, VoidCore, 4.4f);

        /// <summary>
        /// The winged crest burned into the chest plate and the mask — an additive
        /// glyph rather than a lit quad, so it blooms as a shape instead of a slab.
        /// </summary>
        public static Material Sigil => _sigil != null
            ? _sigil
            : _sigil = Additive("DarkAngel_Sigil", SigilGlyph, Color.Lerp(Void, VoidCore, 0.55f) * 2.8f);

        /// <summary>Additive sprite material for aura wisps, embers and trails.</summary>
        public static Material Sheer => _sheer != null
            ? _sheer
            : _sheer = Additive("DarkAngel_Sheer", WispSprite, Color.white);

        /// <summary>Soft radial sprite for particles and trails.</summary>
        public static Texture2D WispSprite
        {
            get
            {
                if (_wispSprite != null)
                {
                    return _wispSprite;
                }

                const int size = 48;
                _wispSprite = new Texture2D(size, size, TextureFormat.RGBA32, false)
                {
                    name = "DarkAngel_Wisp",
                    wrapMode = TextureWrapMode.Clamp,
                };
                float half = (size - 1) * 0.5f;
                for (int y = 0; y < size; y++)
                {
                    for (int x = 0; x < size; x++)
                    {
                        float d = new Vector2((x - half) / half, (y - half) / half).magnitude;
                        float a = Mathf.Clamp01(1f - d);
                        a = a * a * (1f + 0.6f * Mathf.Exp(-d * 6f));
                        Color c = Color.Lerp(Void, VoidCore, Mathf.Clamp01(1f - d * 1.4f));
                        _wispSprite.SetPixel(x, y, new Color(c.r, c.g, c.b, Mathf.Clamp01(a)));
                    }
                }
                _wispSprite.Apply(false, false);
                return _wispSprite;
            }
        }

        /// <summary>
        /// A winged crest: a bladed spine flanked by two swept wing strokes, drawn into
        /// an alpha texture so the sigil reads as a mark rather than a lit rectangle.
        /// </summary>
        public static Texture2D SigilGlyph
        {
            get
            {
                if (_sigilGlyph != null)
                {
                    return _sigilGlyph;
                }

                const int size = 96;
                _sigilGlyph = new Texture2D(size, size, TextureFormat.RGBA32, false)
                {
                    name = "DarkAngel_SigilGlyph",
                    wrapMode = TextureWrapMode.Clamp,
                };
                for (int y = 0; y < size; y++)
                {
                    float v = y / (float)(size - 1);
                    for (int x = 0; x < size; x++)
                    {
                        float u = x / (float)(size - 1);
                        float dx = Mathf.Abs(u - 0.5f) * 2f;   // 0 centre → 1 edge
                        float dy = v;                           // 0 bottom → 1 top

                        // Central blade: a tapered spearhead down the middle.
                        float bladeWidth = Mathf.Lerp(0.10f, 0.015f, Mathf.Pow(dy, 0.7f));
                        float blade = Mathf.Clamp01(1f - dx / Mathf.Max(0.001f, bladeWidth));

                        // Wing strokes: two arcs sweeping up and out from the middle.
                        float arc = Mathf.Abs((dy - 0.52f) - Mathf.Pow(dx, 1.5f) * 0.42f);
                        float stroke = Mathf.Clamp01(1f - arc / Mathf.Lerp(0.075f, 0.018f, dx)) *
                                       Mathf.Clamp01((dx - 0.06f) * 6f) * Mathf.Clamp01((0.97f - dx) * 8f);

                        // A second, shorter pair below for weight.
                        float arc2 = Mathf.Abs((dy - 0.30f) - Mathf.Pow(dx, 1.6f) * 0.30f);
                        float stroke2 = Mathf.Clamp01(1f - arc2 / Mathf.Lerp(0.055f, 0.012f, dx)) *
                                        Mathf.Clamp01((dx - 0.08f) * 6f) * Mathf.Clamp01((0.72f - dx) * 8f);

                        float a = Mathf.Clamp01(Mathf.Max(blade, Mathf.Max(stroke, stroke2 * 0.8f)));
                        a *= Mathf.Clamp01((1f - dy) * 6f);   // fade the very top out
                        Color c = Color.Lerp(Void, VoidCore, Mathf.Clamp01(a * 1.2f));
                        _sigilGlyph.SetPixel(x, y, new Color(c.r, c.g, c.b, a));
                    }
                }
                _sigilGlyph.Apply(false, false);
                return _sigilGlyph;
            }
        }

        /// <summary>
        /// Additively blended unlit material. The blend states are set explicitly
        /// rather than through the shader's surface-type UI, which only runs in the
        /// editor inspector and would leave a runtime material opaque.
        /// </summary>
        private static Material Additive(string name, Texture texture, Color tint)
        {
            var shader = Shader.Find("Universal Render Pipeline/Particles/Unlit")
                      ?? Shader.Find("Universal Render Pipeline/Unlit")
                      ?? Shader.Find("Sprites/Default");
            var m = new Material(shader) { name = name };
            m.SetOverrideTag("RenderType", "Transparent");
            m.SetFloat("_Surface", 1f);
            m.SetFloat("_Blend", 2f);
            m.SetFloat("_ZWrite", 0f);
            m.SetInt("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.SrcAlpha);
            m.SetInt("_DstBlend", (int)UnityEngine.Rendering.BlendMode.One);
            m.SetFloat("_Cull", (float)UnityEngine.Rendering.CullMode.Off);
            m.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            m.DisableKeyword("_ALPHATEST_ON");
            m.renderQueue = (int)UnityEngine.Rendering.RenderQueue.Transparent;
            if (texture != null)
            {
                m.mainTexture = texture;
                m.SetTexture("_BaseMap", texture);
            }
            m.SetColor("_BaseColor", tint);
            m.color = tint;
            return m;
        }

        /// <summary>
        /// Hangs a procedural PBR set on a Lit material. URP reads metallic from the
        /// map's R and smoothness from its A, and occlusion from G of the same texture,
        /// so one packed map drives all three.
        /// </summary>
        private static void Surface(Material m, Texture2D albedo, Texture2D normal, Texture2D maos,
                                    float tiling, float bumpScale)
        {
            var scale = new Vector2(tiling, tiling);
            if (albedo != null)
            {
                m.SetTexture("_BaseMap", albedo);
                m.SetTexture("_MainTex", albedo);
            }
            if (normal != null)
            {
                m.SetTexture("_BumpMap", normal);
                m.SetFloat("_BumpScale", bumpScale);
                m.EnableKeyword("_NORMALMAP");
            }
            if (maos != null)
            {
                m.SetTexture("_MetallicGlossMap", maos);
                m.EnableKeyword("_METALLICSPECGLOSSMAP");
                m.SetTexture("_OcclusionMap", maos);
                m.SetFloat("_OcclusionStrength", 1f);
                m.EnableKeyword("_OCCLUSIONMAP");
            }
            m.SetTextureScale("_BaseMap", scale);
            m.SetTextureScale("_MainTex", scale);
            m.SetTextureScale("_BumpMap", scale);
            m.SetTextureScale("_MetallicGlossMap", scale);
            m.SetTextureScale("_OcclusionMap", scale);
            m.SetTextureScale("_EmissionMap", scale);
        }

        private static Material Lit(string name, Color baseColor, float metallic, float smoothness)
        {
            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            var m = new Material(shader) { name = name };
            m.SetColor("_BaseColor", baseColor);
            m.color = baseColor;
            m.SetFloat("_Metallic", metallic);
            m.SetFloat("_Smoothness", smoothness);
            m.SetFloat("_Glossiness", smoothness);
            m.enableInstancing = true;
            return m;
        }

        private static Material Emissive(string name, Color tint, Color core, float intensity)
        {
            var m = Lit(name, tint * 0.12f, metallic: 0.1f, smoothness: 0.9f);
            m.EnableKeyword("_EMISSION");
            m.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
            m.SetColor("_EmissionColor", Color.Lerp(tint, core, 0.35f) * intensity);
            return m;
        }
    }
}
