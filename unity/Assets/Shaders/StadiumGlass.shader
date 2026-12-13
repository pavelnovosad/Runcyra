Shader "RunCyra/StadiumGlass"
{
    // Smart-glass ETFE/polycarbonate panel shader
    // Inspired by Hayward Field ETFE membrane and SoFi Stadium translucent roof
    // – Semi-transparent with Fresnel-based opacity
    // – Subtle tint (neutral/blue-grey for daylight, warm gold at sunset)
    // – Structural grid overlay (glulam/steel diagrid pattern)
    // – Condensation normal-map noise for wet weather
    // – Dual-sided

    Properties
    {
        _BaseColor      ("Base Tint",           Color)      = (0.75, 0.88, 0.95, 0.35)
        _FresnelPower   ("Fresnel Power",        Range(1,8)) = 3.5
        _FresnelMin     ("Fresnel Min Alpha",    Range(0,1)) = 0.08
        _FresnelMax     ("Fresnel Max Alpha",    Range(0,1)) = 0.72
        _GridColor      ("Grid Line Color",      Color)      = (0.6, 0.7, 0.75, 1)
        _GridScale      ("Grid Scale",           Float)      = 18
        _GridWidth      ("Grid Line Width",      Range(0,0.2)) = 0.04
        _GridDiag       ("Diagonal Grid",        Float)      = 1        // 1 = diagrid, 0 = rect
        _Smoothness     ("Smoothness",           Range(0,1)) = 0.92
        _CondensationStr("Condensation Strength",Range(0,1)) = 0
        _EmissiveNight  ("Night Emissive",       Color)      = (0.02,0.05,0.12,0)
        _SunsetLerp     ("Sunset Lerp",          Range(0,1)) = 0
        _SunsetTint     ("Sunset Tint",          Color)      = (1.0, 0.68, 0.30, 0.5)
    }

    SubShader
    {
        Tags { "RenderType"="Transparent" "RenderPipeline"="UniversalPipeline"
               "Queue"="Transparent" }
        LOD 200
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex   vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseColor;
                float4 _GridColor;
                float4 _EmissiveNight;
                float4 _SunsetTint;
                float  _FresnelPower;
                float  _FresnelMin;
                float  _FresnelMax;
                float  _GridScale;
                float  _GridWidth;
                float  _GridDiag;
                float  _Smoothness;
                float  _CondensationStr;
                float  _SunsetLerp;
            CBUFFER_END

            struct Attributes { float4 pos:POSITION; float3 nrm:NORMAL; float2 uv:TEXCOORD0; };
            struct Varyings
            {
                float4 posHCS  :SV_POSITION;
                float3 posWS   :TEXCOORD0;
                float3 nrmWS   :TEXCOORD1;
                float2 uv      :TEXCOORD2;
                float  fog     :TEXCOORD3;
            };

            float Hash1(float2 p){ return frac(sin(dot(p,float2(127.1,311.7)))*43758.545);}

            // Condensation noise: smooth bumps on glass
            float Condensation(float2 uv, float str)
            {
                float n = Hash1(floor(uv * 40));
                float2 f = frac(uv * 40);
                float smooth = f.x*f.x*(3-2*f.x)*f.y*f.y*(3-2*f.y);
                return n * smooth * str;
            }

            Varyings vert(Attributes IN)
            {
                Varyings OUT;
                VertexPositionInputs vp = GetVertexPositionInputs(IN.pos.xyz);
                OUT.posHCS = vp.positionCS;
                OUT.posWS  = vp.positionWS;
                OUT.nrmWS  = TransformObjectToWorldNormal(IN.nrm);
                OUT.uv     = IN.uv;
                OUT.fog    = ComputeFogFactor(vp.positionCS.z);
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                float3 V = GetWorldSpaceNormalizeViewDir(IN.posWS);
                float3 N = normalize(IN.nrmWS);
                float  NdV = abs(dot(N, V));

                // Fresnel-based alpha: edges more opaque
                float alpha = lerp(_FresnelMax, _FresnelMin, pow(NdV, _FresnelPower));
                alpha += Condensation(IN.uv, _CondensationStr * 0.4);

                // Tint with sunset blend
                float4 tint = lerp(_BaseColor, _SunsetTint, _SunsetLerp);
                float3 col  = tint.rgb;

                // Structural grid overlay
                float2 gs  = IN.uv * _GridScale;
                // Rectangular grid
                float2 gf  = frac(gs);
                float gridR = step(gf.x, _GridWidth) + step(1-_GridWidth, gf.x)
                            + step(gf.y, _GridWidth) + step(1-_GridWidth, gf.y);
                // Diagonal diagrid (45°)
                float2 gs45 = IN.uv * _GridScale * 0.707 + float2(IN.uv.y, -IN.uv.x) * _GridScale * 0.707;
                float2 gf45 = frac(gs45);
                float gridD = step(gf45.x, _GridWidth) + step(1-_GridWidth, gf45.x);
                float grid  = saturate(lerp(gridR, gridD, _GridDiag));
                col         = lerp(col, _GridColor.rgb, grid * 0.7);
                alpha        = lerp(alpha, alpha + 0.35, grid);

                // Night emissive from interior lighting bleed
                col += _EmissiveNight.rgb * (1.0 - NdV);

                // Simple specular highlight (no full PBR to keep transparent cheap)
                Light mainLight = GetMainLight(TransformWorldToShadowCoord(IN.posWS));
                float3 H   = normalize(V + mainLight.direction);
                float  spec= pow(saturate(dot(N,H)), 64.0 * _Smoothness) * _Smoothness;
                col       += spec * mainLight.color * 0.6;

                half4 result = half4(col, saturate(alpha));
                result.rgb   = MixFog(result.rgb, IN.fog);
                return result;
            }
            ENDHLSL
        }
    }
}
