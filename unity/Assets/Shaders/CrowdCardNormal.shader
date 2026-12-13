// Helper asset — normal map used by CrowdCard renderer for subtle depth
// (Flat generated normal, no real asset needed)
Shader "RunCyra/CrowdCardNormal"
{
    Properties { _Color ("Tint", Color) = (0.5,0.5,1,1) }
    SubShader
    {
        Tags { "RenderType"="Opaque" }
        Pass
        {
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            struct A { float4 p:POSITION; };
            struct V { float4 p:SV_POSITION; };
            CBUFFER_START(UnityPerMaterial) float4 _Color; CBUFFER_END
            V vert(A a) { V o; o.p=TransformObjectToHClip(a.p.xyz); return o; }
            half4 frag(V v):SV_Target { return _Color; }
            ENDHLSL
        }
    }
}
