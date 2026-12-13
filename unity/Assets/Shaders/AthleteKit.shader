Shader "RunCyra/AthleteKit"
{
    // Athlete uniform shader:
    // – Primary/secondary team colours injected at runtime
    // – Number plate region (UV island) rendered with bib colour
    // – Micro-weave fabric normal
    // – Sweat/gloss accumulation over race progress
    // – Sponsor stripe patterns via procedural bands

    Properties
    {
        _PrimaryColor     ("Primary Color",     Color)      = (0.05, 0.38, 0.92, 1)
        _SecondaryColor   ("Secondary Color",   Color)      = (1, 1, 1, 1)
        _BibColor         ("Bib Color",         Color)      = (1, 1, 1, 1)
        _BibUVMin         ("Bib UV Min (XY)",   Vector)     = (0.35, 0.55, 0, 0)
        _BibUVMax         ("Bib UV Max (XY)",   Vector)     = (0.65, 0.80, 0, 0)
        _StripeWidthU     ("Stripe Width U",    Range(0,1)) = 0.18
        _StripeOffsetU    ("Stripe Offset U",   Range(0,1)) = 0.41
        _FabricScale      ("Fabric Scale",      Float)      = 120
        _FabricStrength   ("Fabric Normal Str", Range(0,2)) = 0.45
        _Smoothness       ("Base Smoothness",   Range(0,1)) = 0.25
        _SweatFactor      ("Sweat Factor",      Range(0,1)) = 0
        _EmissiveColor    ("Emissive (sponsor)",Color)      = (0,0,0,0)
        _HeartPulse       ("Heart Pulse",       Range(0,1)) = 0
        _VascularFlow     ("Vascular Flow",     Range(0,1)) = 0
        _WindShear        ("Wind Shear",        Range(0,1)) = 0
        _WrinkleFactor    ("Wrinkle Factor",    Range(0,1)) = 0
        _SkinStrain       ("Skin Strain",       Range(0,1)) = 0
        _AlbedoTex        ("Albedo Override",   2D)         = "white" {}

        // ── Mud Splattering (Phase 32) ──────────────────────────────────────
        _MudAmount        ("Mud Splatter Amount",   Range(0,1)) = 0
        _MudColor         ("Mud Splatter Color",    Color)      = (0.24, 0.16, 0.11, 1.0)
        _MudScale         ("Mud Splatter Scale",    Float)      = 22.0
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }
        LOD 150

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex   vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            TEXTURE2D(_AlbedoTex); SAMPLER(sampler_AlbedoTex);

            CBUFFER_START(UnityPerMaterial)
                float4 _PrimaryColor;
                float4 _SecondaryColor;
                float4 _BibColor;
                float4 _BibUVMin;
                float4 _BibUVMax;
                float4 _EmissiveColor;
                float4 _AlbedoTex_ST;
                float  _StripeWidthU;
                float  _StripeOffsetU;
                float  _FabricScale;
                float  _FabricStrength;
                float  _Smoothness;
                float  _SweatFactor;
                float  _HeartPulse;
                float  _VascularFlow;
                float  _WindShear;
                float  _WrinkleFactor;
                float  _SkinStrain;
                float  _MudAmount;
                float  _MudScale;
                float4 _MudColor;
            CBUFFER_END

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
                float3 tangentWS   : TEXCOORD3;
                float3 bitangentWS : TEXCOORD4;
                float4 shadowCoord : TEXCOORD5;
                float  fogFactor   : TEXCOORD6;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            // --- Math Noise Helpers for Procedural Textures ---
            float Hash1(float2 p) { return frac(sin(dot(p, float2(127.1,311.7)))*43758.5453); }
            float2 Hash2(float2 p)
            {
                p = float2(dot(p,float2(127.1,311.7)), dot(p,float2(269.5,183.3)));
                return frac(sin(p)*43758.5453);
            }

            float ValueNoise2(float2 p)
            {
                float2 i = floor(p), f = frac(p);
                float2 u = f*f*(3.0-2.0*f);
                return lerp(lerp(Hash1(i), Hash1(i+float2(1,0)), u.x),
                            lerp(Hash1(i+float2(0,1)), Hash1(i+float2(1,1)), u.x), u.y);
            }

            // Micro-weave normal from UV (no texture needed)
            float3 FabricNormal(float2 uv, float scale, float strength)
            {
                float2 p = uv * scale;
                float wx = sin(p.x * 6.2832) * cos(p.y * 6.2832 * 0.5);
                float wy = cos(p.x * 6.2832 * 0.5) * sin(p.y * 6.2832);
                return normalize(float3(wx * strength, wy * strength, 1.0));
            }

            // Procedural aerodynamic wrinkle normal (folds driven by relative wind shear & flutter)
            float3 WrinkleNormal(float2 uv, float windShear, float wrinkleFactor)
            {
                float2 p = uv * 32.0; // scale of wrinkles
                // Wavy folds aligned diagonally on the fabric
                float wave = sin(p.x * 3.1416 + p.y * 1.5708 + wrinkleFactor * 12.0) * cos(p.x * 0.6 - p.y * 1.8);
                float wx = wave * 0.65 * windShear;
                float wy = cos(p.y * 6.2832 + wrinkleFactor * 6.0) * 0.35 * windShear;
                return normalize(float3(wx, wy, 1.0));
            }

            Varyings vert(Attributes IN)
            {
                UNITY_SETUP_INSTANCE_ID(IN);
                Varyings OUT;
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(OUT);
                VertexPositionInputs pos = GetVertexPositionInputs(IN.positionOS.xyz);
                VertexNormalInputs   nrm = GetVertexNormalInputs(IN.normalOS, IN.tangentOS);
                OUT.positionHCS  = pos.positionCS;
                OUT.positionWS   = pos.positionWS;
                OUT.normalWS     = nrm.normalWS;
                OUT.tangentWS    = nrm.tangentWS;
                OUT.bitangentWS  = nrm.bitangentWS;
                OUT.uv           = IN.uv;
                OUT.shadowCoord  = GetShadowCoord(pos);
                OUT.fogFactor    = ComputeFogFactor(pos.positionCS.z);
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float2 uv = IN.uv;

                // --- Colour regions ---
                // Vertical sponsor stripe
                float inStripe = step(abs(uv.x - _StripeOffsetU), _StripeWidthU * 0.5);
                float3 baseCol = lerp(_PrimaryColor.rgb, _SecondaryColor.rgb, inStripe);

                // Bib (number plate) region
                float2 bibMn = _BibUVMin.xy, bibMx = _BibUVMax.xy;
                float inBib = step(bibMn.x, uv.x) * step(uv.x, bibMx.x)
                            * step(bibMn.y, uv.y) * step(uv.y, bibMx.y);
                baseCol = lerp(baseCol, _BibColor.rgb, inBib);

                // Optional albedo override (if a real texture is assigned)
                float4 texSample = SAMPLE_TEXTURE2D(_AlbedoTex, sampler_AlbedoTex, uv);
                // Blend only where texture deviates from white
                float texMask = dot(abs(texSample.rgb - 1.0), 0.333);
                baseCol = lerp(baseCol, texSample.rgb, saturate(texMask * 2.0));

                // Sweat: darken + raise smoothness
                baseCol = lerp(baseCol, baseCol * 0.75, _SweatFactor * 0.5);
                float smoothness = lerp(_Smoothness, 0.78, _SweatFactor * 0.6);
                // Wet highlights near highlights increase more
                smoothness = lerp(smoothness, 0.92, _SweatFactor * inStripe * 0.3);

                // Vascular blood flushing + muscle skin strain (reddish tint) based on flow, fatigue, and muscle contractions
                float3 vascularTint = float3(0.88, 0.06, 0.08); // high oxygen/fatigue vascular flow
                float activation = saturate(_VascularFlow * _SweatFactor + _SkinStrain * 0.35);
                baseCol = lerp(baseCol, baseCol * 0.88 + vascularTint * 0.12, activation);

                // Procedural mud/clay splatter (Phase 32)
                float mudNoise = ValueNoise2(uv * _MudScale);
                mudNoise = saturate(pow(mudNoise, 3.2) * 5.0);
                float legHeightMask = saturate((1.0 - uv.y) * 1.8);
                float finalMudMask = mudNoise * legHeightMask * _MudAmount;

                // Blend albedo and smoothness
                baseCol = lerp(baseCol, _MudColor.rgb, finalMudMask);
                float mudSmoothness = lerp(0.12, 0.85, _SweatFactor);
                smoothness = lerp(smoothness, mudSmoothness, finalMudMask);

                // --- Fabric normal (tangent space) ---
                float3 fabricN = FabricNormal(uv, _FabricScale, _FabricStrength);
                
                // --- Procedural wrinkles ---
                float3 wrinkleN = WrinkleNormal(uv, _WindShear, _WrinkleFactor);
                // Blend normals: normal fabric vs wind-pressed wrinkles
                float3 combinedN = normalize(lerp(fabricN, wrinkleN, _WrinkleFactor * 0.85));

                float3x3 TBN   = float3x3(IN.tangentWS, IN.bitangentWS, IN.normalWS);
                float3 normalWS = normalize(mul(combinedN, TBN));

                // --- PBR lighting ---
                InputData lightData = (InputData)0;
                lightData.positionWS           = IN.positionWS;
                lightData.normalWS             = normalWS;
                lightData.viewDirectionWS      = GetWorldSpaceNormalizeViewDir(IN.positionWS);
                lightData.shadowCoord          = IN.shadowCoord;
                lightData.fogCoord             = IN.fogFactor;
                lightData.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(IN.positionHCS);

                SurfaceData surf = (SurfaceData)0;
                surf.albedo      = baseCol;
                surf.metallic    = 0;
                surf.smoothness  = smoothness;
                surf.emission    = _EmissiveColor.rgb * inStripe * (1.0 + _HeartPulse * 2.0);
                surf.alpha       = 1;
                surf.normalTS    = combinedN;

                half4 result = UniversalFragmentPBR(lightData, surf);
                result.rgb   = MixFog(result.rgb, IN.fogFactor);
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
            #pragma vertex   ShadowPassVertex
            #pragma fragment ShadowPassFragment
            #include "Packages/com.unity.render-pipelines.universal/Shaders/ShadowCasterPass.hlsl"
            ENDHLSL
        }
    }
}
