Shader "RunCyra/RainWetSurface"
{
    // Overlay shader for any surface in rain/wet weather
    // Apply as a second material layer or blend into base material via _WetFactor
    // – Procedural ripple rings (animated concentric normals)
    // – Puddle accumulation mask driven by surface height/AO
    // – Darkened albedo + high smoothness
    // – Foam/splash particles at impact centres

    Properties
    {
        _BaseColor      ("Dry Color",           Color)      = (0.5, 0.5, 0.5, 1)
        _WetColor       ("Wet Color Mult",      Color)      = (0.62, 0.62, 0.62, 1)
        _WetFactor      ("Wet Factor",          Range(0,1)) = 0
        _RippleScale    ("Ripple Scale",        Float)      = 4.0
        _RippleSpeed    ("Ripple Speed",        Float)      = 1.2
        _RippleStrength ("Ripple Normal Str",   Range(0,2)) = 0.6
        _RippleCount    ("Ripple Count",        Float)      = 3
        _PuddleContrast ("Puddle Contrast",     Range(1,8)) = 3.5
        _Smoothness     ("Dry Smoothness",      Range(0,1)) = 0.25
        _WetSmoothness  ("Wet Smoothness",      Range(0,1)) = 0.92
        _Metallic       ("Metallic",            Range(0,1)) = 0
        _NormalMap      ("Base Normal",         2D)         = "bump" {}
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }
        LOD 200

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

            TEXTURE2D(_NormalMap); SAMPLER(sampler_NormalMap);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor;
                float4 _WetColor;
                float4 _NormalMap_ST;
                float  _WetFactor;
                float  _RippleScale;
                float  _RippleSpeed;
                float  _RippleStrength;
                float  _RippleCount;
                float  _PuddleContrast;
                float  _Smoothness;
                float  _WetSmoothness;
                float  _Metallic;
            CBUFFER_END

            struct Attributes { float4 pos:POSITION; float3 nrm:NORMAL; float4 tan:TANGENT; float2 uv:TEXCOORD0; };
            struct Varyings
            {
                float4 posHCS  : SV_POSITION;
                float3 posWS   : TEXCOORD0;
                float3 nrmWS   : TEXCOORD1;
                float3 tanWS   : TEXCOORD2;
                float3 bitWS   : TEXCOORD3;
                float2 uv      : TEXCOORD4;
                float4 shadow  : TEXCOORD5;
                float  fog     : TEXCOORD6;
            };

            // Animated concentric ripple rings
            float3 RippleNormal(float2 uv, float time, float scale, float speed, float strength, float count)
            {
                float3 N = float3(0,0,1);
                [unroll]
                for(float i = 0; i < count; i++)
                {
                    // Each ripple origin is offset
                    float2 seed = float2(i * 3.71 + 1.2, i * 5.13 + 0.4);
                    float2 center = frac(seed) * scale;
                    float2 delta  = uv * scale - center;
                    float  dist   = length(delta);
                    float  phase  = dist - time * speed + i * 2.1;
                    float  ring   = sin(phase * 6.2832) * exp(-dist * 0.8);
                    float  fade   = saturate(1.0 - dist * 0.5) * saturate(time * speed - dist);
                    float2 grad   = normalize(delta + 0.001) * ring * strength * fade;
                    N.xy         += grad;
                }
                return normalize(N);
            }

            Varyings vert(Attributes IN)
            {
                Varyings OUT;
                VertexPositionInputs vp = GetVertexPositionInputs(IN.pos.xyz);
                VertexNormalInputs   vn = GetVertexNormalInputs(IN.nrm, IN.tan);
                OUT.posHCS = vp.positionCS;
                OUT.posWS  = vp.positionWS;
                OUT.nrmWS  = vn.normalWS;
                OUT.tanWS  = vn.tangentWS;
                OUT.bitWS  = vn.bitangentWS;
                OUT.uv     = IN.uv;
                OUT.shadow = GetShadowCoord(vp);
                OUT.fog    = ComputeFogFactor(vp.positionCS.z);
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                // Puddle accumulation: low-frequency noise as height proxy
                float2 puddleUV = IN.uv * 2.3;
                float ph = sin(puddleUV.x * 4.1) * cos(puddleUV.y * 3.7) * 0.5 + 0.5;
                ph += sin(puddleUV.x * 8.3 + 1.1) * cos(puddleUV.y * 7.6 + 2.2) * 0.25;
                ph  = saturate(ph);
                float puddleMask = saturate(pow(ph, _PuddleContrast) * _WetFactor * 2.0);

                // Base normal
                float3 baseN = UnpackNormal(SAMPLE_TEXTURE2D(_NormalMap, sampler_NormalMap, IN.uv));

                // Ripple normal (only in puddles)
                float3 rippleN = RippleNormal(IN.uv, _Time.y, _RippleScale,
                                              _RippleSpeed, _RippleStrength, _RippleCount);
                float3 normalTS = lerp(baseN, rippleN, puddleMask);

                float3x3 TBN = float3x3(IN.tanWS, IN.bitWS, IN.nrmWS);
                float3 nWS   = normalize(mul(normalTS, TBN));

                // Albedo: dry→wet darkening
                float3 albedo = lerp(_BaseColor.rgb, _WetColor.rgb * _BaseColor.rgb, puddleMask);

                // Smoothness
                float smooth = lerp(_Smoothness, _WetSmoothness, puddleMask);

                InputData ld = (InputData)0;
                ld.positionWS           = IN.posWS;
                ld.normalWS             = nWS;
                ld.viewDirectionWS      = GetWorldSpaceNormalizeViewDir(IN.posWS);
                ld.shadowCoord          = IN.shadow;
                ld.fogCoord             = IN.fog;
                ld.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(IN.posHCS);

                SurfaceData sd = (SurfaceData)0;
                sd.albedo     = albedo;
                sd.metallic   = _Metallic;
                sd.smoothness = smooth;
                sd.alpha      = 1;
                sd.normalTS   = normalTS;

                half4 result = UniversalFragmentPBR(ld, sd);
                result.rgb   = MixFog(result.rgb, IN.fog);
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
