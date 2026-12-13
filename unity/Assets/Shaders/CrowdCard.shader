Shader "RunCyra/CrowdCard"
{
    // GPU-instanced billboard crowd card shader
    // – Each "person" is a flat quad facing camera
    // – Per-instance colour variation (team colours, neutrals)
    // – Cheer/sway animation driven by _CheerPhase (set per row)
    // – Vertical gradient for depth illusion
    // – Alpha cutout for head silhouette
    // – LOD: far distance collapses to solid colour block

    Properties
    {
        _MainTex        ("Crowd Sprite Atlas",  2D)         = "white" {}
        _AtlasRows      ("Atlas Rows",          Float)      = 4
        _AtlasCols      ("Atlas Cols",          Float)      = 8
        _TintA          ("Primary Fan Tint",    Color)      = (0.9, 0.1, 0.1, 1)
        _TintB          ("Secondary Fan Tint",  Color)      = (1.0, 1.0, 1.0, 1)
        _NeutralTint    ("Neutral Tint",        Color)      = (0.4, 0.4, 0.42, 1)
        _Cutoff         ("Alpha Cutoff",        Range(0,1)) = 0.35
        _SwayAmp        ("Sway Amplitude",      Float)      = 0.06
        _SwaySpeed      ("Sway Speed",          Float)      = 2.2
        _CheerPhase     ("Cheer Phase",         Float)      = 0
        _CheerAmp       ("Cheer Lift Amp",      Float)      = 0.18
        _CheerSpeed     ("Cheer Speed",         Float)      = 5.0
        _FogStrength    ("Crowd Fog Strength",  Range(0,1)) = 0.35
    }

    SubShader
    {
        Tags { "RenderType"="TransparentCutout" "RenderPipeline"="UniversalPipeline"
               "Queue"="AlphaTest" }
        LOD 80
        Cull Off

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex   vert
            #pragma fragment frag
            #pragma multi_compile_instancing
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);

            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST;
                float4 _TintA;
                float4 _TintB;
                float4 _NeutralTint;
                float  _AtlasRows;
                float  _AtlasCols;
                float  _Cutoff;
                float  _SwayAmp;
                float  _SwaySpeed;
                float  _CheerPhase;
                float  _CheerAmp;
                float  _CheerSpeed;
                float  _FogStrength;
            CBUFFER_END

            // Per-instance data: tintIndex (0=A,1=B,2=neutral), atlasIndex, rowOffset
            UNITY_INSTANCING_BUFFER_START(Props)
                UNITY_DEFINE_INSTANCED_PROP(float, _TintIndex)
                UNITY_DEFINE_INSTANCED_PROP(float, _AtlasIndex)
                UNITY_DEFINE_INSTANCED_PROP(float, _RowPhase)
            UNITY_INSTANCING_BUFFER_END(Props)

            struct Attributes
            {
                float4 posOS : POSITION;
                float2 uv    : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };
            struct Varyings
            {
                float4 posHCS : SV_POSITION;
                float2 uv     : TEXCOORD0;
                float3 tint   : TEXCOORD1;
                float  fog    : TEXCOORD2;
                // Required by UNITY_TRANSFER_INSTANCE_ID below. Without it the
                // macro expands to a write to a field that does not exist and the
                // shader fails to compile — which it had been doing since it was
                // written, leaving every stadium in the game with an empty stand.
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };

            Varyings vert(Attributes IN)
            {
                UNITY_SETUP_INSTANCE_ID(IN);
                Varyings OUT;
                UNITY_TRANSFER_INSTANCE_ID(IN, OUT);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(OUT);

                float rowPhase  = UNITY_ACCESS_INSTANCED_PROP(Props, _RowPhase);
                float tintIdx   = UNITY_ACCESS_INSTANCED_PROP(Props, _TintIndex);
                float atlasIdx  = UNITY_ACCESS_INSTANCED_PROP(Props, _AtlasIndex);

                // Sway (horizontal oscillation)
                float sway  = sin(_Time.y * _SwaySpeed + rowPhase) * _SwayAmp * IN.posOS.y;
                // Cheer (vertical lift, top of card only)
                float cheer = max(0, IN.posOS.y) *
                              abs(sin(_Time.y * _CheerSpeed + _CheerPhase + rowPhase)) * _CheerAmp;

                float3 posOS = IN.posOS.xyz;
                posOS.x += sway;
                posOS.y += cheer;

                // Billboard: face camera (replace X/Y with view-space axes)
                float3 camRight = UNITY_MATRIX_V[0].xyz;
                float3 camUp    = UNITY_MATRIX_V[1].xyz;
                float3 worldPos = TransformObjectToWorld(float3(0,0,0))
                                + camRight * posOS.x
                                + camUp    * posOS.y;

                OUT.posHCS = TransformWorldToHClip(worldPos);

                // Atlas UV
                float col = fmod(atlasIdx, _AtlasCols);
                float row = floor(atlasIdx / _AtlasCols);
                float2 cellSize = float2(1.0/_AtlasCols, 1.0/_AtlasRows);
                OUT.uv = (IN.uv + float2(col, _AtlasRows - 1 - row)) * cellSize;

                // Tint selection
                OUT.tint = tintIdx < 0.5 ? _TintA.rgb
                         : tintIdx < 1.5 ? _TintB.rgb
                         : _NeutralTint.rgb;

                OUT.fog = ComputeFogFactor(OUT.posHCS.z);
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                half4 tex = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, IN.uv);
                clip(tex.a - _Cutoff);

                // The atlas already carries a different shirt colour per person, so
                // the allegiance tint is applied as a wash rather than a multiply.
                // Multiplying by a saturated team colour collapses thirty thousand
                // individuals into one red wall.
                float3 col = lerp(tex.rgb, tex.rgb * IN.tint * 1.9, 0.40);
                // Vertical gradient: darken bottom (shadow from stands)
                col *= 1.0 - (1.0 - IN.uv.y) * 0.25;

                // Cheap ambient only (crowd doesn't receive shadows for perf)
                float3 ambient = unity_SHAr.xyz + unity_SHAg.xyz + unity_SHAb.xyz;
                col *= max(0.4, length(ambient) * 0.6 + 0.4);

                half4 result = half4(col, 1);
                result.rgb   = MixFog(result.rgb, IN.fog);
                return result;
            }
            ENDHLSL
        }
    }
}
