Shader "RunCyra/LuminescentTrackLine"
{
    Properties
    {
        [Header(Base Textures and PBR)]
        _BaseMap("Base Color (RGB) Smoothness (A)", 2D) = "white" {}
        _BaseColor("Base Color Tint", Color) = (1.0, 1.0, 1.0, 1.0)
        _MaskMap("Mask Map (R:Metallic, G:AO, B:Detail, A:Smoothness)", 2D) = "white" {}
        _BumpMap("Normal Map", 2D) = "bump" {}
        _BumpScale("Normal Scale", Range(0.0, 2.0)) = 1.0

        [Header(Luminescence and Pacing Beam)]
        [HDR] _GlowColor("Glow Color (HDR)", Color) = (0.0, 0.94, 1.0, 1.0)
        _BaseIntensity("Base Ambient Intensity", Range(0.0, 10.0)) = 1.5
        _PacerPositionS("Pacer Distance (s-coord)", Float) = 0.0
        _PacerBeamWidth("Pacer Beam Width (m)", Float) = 3.5
        _CometTailLength("Trailing Comet Length (m)", Float) = 12.0
        _PulseFrequency("Ambient Pulse Frequency", Float) = 1.2
        _TrackCircumference("Track Circumference (m)", Float) = 400.0

        [Header(Split Time Triggers)]
        [HDR] _SplitFlashColor("Split Flash Color (HDR)", Color) = (1.0, 0.84, 0.0, 1.0)
        _SplitFlashIntensity("Split Flash Intensity", Range(0.0, 10.0)) = 0.0

        [Header(Fallback PBR Properties)]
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
                float4 color        : COLOR; // R: LaneID, G: IsCurve, B: StaggerAnchor, A: LumMask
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

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _BaseColor;
                float4 _GlowColor;
                float4 _SplitFlashColor;
                float _BaseIntensity;
                float _PacerPositionS;
                float _PacerBeamWidth;
                float _CometTailLength;
                float _PulseFrequency;
                float _TrackCircumference;
                float _SplitFlashIntensity;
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
                // Sample PBR Base Maps
                half4 albedoSample = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv) * _BaseColor;
                half4 maskSample = SAMPLE_TEXTURE2D(_MaskMap, sampler_MaskMap, input.uv);
                half4 normalSample = SAMPLE_TEXTURE2D(_BumpMap, sampler_BumpMap, input.uv);

                // Unpack Normal
                float3 unpackedNormal = UnpackNormalScale(normalSample, _BumpScale);
                float3x3 tangentToWorld = float3x3(input.tangentWS, input.bitangentWS, input.normalWS);
                float3 N = normalize(mul(unpackedNormal, tangentToWorld));

                // Track distance mapping along lap (U coordinate maps 0-400m)
                float s_pos = input.uv.x * _TrackCircumference;
                float delta_s = abs(s_pos - _PacerPositionS);

                // 1. Gaussian pacer glow calculation: exp(-delta_s^2 / (2 * sigma^2))
                float pacer_glow = exp(-(delta_s * delta_s) / (2.0 * _PacerBeamWidth * _PacerBeamWidth));

                // 2. Trailing comet tail calculation: linear decay over trailing distance (0, 12m)
                float trail_dist = s_pos - _PacerPositionS;
                float comet_tail = 0.0;
                if (trail_dist > 0.0 && trail_dist <= _CometTailLength)
                {
                    comet_tail = max(0.0, 1.0 - (trail_dist / _CometTailLength));
                }

                // 3. Ambient gentle breathing pulse: 0.15 + 0.08 * sin(omega * t + phi) in [0.07, 0.23]
                float ambient_pulse = 0.15 + 0.08 * sin(_Time.y * _PulseFrequency + input.color.r * 6.2831853);

                // 4. Split-time flash trigger
                half3 split_flash = _SplitFlashColor.rgb * _SplitFlashIntensity;

                // 5. Combine emission components strictly gated by Vertex Color Alpha (mask)
                float total_intensity = (_BaseIntensity * ambient_pulse + pacer_glow * 6.0 + comet_tail * 2.5);
                half3 emission = (_GlowColor.rgb * total_intensity + split_flash) * input.color.a;

                // PBR Surface Properties
                half metallic = maskSample.r * _Metallic;
                half ao = maskSample.g;
                half smoothness = maskSample.a * _Smoothness;

                // Main Directional Light & Shadows
                float4 shadowCoord = TransformWorldToShadowCoord(input.positionWS);
                Light mainLight = GetMainLight(shadowCoord);
                float3 L = normalize(mainLight.direction);
                float3 V = normalize(GetCameraPositionWS() - input.positionWS);
                float3 H = normalize(L + V);

                half NdotL = saturate(dot(N, L));
                half NdotH = saturate(dot(N, H));
                half spec = pow(NdotH, max(1.0, smoothness * 64.0)) * metallic;

                half3 directLighting = (albedoSample.rgb * NdotL + spec * mainLight.color) * mainLight.color * mainLight.shadowAttenuation * ao;
                half3 ambientLighting = albedoSample.rgb * half3(0.08, 0.09, 0.12) * ao;

                // Additional Lights (Forward+ / Clustered)
                half3 additionalLighting = half3(0.0, 0.0, 0.0);
                #ifdef _ADDITIONAL_LIGHTS
                uint pixelLightCount = GetAdditionalLightsCount();
                for (uint lightIndex = 0u; lightIndex < pixelLightCount; ++lightIndex)
                {
                    Light addLight = GetAdditionalLight(lightIndex, input.positionWS);
                    half addNdotL = saturate(dot(N, addLight.direction));
                    additionalLighting += albedoSample.rgb * addLight.color * (addNdotL * addLight.distanceAttenuation * addLight.shadowAttenuation);
                }
                #endif

                half3 finalColor = directLighting + ambientLighting + additionalLighting + emission;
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
