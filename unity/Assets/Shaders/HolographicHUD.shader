Shader "RunCyra/HolographicHUD"
{
    // Near-future holographic UI element shader for world-space HUD panels
    // – Scan-line sweep animation
    // – Edge fresnel glow (RunCyra BroadcastPrimary cyan)
    // – Glitch displacement on trigger
    // – Additive blending over world
    // – Depth fade (soft intersection)

    Properties
    {
        _MainTex        ("Content Texture",   2D)         = "white" {}
        _TintColor      ("Tint Color",        Color)      = (0.00, 0.82, 0.98, 0.85)
        _ScanSpeed      ("Scan Line Speed",   Float)      = 0.6
        _ScanWidth      ("Scan Band Width",   Range(0,1)) = 0.12
        _ScanBrightness ("Scan Brightness",   Range(0,3)) = 1.4
        _EdgeGlow       ("Edge Glow",         Range(0,4)) = 1.8
        _EdgeWidth      ("Edge Width",        Range(0,0.15)) = 0.04
        _GlitchAmt      ("Glitch Amount",     Range(0,1)) = 0
        _GlitchSpeed    ("Glitch Speed",      Float)      = 8.0
        _Opacity        ("Opacity",           Range(0,1)) = 0.9
        _IntersectFade  ("Depth Intersect Fade",Range(0,2)) = 0.5
        _CameraDepthTex ("Camera Depth",      2D)         = "black" {}
    }

    SubShader
    {
        Tags { "RenderType"="Transparent" "RenderPipeline"="UniversalPipeline"
               "Queue"="Overlay" }
        LOD 50
        Cull Off ZWrite Off
        Blend SrcAlpha One    // Additive for glow

        Pass
        {
            Name "HoloForward"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex   vert
            #pragma fragment frag
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"

            TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);

            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST;
                float4 _TintColor;
                float  _ScanSpeed;
                float  _ScanWidth;
                float  _ScanBrightness;
                float  _EdgeGlow;
                float  _EdgeWidth;
                float  _GlitchAmt;
                float  _GlitchSpeed;
                float  _Opacity;
                float  _IntersectFade;
            CBUFFER_END

            struct Attributes { float4 pos:POSITION; float3 nrm:NORMAL; float2 uv:TEXCOORD0; };
            struct Varyings
            {
                float4 posHCS : SV_POSITION;
                float2 uv     : TEXCOORD0;
                float3 nrmWS  : TEXCOORD1;
                float3 posWS  : TEXCOORD2;
                float  fog    : TEXCOORD3;
                float4 screenPos : TEXCOORD4;
            };

            float Hash(float x){ return frac(sin(x * 74.1) * 43758.545); }

            Varyings vert(Attributes IN)
            {
                Varyings OUT;
                VertexPositionInputs vp = GetVertexPositionInputs(IN.pos.xyz);
                OUT.posHCS    = vp.positionCS;
                OUT.posWS     = vp.positionWS;
                OUT.nrmWS     = TransformObjectToWorldNormal(IN.nrm);
                OUT.uv        = TRANSFORM_TEX(IN.uv, _MainTex);
                OUT.fog       = ComputeFogFactor(vp.positionCS.z);
                OUT.screenPos = ComputeScreenPos(vp.positionCS);
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float2 uv = IN.uv;

                // Glitch: horizontal strip shift
                float glitchRow  = floor(uv.y * 24) / 24.0;
                float glitchRand = Hash(glitchRow + floor(_Time.y * _GlitchSpeed));
                float glitchX    = (glitchRand - 0.5) * _GlitchAmt * 0.08;
                uv.x            += glitchX * step(0.92, glitchRand);

                float4 tex  = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, saturate(uv));

                // Scan line sweep
                float scanY  = frac(uv.y - _Time.y * _ScanSpeed);
                float scan   = smoothstep(0, _ScanWidth, scanY) * smoothstep(_ScanWidth * 2, _ScanWidth, scanY);
                float scanMult = 1.0 + scan * (_ScanBrightness - 1.0);

                // Edge glow: bright rim near UV edges
                float edgeX = min(uv.x, 1-uv.x) / _EdgeWidth;
                float edgeY = min(uv.y, 1-uv.y) / _EdgeWidth;
                float edge  = 1.0 - saturate(min(edgeX, edgeY));
                float3 glow = _TintColor.rgb * edge * _EdgeGlow;

                // Depth fade (soft edge where holo intersects geometry)
                float2 screenUV  = IN.screenPos.xy / IN.screenPos.w;
                float sceneDepth = LinearEyeDepth(SampleSceneDepth(screenUV), _ZBufferParams);
                float selfDepth  = IN.screenPos.w;
                float depthFade  = saturate((sceneDepth - selfDepth) / _IntersectFade);

                float3 col   = tex.rgb * _TintColor.rgb * scanMult + glow;
                float  alpha = tex.a * _Opacity * depthFade;

                // Subtle horizontal scan lines
                float hLines = sin(uv.y * 800) * 0.5 + 0.5;
                col *= lerp(0.88, 1.0, hLines);

                half4 result = half4(col, alpha);
                result.rgb   = MixFog(result.rgb, IN.fog);
                return result;
            }
            ENDHLSL
        }
    }
}
