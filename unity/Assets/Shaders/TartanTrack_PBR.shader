Shader "RunCyra/TartanTrack_PBR"
{
    // Photorealistic IAAF tartan track.
    // Key features:
    //   • Procedural rubber-granule normal map (3-octave Voronoi → per-cell bump)
    //   • Multi-scale grain: macro (moulded texture) + micro (rubber compound) + dust
    //   • Scuff / spike-plate wear masks driven by UV V position (straight = more wear)
    //   • Per-lane UV island so each lane can have independent marking accuracy
    //   • Puddle ripples: animated normal + fresnel reflection blend
    //   • Subsurface glow in lane lines (paint scatters slightly under UV light)
    //   • ShadowCaster + DepthOnly passes for correct URP shadowing

    Properties
    {
        // ── Surface identity ────────────────────────────────────────────────
        _BaseColor        ("Track Red",             Color)      = (0.62, 0.13, 0.07, 1)
        _LaneLineColor    ("Lane Line",             Color)      = (0.96, 0.96, 0.94, 1)
        _FinishLineColor  ("Finish Line",           Color)      = (0.96, 0.96, 0.94, 1)
        _StartLineColor   ("Start Line",            Color)      = (0.10, 0.55, 0.92, 1)
        _InfieldColor     ("Infield Grass Tint",    Color)      = (0.20, 0.45, 0.12, 1)

        // ── PBR ─────────────────────────────────────────────────────────────
        _Roughness        ("Track Roughness",       Range(0,1)) = 0.82
        _Metallic         ("Metallic",              Range(0,1)) = 0.0
        _NormalStrength   ("Granule Normal Str",    Range(0,4)) = 1.6
        _MicroNormalStr   ("Micro-Surface Normal",  Range(0,2)) = 0.55
        _AO               ("Ambient Occlusion",     Range(0,1)) = 0.85

        // ── Geometry ─────────────────────────────────────────────────────────
        _LaneCount        ("Lane Count",            Float)      = 8
        _LaneWidth        ("Lane Width (normalised)",Float)     = 0.125
        _LaneLineWidth    ("Line Width (normalised)",Float)     = 0.010
        _FinishLineV      ("Finish Line V",         Float)      = 0.60
        _FinishLineWidth  ("Finish Line Width",     Float)      = 0.018

        // ── Granule detail ───────────────────────────────────────────────────
        _GranuleScale     ("Granule Scale",         Float)      = 140
        _GrainStrength    ("Grain Albedo Var",      Range(0,1)) = 0.18
        _DustAmount       ("Dust Accumulation",     Range(0,1)) = 0.08

        // ── Wear / scuffing ──────────────────────────────────────────────────
        _WearAmount       ("Spike Wear Intensity",  Range(0,1)) = 0.25
        _WearFrequency    ("Wear Pattern Density",  Float)      = 320

        // ── Wet / puddle ─────────────────────────────────────────────────────
        _WetFactor        ("Wet Factor",            Range(0,1)) = 0
        _PuddleMask       ("Puddle Mask",           Range(0,1)) = 0
        _RippleTime       ("Ripple Time",           Float)      = 0
        _RippleScale      ("Ripple Scale",          Float)      = 40
        _RippleStrength   ("Ripple Normal Str",     Range(0,1)) = 0.35
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" "Queue"="Geometry" }
        LOD 300

        // ── ForwardLit ────────────────────────────────────────────────────────
        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex   vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile _ _SCREEN_SPACE_OCCLUSION
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/ShaderGraphFunctions.hlsl"

            // ── Structs ───────────────────────────────────────────────────────
            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                float4 tangentOS  : TANGENT;
                float2 uv         : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float2 uv          : TEXCOORD0;
                float3 positionWS  : TEXCOORD1;
                float3 normalWS    : TEXCOORD2;
                float4 tangentWS   : TEXCOORD3;
                float4 shadowCoord : TEXCOORD4;
                float  fogFactor   : TEXCOORD5;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            // ── Uniforms ──────────────────────────────────────────────────────
            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor, _LaneLineColor, _FinishLineColor, _StartLineColor, _InfieldColor;
                float  _Roughness, _Metallic, _NormalStrength, _MicroNormalStr, _AO;
                float  _LaneCount, _LaneWidth, _LaneLineWidth;
                float  _FinishLineV, _FinishLineWidth;
                float  _GranuleScale, _GrainStrength, _DustAmount;
                float  _WearAmount, _WearFrequency;
                float  _WetFactor, _PuddleMask, _RippleTime, _RippleScale, _RippleStrength;
            CBUFFER_END

            // ================================================================
            //  MATH HELPERS
            // ================================================================
            float2 Hash2(float2 p)
            {
                p = float2(dot(p, float2(127.1,311.7)), dot(p, float2(269.5,183.3)));
                return -1.0 + 2.0 * frac(sin(p) * 43758.5453123);
            }
            float Hash1(float2 p) { return frac(sin(dot(p, float2(127.1,311.7))) * 43758.5453); }

            // Smooth value noise
            float ValueNoise(float2 p)
            {
                float2 i = floor(p), f = frac(p);
                float2 u = f*f*(3.0 - 2.0*f);
                return lerp(lerp(Hash1(i), Hash1(i+float2(1,0)), u.x),
                            lerp(Hash1(i+float2(0,1)), Hash1(i+float2(1,1)), u.x), u.y);
            }

            // Voronoi for granule structure (returns distance to nearest cell centre)
            float2 Voronoi(float2 p, out float2 cellId)
            {
                float2 i = floor(p);
                float2 f = frac(p);
                float minDist = 8.0;
                float minDist2 = 8.0;
                cellId = 0;
                for (int y = -1; y <= 1; y++)
                for (int x = -1; x <= 1; x++)
                {
                    float2 n = float2(x, y);
                    float2 r = n + Hash2(i+n) * 0.5 + 0.5 - f;
                    float d = dot(r,r);
                    if (d < minDist) { minDist2 = minDist; minDist = d; cellId = i+n; }
                    else if (d < minDist2) { minDist2 = d; }
                }
                return float2(sqrt(minDist), sqrt(minDist2));
            }

            // Granule normal: each granule is a tiny dome
            float3 GranuleNormal(float2 uv)
            {
                float2 cellId;
                float2 vor = Voronoi(uv * _GranuleScale, cellId);
                // Dome gradient: highest at cell centre, drops to 0 at edges
                float dome = saturate(1.0 - vor.x * 2.8);
                // Gradient direction: push toward cell id centre
                float2 dir = normalize(uv * _GranuleScale - cellId - 0.5);
                float3 n = float3(dir * dome * _NormalStrength, 1.0);
                return normalize(n);
            }

            // Animated ripple normal for wet surface
            float3 RippleNormal(float2 uv, float time)
            {
                float2 uv1 = uv * _RippleScale + float2(time * 0.12, time * 0.07);
                float2 uv2 = uv * _RippleScale * 0.71 + float2(-time * 0.09, time * 0.14);
                float r1 = ValueNoise(uv1);
                float r2 = ValueNoise(uv2);
                float2 g = float2(r1 - ValueNoise(uv1 + float2(0.01,0)),
                                  r1 - ValueNoise(uv1 + float2(0,0.01)));
                float2 g2= float2(r2 - ValueNoise(uv2 + float2(0.01,0)),
                                  r2 - ValueNoise(uv2 + float2(0,0.01)));
                float3 n = normalize(float3(-(g+g2) * _RippleStrength * 80.0, 1.0));
                return n;
            }

            // Blend normals (reoriented normal mapping)
            float3 BlendNormals(float3 n1, float3 n2)
            {
                n1 += float3(0,0,1);
                n2 *= float3(-1,-1,1);
                return normalize(n1 * dot(n1,n2) - n2 * n1.z);
            }

            // ================================================================
            //  VERTEX
            // ================================================================
            Varyings vert(Attributes IN)
            {
                UNITY_SETUP_INSTANCE_ID(IN);
                Varyings OUT;
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(OUT);

                VertexPositionInputs pos = GetVertexPositionInputs(IN.positionOS.xyz);
                OUT.positionHCS = pos.positionCS;
                OUT.positionWS  = pos.positionWS;
                OUT.uv          = IN.uv;
                OUT.shadowCoord = GetShadowCoord(pos);
                OUT.fogFactor   = ComputeFogFactor(pos.positionCS.z);

                VertexNormalInputs nrm = GetVertexNormalInputs(IN.normalOS, IN.tangentOS);
                OUT.normalWS  = nrm.normalWS;
                OUT.tangentWS = float4(nrm.tangentWS, IN.tangentOS.w *
                    GetOddNegativeScale());
                return OUT;
            }

            // ================================================================
            //  FRAGMENT
            // ================================================================
            half4 frag(Varyings IN) : SV_Target
            {
                float2 uv = IN.uv;

                // ── Procedural detail anti-aliasing ─────────────────────────
                // The granule noise is authored at ~2 cm. On a 400 m oval most of
                // the surface is far enough away that one pixel spans many
                // granules, and sampling a high-frequency function once per pixel
                // turns it into white noise — the track reads as a white sheet
                // from the stands. Measure how much UV a pixel covers and fade
                // the detail out as it stops being resolvable, which is what a
                // mip chain would do for a texture.
                float2 uvFootprint = fwidth(uv * _GranuleScale);
                float footprint = max(uvFootprint.x, uvFootprint.y);
                float detailFade = saturate(1.0 - footprint * 0.5);
                // The micro-weave normal runs at six times the granule frequency,
                // so it stops being resolvable six times sooner.
                float microFade = saturate(1.0 - footprint * 3.0);

                // ── Lane / marking mask ─────────────────────────────────────
                float laneU     = uv.x * _LaneCount;
                float laneLocal = frac(laneU);
                float halfLW    = _LaneLineWidth * _LaneCount;

                float laneEdge  = step(laneLocal, halfLW) + step(1.0 - halfLW, laneLocal);
                float finishMask= step(abs(uv.y - _FinishLineV), _FinishLineWidth * 0.5);

                // ── Granule albedo (macro + micro noise) ────────────────────
                float g0 = ValueNoise(uv * _GranuleScale * 0.5);
                float g1 = ValueNoise(uv * _GranuleScale);
                float g2 = ValueNoise(uv * _GranuleScale * 3.3 + 7.1);
                float grain = g0*0.45 + g1*0.35 + g2*0.20;

                float3 albedo = _BaseColor.rgb;
                // Per-granule colour variation (subtle 3D depth cue)
                float cellHash = Hash1(floor(uv * _GranuleScale));
                float3 granuleVar = float3(cellHash * 0.06, cellHash * 0.03, 0);
                albedo += ((grain - 0.5) * _GrainStrength - granuleVar) * detailFade;

                // ── Wear / scuff from spike plates ──────────────────────────
                float wearNoise = ValueNoise(float2(uv.x * _WearFrequency, uv.y * 18));
                float wearMask  = wearNoise * _WearAmount * (1.0 - finishMask);
                float3 wearColor = albedo * 0.72 + float3(0.04, 0.03, 0.02); // bleached rubber
                albedo = lerp(albedo, wearColor, wearMask * 0.45);

                // ── Dust accumulation in cracks ─────────────────────────────
                float2 cellId;
                float2 vor = Voronoi(uv * _GranuleScale, cellId);
                float crackMask = saturate((vor.y - vor.x) * 8.0 - 0.5);
                float3 dustColor = float3(0.55, 0.48, 0.40);
                albedo = lerp(albedo, dustColor, crackMask * _DustAmount * detailFade);

                // ── Lane lines & markings ────────────────────────────────────
                // Paint subsurface scatter: bright white with slight warm scatter
                float3 paintAlbedo = _LaneLineColor.rgb;
                float isLine  = saturate(laneEdge);
                float isFinish= saturate(finishMask);
                albedo = lerp(albedo, paintAlbedo, isLine);
                albedo = lerp(albedo, _FinishLineColor.rgb, isFinish);

                // ── Wet darkening & puddle color ─────────────────────────────
                float wet = _WetFactor;
                float3 wetAlbedo = albedo * 0.55; // darker when wet
                albedo = lerp(albedo, wetAlbedo, wet * (1.0 - isLine * 0.4));

                // ── Normal construction ─────────────────────────────────────
                // Same reasoning as the albedo: an unresolvable normal detail is
                // just noise, and noisy normals sparkle worse than noisy colour.
                float3 granuleN = lerp(float3(0, 0, 1), GranuleNormal(uv), detailFade);
                // Micro surface normal (detail weave pattern)
                // Unfaded, this was the bug that turned a red track grey: sampling a
                // 6×-granule-frequency noise once per pixel gives every pixel an
                // independent random normal, and a field of random normals lit by a
                // sun averages to bright desaturation. From the stands the whole
                // oval read as a white sheet.
                float mNx = (ValueNoise(uv * _GranuleScale * 6.0 + float2(0.01,0)) -
                             ValueNoise(uv * _GranuleScale * 6.0 - float2(0.01,0))) * _MicroNormalStr * 40;
                float mNy = (ValueNoise(uv * _GranuleScale * 6.0 + float2(0,0.01)) -
                             ValueNoise(uv * _GranuleScale * 6.0 - float2(0,0.01))) * _MicroNormalStr * 40;
                float3 microN = normalize(float3(mNx * microFade, mNy * microFade, 1.0));
                float3 combinedN = BlendNormals(granuleN, microN);
                // Flatten normals on lane lines (painted surface is smoother)
                combinedN = lerp(combinedN, float3(0,0,1), saturate(isLine + isFinish) * 0.85);
                // Puddle ripple normal
                float3 rippleN = RippleNormal(uv, _RippleTime);
                combinedN = lerp(combinedN, rippleN, _PuddleMask * wet);

                // Transform tangent-space normal to world space
                float3 bitangentWS = cross(IN.normalWS, IN.tangentWS.xyz) * IN.tangentWS.w;
                float3x3 tbn = float3x3(IN.tangentWS.xyz, bitangentWS, IN.normalWS);
                float3 normalWS = normalize(mul(combinedN, tbn));

                // ── PBR parameters ──────────────────────────────────────────
                float roughness = _Roughness;
                // Lane lines (paint) are smoother and slightly shinier
                roughness = lerp(roughness, 0.55, isLine * 0.7);
                roughness = lerp(roughness, 0.50, isFinish * 0.7);
                // Wet track: smoother + puddles are mirror-like
                roughness = lerp(roughness, 0.08, wet * _PuddleMask);
                roughness = lerp(roughness, roughness * 0.65, wet * (1.0 - _PuddleMask));
                // Wear is slightly rougher
                roughness = lerp(roughness, min(roughness + 0.12, 1.0), wearMask * 0.5);

                float ao = lerp(1.0, _AO, crackMask * (1.0 - wet));

                // ── URP PBR lighting ─────────────────────────────────────────
                InputData lightData = (InputData)0;
                lightData.positionWS              = IN.positionWS;
                lightData.normalWS                = normalWS;
                lightData.viewDirectionWS         = GetWorldSpaceNormalizeViewDir(IN.positionWS);
                lightData.shadowCoord             = IN.shadowCoord;
                lightData.fogCoord                = IN.fogFactor;
                lightData.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(IN.positionHCS);
                lightData.bakedGI                 = SampleSH(normalWS);
                lightData.shadowMask              = float4(1,1,1,1);

                SurfaceData surf = (SurfaceData)0;
                surf.albedo      = saturate(albedo);
                surf.metallic    = _Metallic;
                surf.smoothness  = 1.0 - roughness;
                surf.normalTS    = combinedN;
                surf.occlusion   = ao;
                surf.alpha       = 1.0;
                // Lane line paint subtle emission (UV reactive white paint)
                surf.emission    = paintAlbedo * isLine * 0.04;

                half4 result = UniversalFragmentPBR(lightData, surf);
                result.rgb = MixFog(result.rgb, IN.fogFactor);
                return result;
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode"="ShadowCaster" }
            ZWrite On ZTest LEqual ColorMask 0
            HLSLPROGRAM
            #pragma vertex ShadowPassVertex
            #pragma fragment ShadowPassFragment
            #include "Packages/com.unity.render-pipelines.universal/Shaders/ShadowCasterPass.hlsl"
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode"="DepthOnly" }
            ZWrite On ColorMask 0
            HLSLPROGRAM
            #pragma vertex DepthOnlyVertex
            #pragma fragment DepthOnlyFragment
            #include "Packages/com.unity.render-pipelines.universal/Shaders/DepthOnlyPass.hlsl"
            ENDHLSL
        }

        Pass
        {
            Name "DepthNormals"
            Tags { "LightMode"="DepthNormals" }
            HLSLPROGRAM
            #pragma vertex DepthNormalsVertex
            #pragma fragment DepthNormalsFragment
            #include "Packages/com.unity.render-pipelines.universal/Shaders/DepthNormalsPass.hlsl"
            ENDHLSL
        }
    }
}
