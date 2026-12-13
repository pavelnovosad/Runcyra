Shader "RunCyra/PhotorealHumanSkinSSS"
{
    Properties
    {
        _BaseMap ("Skin Albedo (RGB) / Subdermal Map (A)", 2D) = "white" {}
        _NormalMap ("Skin Macro Normal Map", 2D) = "bump" {}
        _MicroPoreNormal ("Micro-Pore Normal Detail", 2D) = "bump" {}
        _MicroPoreTiling ("Micro-Pore Tiling Frequency", Float) = 24.0
        
        [Header(Subsurface Scattering (SSS))]
        _SubsurfaceColor ("Subdermal Blood Glow Tint", Color) = (0.85, 0.28, 0.18, 1.0)
        _SubsurfaceRadius ("Scattering Radius (mm)", Range(0, 5)) = 1.8
        _CurvatureScatter ("Curvature Silhouette Scattering", Range(0, 1)) = 0.55
        
        [Header(Dual Lobe Specular)]
        _EpidermalRoughness ("Epidermal Skin Roughness", Range(0.1, 0.9)) = 0.52
        _SebaceousOilyRoughness ("Sebaceous Clearcoat Roughness", Range(0.02, 0.4)) = 0.18
        _SpecularTint ("Specular Reflection Tint", Color) = (0.95, 0.95, 0.98, 1.0)
        
        [Header(Physical Exertion Sweat)]
        _SweatDropletNormal ("Sweat Droplet Normal Map", 2D) = "bump" {}
        _SweatIntensity ("Live Sweat Accumulation (0=Dry, 1=Soaked)", Range(0, 1)) = 0.0
        _SweatGlossBoost ("Sweat Specular Boost", Range(0, 1)) = 0.65
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" "Queue"="Geometry" }
        LOD 350

        Pass
        {
            Name "SkinForwardLit"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                float4 tangentOS  : TANGENT;
                float2 uv         : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 normalWS   : TEXCOORD1;
                float3 tangentWS  : TEXCOORD3;
                float3 bitangentWS: TEXCOORD4;
                float2 uv         : TEXCOORD2;
            };

            TEXTURE2D(_BaseMap);           SAMPLER(sampler_BaseMap);
            TEXTURE2D(_NormalMap);         SAMPLER(sampler_NormalMap);
            TEXTURE2D(_MicroPoreNormal);    SAMPLER(sampler_MicroPoreNormal);
            TEXTURE2D(_SweatDropletNormal); SAMPLER(sampler_SweatDropletNormal);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _SubsurfaceColor;
                float4 _SpecularTint;
                float _MicroPoreTiling;
                float _SubsurfaceRadius;
                float _CurvatureScatter;
                float _EpidermalRoughness;
                float _SebaceousOilyRoughness;
                float _SweatIntensity;
                float _SweatGlossBoost;
            CBUFFER_END

            Varyings vert(Attributes input)
            {
                Varyings output;
                VertexPositionInputs vertexInput = GetVertexPositionInputs(input.positionOS.xyz);
                VertexNormalInputs normalInput = GetVertexNormalInputs(input.normalOS, input.tangentOS);

                output.positionCS = vertexInput.positionCS;
                output.positionWS = vertexInput.positionWS;
                output.normalWS   = normalInput.normalWS;
                output.tangentWS  = normalInput.tangentWS;
                output.bitangentWS= normalInput.bitangentWS;
                output.uv         = TRANSFORM_TEX(input.uv, _BaseMap);
                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                // 1. Albedo and Subdermal Blood Layer
                half4 albedoTex = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv);
                half3 baseAlbedo = albedoTex.rgb;

                // 2. Normal Mapping with Micro-Pores and Sweat Droplets
                half3 macroNorm = UnpackNormal(SAMPLE_TEXTURE2D(_NormalMap, sampler_NormalMap, input.uv));
                half3 microNorm = UnpackNormal(SAMPLE_TEXTURE2D(_MicroPoreNormal, sampler_MicroPoreNormal, input.uv * _MicroPoreTiling));
                half3 sweatNorm = UnpackNormal(SAMPLE_TEXTURE2D(_SweatDropletNormal, sampler_SweatDropletNormal, input.uv * 18.0));

                half3 blendedNormalTS = normalize(macroNorm + microNorm * 0.45 + sweatNorm * (_SweatIntensity * 0.65));
                float3x3 TBN = float3x3(input.tangentWS, input.bitangentWS, input.normalWS);
                float3 N = normalize(mul(blendedNormalTS, TBN));
                float3 V = normalize(_WorldSpaceCameraPos - input.positionWS);

                // 3. Lighting & Subsurface Scattering (SSS)
                Light mainLight = GetMainLight(TransformWorldToShadowCoord(input.positionWS));
                float3 L = normalize(mainLight.direction);
                float3 H = normalize(L + V);

                float NdotL = dot(N, L);
                float NdotV = saturate(dot(N, V));
                float NdotH = saturate(dot(N, H));

                // Subsurface blood transmission (light wraps softly around shadow terminator)
                float sssWrap = saturate((NdotL + _CurvatureScatter) / (1.0 + _CurvatureScatter));
                half3 sssGlow = _SubsurfaceColor.rgb * (1.0 - sssWrap) * _SubsurfaceRadius * 0.35;
                half3 diffuseLight = baseAlbedo * (sssWrap * mainLight.shadowAttenuation) + sssGlow;

                // 4. Dual-Lobe Specular (Epidermal Base + Sebaceous Sweat Layer)
                float rough = lerp(_EpidermalRoughness, _SebaceousOilyRoughness, _SweatIntensity * _SweatGlossBoost);
                float alpha = rough * rough;
                float D = alpha / (PI * pow(pow(NdotH, 2.0) * (alpha * alpha - 1.0) + 1.0, 2.0)); // GGX Normal Distribution
                float F = 0.04 + (1.0 - 0.04) * pow(1.0 - saturate(dot(V, H)), 5.0); // Schlick Fresnel
                float specularTerm = (D * F) / max(4.0 * NdotL * NdotV, 0.001);

                half3 directSpecular = _SpecularTint.rgb * specularTerm * saturate(NdotL) * mainLight.color * mainLight.shadowAttenuation;
                half3 directDiffuse = diffuseLight * mainLight.color;
                half3 ambient = baseAlbedo * half3(0.24, 0.22, 0.28);

                half3 finalColor = directDiffuse + directSpecular + ambient;
                return half4(finalColor, 1.0);
            }
            ENDHLSL
        }
    }
}
