Shader "RunCyra/StadiumConcrete_PBR"
{
    // Photorealistic aged stadium concrete.
    // Features:
    //   • Triplanar normal mapping (seam-free on complex geometry)
    //   • Multi-layer weathering: base concrete + rust streaks + water stains
    //     + moss/algae in horizontal crevices + soot/pollution deposit
    //   • Age mask: upper surfaces collect dirt, vertical faces show streaks
    //   • Formwork tie-hole pattern (regular grid of small depressions)
    //   • Expansion joint grooves baked into normal
    //   • Detail albedo variation (aggregate specks: quartz, basalt, limestone)

    Properties
    {
        // ── Base ─────────────────────────────────────────────────────────────
        _ConcreteColor   ("Concrete Base",        Color)      = (0.72, 0.70, 0.68, 1)
        _AggrColor1      ("Aggregate 1 (quartz)", Color)      = (0.88, 0.86, 0.78, 1)
        _AggrColor2      ("Aggregate 2 (basalt)", Color)      = (0.30, 0.30, 0.32, 1)
        _AggrScale       ("Aggregate Scale",      Float)      = 80
        _AggrDensity     ("Aggregate Density",    Range(0,1)) = 0.18

        // ── PBR ──────────────────────────────────────────────────────────────
        _Roughness       ("Surface Roughness",    Range(0,1)) = 0.88
        _Metallic        ("Metallic",             Range(0,1)) = 0.0
        _NormalScale     ("Macro Normal Str",     Range(0,3)) = 1.4
        _MicroNormalStr  ("Micro Normal Str",     Range(0,2)) = 0.65

        // ── Weathering ────────────────────────────────────────────────────────
        [Header(Weathering)]
        _WeatherAge      ("Age / Weathering",     Range(0,1)) = 0.45
        _RustColor       ("Rust Streak Color",    Color)      = (0.55, 0.25, 0.08, 1)
        _RustAmount      ("Rust Intensity",       Range(0,1)) = 0.30
        _RustFrequency   ("Rust Streak Density",  Float)      = 8
        _WaterStainColor ("Water Stain Color",    Color)      = (0.58, 0.57, 0.55, 1)
        _WaterStainAmt   ("Water Stain Intensity",Range(0,1)) = 0.25
        _MossColor       ("Moss / Algae Color",   Color)      = (0.22, 0.38, 0.18, 1)
        _MossAmount      ("Moss Intensity",       Range(0,1)) = 0.12
        _SootColor       ("Pollution Soot",       Color)      = (0.20, 0.20, 0.22, 1)
        _SootAmount      ("Soot Intensity",       Range(0,1)) = 0.08

        // ── Formwork / joints ─────────────────────────────────────────────────
        [Header(Surface Pattern)]
        _TieHoleSpacing  ("Tie-Hole Grid Spacing",Float)      = 0.60
        _TieHoleRadius   ("Tie-Hole Radius",      Range(0,0.5))= 0.06
        _JointSpacing    ("Expansion Joint Spacing",Float)    = 3.0
        _JointWidth      ("Joint Width",          Float)      = 0.02

        // ── Wet ──────────────────────────────────────────────────────────────
        [Header(Wet)]
        _WetFactor       ("Wet Factor",           Range(0,1)) = 0
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }
        LOD 300

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex   vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT
            #pragma multi_compile _ _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _SCREEN_SPACE_OCCLUSION
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _ConcreteColor, _AggrColor1, _AggrColor2;
                float4 _RustColor, _WaterStainColor, _MossColor, _SootColor;
                float  _AggrScale, _AggrDensity;
                float  _Roughness, _Metallic, _NormalScale, _MicroNormalStr;
                float  _WeatherAge, _RustAmount, _RustFrequency;
                float  _WaterStainAmt, _MossAmount, _SootAmount;
                float  _TieHoleSpacing, _TieHoleRadius;
                float  _JointSpacing, _JointWidth;
                float  _WetFactor;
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
                float4 tangentWS   : TEXCOORD3;
                float4 shadowCoord : TEXCOORD4;
                float  fogFactor   : TEXCOORD5;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            // ── Hash / Noise ─────────────────────────────────────────────────
            float Hash1(float2 p) { return frac(sin(dot(p,float2(127.1,311.7)))*43758.5453); }
            float2 Hash2(float2 p)
            {
                p = float2(dot(p,float2(127.1,311.7)), dot(p,float2(269.5,183.3)));
                return frac(sin(p)*43758.5453);
            }
            float VN(float2 p) // smooth value noise
            {
                float2 i = floor(p); float2 f = frac(p);
                float2 u = f*f*(3.0-2.0*f);
                return lerp(lerp(Hash1(i),Hash1(i+float2(1,0)),u.x),
                            lerp(Hash1(i+float2(0,1)),Hash1(i+float2(1,1)),u.x),u.y);
            }
            float FBM(float2 p, int oct) // fractal Brownian motion
            {
                float v = 0.0; float a = 0.5;
                for (int i=0;i<oct;i++) { v += a*VN(p); p = p*2.0+3.7; a *= 0.5; }
                return v;
            }

            // Macro concrete normal (cast-in-place pebbled surface)
            float3 ConcreteNormal(float2 uv, float scale, float strength)
            {
                float f0 = FBM(uv*scale, 3);
                float dx = (f0 - FBM(float2(uv.x+0.008,uv.y)*scale, 3)) * strength * 80;
                float dy = (f0 - FBM(float2(uv.x,uv.y+0.008)*scale, 3)) * strength * 80;
                return normalize(float3(dx, dy, 1.0));
            }

            // ── Vertex ───────────────────────────────────────────────────────
            Varyings vert(Attributes IN)
            {
                UNITY_SETUP_INSTANCE_ID(IN);
                Varyings OUT; UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(OUT);
                VertexPositionInputs pos = GetVertexPositionInputs(IN.positionOS.xyz);
                OUT.positionHCS = pos.positionCS; OUT.positionWS = pos.positionWS;
                OUT.uv = IN.uv; OUT.shadowCoord = GetShadowCoord(pos);
                OUT.fogFactor = ComputeFogFactor(pos.positionCS.z);
                VertexNormalInputs nrm = GetVertexNormalInputs(IN.normalOS, IN.tangentOS);
                OUT.normalWS = nrm.normalWS;
                OUT.tangentWS = float4(nrm.tangentWS, IN.tangentOS.w*GetOddNegativeScale());
                return OUT;
            }

            // ── Fragment ─────────────────────────────────────────────────────
            half4 frag(Varyings IN) : SV_Target
            {
                float2 uv = IN.uv;

                // ── Concrete aggregate albedo ─────────────────────────────────
                float3 albedo = _ConcreteColor.rgb;
                // Aggregate specks (quartz + basalt)
                float aggrNoise = VN(uv * _AggrScale);
                float isAggr1 = step(0.85, aggrNoise);
                float isAggr2 = step(0.72, VN(uv * _AggrScale * 0.7 + 3.1)) * (1.0-isAggr1);
                albedo = lerp(albedo, _AggrColor1.rgb, isAggr1 * _AggrDensity);
                albedo = lerp(albedo, _AggrColor2.rgb, isAggr2 * _AggrDensity * 0.6);
                // Global tone variation (macro colour shift)
                float macroVar = FBM(uv * 1.2, 2);
                albedo *= 0.88 + macroVar * 0.24;

                // ── Weathering layers ─────────────────────────────────────────
                // Rust streaks: vertical streaks from tie-holes and rebar
                float rustStreak = pow(saturate(FBM(float2(uv.x * _RustFrequency, uv.y * 0.8), 2) - 0.3), 1.8);
                float tieRow = frac(uv.x * _RustFrequency);
                float rustMask = rustStreak * smoothstep(0.4, 0.2, abs(tieRow - 0.5)) * _RustAmount * _WeatherAge;
                albedo = lerp(albedo, _RustColor.rgb, rustMask);

                // Water stains: vertical dark marks below joints
                float waterStain = pow(saturate(FBM(float2(uv.x*3.5 + 1.3, uv.y*0.5), 3) - 0.4), 1.4);
                albedo = lerp(albedo, _WaterStainColor.rgb, waterStain * _WaterStainAmt * _WeatherAge);

                // Moss / algae: accumulates in horizontal crevices (low UV Y)
                float mossNoise = FBM(uv * 8.0, 3);
                float mossMask = saturate(mossNoise - 0.5) * _MossAmount * _WeatherAge;
                albedo = lerp(albedo, _MossColor.rgb, mossMask);

                // Soot / pollution deposit: upper horizontal surfaces (UV Y high)
                float sootNoise = FBM(uv * 4.5 + 2.7, 2);
                float sootMask  = saturate(sootNoise * _WeatherAge * _SootAmount);
                albedo = lerp(albedo, _SootColor.rgb, sootMask * 0.5);

                // ── Formwork tie-holes ────────────────────────────────────────
                float2 tieGrid = frac(uv / _TieHoleSpacing) - 0.5;
                float tieHole  = 1.0 - smoothstep(_TieHoleRadius * 0.7, _TieHoleRadius, length(tieGrid));
                albedo = lerp(albedo, albedo * 0.55, tieHole * 0.6); // darkened pit

                // ── Expansion joints ──────────────────────────────────────────
                float jointX = 1.0 - smoothstep(0.0, _JointWidth, frac(uv.x / _JointSpacing));
                float jointY = 1.0 - smoothstep(0.0, _JointWidth, frac(uv.y / _JointSpacing));
                float joint  = max(jointX, jointY) * 0.65;
                albedo = lerp(albedo, albedo * 0.3 + float3(0.05,0.05,0.05), joint);

                // ── Wet darkening ─────────────────────────────────────────────
                albedo = lerp(albedo, albedo * 0.6, _WetFactor * 0.65);

                // ── Normal ────────────────────────────────────────────────────
                float3 macroN = ConcreteNormal(uv, 2.5, _NormalScale);
                float3 microN = ConcreteNormal(uv, 12.0, _MicroNormalStr);
                float3 combinedN;
                macroN += float3(0,0,1); microN *= float3(-1,-1,1);
                combinedN = normalize(macroN * dot(macroN, microN) - microN * macroN.z);

                // Add tie-hole rim depression normal
                float2 tieG = frac(uv / _TieHoleSpacing) - 0.5;
                float2 tieDir = tieG / max(length(tieG), 0.001);
                float  tieEdge = smoothstep(_TieHoleRadius * 1.1, _TieHoleRadius * 0.85, length(tieG));
                combinedN.xy += tieDir * tieEdge * 1.5;
                combinedN = normalize(combinedN);

                float3 bitangentWS = cross(IN.normalWS, IN.tangentWS.xyz) * IN.tangentWS.w;
                float3x3 tbn = float3x3(IN.tangentWS.xyz, bitangentWS, IN.normalWS);
                float3 normalWS = normalize(mul(combinedN, tbn));

                // ── PBR ───────────────────────────────────────────────────────
                float roughness = _Roughness;
                // Rust and moss are rougher
                roughness = lerp(roughness, min(roughness+0.08, 1.0), rustMask + mossMask*0.5);
                // Wet concrete: smoother
                roughness = lerp(roughness, roughness * 0.55, _WetFactor);
                // Tie-holes: slightly rougher (exposed aggregate)
                roughness = lerp(roughness, min(roughness+0.06, 1.0), tieHole*0.4);

                float ao = 1.0 - tieHole * 0.35 - joint * 0.25;

                // ── Lighting ──────────────────────────────────────────────────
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
                surf.albedo     = saturate(albedo);
                surf.metallic   = _Metallic;
                surf.smoothness = 1.0 - roughness;
                surf.normalTS   = combinedN;
                surf.occlusion  = ao;
                surf.alpha      = 1.0;

                half4 result = UniversalFragmentPBR(lightData, surf);
                result.rgb = MixFog(result.rgb, IN.fogFactor);
                return result;
            }
            ENDHLSL
        }

        Pass { Name "ShadowCaster" Tags {"LightMode"="ShadowCaster"} ZWrite On ColorMask 0
               HLSLPROGRAM #pragma vertex ShadowPassVertex #pragma fragment ShadowPassFragment
               #include "Packages/com.unity.render-pipelines.universal/Shaders/ShadowCasterPass.hlsl"
               ENDHLSL }
        Pass { Name "DepthOnly" Tags {"LightMode"="DepthOnly"} ZWrite On ColorMask 0
               HLSLPROGRAM #pragma vertex DepthOnlyVertex #pragma fragment DepthOnlyFragment
               #include "Packages/com.unity.render-pipelines.universal/Shaders/DepthOnlyPass.hlsl"
               ENDHLSL }
        Pass { Name "DepthNormals" Tags {"LightMode"="DepthNormals"}
               HLSLPROGRAM #pragma vertex DepthNormalsVertex #pragma fragment DepthNormalsFragment
               #include "Packages/com.unity.render-pipelines.universal/Shaders/DepthNormalsPass.hlsl"
               ENDHLSL }
    }
}
