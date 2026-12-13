using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Procedural PBR Micro-Texture, Normal Map & Pore Map Baker.
    /// Synthesizes high-resolution tangent-space Normal maps, Ambient Occlusion, and Height displacement maps
    /// for Tartan granule rubber, Spandex kit fabric weave, and human skin micro-pores.
    /// </summary>
    public static class PbrProceduralTextureBaker
    {
        public enum SurfaceMaterialType
        {
            TartanRubberGranules,
            AthleteSpandexFabric,
            HumanSkinMicroPores,
            StadiumWeatheredConcrete
        }

        /// <summary>
        /// Pure static calculation of tangent-space Normal and Height values at UV coordinates.
        /// </summary>
        public static (Vector3 normal, float height, float roughness) EvaluatePbrMicroSurface(
            SurfaceMaterialType surfaceType,
            float u,
            float v,
            float scale = 32f)
        {
            float su = u * scale;
            float sv = v * scale;
            float h = 0.5f;
            float rough = 0.5f;
            Vector3 n = Vector3.up;

            switch (surfaceType)
            {
                case SurfaceMaterialType.TartanRubberGranules:
                    // Voronoi-like granule height cellular noise approximation
                    float g1 = Mathf.Sin(su * 2.1f) * Mathf.Cos(sv * 2.3f);
                    float g2 = Mathf.Sin(su * 4.7f + 1.2f) * Mathf.Cos(sv * 5.1f + 0.8f) * 0.5f;
                    h = Mathf.Clamp01(0.5f + (g1 + g2) * 0.35f);
                    rough = 0.82f + (g2 * 0.12f);

                    // Compute tangent normal from height gradients (dh/du, dh/dv)
                    float dhu = Mathf.Cos(su * 2.1f) * 2.1f * Mathf.Cos(sv * 2.3f) * 0.35f;
                    float dhv = -Mathf.Sin(su * 2.1f) * Mathf.Sin(sv * 2.3f) * 2.3f * 0.35f;
                    n = new Vector3(-dhu * 0.45f, 1.0f, -dhv * 0.45f).normalized;
                    break;

                case SurfaceMaterialType.AthleteSpandexFabric:
                    // Anisotropic fine weave mesh pattern (cross-hatch high frequency)
                    float weaveU = Mathf.Sin(su * 80f);
                    float weaveV = Mathf.Sin(sv * 80f);
                    h = 0.5f + (weaveU * weaveV * 0.18f);
                    rough = 0.45f + (Mathf.Abs(weaveU - weaveV) * 0.15f);

                    float fdu = Mathf.Cos(su * 80f) * 80f * weaveV * 0.003f;
                    float fdv = weaveU * Mathf.Cos(sv * 80f) * 80f * 0.003f;
                    n = new Vector3(-fdu, 1.0f, -fdv).normalized;
                    break;

                case SurfaceMaterialType.HumanSkinMicroPores:
                    // Micro-pore fine stippling and dermal ridges
                    float pore1 = Mathf.Sin(su * 120f) * Mathf.Cos(sv * 120f);
                    float pore2 = Mathf.Sin(su * 240f + 0.4f) * Mathf.Cos(sv * 240f + 0.7f) * 0.5f;
                    h = Mathf.Clamp01(0.5f + (pore1 + pore2) * 0.15f);
                    rough = 0.62f + (pore1 * 0.08f);

                    float sdu = Mathf.Cos(su * 120f) * 120f * Mathf.Cos(sv * 120f) * 0.002f;
                    float sdv = -Mathf.Sin(su * 120f) * Mathf.Sin(sv * 120f) * 120f * 0.002f;
                    n = new Vector3(-sdu, 1.0f, -sdv).normalized;
                    break;

                case SurfaceMaterialType.StadiumWeatheredConcrete:
                default:
                    float c1 = Mathf.Sin(su * 1.5f) * Mathf.Cos(sv * 1.5f);
                    float c2 = Mathf.Sin(su * 8.0f) * Mathf.Cos(sv * 8.0f) * 0.25f;
                    h = Mathf.Clamp01(0.5f + (c1 * 0.3f + c2));
                    rough = 0.88f;
                    n = new Vector3(-c1 * 0.2f, 1.0f, -c2 * 0.2f).normalized;
                    break;
            }

            return (n, h, rough);
        }

        /// <summary>
        /// Generates a Texture2D Normal Map in memory.
        /// </summary>
        public static Texture2D BakeNormalMap(SurfaceMaterialType surfaceType, int resolution = 256, float scale = 32f)
        {
            var tex = new Texture2D(resolution, resolution, TextureFormat.RGBA32, false);
            for (int y = 0; y < resolution; y++)
            {
                float v = y / (float)resolution;
                for (int x = 0; x < resolution; x++)
                {
                    float u = x / (float)resolution;
                    var (normal, _, _) = EvaluatePbrMicroSurface(surfaceType, u, v, scale);

                    // Pack tangent normal (-1..1) into RGB (0..1)
                    Color color = new Color(
                        (normal.x * 0.5f) + 0.5f,
                        (normal.z * 0.5f) + 0.5f, // Tangent Y maps to Texture G/B
                        (normal.y * 0.5f) + 0.5f,
                        1.0f
                    );
                    tex.SetPixel(x, y, color);
                }
            }
            tex.Apply();
            return tex;
        }
    }
}
