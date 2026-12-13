Shader "RunCyra/SubsurfaceFoliage"
{
    Properties
    {
        [Header(Foliage Textures and Cutout)]
        _BaseMap("Foliage Texture (RGBA)", 2D) = "white" {}
        _BaseColor("Color Tint", Color) = (1.0, 1.0, 1.0, 1.0)
        _Cutoff("Alpha Cutoff", Range(0.0, 1.0)) = 0.5
        _BumpMap("Normal Map", 2D) = "bump" {}
        _BumpScale("Normal Scale", Range(0.0, 2.0)) = 1.0
        _Smoothness("Leaf Cuticle Smoothness", Range(0.0, 1.0)) = 0.38

        [Header(Subsurface Scattering and Seasonal Tint)]
        _SubsurfaceColor("Chlorophyll SSS Tint", Color) = (0.52, 0.85, 0.22, 1.0)
        _SeasonalTint("Autumn Seasonal Tint", Color) = (0.85, 0.62, 0.18, 1.0)
        _SeasonBlend("Season Blend (0=Summer, 1=Autumn)", Range(0.0, 1.0)) = 0.0
        _SubsurfaceScale("SSS Scale", Range(0.0, 5.0)) = 1.5
        _SubsurfacePower("SSS Power", Range(1.0, 8.0)) = 2.0
        _LeafThickness("Leaf Thickness", Range(0.0, 1.0)) = 0.2

        [Header(Wind and Flutter Dynamics)]
        _WindFrequency("Wind Sway Frequency", Float) = 1.5
        _WindAmplitude("Wind Sway Amplitude", Float) = 0.08
        _WindFlutterSpeed("Leaf Flutter Speed", Float) = 4.0
        _WindFlutterStrength("Leaf Flutter Strength", Range(0.0, 0.05)) = 0.02
    }

    SubShader
    {
        Tags 
        { 
            "RenderType" = "TransparentCutout" 
            "RenderPipeline" = "UniversalPipeline" 
            "Queue" = "AlphaTest" 
        }

        Cull Off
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
            #pragma multi_compile _ _SCREEN_SPACE_OCCLUSION
            #pragma multi_compile _ _FORWARD_PLUS
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS   : POSITION;
                float3 normalOS     : NORMAL;
                float4 tangentOS    : TANGENT;
                float2 uv           : TEXCOORD0;
                float4 color        : COLOR;
                UNITY_VERTEX_INPUT_INSTANCE_ID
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
                float  fogFactor    : TEXCOORD5;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
            TEXTURE2D(_BumpMap); SAMPLER(sampler_BumpMap);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _BaseColor;
                float4 _SubsurfaceColor;
                float4 _SeasonalTint;
                float _Cutoff;
                float _Smoothness;
                float _SeasonBlend;
                float _SubsurfaceScale;
                float _SubsurfacePower;
                float _LeafThickness;
                float _WindFrequency;
                float _WindAmplitude;
                float _WindFlutterSpeed;
                float _WindFlutterStrength;
                float _BumpScale;
            CBUFFER_END

            Varyings vert(Attributes input)
            {
                UNITY_SETUP_INSTANCE_ID(input);
                Varyings output;
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);

                // World-position phase offset so adjacent trees sway organically out of phase
                float3 worldOrigin = TransformObjectToWorld(float3(0, 0, 0));
                float phaseOffset = dot(worldOrigin.xz, float2(0.17, 0.23));
                float heightMask = saturate(input.positionOS.y * 0.35);

                // Multi-frequency wind simulation: macro branch sway + high-frequency leaf flutter
                float macroWind = sin(_Time.y * _WindFrequency + phaseOffset + input.positionOS.x * 2.0 + input.positionOS.y * 1.5) * _WindAmplitude * heightMask;
                float microFlutter = cos(_Time.y * _WindFlutterSpeed + phaseOffset * 3.1 + dot(input.positionOS.xyz, float3(7.0, 11.0, 5.0))) * _WindFlutterStrength;
                float3 animatedPos = input.positionOS.xyz + float3(macroWind + microFlutter, microFlutter * 0.5, macroWind * 0.5);

                VertexPositionInputs posInputs = GetVertexPositionInputs(animatedPos);
                VertexNormalInputs normInputs = GetVertexNormalInputs(input.normalOS, input.tangentOS);

                output.positionCS   = posInputs.positionCS;
                output.positionWS   = posInputs.positionWS;
                output.normalWS     = normInputs.normalWS;
                output.tangentWS    = normInputs.tangentWS;
                output.bitangentWS  = normInputs.bitangentWS;
                output.uv           = TRANSFORM_TEX(input.uv, _BaseMap);
                output.color        = input.color;
                output.fogFactor    = ComputeFogFactor(posInputs.positionCS.z);

                return output;
            }

            half4 frag(Varyings input, half facing : VFACE) : SV_Target
            {
                // Sample Foliage Albedo & Cutout Alpha
                half4 albedoSample = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv) * _BaseColor;
                clip(albedoSample.a - _Cutoff);

                // Normal mapping with correct two-sided VFACE flip
                half4 normalSample = SAMPLE_TEXTURE2D(_BumpMap, sampler_BumpMap, input.uv);
                float3 unpackedNormal = UnpackNormalScale(normalSample, _BumpScale);
                float3x3 tangentToWorld = float3x3(input.tangentWS, input.bitangentWS, input.normalWS);
                float3 N = normalize(mul(unpackedNormal, tangentToWorld)) * (facing >= 0 ? 1.0 : -1.0);

                // Lighting vectors
                float4 shadowCoord = TransformWorldToShadowCoord(input.positionWS);
                Light mainLight = GetMainLight(shadowCoord);
                float3 L = normalize(mainLight.direction);
                float3 V = GetWorldSpaceNormalizeViewDir(input.positionWS);
                float3 H = normalize(L + V);

                // Two-sided diffuse lighting
                half NdotL = saturate(dot(N, L));
                half backNdotL = saturate(dot(-N, L));
                half NdotH = saturate(dot(N, H));
                half NdotV = saturate(dot(N, V));

                // Subsurface Scattering transmission through backside of leaf
                float dotBack = saturate(dot(V, -L) * 0.65 + backNdotL * 0.35);
                float sss = pow(dotBack, _SubsurfacePower) * _SubsurfaceScale * (1.0 - _LeafThickness);

                // Seasonal tint interpolation (Summer lush emerald <-> Autumn golden amber)
                half3 activeSSSTint = lerp(_SubsurfaceColor.rgb, _SeasonalTint.rgb, _SeasonBlend);
                half3 leafAlbedo = lerp(albedoSample.rgb, albedoSample.rgb * _SeasonalTint.rgb * 1.15, _SeasonBlend * 0.65);
                half3 sssRadiance = activeSSSTint * leafAlbedo * (sss * mainLight.color * lerp(0.25, 1.0, mainLight.shadowAttenuation));

                // Waxy leaf cuticle specular highlight + environment reflection
                float specPower = exp2(6.0 * _Smoothness + 1.0);
                float F = 0.04 + 0.96 * pow(1.0 - NdotV, 5.0);
                half3 cuticleSpec = mainLight.color * pow(NdotH, specPower) * F * _Smoothness * NdotL * mainLight.shadowAttenuation;
                half3 envSpec = GlossyEnvironmentReflection(reflect(-V, N), 1.0 - _Smoothness, 1.0) * F * 0.35;

                // Direct front and back-transmitted diffuse lighting + Spherical Harmonics GI
                half3 directLighting = leafAlbedo * mainLight.color * (max(NdotL, backNdotL * 0.45) * mainLight.shadowAttenuation);
                half3 ambientLighting = SampleSH(N) * leafAlbedo;

                // Additional Lights
                half3 additionalLighting = half3(0.0, 0.0, 0.0);
                #ifdef _ADDITIONAL_LIGHTS
                uint pixelLightCount = GetAdditionalLightsCount();
                for (uint lightIndex = 0u; lightIndex < pixelLightCount; ++lightIndex)
                {
                    Light addLight = GetAdditionalLight(lightIndex, input.positionWS);
                    half addNdotL = saturate(dot(N, addLight.direction));
                    half addBackNdotL = saturate(dot(-N, addLight.direction));
                    additionalLighting += leafAlbedo * addLight.color * (max(addNdotL, addBackNdotL * 0.45) * addLight.distanceAttenuation * addLight.shadowAttenuation);
                }
                #endif

                half3 finalColor = directLighting + sssRadiance + cuticleSpec + envSpec + ambientLighting + additionalLighting;
                finalColor = MixFog(finalColor, input.fogFactor);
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
                float2 uv           : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS   : SV_POSITION;
                float2 uv           : TEXCOORD0;
            };

            TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float _Cutoff;
            CBUFFER_END

            Varyings ShadowPassVertex(Attributes input)
            {
                Varyings output;
                VertexPositionInputs posInputs = GetVertexPositionInputs(input.positionOS.xyz);
                VertexNormalInputs normInputs = GetVertexNormalInputs(input.normalOS, float4(1, 0, 0, 1));
                output.positionCS = GetShadowPositionHClip(posInputs, normInputs.normalWS);
                output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
                return output;
            }

            half4 ShadowPassFragment(Varyings input) : SV_Target
            {
                half alpha = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv).a;
                clip(alpha - _Cutoff);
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
                float2 uv           : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS   : SV_POSITION;
                float2 uv           : TEXCOORD0;
            };

            TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float _Cutoff;
            CBUFFER_END

            Varyings DepthOnlyVertex(Attributes input)
            {
                Varyings output;
                output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
                output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
                return output;
            }

            half4 DepthOnlyFragment(Varyings input) : SV_Target
            {
                half alpha = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv).a;
                clip(alpha - _Cutoff);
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
                float2 uv           : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS   : SV_POSITION;
                float3 normalWS     : NORMAL;
                float2 uv           : TEXCOORD0;
            };

            TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float _Cutoff;
            CBUFFER_END

            Varyings DepthNormalsVertex(Attributes input)
            {
                Varyings output;
                output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
                output.normalWS = TransformObjectToWorldNormal(input.normalOS);
                output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
                return output;
            }

            half4 DepthNormalsFragment(Varyings input) : SV_Target
            {
                half alpha = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv).a;
                clip(alpha - _Cutoff);
                return half4(NormalizeNormalPerPixel(input.normalWS), 0.0);
            }
            ENDHLSL
        }
    }
}
