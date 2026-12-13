Shader "RunCyra/StadiumFacade"
{
    // Parametric perforated metal facade shader
    // Inspired by: Hayward Field torch tower (perforated aluminium portrait panels)
    //              Prince Moulay Abdellah (19,200 triangular LED-edged panels)
    // – Hexagonal/triangular cell perforation pattern
    // – Edge emissive highlight (LED-strip in triangle gaps)
    // – Anisotropic brushed-metal base
    // – Wind-driven micro-vibration offset (vertex animation)
    // – LOD-aware detail fade

    Properties
    {
        _BaseColor      ("Metal Base Color",  Color)      = (0.78, 0.80, 0.82, 1)
        _PerfColor      ("Perforation Dark",  Color)      = (0.04, 0.04, 0.06, 1)
        _EdgeEmissive   ("Edge LED Color",    Color)      = (0.00, 0.82, 0.98, 1)
        _EdgeGlow       ("Edge Glow Intensity",Range(0,5))= 1.2
        _CellScale      ("Cell Scale",        Float)      = 22
        _CellType       ("Cell Type (0=hex,1=tri,2=rect)",Float) = 1
        _PerfRadius     ("Perf Hole Radius",  Range(0,0.48)) = 0.30
        _EdgeWidth      ("LED Edge Width",    Range(0,0.15)) = 0.06
        _BrushAngle     ("Brush Angle Deg",   Float)      = 15
        _BrushScale     ("Brush Frequency",   Float)      = 200
        _BrushStrength  ("Brush Anisotropy",  Range(0,1)) = 0.45
        _Smoothness     ("Smoothness",        Range(0,1)) = 0.68
        _Metallic       ("Metallic",          Range(0,1)) = 0.92
        _WindFreq       ("Wind Freq",         Float)      = 1.3
        _WindAmp        ("Wind Amplitude",    Float)      = 0.0015
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }
        LOD 300

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex   vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor;
                float4 _PerfColor;
                float4 _EdgeEmissive;
                float  _EdgeGlow;
                float  _CellScale;
                float  _CellType;
                float  _PerfRadius;
                float  _EdgeWidth;
                float  _BrushAngle;
                float  _BrushScale;
                float  _BrushStrength;
                float  _Smoothness;
                float  _Metallic;
                float  _WindFreq;
                float  _WindAmp;
            CBUFFER_END

            struct Attributes
            {
                float4 posOS : POSITION;
                float3 nrmOS : NORMAL;
                float4 tanOS : TANGENT;
                float2 uv    : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            struct Varyings
            {
                float4 posHCS  : SV_POSITION;
                float3 posWS   : TEXCOORD0;
                float3 nrmWS   : TEXCOORD1;
                float3 tanWS   : TEXCOORD2;
                float3 bitWS   : TEXCOORD3;
                float2 uv      : TEXCOORD4;
                float4 shadow  : TEXCOORD5;
                float  fog     : TEXCOORD6;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            // Hexagonal cell distance
            float HexDist(float2 p)
            {
                p = abs(p);
                return max(dot(p, float2(0.866025, 0.5)), p.y);
            }
            float2 HexCell(float2 uv, out float2 cellCenter)
            {
                float2 r = float2(1, 1.732050808);
                float2 h = 0.5 * r;
                float2 a = fmod(uv, r) - h;
                float2 b = fmod(uv - h, r) - h;
                cellCenter = (dot(a,a) < dot(b,b)) ? uv - a : uv - b + h;
                return (dot(a,a) < dot(b,b)) ? a : b;
            }

            // Triangular cell (equilateral)
            float TriDist(float2 p)
            {
                p.x = abs(frac(p.x) - 0.5);
                p.y = frac(p.y);
                float tri = max(p.x * 1.732 + p.y * 1.0, -p.y) - 0.5;
                return -tri;   // positive inside
            }

            Varyings vert(Attributes IN)
            {
                UNITY_SETUP_INSTANCE_ID(IN);
                Varyings OUT;
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(OUT);
                // Wind micro-vibration along normal
                float  wave   = sin(_Time.y * _WindFreq + IN.posOS.y * 3.0) * _WindAmp;
                float3 posOS  = IN.posOS.xyz + IN.nrmOS * wave;
                VertexPositionInputs vp = GetVertexPositionInputs(posOS);
                VertexNormalInputs   vn = GetVertexNormalInputs(IN.nrmOS, IN.tanOS);
                OUT.posHCS = vp.positionCS;
                OUT.posWS  = vp.positionWS;
                OUT.nrmWS  = vn.normalWS;
                OUT.tanWS  = vn.tangentWS;
                OUT.bitWS  = vn.bitangentWS;
                OUT.uv     = IN.uv;
                OUT.shadow = GetShadowCoord(vp);
                OUT.fog    = ComputeFogFactor(vp.positionCS.z);
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float2 uv   = IN.uv * _CellScale;

                // --- Perforation pattern ---
                float cellDist  = 0;
                float edgeDist  = 0;

                if (_CellType < 0.5)        // Hexagonal
                {
                    float2 cc;
                    float2 p = HexCell(uv, cc);
                    cellDist = HexDist(p);
                    edgeDist = cellDist;
                }
                else if (_CellType < 1.5)   // Triangular (parametric like Morocco stadium)
                {
                    cellDist = TriDist(uv);
                    edgeDist = cellDist;
                }
                else                        // Rectangular
                {
                    float2 f = frac(uv) - 0.5;
                    cellDist = max(abs(f.x), abs(f.y));
                    edgeDist = cellDist;
                }

                // Perforation: hole where cellDist < _PerfRadius
                float isHole = step(cellDist, _PerfRadius);
                // Edge LED strip: ring just outside hole
                float isEdge = (1.0 - isHole) * step(cellDist, _PerfRadius + _EdgeWidth);

                // Discard perforations (alpha clip)
                clip(isHole > 0.5 ? -1 : 1);

                // --- Brushed-metal anisotropic normal ---
                float angleRad = _BrushAngle * 0.01745329;
                float2 brushDir = float2(cos(angleRad), sin(angleRad));
                float brushU    = dot(IN.uv, brushDir) * _BrushScale;
                float brush     = sin(brushU * 6.28318) * 0.5 + 0.5;
                float3 nTs      = float3(brush * _BrushStrength, 0, 1);
                nTs             = normalize(nTs);
                float3x3 TBN    = float3x3(IN.tanWS, IN.bitWS, IN.nrmWS);
                float3 normalWS = normalize(mul(nTs, TBN));

                // --- LED edge emissive ---
                float3 emission = _EdgeEmissive.rgb * isEdge * _EdgeGlow;

                // PBR
                InputData ld = (InputData)0;
                ld.positionWS           = IN.posWS;
                ld.normalWS             = normalWS;
                ld.viewDirectionWS      = GetWorldSpaceNormalizeViewDir(IN.posWS);
                ld.shadowCoord          = IN.shadow;
                ld.fogCoord             = IN.fog;
                ld.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(IN.posHCS);

                SurfaceData sd = (SurfaceData)0;
                sd.albedo      = _BaseColor.rgb;
                sd.metallic    = _Metallic;
                sd.smoothness  = _Smoothness;
                sd.emission    = emission;
                sd.alpha       = 1;
                sd.normalTS    = nTs;

                half4 result = UniversalFragmentPBR(ld, sd);
                result.rgb   = MixFog(result.rgb, IN.fog);
                return result;
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode"="ShadowCaster" }
            ZWrite On ZTest LEqual ColorMask 0
            HLSLPROGRAM
            #pragma vertex   ShadowPassVertex
            #pragma fragment ShadowPassFragment
            #include "Packages/com.unity.render-pipelines.universal/Shaders/ShadowCasterPass.hlsl"
            ENDHLSL
        }
    }
}
