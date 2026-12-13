Shader "RunCyra/PhotorealAthleticGrass"
{
    Properties
    {
        _BaseMap ("Grass Texture (RGB)", 2D) = "white" {}
        _NormalMap ("Normal Map", 2D) = "bump" {}
        _LightStripeColor ("Light Lawn Stripe Color", Color) = (0.28, 0.58, 0.16, 1.0)
        _DarkStripeColor ("Dark Lawn Stripe Color", Color) = (0.16, 0.42, 0.09, 1.0)
        _StripeFrequency ("Lawn Mower Stripe Width (m)", Float) = 5.0
        _DewSpecular ("Morning Dew Specular Sheen", Range(0, 1)) = 0.35
        _Roughness ("Base Roughness", Range(0, 1)) = 0.72
        _SubsurfaceScattering ("Chlorophyll Subsurface Glow", Range(0, 1)) = 0.25
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" "Queue"="Geometry" }
        LOD 300

        Pass
        {
            Name "ForwardLit"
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
                float2 uv         : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 normalWS   : TEXCOORD1;
                float2 uv         : TEXCOORD2;
            };

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _LightStripeColor;
                float4 _DarkStripeColor;
                float _StripeFrequency;
                float _DewSpecular;
                float _Roughness;
                float _SubsurfaceScattering;
            CBUFFER_END

            Varyings vert(Attributes input)
            {
                Varyings output;
                VertexPositionInputs vertexInput = GetVertexPositionInputs(input.positionOS.xyz);
                VertexNormalInputs normalInput = GetVertexNormalInputs(input.normalOS);

                output.positionCS = vertexInput.positionCS;
                output.positionWS = vertexInput.positionWS;
                output.normalWS   = normalInput.normalWS;
                output.uv         = TRANSFORM_TEX(input.uv, _BaseMap);
                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                // Procedural two-tone lawn mowing stripe pattern (5m bands along Z)
                float stripeWave = sin(input.positionWS.z * (PI / _StripeFrequency));
                float stripeT = smoothstep(-0.2, 0.2, stripeWave);
                half4 stripeColor = lerp(_DarkStripeColor, _LightStripeColor, stripeT);

                half4 texColor = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv);
                half3 albedo = texColor.rgb * stripeColor.rgb;

                // URP Real-time Lighting
                Light mainLight = GetMainLight(TransformWorldToShadowCoord(input.positionWS));
                half NdotL = saturate(dot(input.normalWS, mainLight.direction));

                // Subsurface chlorophyll transmission simulation
                half3 sss = _SubsurfaceScattering * stripeColor.rgb * mainLight.color * (1.0 - NdotL) * 0.35;

                // Direct diffuse + shadows
                half3 direct = albedo * mainLight.color * (NdotL * mainLight.shadowAttenuation) + sss;
                half3 ambient = albedo * half3(0.22, 0.25, 0.32);

                return half4(direct + ambient, 1.0);
            }
            ENDHLSL
        }
    }
}
