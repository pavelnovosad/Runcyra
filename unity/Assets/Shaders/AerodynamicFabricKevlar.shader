Shader "RunCyra/AerodynamicFabricKevlar"
{
    Properties
    {
        _BaseMap ("Suit Base Texture & Colors (RGB)", 2D) = "white" {}
        _NormalMap ("Fabric Macro Wrinkles Normal", 2D) = "bump" {}
        _WeaveMicroNormal ("Micro-Weave Textile Detail", 2D) = "bump" {}
        _WeaveTiling ("Micro-Weave Tiling", Float) = 64.0
        
        [Header(Fabric Sheen & Velvet Fuzz)]
        _SheenColor ("Micro-Fiber Velvet Sheen Color", Color) = (0.7, 0.75, 0.9, 1.0)
        _SheenRoughness ("Sheen Roughness", Range(0.1, 1.0)) = 0.45
        _SheenIntensity ("Sheen Intensity", Range(0, 2)) = 1.15
        
        [Header(AeroBlade Turbulence Ridges)]
        _AeroRidgeHeight ("Aerodynamic Ridge Elevation", Range(0, 1)) = 0.35
        _AeroRidgeTiling ("Aero Ridge Frequency", Float) = 32.0
        
        [Header(Vinyl Decals & Bib Gloss)]
        _DecalMap ("Heat-Pressed Vinyl Numbers / Logos", 2D) = "black" {}
        _VinylGlossiness ("Vinyl Decal Glossiness", Range(0, 1)) = 0.85
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" "Queue"="Geometry" }
        LOD 350

        Pass
        {
            Name "FabricForwardLit"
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

            TEXTURE2D(_BaseMap);          SAMPLER(sampler_BaseMap);
            TEXTURE2D(_NormalMap);        SAMPLER(sampler_NormalMap);
            TEXTURE2D(_WeaveMicroNormal); SAMPLER(sampler_WeaveMicroNormal);
            TEXTURE2D(_DecalMap);         SAMPLER(sampler_DecalMap);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _SheenColor;
                float _WeaveTiling;
                float _SheenRoughness;
                float _SheenIntensity;
                float _AeroRidgeHeight;
                float _AeroRidgeTiling;
                float _VinylGlossiness;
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
                half4 baseTex = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv);
                half4 decalTex = SAMPLE_TEXTURE2D(_DecalMap, sampler_DecalMap, input.uv);

                // Blend Decal Logo/Bib over suit base color
                half3 finalAlbedo = lerp(baseTex.rgb, decalTex.rgb, decalTex.a);

                // Micro-weave + Aero ridges
                half3 macroN = UnpackNormal(SAMPLE_TEXTURE2D(_NormalMap, sampler_NormalMap, input.uv));
                half3 weaveN = UnpackNormal(SAMPLE_TEXTURE2D(_WeaveMicroNormal, sampler_WeaveMicroNormal, input.uv * _WeaveTiling));
                
                // Procedural AeroBlade turbulence lines
                float aeroPattern = sin(input.uv.y * _AeroRidgeTiling) * _AeroRidgeHeight;
                half3 blendedN = normalize(macroN + weaveN * 0.45 + half3(0, aeroPattern, 1.0));

                float3x3 TBN = float3x3(input.tangentWS, input.bitangentWS, input.normalWS);
                float3 N = normalize(mul(blendedN, TBN));
                float3 V = normalize(_WorldSpaceCameraPos - input.positionWS);

                Light mainLight = GetMainLight(TransformWorldToShadowCoord(input.positionWS));
                float3 L = normalize(mainLight.direction);
                float3 H = normalize(L + V);

                float NdotL = saturate(dot(N, L));
                float NdotV = saturate(dot(N, V));
                float NdotH = saturate(dot(N, H));

                // 1. Charlie / Velvet Sheen BRDF for micro-fiber fabrics
                float invNdotV = 1.0 - NdotV;
                float sheenFresnel = pow(invNdotV, 4.0) * _SheenIntensity;
                half3 sheenColorTerm = _SheenColor.rgb * sheenFresnel * mainLight.color * NdotL;

                // 2. Vinyl Glossy Decal Specular
                float vinylRough = 1.0 - _VinylGlossiness;
                float vinylSpec = pow(NdotH, 64.0) * decalTex.a;
                half3 directVinylSpec = half3(1, 1, 1) * vinylSpec * mainLight.color * mainLight.shadowAttenuation;

                // 3. Diffuse Light
                half3 diffuse = finalAlbedo * (NdotL * mainLight.shadowAttenuation) * mainLight.color;
                half3 ambient = finalAlbedo * half3(0.25, 0.24, 0.28);

                half3 finalColor = diffuse + sheenColorTerm + directVinylSpec + ambient;
                return half4(finalColor, 1.0);
            }
            ENDHLSL
        }
    }
}
