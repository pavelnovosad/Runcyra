Shader "RunCyra/LEDRibbon"
{
    // Animated LED scoreboard / perimeter ribbon shader
    // – Scrolling text mask driven by _ScrollSpeed (Unity sets via MaterialPropertyBlock)
    // – Per-pixel LED dot grid with bloom bleed
    // – Two-colour gradient (content colour + background dark)
    // – Flicker and scan-line noise for authentic LED look
    // – Emissive so it glows in night/dusk lighting

    Properties
    {
        _ContentColor   ("Content Color",    Color)      = (0.00, 0.82, 0.98, 1)
        _BgColor        ("Background Color", Color)      = (0.02, 0.02, 0.06, 1)
        _ContentMask    ("Content Mask Tex", 2D)         = "black" {}
        _ScrollSpeed    ("Scroll Speed U",   Float)      = 0.04
        _LEDCols        ("LED Columns",      Float)      = 320
        _LEDRows        ("LED Rows",         Float)      = 24
        _LEDGap         ("LED Gap Fraction", Range(0,0.5)) = 0.15
        _Bloom          ("Bloom Bleed",      Range(0,1)) = 0.35
        _Brightness     ("Brightness",       Range(0.5,8)) = 3.0
        _FlickerSpeed   ("Flicker Speed",    Float)      = 12.0
        _FlickerAmt     ("Flicker Amount",   Range(0,0.2)) = 0.04
        _ScanlineStr    ("Scanline Strength",Range(0,1)) = 0.08
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" "Queue"="Geometry+1" }
        LOD 100

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }
            Cull Off

            HLSLPROGRAM
            #pragma vertex   vert
            #pragma fragment frag
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            TEXTURE2D(_ContentMask); SAMPLER(sampler_ContentMask);

            CBUFFER_START(UnityPerMaterial)
                float4 _ContentColor;
                float4 _BgColor;
                float4 _ContentMask_ST;
                float  _ScrollSpeed;
                float  _LEDCols;
                float  _LEDRows;
                float  _LEDGap;
                float  _Bloom;
                float  _Brightness;
                float  _FlickerSpeed;
                float  _FlickerAmt;
                float  _ScanlineStr;
            CBUFFER_END

            struct Attributes { float4 pos:POSITION; float2 uv:TEXCOORD0; };
            struct Varyings
            {
                float4 posHCS   : SV_POSITION;
                float2 uv       : TEXCOORD0;
                float  fogFactor: TEXCOORD1;
            };

            float Hash(float2 p) { return frac(sin(dot(p, float2(127.1,311.7))) * 43758.545); }

            Varyings vert(Attributes IN)
            {
                Varyings OUT;
                VertexPositionInputs vp = GetVertexPositionInputs(IN.pos.xyz);
                OUT.posHCS   = vp.positionCS;
                OUT.uv       = IN.uv;
                OUT.fogFactor= ComputeFogFactor(vp.positionCS.z);
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float2 uv = IN.uv;

                // Scrolling content UV
                float scrolledU = frac(uv.x - _Time.y * _ScrollSpeed);
                float2 contentUV = float2(scrolledU, uv.y);
                float mask = SAMPLE_TEXTURE2D(_ContentMask, sampler_ContentMask, contentUV).r;

                // LED dot grid
                float2 ledCell   = float2(_LEDCols, _LEDRows);
                float2 cellUV    = frac(uv * ledCell);        // 0-1 within each cell
                float2 cellID    = floor(uv * ledCell);

                // Round dot inside each cell; gap removes edges
                float dotRadius  = 0.5 - _LEDGap * 0.5;
                float2 fromCenter = cellUV - 0.5;
                float dist       = length(fromCenter);
                float dot01      = 1.0 - smoothstep(dotRadius - 0.08, dotRadius, dist);

                // Bloom: sample mask in 3x3 neighbourhood (cheap)
                float bloom = 0;
                [unroll]
                for(int dx=-1; dx<=1; dx++)
                for(int dy=-1; dy<=1; dy++)
                {
                    float2 nc = (cellID + float2(dx,dy)) / ledCell;
                    float2 ncs = float2(frac(nc.x - _Time.y * _ScrollSpeed), nc.y);
                    bloom += SAMPLE_TEXTURE2D(_ContentMask, sampler_ContentMask, ncs).r;
                }
                bloom = saturate(bloom / 9.0 * _Bloom);

                // Combine dot with mask
                float lit = dot01 * mask + bloom;

                // Scanlines
                float scanline  = sin(uv.y * _LEDRows * 3.14159) * 0.5 + 0.5;
                lit            *= 1.0 - _ScanlineStr * (1.0 - scanline);

                // Flicker per cell
                float flickerHash = Hash(cellID + floor(_Time.y * _FlickerSpeed));
                lit *= 1.0 - flickerHash * _FlickerAmt;

                float3 col = lerp(_BgColor.rgb, _ContentColor.rgb, saturate(lit)) * _Brightness;

                half4 result = half4(col, 1);
                result.rgb = MixFog(result.rgb, IN.fogFactor);
                return result;
            }
            ENDHLSL
        }
    }
}
