Shader "RunCyra/AnisotropicAthleticTartan"
{
    Properties
    {
        [Header(Base PBR Textures)]
        _BaseMap("Base Color (RGB) Roughness (A)", 2D) = "white" {}
        _BaseColor("Color Tint", Color) = (0.102, 0.325, 0.549, 1.0) // Terracotta / Electric Blue
        _MaskMap("Mask Map (R:Metallic, G:AO, B:Detail, A:Smoothness)", 2D) = "white" {}
        _BumpMap("Normal Map", 2D) = "bump" {}
        _BumpScale("Normal Scale", Range(0.0, 2.0)) = 1.0

        [Header(Anisotropic Micro Structure)]
        _AnisotropyStrength("Anisotropy Strength", Range(0.0, 1.0)) = 0.65
        _AnisotropyRoughnessX("Anisotropy Roughness X (Along Track)", Range(0.01, 1.0)) = 0.25
        _AnisotropyRoughnessY("Anisotropy Roughness Y (Cross Track)", Range(0.01, 1.0)) = 0.65
        _GrainTiling("Micro-Grain Tiling", Float) = 120.0
        _MicroGrooveStrength("Micro-Groove Normal Depth", Range(0.0, 1.0)) = 0.35

        [Header(Weather and Rain Wetness)]
        _RainPuddleWetness("Rain Puddle Wetness", Range(0.0, 1.0)) = 0.0
        _PuddleMask("Puddle Distribution Mask", 2D) = "white" {}
        _WearMask("Lane Wear Factor", Range(0.0, 1.0)) = 0.0

        [Header(Fallback PBR Inputs)]
        _Metallic("Metallic Fallback", Range(0.0, 1.0)) = 0.0
        _Smoothness("Smoothness Fallback", Range(0.0, 1.0)) = 0.25
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" "RenderPipeline" = "UniversalPipeline" "Queue" = "Geometry" }
        LOD 300

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForward" }

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile _ _SHADOWS_SOFT
            #pragma multi_compile _ _FORWARD_PLUS

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS   : POSITION;
                float3 normalOS     : NORMAL;
                float4 tangentOS    : TANGENT;
                float2 uv           : TEXCOORD0;
                float4 color        : COLOR;
            };

            struct Varyings
            {
                float4 positionCS   : SV_POSITION;
                float3 positionWS   : TEXCOORD1;
                float3 normalWS     : NORMAL;
                float3 tangentWS    : TEXCOORD3;
                float3 bitangentWS  : TEXCOORD4;
                float2 uv           : TEXCOORD0;
                float4 color        : COLOR;
            };

            TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
            TEXTURE2D(_MaskMap); SAMPLER(sampler_MaskMap);
            TEXTURE2D(_BumpMap); SAMPLER(sampler_BumpMap);
            TEXTURE2D(_PuddleMask); SAMPLER(sampler_PuddleMask);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _BaseColor;
                float _AnisotropyStrength;
                float _AnisotropyRoughnessX;
                float _AnisotropyRoughnessY;
                float _GrainTiling;
                float _MicroGrooveStrength;
                float _RainPuddleWetness;
                float _WearMask;
                float _BumpScale;
                float _Metallic;
                float _Smoothness;
            CBUFFER_END

            Varyings vert(Attributes input)
            {
                Varyings output;
                VertexPositionInputs posInputs = GetVertexPositionInputs(input.positionOS.xyz);
                VertexNormalInputs normInputs = GetVertexNormalInputs(input.normalOS, input.tangentOS);

                output.positionCS   = posInputs.positionCS;
                output.positionWS   = posInputs.positionWS;
                output.normalWS     = normInputs.normalWS;
                output.tangentWS    = normInputs.tangentWS;
                output.bitangentWS  = normInputs.bitangentWS;
                output.uv           = TRANSFORM_TEX(input.uv, _BaseMap);
                output.color        = input.color;
                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                // Sample PBR Textures
                half4 albedoSample = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv) * _BaseColor;
                half4 maskSample = SAMPLE_TEXTURE2D(_MaskMap, sampler_MaskMap, input.uv);
                half4 normalSample = SAMPLE_TEXTURE2D(_BumpMap, sampler_BumpMap, input.uv);
                half puddleSample = SAMPLE_TEXTURE2D(_PuddleMask, sampler_PuddleMask, input.uv * 4.0).r;

                // Tangent-space Micro-groove normal perturbation
                float microGroove = sin(input.uv.y * _GrainTiling * 6.2831853) * _MicroGrooveStrength;
                float3 unpackedNormal = UnpackNormalScale(normalSample, _BumpScale);
                unpackedNormal.y += microGroove * (1.0 - _RainPuddleWetness);

                float3x3 tangentToWorld = float3x3(input.tangentWS, input.bitangentWS, input.normalWS);
                float3 N = normalize(mul(unpackedNormal, tangentToWorld));
                float3 T = normalize(input.tangentWS);
                float3 B = normalize(input.bitangentWS);

                // Rain Puddle & Wear Modulation
                float wetnessFactor = saturate(_RainPuddleWetness * puddleSample);
                float wearFactor = _WearMask * (1.0 - maskSample.b);

                half metallic = maskSample.r * _Metallic;
                half ao = maskSample.g;
                half baseSmoothness = lerp(maskSample.a * _Smoothness, 0.15, wearFactor);
                half smoothness = lerp(baseSmoothness, 0.98, wetnessFactor);

                // Wet surfaces darken diffuse albedo
                half3 albedoRGB = albedoSample.rgb * lerp(1.0, 0.70, wetnessFactor);

                // Lighting vectors
                float4 shadowCoord = TransformWorldToShadowCoord(input.positionWS);
                Light mainLight = GetMainLight(shadowCoord);
                float3 L = normalize(mainLight.direction);
                float3 V = normalize(GetCameraPositionWS() - input.positionWS);
                float3 H = normalize(L + V);

                // Anisotropic Specular Highlight (Ward / GGX Anisotropic model)
                float HdotT = dot(H, T);
                float HdotB = dot(H, B);
                float HdotN = saturate(dot(H, N));
                float NdotL = saturate(dot(N, L));
                float NdotV = saturate(dot(N, V));

                // Anisotropic highlight along micro-grooves
                float anisoFactor = sqrt(saturate(1.0 - HdotT * HdotT));
                float anisoHighlight = pow(anisoFactor, 32.0) * _AnisotropyStrength * (1.0 - wetnessFactor);

                // Isotropic highlight for water puddle layer
                float isoHighlight = pow(HdotN, 256.0) * wetnessFactor * 2.0;

                // Fresnel reflectance
                float fresnel = pow(1.0 - NdotV, 5.0);
                float specularIntensity = lerp(anisoHighlight, 0.04 + 0.96 * fresnel + isoHighlight, wetnessFactor);

                // Direct & Ambient lighting
                half3 directLighting = albedoRGB * (mainLight.color * NdotL * ao * mainLight.shadowAttenuation)
                                     + (specularIntensity * mainLight.color * mainLight.shadowAttenuation);
                half3 ambientLighting = albedoRGB * half3(0.12, 0.12, 0.15) * ao;

                // Additional Lights
                half3 additionalLighting = half3(0.0, 0.0, 0.0);
                #ifdef _ADDITIONAL_LIGHTS
                uint pixelLightCount = GetAdditionalLightsCount();
                for (uint lightIndex = 0u; lightIndex < pixelLightCount; ++lightIndex)
                {
                    Light addLight = GetAdditionalLight(lightIndex, input.positionWS);
                    half addNdotL = saturate(dot(N, addLight.direction));
                    additionalLighting += albedoRGB * addLight.color * (addNdotL * addLight.distanceAttenuation * addLight.shadowAttenuation);
                }
                #endif

                half3 finalColor = directLighting + ambientLighting + additionalLighting;
                return half4(finalColor, 1.0);
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }
            ZWrite On
            ZTest LEqual
            ColorMask 0

            HLSLPROGRAM
            #pragma vertex ShadowPassVertex
            #pragma fragment ShadowPassFragment

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"

            struct Attributes
            {
                float4 positionOS   : POSITION;
                float3 normalOS     : NORMAL;
            };

            struct Varyings
            {
                float4 positionCS   : SV_POSITION;
            };

            Varyings ShadowPassVertex(Attributes input)
            {
                Varyings output;
                VertexPositionInputs posInputs = GetVertexPositionInputs(input.positionOS.xyz);
                VertexNormalInputs normInputs = GetVertexNormalInputs(input.normalOS, float4(1, 0, 0, 1));
                output.positionCS = GetShadowPositionHClip(posInputs, normInputs.normalWS);
                return output;
            }

            half4 ShadowPassFragment(Varyings input) : SV_Target
            {
                return 0;
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode" = "DepthOnly" }
            ZWrite On
            ColorMask 0

            HLSLPROGRAM
            #pragma vertex DepthOnlyVertex
            #pragma fragment DepthOnlyFragment

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS   : POSITION;
            };

            struct Varyings
            {
                float4 positionCS   : SV_POSITION;
            };

            Varyings DepthOnlyVertex(Attributes input)
            {
                Varyings output;
                output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
                return output;
            }

            half4 DepthOnlyFragment(Varyings input) : SV_Target
            {
                return 0;
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthNormals"
            Tags { "LightMode" = "DepthNormals" }
            ZWrite On

            HLSLPROGRAM
            #pragma vertex DepthNormalsVertex
            #pragma fragment DepthNormalsFragment

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS   : POSITION;
                float3 normalOS     : NORMAL;
            };

            struct Varyings
            {
                float4 positionCS   : SV_POSITION;
                float3 normalWS     : NORMAL;
            };

            Varyings DepthNormalsVertex(Attributes input)
            {
                Varyings output;
                output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
                output.normalWS = TransformObjectToWorldNormal(input.normalOS);
                return output;
            }

            half4 DepthNormalsFragment(Varyings input) : SV_Target
            {
                return half4(NormalizeNormalPerPixel(input.normalWS), 0.0);
            }
            ENDHLSL
        }
    }
}
