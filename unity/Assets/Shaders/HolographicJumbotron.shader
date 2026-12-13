Shader "RunCyra/HolographicJumbotron"
{
    Properties
    {
        [Header(Holographic Display Texture)]
        _MainTex("Hologram Content (RGBA)", 2D) = "white" {}
        [HDR] _HoloColor("Hologram Tint (HDR)", Color) = (0.0, 0.94, 1.0, 1.0)
        [HDR] _SecondaryHoloColor("Secondary Color Tint (HDR)", Color) = (0.0, 1.0, 0.53, 1.0)

        [Header(Optical and Fresnel Parameters)]
        _FresnelPower("Fresnel Rim Power", Range(0.5, 8.0)) = 3.0
        _FresnelIntensity("Fresnel Rim Intensity", Range(0.0, 5.0)) = 2.0
        _AlphaTransparency("Base Transparency", Range(0.0, 1.0)) = 0.85

        [Header(Scanline Modulation)]
        _ScanlineDensity("Scanline Density", Float) = 150.0
        _ScanlineSpeed("Scanline Speed", Float) = 4.0
        _ScanlineMinBound("Scanline Min Bound", Range(0.0, 0.5)) = 0.30

        [Header(Glitch and Chromatic Aberration)]
        _GlitchIntensity("Glitch Displacement", Range(0.0, 1.0)) = 0.05
        _GlitchFrequency("Glitch Frequency", Float) = 25.0
        _GlitchThreshold("Glitch Activation Threshold", Range(0.8, 1.0)) = 0.96
        _ChromaticAberration("Chromatic Aberration Spread", Range(0.0, 0.05)) = 0.008

        [Header(Audio Reactivity)]
        _AudioReactiveScale("Audio Reactivity Scale", Range(0.0, 2.0)) = 1.0
        _AudioBeatPulse("Audio Beat Pulse", Range(0.0, 2.0)) = 0.0

        [Header(Projection Geometry)]
        _CylindricalCurvature("Cylindrical Curvature Factor", Range(0.0, 1.0)) = 0.0
    }

    SubShader
    {
        Tags 
        { 
            "RenderType" = "Transparent" 
            "RenderPipeline" = "UniversalPipeline" 
            "Queue" = "Transparent+100" 
            "DisableBatching" = "False"
        }

        Blend SrcAlpha One
        ZWrite Off
        Cull Off

        Pass
        {
            Name "HoloForward"
            Tags { "LightMode" = "UniversalForward" }

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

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
                float3 viewDirWS    : TEXCOORD3;
                float2 uv           : TEXCOORD0;
                float4 color        : COLOR;
                float glitchFactor  : TEXCOORD4;
            };

            TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);

            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST;
                float4 _HoloColor;
                float4 _SecondaryHoloColor;
                float _FresnelPower;
                float _FresnelIntensity;
                float _AlphaTransparency;
                float _ScanlineDensity;
                float _ScanlineSpeed;
                float _ScanlineMinBound;
                float _GlitchIntensity;
                float _GlitchFrequency;
                float _GlitchThreshold;
                float _ChromaticAberration;
                float _AudioReactiveScale;
                float _AudioBeatPulse;
                float _CylindricalCurvature;
            CBUFFER_END

            Varyings vert(Attributes input)
            {
                Varyings output;

                // Audio reactive expansion pulse
                float audioScale = 1.0 + _AudioBeatPulse * _AudioReactiveScale * 0.05;
                float3 scaledPosOS = input.positionOS.xyz * audioScale;

                // High-frequency holographic glitch disruption trigger: step(0.96, sin(t * freq))
                float glitch_trigger = step(_GlitchThreshold, sin(_Time.y * _GlitchFrequency));
                float jitter = sin(scaledPosOS.y * 50.0 + _Time.y * 20.0) * _GlitchIntensity * glitch_trigger;
                float3 modifiedPos = scaledPosOS + float3(jitter, 0.0, 0.0);

                VertexPositionInputs posInputs = GetVertexPositionInputs(modifiedPos);
                VertexNormalInputs normInputs = GetVertexNormalInputs(input.normalOS, input.tangentOS);

                output.positionCS   = posInputs.positionCS;
                output.positionWS   = posInputs.positionWS;
                output.normalWS     = normInputs.normalWS;
                output.viewDirWS    = normalize(GetCameraPositionWS() - posInputs.positionWS);
                output.uv           = TRANSFORM_TEX(input.uv, _MainTex);
                output.color        = input.color;
                output.glitchFactor = glitch_trigger;

                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                // Chromatic aberration glitch displacement
                float chromaOffset = _ChromaticAberration * input.glitchFactor;
                half redChannel   = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv + float2(chromaOffset, 0.0)).r;
                half greenChannel = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv).g;
                half blueChannel  = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv - float2(chromaOffset, 0.0)).b;
                half alphaChannel = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv).a;
                half3 contentRGB  = half3(redChannel, greenChannel, blueChannel);

                // Fresnel rim glow: pow(1.0 - NdotV, FresnelPower)
                float3 N = normalize(input.normalWS);
                float3 V = normalize(input.viewDirWS);
                float NdotV = saturate(dot(N, V));
                float fresnel = pow(1.0 - NdotV, _FresnelPower);

                // Horizontal scanline modulation: 0.65 + 0.35 * sin(y * density + t * speed) in [0.30, 1.00]
                float scanline = 0.65 + 0.35 * sin(input.positionWS.y * _ScanlineDensity + _Time.y * _ScanlineSpeed);
                scanline = max(_ScanlineMinBound, scanline);

                // Audio beat modulation
                float audioGlow = 1.0 + _AudioBeatPulse * _AudioReactiveScale * 0.4;

                // Blend primary and secondary hologram color based on vertical gradient
                half3 baseHoloColor = lerp(_HoloColor.rgb, _SecondaryHoloColor.rgb, saturate(input.uv.y)) * audioGlow;

                // Combine content radiance with Fresnel rim glow and scanlines
                half3 glowOutput = (contentRGB * baseHoloColor + baseHoloColor * (fresnel * _FresnelIntensity)) * scanline;
                float finalAlpha = saturate((alphaChannel * _AlphaTransparency + fresnel * 0.4) * scanline * audioGlow);

                return half4(glowOutput, finalAlpha);
            }
            ENDHLSL
        }
    }
}
