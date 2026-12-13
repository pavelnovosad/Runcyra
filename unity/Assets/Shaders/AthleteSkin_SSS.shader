Shader "RunCyra/AthleteSkin_SSS"
{
    // Photorealistic athlete skin with pre-integrated subsurface scattering.
    //
    // Technique: Approximated pre-integrated SSS (Jimenez et al. / UE4 method)
    //   - Wide scatter lobe (red, diffuse): simulates deep blood/dermis
    //   - Narrow scatter lobe (yellow, epidermis): fine detail near surface
    //   - Specular: dual lobes (oily/wet clearcoat + matte epidermal pore) + IBL Reflection Probe
    //
    // Extra features:
    //   • Optional 4K Albedo/Subdermal texture support (_BaseMap) multiplied by _SkinBaseColor
    //   • Procedural pore + fine-wrinkle normal (hash-based) blended with baked _NormalTex
    //   • Sweat: increases gloss + adds specular drip streaks + environment reflections
    //   • Tan variation: exposed areas (UV Y) are slightly darker
    //   • Vein visibility: subtle dermal shift in shadow areas + vascular effort boost

    Properties
    {
        // ── Skin identity ───────────────────────────────────────────────────
        [Header(Skin Tone)]
        _BaseMap          ("Skin Albedo Texture (4K)", 2D)      = "white" {}
        _SkinBaseColor    ("Base Skin Color",       Color)      = (0.82, 0.62, 0.48, 1)
        _SkinShadowColor  ("Shadow / Dermal Color", Color)      = (0.72, 0.38, 0.30, 1)
        _SkinSSS          ("SSS Intensity",         Range(0,1)) = 0.55
        _SSSRadius        ("SSS Width",             Range(0,2)) = 0.8
        _TanStrength      ("Sun-Tan Strength",      Range(0,1)) = 0.12

        // ── Surface detail ───────────────────────────────────────────────────
        [Header(Surface)]
        _NormalTex        ("Normal Map",            2D)         = "bump" {}
        _PoreScale        ("Pore Scale",            Float)      = 180
        _PoreStrength     ("Pore Normal Str",       Range(0,3)) = 1.2
        _WrinkleScale     ("Wrinkle Scale",         Float)      = 35
        _WrinkleStrength  ("Wrinkle Normal Str",    Range(0,2)) = 0.4
        _DetailNormalStr  ("Combined Detail Str",   Range(0,1)) = 1.0
        _VeinNormalStrength ("Vein Normal Boost",   Range(0,1)) = 0.15

        // ── PBR ─────────────────────────────────────────────────────────────
        [Header(PBR)]
        _Smoothness       ("Base Smoothness",       Range(0,1)) = 0.42
        _SpecularA        ("Primary Spec (oily)",   Range(0,1)) = 0.035  // F0 = 3.5% for physiological skin
        _SpecWidth        ("Spec Highlight Width",  Range(0,1)) = 0.15
        _LobeGlossBoost   ("Dynamic Gloss Boost",   Range(0,1)) = 0.10

        // ── Sweat ────────────────────────────────────────────────────────────
        [Header(Sweat)]
        _SweatAmount      ("Sweat Amount",          Range(0,1)) = 0
        _SweatStreakScale ("Drip Streak Scale",      Float)      = 60
        _SweatGlossBoost  ("Sweat Gloss Boost",     Range(0,0.5)) = 0.35

        // ── Lips / eyes override ─────────────────────────────────────────────
        [Header(Feature Zones)]
        _LipColor         ("Lip Color",             Color)      = (0.75, 0.40, 0.35, 1)
        _LipUVMask        ("Lip UV Y Range (min max)", Vector)  = (0.60, 0.72, 0, 0)

        // ── Mud Splattering (Phase 32) ──────────────────────────────────────
        [Header(Mud Splattering)]
        _MudAmount        ("Mud Splatter Amount",   Range(0,1)) = 0
        _MudColor         ("Mud Splatter Color",    Color)      = (0.24, 0.16, 0.11, 1.0)
        _MudScale         ("Mud Splatter Scale",    Float)      = 22.0
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" "Queue"="Geometry+1" }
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
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile _ _SCREEN_SPACE_OCCLUSION
            #pragma multi_compile_fog

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            TEXTURE2D(_BaseMap);   SAMPLER(sampler_BaseMap);
            TEXTURE2D(_NormalTex); SAMPLER(sampler_NormalTex);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _SkinBaseColor, _SkinShadowColor, _LipColor;
                float4 _NormalTex_ST;
                float4 _LipUVMask;
                float  _SkinSSS, _SSSRadius, _TanStrength;
                float  _PoreScale, _PoreStrength, _WrinkleScale, _WrinkleStrength, _DetailNormalStr, _VeinNormalStrength;
                float  _Smoothness, _SpecularA, _SpecWidth, _LobeGlossBoost;
                float  _SweatAmount, _SweatStreakScale, _SweatGlossBoost;
                float  _MudAmount, _MudScale;
                float4 _MudColor;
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

            // ================================================================
            //  Helpers
            // ================================================================
            float Hash1(float2 p) { return frac(sin(dot(p, float2(127.1,311.7)))*43758.5453); }
            float2 Hash2(float2 p)
            {
                p = float2(dot(p,float2(127.1,311.7)), dot(p,float2(269.5,183.3)));
                return frac(sin(p)*43758.5453);
            }

            float ValueNoise2(float2 p)
            {
                float2 i = floor(p), f = frac(p);
                float2 u = f*f*(3.0-2.0*f);
                return lerp(lerp(Hash1(i), Hash1(i+float2(1,0)), u.x),
                            lerp(Hash1(i+float2(0,1)), Hash1(i+float2(1,1)), u.x), u.y);
            }

            // Procedural pore normal (Voronoi pit per pore) with screen-space derivative fade
            float3 PoreNormal(float2 uv, float scale, float strength)
            {
                float2 p = uv * scale;
                float2 fw = fwidth(p);
                float mipFade = saturate(1.0 - max(fw.x, fw.y) * 0.45);
                if (mipFade <= 0.001) return float3(0, 0, 1);

                float2 i = floor(p);
                float2 f = frac(p);
                float minD = 8.0;
                for (int y=-1;y<=1;y++) for (int x=-1;x<=1;x++)
                {
                    float2 n = float2(x,y);
                    float2 r = n + Hash2(i+n)*0.7 - f;
                    minD = min(minD, dot(r,r));
                }
                float pit = saturate(sqrt(minD) * 3.0 - 0.6);
                float dx = (ValueNoise2(float2(p.x+0.02,p.y)) - ValueNoise2(float2(p.x-0.02,p.y))) * strength * 60 * mipFade;
                float dy = (ValueNoise2(float2(p.x,p.y+0.02)) - ValueNoise2(float2(p.x,p.y-0.02))) * strength * 60 * mipFade;
                return normalize(float3(dx * pit, dy * pit, 1.0));
            }

            // Fine wrinkle normal (fbm ridges)
            float3 WrinkleNormal(float2 uv, float scale, float strength)
            {
                float2 p = uv * scale;
                float2 fw = fwidth(p);
                float mipFade = saturate(1.0 - max(fw.x, fw.y) * 0.45);
                float n0 = ValueNoise2(p);
                float n1 = ValueNoise2(p * 2.1 + 3.5);
                float n2 = ValueNoise2(p * 4.3 + 7.1);
                float ridge = n0*0.5 + n1*0.3 + n2*0.2;
                float dx = (ridge - ValueNoise2(float2(p.x+0.05,p.y))) * strength * 40 * mipFade;
                float dy = (ridge - ValueNoise2(float2(p.x,p.y+0.05))) * strength * 40 * mipFade;
                return normalize(float3(dx, dy, 1.0));
            }

            // RNM blend
            float3 BlendNormals(float3 a, float3 b)
            {
                a += float3(0,0,1); b *= float3(-1,-1,1);
                return normalize(a*dot(a,b) - b*a.z);
            }

            // Pre-integrated SSS approximation: returns scatter colour
            float3 SSSLighting(float3 baseColor, float3 shadowColor, float NdotL, float sssInt, float sssWidth)
            {
                float wrapR = saturate((NdotL + sssWidth * 1.0) / (1.0 + sssWidth));
                float wrapN = saturate((NdotL + sssWidth * 0.4) / (1.0 + sssWidth * 0.4));
                float terminator = smoothstep(-0.35, 0.20, NdotL) * (1.0 - saturate(NdotL));
                float3 deepScatter = shadowColor * (pow(wrapR, 0.65) + terminator * 0.45) * sssInt;
                float3 surfScatter = baseColor * pow(wrapN, 1.2) * sssInt * 0.4;
                float3 direct      = baseColor * saturate(NdotL);
                return direct + deepScatter + surfScatter;
            }

            // ================================================================
            //  Vertex
            // ================================================================
            Varyings vert(Attributes IN)
            {
                UNITY_SETUP_INSTANCE_ID(IN);
                Varyings OUT;
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(OUT);
                VertexPositionInputs pos = GetVertexPositionInputs(IN.positionOS.xyz);
                OUT.positionHCS = pos.positionCS;
                OUT.positionWS  = pos.positionWS;
                OUT.uv          = TRANSFORM_TEX(IN.uv, _NormalTex);
                OUT.shadowCoord = GetShadowCoord(pos);
                OUT.fogFactor   = ComputeFogFactor(pos.positionCS.z);
                VertexNormalInputs nrm = GetVertexNormalInputs(IN.normalOS, IN.tangentOS);
                OUT.normalWS    = nrm.normalWS;
                OUT.tangentWS   = float4(nrm.tangentWS, IN.tangentOS.w * GetOddNegativeScale());
                return OUT;
            }

            // ================================================================
            //  Fragment
            // ================================================================
            half4 frag(Varyings IN) : SV_Target
            {
                float2 uv = IN.uv;

                // ── Normals ──────────────────────────────────────────────────
                float3 mapN = UnpackNormal(SAMPLE_TEXTURE2D(_NormalTex, sampler_NormalTex, uv));
                mapN.xy *= (1.0 + _VeinNormalStrength * 0.35);
                float3 poreN    = PoreNormal(uv, _PoreScale, _PoreStrength);
                float3 wrinkleN = WrinkleNormal(uv, _WrinkleScale, _WrinkleStrength);
                float3 combinedN = BlendNormals(mapN, BlendNormals(poreN, wrinkleN));
                combinedN = lerp(float3(0,0,1), combinedN, _DetailNormalStr);

                float3 bitangentWS = cross(IN.normalWS, IN.tangentWS.xyz) * IN.tangentWS.w;
                float3x3 tbn = float3x3(IN.tangentWS.xyz, bitangentWS, IN.normalWS);
                float3 normalWS = normalize(mul(combinedN, tbn));

                // ── Skin albedo (supports both 4K texture & procedural tone) ──
                float3 texAlbedo = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, uv).rgb;
                float3 skinColor = texAlbedo * _SkinBaseColor.rgb;

                // Sun tan: UV-Y drives subtle darkening on upper face/shoulder
                float tanMask = saturate(uv.y * 1.2 - 0.1);
                float3 tanColor = skinColor * float3(0.92, 0.88, 0.82);
                skinColor = lerp(skinColor, tanColor, tanMask * _TanStrength);

                // Procedural mud/clay splatter (Phase 32)
                float mudNoise = ValueNoise2(uv * _MudScale);
                mudNoise = saturate(pow(mudNoise, 3.2) * 5.0);
                float legHeightMask = saturate((1.0 - uv.y) * 1.8);
                float finalMudMask = mudNoise * legHeightMask * _MudAmount;
                skinColor = lerp(skinColor, _MudColor.rgb, finalMudMask);

                // ── Sweat ────────────────────────────────────────────────────
                float drip = ValueNoise2(float2(uv.x * _SweatStreakScale, uv.y * _SweatStreakScale * 3.0));
                drip = pow(drip, 2.5);
                float sweatMask = saturate(_SweatAmount * (0.5 + drip * 0.5) + _LobeGlossBoost * 0.3);

                // ── Lighting setup ───────────────────────────────────────────
                Light mainLight  = GetMainLight(IN.shadowCoord);
                float3 lightDir  = normalize(mainLight.direction);
                float3 viewDir   = GetWorldSpaceNormalizeViewDir(IN.positionWS);
                float NdotL      = dot(normalWS, lightDir);
                float shadow     = mainLight.shadowAttenuation;

                // ── SSS diffuse ──────────────────────────────────────────────
                float3 sssColor = SSSLighting(
                    skinColor, _SkinShadowColor.rgb,
                    NdotL * shadow, _SkinSSS, _SSSRadius);
                float3 ambient = SampleSH(normalWS) * skinColor;
                float3 diffuse = sssColor * mainLight.color + ambient;

                // ── Specular (Dual Lobe GGX + Environment Reflection) ────────
                float3 halfVec = normalize(lightDir + viewDir);
                float NdotH    = saturate(dot(normalWS, halfVec));
                float NdotV    = saturate(dot(normalWS, viewDir));
                float smooth   = saturate(_Smoothness + sweatMask * _SweatGlossBoost);

                // Primary epidermal lobe + narrow sebaceous/sweat clearcoat lobe
                float expPrimary = max(2.0, 256.0 * smooth);
                float expSecondary = max(8.0, 768.0 * smooth);
                float specLobe = lerp(pow(NdotH, expPrimary), pow(NdotH, expSecondary), 0.22 + sweatMask * 0.35);

                float F0    = lerp(_SpecularA, 0.28, sweatMask);
                F0          = lerp(F0, lerp(0.015, 0.22, sweatMask), finalMudMask);
                float F     = F0 + (1.0 - F0) * pow(1.0 - NdotV, 5.0);
                float3 spec = mainLight.color * specLobe * F * shadow;

                // Environment IBL reflection on skin & sweat layer
                float3 reflDir = reflect(-viewDir, normalWS);
                float3 envSpec = GlossyEnvironmentReflection(reflDir, 1.0 - smooth, 1.0) * F;

                // ── Additional Stadium Lights ────────────────────────────────
                float3 addLighting = float3(0, 0, 0);
                #ifdef _ADDITIONAL_LIGHTS
                uint addCount = GetAdditionalLightsCount();
                for (uint li = 0u; li < addCount; ++li)
                {
                    Light addL = GetAdditionalLight(li, IN.positionWS);
                    float addNdotL = dot(normalWS, addL.direction);
                    float addAtten = addL.distanceAttenuation * addL.shadowAttenuation;
                    float3 addSSS  = SSSLighting(skinColor, _SkinShadowColor.rgb, addNdotL * addAtten, _SkinSSS * 0.7, _SSSRadius);
                    addLighting   += addSSS * addL.color * addAtten;
                }
                #endif

                // ── Combine ──────────────────────────────────────────────────
                float3 col = diffuse + spec + envSpec + addLighting;

                // Vein tint (very subtle blue in shadow areas)
                float veinMask = saturate(1.0 - NdotL) * (0.04 + _VeinNormalStrength * 0.04);
                col += float3(0.0, 0.01, 0.04) * veinMask * skinColor;

                half4 result = half4(col, 1.0);
                result.rgb = MixFog(result.rgb, IN.fogFactor);
                return result;
            }
            ENDHLSL
        }

        Pass { Name "ShadowCaster" Tags { "LightMode"="ShadowCaster" } ZWrite On ColorMask 0
               HLSLPROGRAM
               #pragma vertex ShadowPassVertex
               #pragma fragment ShadowPassFragment
               #include "Packages/com.unity.render-pipelines.universal/Shaders/ShadowCasterPass.hlsl"
               ENDHLSL }

        Pass { Name "DepthOnly" Tags { "LightMode"="DepthOnly" } ZWrite On ColorMask 0
               HLSLPROGRAM
               #pragma vertex DepthOnlyVertex
               #pragma fragment DepthOnlyFragment
               #include "Packages/com.unity.render-pipelines.universal/Shaders/DepthOnlyPass.hlsl"
               ENDHLSL }

        Pass { Name "DepthNormals" Tags { "LightMode"="DepthNormals" }
               HLSLPROGRAM
               #pragma vertex DepthNormalsVertex
               #pragma fragment DepthNormalsFragment
               #include "Packages/com.unity.render-pipelines.universal/Shaders/DepthNormalsPass.hlsl"
               ENDHLSL }
    }
}
