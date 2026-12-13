Shader "RunCyra/CarbonSpikesPlate"
{
    Properties
    {
        _BaseColor ("Base Carbon Tint", Color) = (0.12, 0.12, 0.14, 1.0)
        _CarbonPatternTiling ("Carbon Twill Weave Tiling", Float) = 38.0
        
        [Header(Anisotropic Carbon Specular)]
        _AnisotropyStrength ("Anisotropic Directionality", Range(0, 1)) = 0.85
        _ClearcoatSmoothness ("Clearcoat Resin Gloss", Range(0.5, 1.0)) = 0.96
        
        [Header(Thin Film Iridescence)]
        _IridescenceIntensity ("Iridescence Rainbow Strength", Range(0, 1)) = 0.65
        _FilmThickness ("Thin-Film Thickness", Range(100, 800)) = 420.0
        
        [Header(Metallic Spike Pins)]
        _SpikeMetalTint ("Gold / Chrome Pin Color", Color) = (1.0, 0.82, 0.28, 1.0)
        _PinMetallic ("Pin Metalness", Range(0, 1)) = 1.0
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" "Queue"="Geometry" }
        LOD 350

        Pass
        {
            Name "CarbonSpikeForwardLit"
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

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor;
                float4 _SpikeMetalTint;
                float _CarbonPatternTiling;
                float _AnisotropyStrength;
                float _ClearcoatSmoothness;
                float _IridescenceIntensity;
                float _FilmThickness;
                float _PinMetallic;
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
                output.uv         = input.uv;
                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                // Procedural 2x2 Twill Carbon Weave pattern
                float2 carbonUV = input.uv * _CarbonPatternTiling;
                float pattern = step(0.5, frac(carbonUV.x + step(0.5, frac(carbonUV.y))));

                float3 N = normalize(input.normalWS);
                float3 T = normalize(input.tangentWS);
                float3 B = normalize(input.bitangentWS);
                float3 V = normalize(_WorldSpaceCameraPos - input.positionWS);

                // Alternating fiber directions
                float3 anisoDir = pattern > 0.5 ? T : B;

                Light mainLight = GetMainLight(TransformWorldToShadowCoord(input.positionWS));
                float3 L = normalize(mainLight.direction);
                float3 H = normalize(L + V);

                float NdotL = saturate(dot(N, L));
                float NdotV = saturate(dot(N, V));
                float NdotH = saturate(dot(N, H));

                // Anisotropic highlight
                float HdotA = dot(H, anisoDir);
                float anisoSpec = pow(1.0 - abs(HdotA), 48.0) * _AnisotropyStrength;

                // Thin-film rainbow iridescence
                float cosTheta = saturate(dot(N, V));
                float3 iridColor = 0.5 + 0.5 * cos(6.28318 * (_FilmThickness * 0.002 * (1.0 - cosTheta) + float3(0.0, 0.33, 0.67)));

                // Clearcoat resin gloss
                float clearcoatSpec = pow(NdotH, 128.0) * _ClearcoatSmoothness;

                half3 baseAlbedo = _BaseColor.rgb * (pattern > 0.5 ? 1.0 : 0.72);
                half3 specularGlow = lerp(half3(1,1,1), iridColor, _IridescenceIntensity) * (anisoSpec + clearcoatSpec);

                half3 finalColor = baseAlbedo * (NdotL * mainLight.shadowAttenuation) * mainLight.color + specularGlow * mainLight.color;
                return half4(finalColor, 1.0);
            }
            ENDHLSL
        }
    }
}
