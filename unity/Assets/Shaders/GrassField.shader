Shader "RunCyra/GrassField"
{
    // Procedural grass — MOBILE COMPATIBLE (vertex shader only, no geometry stage).
    //
    // Works with GrassFieldMeshBuilder.cs which pre-bakes 7-vertex bent-quad blades
    // into a Mesh. Per-blade data is encoded in UV channels at build time:
    //   UV0.xy = (lateral position -1..1, normalised height 0..1)
    //   UV1.xy = (per-blade random 0..1, row wave phase)
    //   UV2.xy = blade root XZ in object space
    //
    // Features:
    //   • Per-blade random phase offset and height variation
    //   • Two-layer wind (gust envelope + high-freq turbulence)
    //   • Height-based root-to-tip colour gradient
    //   • Thin-material subsurface translucency
    //   • Wet darkening and reflectance boost
    //   • Distance LOD colour flattten

    Properties
    {
        [Header(Colour)]
        _BaseColor      ("Root Colour",         Color)        = (0.08, 0.28, 0.06, 1)
        _TipColor       ("Tip Colour",          Color)        = (0.40, 0.72, 0.20, 1)
        _DryColor       ("Dry / Worn Colour",   Color)        = (0.55, 0.50, 0.18, 1)
        _DryMask        ("Dry Mask (R=worn)",   2D)           = "black" {}

        [Header(Blade)]
        _BladeHeight    ("Max Blade Height",    Float)        = 0.12
        _HeightVariance ("Height Variance",     Range(0,1))   = 0.35
        _BladeForward   ("Forward Lean",        Float)        = 0.04
        _BladeCurve     ("Blade Curve",         Range(1,4))   = 2.0

        [Header(Wind)]
        _WindStrength   ("Wind Strength",       Float)        = 0.06
        _WindFreq       ("Wind Frequency",      Float)        = 1.8
        _WindDir        ("Wind Direction",      Vector)       = (1, 0, 0.3, 0)
        _WindTurbulence ("Turbulence",          Float)        = 0.4
        _WindGustFreq   ("Gust Frequency",      Float)        = 0.3

        [Header(Surface)]
        _Smoothness     ("Smoothness",          Range(0,1))   = 0.08
        _Translucency   ("Translucency",        Range(0,1))   = 0.55
        _WetFactor      ("Wet Factor",          Range(0,1))   = 0.0

        [Header(LOD)]
        _LODDistance    ("LOD Fade Start (m)",  Float)        = 25.0
        _LODRange       ("LOD Fade Range (m)",  Float)        = 10.0
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" "Queue"="Geometry" }
        LOD 200
        Cull Off

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex   vert
            #pragma fragment frag
            #pragma target   3.0

            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor, _TipColor, _DryColor;
                float4 _WindDir;
                float4 _DryMask_ST;
                float  _BladeHeight, _HeightVariance, _BladeForward, _BladeCurve;
                float  _WindStrength, _WindFreq, _WindTurbulence, _WindGustFreq;
                float  _Smoothness, _Translucency, _WetFactor;
                float  _LODDistance, _LODRange;
            CBUFFER_END
            TEXTURE2D(_DryMask); SAMPLER(sampler_DryMask);

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                float2 uv0        : TEXCOORD0;  // (bladeX, height01)
                float2 uv1        : TEXCOORD1;  // (random01, rowPhase)
                float2 uv2        : TEXCOORD2;  // blade root XZ (object space)
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float2 uv0         : TEXCOORD0;
                float2 dryUV       : TEXCOORD1;
                float3 positionWS  : TEXCOORD2;
                float3 normalWS    : TEXCOORD3;
                float4 shadowCoord : TEXCOORD4;
                float  fogFactor   : TEXCOORD5;
                float  lodFade     : TEXCOORD6;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            float GrassHash(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }
            float GrassVN(float2 p)
            {
                float2 i = floor(p), f = frac(p);
                float2 u = f*f*(3.0-2.0*f);
                return lerp(lerp(GrassHash(i),             GrassHash(i+float2(1,0)), u.x),
                            lerp(GrassHash(i+float2(0,1)), GrassHash(i+float2(1,1)), u.x), u.y);
            }

            Varyings vert(Attributes IN)
            {
                UNITY_SETUP_INSTANCE_ID(IN);
                Varyings OUT;
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(OUT);

                float h01     = IN.uv0.y;
                float rand01  = IN.uv1.x;
                float rowPhase= IN.uv1.y;

                // Wind (no texture lookup — analytic noise)
                float3 rootWS = TransformObjectToWorld(float3(IN.uv2.x, 0, IN.uv2.y));
                float  seed   = dot(rootWS.xz, float2(0.31, 0.72));
                float  gust   = GrassVN(float2(seed * 0.12 + _Time.y * _WindGustFreq, 0.5));
                float  turb   = GrassVN(float2(seed * 0.85 + _Time.y * _WindFreq * 1.8, 1.3)) * _WindTurbulence;
                float  wave   = sin(_Time.y * _WindFreq + rowPhase * 6.28 + rand01 * 3.14) * 0.5 + 0.5;
                float  windAmt = (gust * 0.6 + turb * 0.25 + wave * 0.15) * _WindStrength;
                // Cubic falloff: root stays fixed, tip bends most
                float  windBend = windAmt * pow(h01, _BladeCurve);
                float3 windDir  = normalize(float3(_WindDir.x, 0, _WindDir.z));
                float3 windVec  = windDir * windBend;

                float3 posWS = TransformObjectToWorld(IN.positionOS.xyz) + windVec;

                // LOD: scale Y toward ground beyond distance threshold
                float camDist = length(GetCameraPositionWS() - posWS);
                float lodFade = 1.0 - saturate((camDist - _LODDistance) / max(_LODRange, 0.001));
                float rootWY  = TransformObjectToWorld(float3(IN.uv2.x, 0, IN.uv2.y)).y;
                posWS.y = lerp(rootWY, posWS.y, saturate(lodFade + (1.0 - h01)));
                OUT.lodFade = lodFade;

                OUT.positionWS  = posWS;
                OUT.positionHCS = TransformWorldToHClip(posWS);

                // Normal: up-tilted at tip for translucency
                float3 nWS = normalize(TransformObjectToWorldNormal(IN.normalOS));
                nWS = normalize(lerp(nWS, float3(0,1,0), h01 * 0.45));
                OUT.normalWS = nWS;

                OUT.uv0     = IN.uv0;
                OUT.dryUV   = TRANSFORM_TEX(IN.uv2, _DryMask);

                VertexPositionInputs vpi = GetVertexPositionInputs(IN.positionOS.xyz);
                OUT.shadowCoord = GetShadowCoord(vpi);
                OUT.fogFactor   = ComputeFogFactor(OUT.positionHCS.z);
                return OUT;
            }

            half4 frag(Varyings IN, bool isFront : SV_IsFrontFace) : SV_Target
            {
                float h01 = IN.uv0.y;

                // Colour gradient root→tip
                float3 col = lerp(_BaseColor.rgb, _TipColor.rgb, h01 * h01);

                // Dry overlay
                float dry = SAMPLE_TEXTURE2D(_DryMask, sampler_DryMask, IN.dryUV).r;
                col = lerp(col, _DryColor.rgb, dry * 0.7);

                // LOD colour flatten
                float3 midCol = lerp(_BaseColor.rgb, _TipColor.rgb, 0.5);
                col = lerp(midCol, col, IN.lodFade);

                // Wet darken
                col *= lerp(1.0, 0.72, _WetFactor * 0.6);

                // Lighting
                float3 normalWS = isFront ? IN.normalWS : -IN.normalWS;
                Light  mainLight = GetMainLight(IN.shadowCoord);
                float  NdotL     = dot(normalWS, mainLight.direction);

                // Thin translucency wrap
                float transL = saturate(-NdotL + _Translucency * 0.7);
                float3 ambient = SampleSH(normalWS) * col;
                float3 diffuse = mainLight.color * mainLight.shadowAttenuation
                               * col * (saturate(NdotL) + transL * _Translucency);

                // Wet specular highlight
                float3 viewDir = GetWorldSpaceNormalizeViewDir(IN.positionWS);
                float3 halfVec = normalize(mainLight.direction + viewDir);
                float  sm      = lerp(_Smoothness, _Smoothness + 0.35, _WetFactor);
                float  spec    = pow(saturate(dot(normalWS, halfVec)), max(1.0, sm * 300.0))
                               * _WetFactor * 0.5;
                float3 result = ambient + diffuse + mainLight.color * spec;
                result = MixFog(result, IN.fogFactor);
                return half4(result, 1.0);
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode"="ShadowCaster" }
            ZWrite On ColorMask 0 Cull Off

            HLSLPROGRAM
            #pragma vertex   ShadowVert
            #pragma fragment ShadowFrag
            #pragma target   3.0
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _WindDir;
                float  _WindStrength, _WindFreq, _WindGustFreq, _WindTurbulence;
                float  _BladeHeight, _HeightVariance, _BladeForward, _BladeCurve;
                float4 _BaseColor, _TipColor, _DryColor; float4 _DryMask_ST;
                float  _Smoothness, _Translucency, _WetFactor, _LODDistance, _LODRange;
            CBUFFER_END

            struct Attr { float4 positionOS:POSITION; float2 uv1:TEXCOORD1; float2 uv2:TEXCOORD2; };
            struct Vary { float4 positionHCS:SV_POSITION; };

            float GH(float2 p){return frac(sin(dot(p,float2(127.1,311.7)))*43758.5);}
            float GV(float2 p){float2 i=floor(p),f=frac(p),u=f*f*(3.-2.*f);
                return lerp(lerp(GH(i),GH(i+float2(1,0)),u.x),lerp(GH(i+float2(0,1)),GH(i+float2(1,1)),u.x),u.y);}

            Vary ShadowVert(Attr IN)
            {
                Vary O;
                float3 rootWS = TransformObjectToWorld(float3(IN.uv2.x,0,IN.uv2.y));
                float  seed   = dot(rootWS.xz, float2(0.31,0.72));
                float  gust   = GV(float2(seed*0.12 + _Time.y*_WindGustFreq, 0.5));
                float3 windVec = normalize(float3(_WindDir.x,0,_WindDir.z)) * gust * _WindStrength;
                float3 posWS  = TransformObjectToWorld(IN.positionOS.xyz) + windVec;
                O.positionHCS = TransformWorldToHClip(posWS);
                return O;
            }
            half4 ShadowFrag(Vary IN):SV_Target { return 0; }
            ENDHLSL
        }

        Pass { Name "DepthOnly" Tags {"LightMode"="DepthOnly"} ZWrite On ColorMask 0 Cull Off
               HLSLPROGRAM #pragma vertex DV #pragma fragment DF #pragma target 3.0
               #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
               struct A{float4 p:POSITION;}; struct V{float4 p:SV_POSITION;};
               V DV(A i){V o;o.p=TransformObjectToHClip(i.p.xyz);return o;}
               half4 DF(V i):SV_Target{return 0;}
               ENDHLSL }
    }
}
