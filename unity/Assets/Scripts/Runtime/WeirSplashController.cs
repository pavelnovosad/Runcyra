using UnityEngine;

public class WeirSplashController : MonoBehaviour
{
    private Material _material;
    
    private void Start()
    {
        // Spawns a localized water spray particle system
        var ps = gameObject.AddComponent<ParticleSystem>();
        
        var main = ps.main;
        main.loop = true;
        main.startLifetime = new ParticleSystem.MinMaxCurve(1.2f, 2.0f);
        main.startSpeed = new ParticleSystem.MinMaxCurve(0.4f, 1.0f);
        main.startSize = new ParticleSystem.MinMaxCurve(0.2f, 0.6f);
        main.startColor = new Color(0.95f, 0.97f, 1.0f, 0.20f);
        main.maxParticles = 80;
        main.gravityModifier = 0.2f;
        main.simulationSpace = ParticleSystemSimulationSpace.World;
        
        var emission = ps.emission;
        emission.rateOverTime = 30f;
        
        var shape = ps.shape;
        shape.enabled = true;
        shape.shapeType = ParticleSystemShapeType.Box;
        shape.scale = new Vector3(3.0f, 0.2f, 0.4f);
        
        var velocity = ps.velocityOverLifetime;
        velocity.enabled = true;
        velocity.y = new ParticleSystem.MinMaxCurve(0.3f, 0.8f); // spray slightly upwards
        velocity.z = new ParticleSystem.MinMaxCurve(-0.1f, 0.1f);
        velocity.x = new ParticleSystem.MinMaxCurve(-0.1f, 0.1f);

        var sizeOverLifetime = ps.sizeOverLifetime;
        sizeOverLifetime.enabled = true;
        
        // Setup size curve (starts normal, shrinks at end of lifetime)
        AnimationCurve curve = new AnimationCurve();
        curve.AddKey(0f, 1.0f);
        curve.AddKey(1f, 0.1f);
        sizeOverLifetime.size = new ParticleSystem.MinMaxCurve(1.0f, curve);

        // Material setup
        var psr = gameObject.GetComponent<ParticleSystemRenderer>();
        if (psr != null)
        {
            psr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            psr.receiveShadows = false;
            var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
            _material = new Material(shader) { name = "WeirSplash_Material" };
            _material.SetFloat("_Surface", 1f); // transparent
            _material.SetFloat("_Blend", 0f); // alpha blend
            _material.SetColor("_BaseColor", new Color(0.95f, 0.97f, 1.0f, 0.18f));
            _material.color = new Color(0.95f, 0.97f, 1.0f, 0.18f);
            _material.SetFloat("_Smoothness", 0.05f);
            _material.renderQueue = 3000;
            psr.material = _material;
        }
    }

    private void OnDestroy()
    {
        if (_material != null)
        {
            Destroy(_material);
        }
    }
}
