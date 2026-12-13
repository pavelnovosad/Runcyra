using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static Material _sandDeform;
    private static Material _heatHazeParticleMaterial;

    private static Material GetSandDeformMaterial()
    {
        if (_sandDeform == null)
        {
            _sandDeform = MakeMaterial("RuntimeSandDeform", new Color(0.55f, 0.44f, 0.25f), 0.0f, 0.12f);
        }
        return _sandDeform;
    }

    private static Material GetHeatHazeParticleMaterial()
    {
        if (_heatHazeParticleMaterial == null)
        {
            var shader = Shader.Find("Universal Render Pipeline/Particles/Unlit")
                      ?? Shader.Find("Particles/Standard Unlit")
                      ?? Shader.Find("Standard");
            
            _heatHazeParticleMaterial = new Material(shader) { name = "RuntimeHeatHazeMaterial" };

            int res = 16;
            var tex = new Texture2D(res, res, TextureFormat.RGBA32, false);
            for (int y = 0; y < res; y++)
            {
                for (int x = 0; x < res; x++)
                {
                    float dx = (x - res * 0.5f) / (res * 0.5f);
                    float dy = (y - res * 0.5f) / (res * 0.5f);
                    float dist = Mathf.Sqrt(dx * dx + dy * dy);
                    float alpha = Mathf.Clamp01(1.0f - dist);
                    alpha = alpha * alpha * (3f - 2f * alpha);

                    tex.SetPixel(x, y, new Color(1.0f, 0.96f, 0.90f, alpha * 0.035f));
                }
            }
            tex.Apply();

            // Support both URP and Standard properties
            _heatHazeParticleMaterial.SetTexture("_BaseMap", tex);
            _heatHazeParticleMaterial.SetTexture("_MainTex", tex);
            
            _heatHazeParticleMaterial.SetFloat("_Surface", 1.0f); // 1 = Transparent in URP
            _heatHazeParticleMaterial.SetInt("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.SrcAlpha);
            _heatHazeParticleMaterial.SetInt("_DstBlend", (int)UnityEngine.Rendering.BlendMode.OneMinusSrcAlpha);
            _heatHazeParticleMaterial.SetInt("_ZWrite", 0);
            _heatHazeParticleMaterial.DisableKeyword("_ALPHATEST_ON");
            _heatHazeParticleMaterial.EnableKeyword("_ALPHABLEND_ON");
            _heatHazeParticleMaterial.renderQueue = (int)UnityEngine.Rendering.RenderQueue.Transparent;
        }
        return _heatHazeParticleMaterial;
    }

    public static void SpawnSandLandingImprint(float distance, bool isTJ)
    {
        var pitName = isTJ ? "TJSandPit" : "SandPit";
        var pitGO = GameObject.Find(pitName);
        if (pitGO == null)
        {
            Debug.LogWarning($"[Realism] SandPit not found for landing imprint: {pitName}");
            return;
        }

        var boardName = isTJ ? "TJBoardHop" : "TakeoffBoard";
        var boardGO = GameObject.Find(boardName);
        float boardZ = boardGO != null ? boardGO.transform.position.z : (isTJ ? 4.8f : 5.9f);

        float targetZ = boardZ + distance;
        float targetX = pitGO.transform.position.x + Random.Range(-0.2f, 0.2f);
        
        // Pit top surface Y position
        float targetY = pitGO.transform.position.y + pitGO.transform.localScale.y * 0.5f + 0.005f;

        // Parent to the sand pit so it cleans up naturally when the scene/discipline teardown runs
        var imprintL = CreatePrimitive(pitGO.transform, PrimitiveType.Cube, "SandImprintLeft", Vector3.zero, Vector3.one, GetSandDeformMaterial());
        var imprintR = CreatePrimitive(pitGO.transform, PrimitiveType.Cube, "SandImprintRight", Vector3.zero, Vector3.one, GetSandDeformMaterial());

        // Set absolute position/rotation/scale correctly respecting parent's local space scale
        Vector3 parentLossy = pitGO.transform.lossyScale;
        Vector3 localScaleL = new Vector3(0.12f / parentLossy.x, 0.01f / parentLossy.y, 0.28f / parentLossy.z);
        Vector3 localScaleR = new Vector3(0.12f / parentLossy.x, 0.01f / parentLossy.y, 0.28f / parentLossy.z);

        imprintL.transform.position = new Vector3(targetX - 0.14f, targetY, targetZ - 0.04f);
        imprintL.transform.localScale = localScaleL;
        imprintL.transform.localRotation = Quaternion.Euler(Random.Range(-3f, 3f), Random.Range(-12f, -4f), 0f);

        imprintR.transform.position = new Vector3(targetX + 0.14f, targetY, targetZ + 0.04f);
        imprintR.transform.localScale = localScaleR;
        imprintR.transform.localRotation = Quaternion.Euler(Random.Range(-3f, 3f), Random.Range(4f, 12f), 0f);
        
        Debug.Log($"[Realism] Spawned sand landing footprints at Z={targetZ:0.00} (distance: {distance}m)");
    }

    public static void SpawnFoulWarningIndicator(bool isTJ)
    {
        var stripName = isTJ ? "TJFoulStrip" : "FoulStrip";
        var stripGO = GameObject.Find(stripName);
        if (stripGO == null)
        {
            Debug.LogWarning($"[Realism] Foul strip not found for warning indicator: {stripName}");
            return;
        }

        var flasher = stripGO.GetComponent<FoulFlashEffect>();
        if (flasher == null)
        {
            flasher = stripGO.AddComponent<FoulFlashEffect>();
        }
        flasher.TriggerFlash();
        Debug.Log("[Realism] Triggered foul plasticine strip flashing warning");
    }

    public static void CreateHeatHazeParticles(Transform root, bool stadium)
    {
        var hazeGo = new GameObject("HeatHazeParticles");
        hazeGo.transform.SetParent(root, false);

        if (stadium)
        {
            hazeGo.transform.localPosition = new Vector3(0f, 0.1f, 40f);
        }
        else
        {
            hazeGo.transform.localPosition = new Vector3(0f, 0.1f, -15f);
        }

        var ps = hazeGo.AddComponent<ParticleSystem>();
        
        var main = ps.main;
        main.duration = 4f;
        main.loop = true;
        main.startLifetime = new ParticleSystem.MinMaxCurve(2.0f, 4.0f);
        main.startSpeed = new ParticleSystem.MinMaxCurve(0.12f, 0.38f);
        main.startSize = new ParticleSystem.MinMaxCurve(1.5f, 3.2f);
        main.startColor = Color.white;
        main.gravityModifier = -0.015f; // slowly rises
        main.simulationSpace = ParticleSystemSimulationSpace.World;
        main.maxParticles = stadium ? 60 : 30;

        var emission = ps.emission;
        emission.enabled = true;
        emission.rateOverTime = stadium ? 15f : 8f;

        var shape = ps.shape;
        shape.enabled = true;
        shape.shapeType = ParticleSystemShapeType.Box;
        if (stadium)
        {
            shape.scale = new Vector3(8.5f, 0.1f, 110f); // whole track straight
        }
        else
        {
            shape.scale = new Vector3(25f, 0.1f, 25f); // campus warmup area
        }

        var sizeOverLifetime = ps.sizeOverLifetime;
        sizeOverLifetime.enabled = true;
        var sizeCurve = new AnimationCurve();
        sizeCurve.AddKey(0f, 0.5f);
        sizeCurve.AddKey(0.4f, 1.0f);
        sizeCurve.AddKey(1f, 1.3f);
        sizeOverLifetime.size = new ParticleSystem.MinMaxCurve(1f, sizeCurve);

        var colorOverLifetime = ps.colorOverLifetime;
        colorOverLifetime.enabled = true;
        var gradient = new Gradient();
        gradient.SetKeys(
            new GradientColorKey[] { new GradientColorKey(Color.white, 0f), new GradientColorKey(Color.white, 1f) },
            new GradientAlphaKey[] { 
                new GradientAlphaKey(0f, 0f), 
                new GradientAlphaKey(1f, 0.25f), 
                new GradientAlphaKey(1f, 0.70f), 
                new GradientAlphaKey(0f, 1f) 
            }
        );
        colorOverLifetime.color = gradient;

        var renderer = hazeGo.GetComponent<ParticleSystemRenderer>();
        if (renderer != null)
        {
            renderer.sharedMaterial = GetHeatHazeParticleMaterial();
        }
        
        Debug.Log($"[Realism] Instantiated procedural convective heat haze particle system (stadium: {stadium})");
    }
}
