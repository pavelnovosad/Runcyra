Shader "RunCyra/StadiumSteel_PBR"
{
    // Photorealistic structural steel for stadium architecture.
    // Covers: hot-rolled I-beams, hollow sections, cable stays, light masts,
    //         galvanised barriers, perforated facade panels.
    //
    // Features:
    //   • Brushed / rolled anisotropic highlight (Schlichting model)
    //   • Multi-layer surface: mill scale + galvanise + paint coat
    //   • Weld seam pattern (UV-grid of linear marks with roughness variation)
    //   • Rust creep from scratch and edge damage (edge detection via NdotV)
    //   • Pollution grime in recesses (cavity shading from AO proxy)
    //   • Rain streak darkening (vertical FBM staining)
    //   • Wet reflectance boost

    Properties
    {
        // ── Base material ────────────────────────────────────────────────────────
        [Header(Base)]
        _SteelColor       ("Steel Base Color",       Color)      = (0.58, 0.59, 0.60, 1)
        _Metallic         ("Metallic",               Range(0,1)) = 0.88
        _Roughness        ("Base Roughness",         Range(0,1)) = 0.32
        _AnisotropyStr    ("Anisotropy Strength",    Range(0,1)) = 0.55
        _AnisotropyDir    ("Anisotropy Direction",   Vector)     = (1, 0, 0, 0)

        // ── Surface type ─────────────────────────────────────────────────────────
        [Header(Surface Type)]
        [KeywordEnum(HotRolled, Galvanised, Painted, PerforatedPanel)]
        _SteelType ("Steel Type", Float) = 0

        _PaintColor       ("Paint Color",            Color)      = (0.18, 0.20, 0.24, 1)
        _PaintRoughness   ("Paint Roughness",        Range(0,1)) = 0.65
        _GalvaniseScale   ("Galvanise Spangle Scale",Float)      = 12.0

        // ── Weld seams ───────────────────────────────────────────────────────────
        [Header(Weld Seams)]
        _WeldSpacing      ("Weld Spacing (m)",       Float)      = 0.4
        _WeldWidth        ("Weld Bead Width",        Float)      = 0.012
        _WeldRoughness    ("Weld Roughness",         Range(0,1)) = 0.72
        _WeldAmount       ("Weld Visibility",        Range(0,1)) = 0.6

        // ── Weathering ───────────────────────────────────────────────────────────
        [Header(Weathering)]
        _WeatherAge       ("Age / Weathering",       Range(0,1)) = 0.3
        _RustColor        ("Rust Color",             Color)      = (0.52, 0.22, 0.08, 1)
        _RustEdgeAmount   ("Edge Rust Amount",       Range(0,1)) = 0.4
        _GrimeColor       ("Grime / Pollution",      Color)      = (0.25, 0.24, 0.22, 1)
        _GrimeAmount      ("Grime Intensity",        Range(0,1)) = 0.2
        _RainStreakAmt    ("Rain Streak Intensity",   Range(0,1)) = 0.15

        // ── Wet ──────────────────────────────────────────────────────────────────
        [Header(Wet)]
        _WetFactor        ("Wet Factor",             Range(0,1)) = 0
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
            #pragma target   3.5

            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT
            #pragma multi_compile _ _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _SCREEN_SPACE_OCCLUSION
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _SteelColor, _PaintColor, _RustColor, _GrimeColor;
                float4 _AnisotropyDir;
                float  _Metallic, _Roughness, _AnisotropyStr;
                float  _SteelType;
                float  _PaintRoughness, _GalvaniseScale;
                float  _WeldSpacing, _WeldWidth, _WeldRoughness, _WeldAmount;
                float  _WeatherAge, _RustEdgeAmount, _GrimeAmount, _RainStreakAmt;
                float  _WetFactor;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                float4 tangentOS  : TANGENT;
                float2 uv         : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float2 uv          : TEXCOORD0;
                float3 positionWS  : TEXCOORD1;
                float3 normalWS    : TEXCOORD2;
                float4 tangentWS   : TEXCOORD3;
                float4 shadowCoord : TEXCOORD4;
                float  fogFactor   : TEXCOORD5;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            // ── Noise helpers ─────────────────────────────────────────────────────
            float SHash(float2 p) { return frac(sin(dot(p, float2(127.1,311.7)))*43758.5453); }
            float SVN(float2 p)
            {
                float2 i=floor(p), f=frac(p), u=f*f*(3.-2.*f);
                return lerp(lerp(SHash(i),SHash(i+float2(1,0)),u.x),
                            lerp(SHash(i+float2(0,1)),SHash(i+float2(1,1)),u.x),u.y);
            }
            float SFBM(float2 p, int oct)
            {
                float v=0.,a=.5;
                for(int i=0;i<oct;i++){v+=a*SVN(p);p=p*2.+3.7;a*=.5;}
                return v;
            }

            // ── Galvanise spangle (crystalline zinc coating pattern) ───────────────
            float GalvaniseSpangle(float2 uv, float scale)
            {
                // Voronoi-like large-crystal pattern
                float2 p = uv * scale;
                float2 i = floor(p);
                float minD = 8.0;
                for (int y=-1;y<=1;y++) for (int x=-1;x<=1;x++)
                {
                    float2 n = float2(x,y);
                    float2 r = n + float2(SHash(i+n)*0.9, SHash(i+n+31.7)*0.9) - frac(p);
                    minD = min(minD, dot(r,r));
                }
                // Crystal facets: bright at facet centre, dark at grain boundary
                float grain = sqrt(minD);
                return saturate(1.0 - grain * 1.8);
            }

            // ── Anisotropic highlight (simplified Schlichting 2012) ───────────────
            float AnisotropicSpec(float3 N, float3 H, float3 T, float3 B,
                                   float roughX, float roughY)
            {
                float NdotH = saturate(dot(N, H));
                float TdotH = dot(T, H);
                float BdotH = dot(B, H);
                float denom = TdotH*TdotH / (roughX*roughX) + BdotH*BdotH / (roughY*roughY)
                            + NdotH*NdotH;
                return 1.0 / (roughX * roughY * denom * denom + 0.001);
            }

            // ── Vertex ────────────────────────────────────────────────────────────
            Varyings vert(Attributes IN)
            {
                UNITY_SETUP_INSTANCE_ID(IN);
                Varyings OUT; UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(OUT);
                VertexPositionInputs pos = GetVertexPositionInputs(IN.positionOS.xyz);
                OUT.positionHCS = pos.positionCS;
                OUT.positionWS  = pos.positionWS;
                OUT.uv          = IN.uv;
                OUT.shadowCoord = GetShadowCoord(pos);
                OUT.fogFactor   = ComputeFogFactor(pos.positionCS.z);
                VertexNormalInputs nrm = GetVertexNormalInputs(IN.normalOS, IN.tangentOS);
                OUT.normalWS  = nrm.normalWS;
                OUT.tangentWS = float4(nrm.tangentWS, IN.tangentOS.w * GetOddNegativeScale());
                return OUT;
            }

            // ── Fragment ──────────────────────────────────────────────────────────
            half4 frag(Varyings IN) : SV_Target
            {
                float2 uv = IN.uv;
                float3 normalWS  = normalize(IN.normalWS);
                float3 viewDir   = GetWorldSpaceNormalizeViewDir(IN.positionWS);
                float  NdotV     = saturate(dot(normalWS, viewDir));

                // ── Base colour and roughness by type ─────────────────────────────
                float3 albedo    = _SteelColor.rgb;
                float  metallic  = _Metallic;
                float  roughness = _Roughness;

                // Type: hot-rolled (default), galvanised, painted, perforated
                int steelType = (int)round(_SteelType);

                if (steelType == 1) // Galvanised
                {
                    float spangle = GalvaniseSpangle(uv, _GalvaniseScale);
                    albedo    = lerp(float3(0.62,0.64,0.65), float3(0.76,0.78,0.80), spangle);
                    roughness = lerp(0.20, 0.45, 1.0 - spangle * 0.5);
                    metallic  = 0.82;
                }
                else if (steelType == 2) // Painted
                {
                    albedo    = _PaintColor.rgb;
                    roughness = _PaintRoughness;
                    metallic  = 0.0;
                }
                else if (steelType == 3) // Perforated panel
                {
                    // Grid of circular holes — discard inside holes
                    float2 cell = frac(uv * 12.0) - 0.5;
                    float  hole = length(cell);
                    clip(hole - 0.3);   // hole radius = 0.3
                    roughness = 0.25;
                    metallic  = 0.90;
                }

                // ── Mill scale micro-texture (hot-rolled) ──────────────────────────
                float mill = SVN(uv * 8.0) * 0.08;
                roughness  = saturate(roughness + mill);

                // ── Weld seams ─────────────────────────────────────────────────────
                float weldX = 1.0 - smoothstep(0.0, _WeldWidth, frac(uv.y / _WeldSpacing));
                float weldY = 1.0 - smoothstep(0.0, _WeldWidth, frac(uv.x / _WeldSpacing));
                float weld  = max(weldX, weldY) * _WeldAmount;
                roughness   = lerp(roughness, _WeldRoughness, weld);
                albedo      = lerp(albedo, albedo * 0.85, weld * 0.4);

                // ── Rust at edges (low NdotV = grazing angles = edges) ────────────
                float edgeMask = pow(1.0 - NdotV, 3.5) * _RustEdgeAmount * _WeatherAge;
                float rustNoise = SFBM(uv * 6.0, 2);
                edgeMask = saturate(edgeMask * (0.5 + rustNoise));
                albedo   = lerp(albedo, _RustColor.rgb, edgeMask);
                roughness = lerp(roughness, 0.88, edgeMask * 0.7);
                metallic  = lerp(metallic,  0.0,  edgeMask);

                // ── Grime in crevices (AO proxy: low NdotV recesses) ──────────────
                float grimeNoise = SFBM(uv * 3.2 + 1.7, 2);
                float grimeMask  = saturate(grimeNoise * _GrimeAmount * _WeatherAge * (1.0 - NdotV * 0.6));
                albedo   = lerp(albedo, _GrimeColor.rgb, grimeMask * 0.6);
                roughness = lerp(roughness, 0.75, grimeMask * 0.4);

                // ── Rain streaks (vertical FBM stain) ─────────────────────────────
                float streak = pow(saturate(SFBM(float2(uv.x * 4.0, uv.y * 0.5), 2) - 0.45), 1.6);
                float rainMask = streak * _RainStreakAmt * _WeatherAge;
                albedo = lerp(albedo, albedo * 0.72, rainMask);

                // ── Wet ───────────────────────────────────────────────────────────
                albedo    = lerp(albedo, albedo * 0.75, _WetFactor * 0.5);
                roughness = lerp(roughness, roughness * 0.40, _WetFactor);
                float wetSheen = _WetFactor * 0.3;

                // ── Anisotropic specular ───────────────────────────────────────────
                float3 bitangentWS = cross(IN.normalWS, IN.tangentWS.xyz) * IN.tangentWS.w;
                float3 T = normalize(IN.tangentWS.xyz);
                float3 B = normalize(bitangentWS);

                // Anisotropy: rougher perpendicular to grain direction
                float roughX = roughness;
                float roughY = roughness * (1.0 + _AnisotropyStr * 2.0);

                // ── URP lighting ──────────────────────────────────────────────────
                InputData lightData = (InputData)0;
                lightData.positionWS              = IN.positionWS;
                lightData.normalWS                = normalWS;
                lightData.viewDirectionWS         = viewDir;
                lightData.shadowCoord             = IN.shadowCoord;
                lightData.fogCoord                = IN.fogFactor;
                lightData.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(IN.positionHCS);
                lightData.bakedGI                 = SampleSH(normalWS);
                lightData.shadowMask              = float4(1,1,1,1);

                SurfaceData surf = (SurfaceData)0;
                surf.albedo     = saturate(albedo);
                surf.metallic   = metallic;
                surf.smoothness = 1.0 - roughness;
                surf.normalTS   = float3(0,0,1);
                surf.occlusion  = 1.0 - grimeMask * 0.3 - edgeMask * 0.2;
                surf.alpha      = 1.0;

                // Add anisotropic specular to main light
                Light mainLight = GetMainLight(IN.shadowCoord);
                float3 halfVec  = normalize(mainLight.direction + viewDir);
                float  aniSpec  = AnisotropicSpec(normalWS, halfVec, T, B, roughX, roughY)
                                * saturate(dot(normalWS, mainLight.direction))
                                * mainLight.shadowAttenuation * metallic * 0.5;
                float3 aniColor = mainLight.color * aniSpec * (albedo + wetSheen);

                half4 result = UniversalFragmentPBR(lightData, surf);
                result.rgb  += aniColor * _AnisotropyStr;
                result.rgb   = MixFog(result.rgb, IN.fogFactor);
                return result;
            }
            ENDHLSL
        }

        Pass { Name "ShadowCaster" Tags {"LightMode"="ShadowCaster"} ZWrite On ColorMask 0
               HLSLPROGRAM #pragma vertex ShadowPassVertex #pragma fragment ShadowPassFragment
               #include "Packages/com.unity.render-pipelines.universal/Shaders/ShadowCasterPass.hlsl"
               ENDHLSL }
        Pass { Name "DepthOnly" Tags {"LightMode"="DepthOnly"} ZWrite On ColorMask 0
               HLSLPROGRAM #pragma vertex DepthOnlyVertex #pragma fragment DepthOnlyFragment
               #include "Packages/com.unity.render-pipelines.universal/Shaders/DepthOnlyPass.hlsl"
               ENDHLSL }
        Pass { Name "DepthNormals" Tags {"LightMode"="DepthNormals"}
               HLSLPROGRAM #pragma vertex DepthNormalsVertex #pragma fragment DepthNormalsFragment
               #include "Packages/com.unity.render-pipelines.universal/Shaders/DepthNormalsPass.hlsl"
               ENDHLSL }
    }
}
