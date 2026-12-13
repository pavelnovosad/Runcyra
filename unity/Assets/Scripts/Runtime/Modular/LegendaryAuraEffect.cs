using UnityEngine;

namespace RunCyra.Modular
{
    public enum LegendaryEffectType
    {
        None,
        InfernoFlame,
        CosmicVoid,
        ThunderLightning,
        GoldenEmperor
    }

    /// <summary>
    /// Spawns and drives real-time procedural particle effects for Legendary athlete items
    /// (e.g. Inferno Flame, Cosmic Galaxy, Thunderbolt Lightning, Golden Emperor Aura).
    /// </summary>
    public class LegendaryAuraEffect : MonoBehaviour
    {
        private ParticleSystem _currentPs;
        private Light _auraLight;
        private LegendaryEffectType _activeType = LegendaryEffectType.None;

        public void ApplyEffect(LegendaryEffectType effectType)
        {
            if (_activeType == effectType && _currentPs != null) return;
            ClearEffect();

            _activeType = effectType;
            if (effectType == LegendaryEffectType.None) return;

            var auraGo = new GameObject("Legendary_Aura_VFX");
            auraGo.transform.SetParent(transform, false);
            auraGo.transform.localPosition = new Vector3(0f, 1.1f, 0f);

            _currentPs = auraGo.AddComponent<ParticleSystem>();
            var psr = auraGo.GetComponent<ParticleSystemRenderer>();
            var main = _currentPs.main;
            var emission = _currentPs.emission;
            var shape = _currentPs.shape;
            var colorOverLifetime = _currentPs.colorOverLifetime;
            var sizeOverLifetime = _currentPs.sizeOverLifetime;

            // Use default particle material
            var shader = Shader.Find("Universal Render Pipeline/Particles/Unlit") ?? Shader.Find("Particles/Standard Unlit") ?? Shader.Find("Sprites/Default");
            psr.material = new Material(shader);

            _auraLight = auraGo.AddComponent<Light>();
            _auraLight.type = LightType.Point;
            _auraLight.range = 2.5f;
            _auraLight.intensity = 1.2f;

            switch (effectType)
            {
                case LegendaryEffectType.InfernoFlame:
                    ConfigureInfernoFlame(main, emission, shape, colorOverLifetime, sizeOverLifetime, psr, _auraLight);
                    break;

                case LegendaryEffectType.CosmicVoid:
                    ConfigureCosmicVoid(main, emission, shape, colorOverLifetime, sizeOverLifetime, psr, _auraLight);
                    break;

                case LegendaryEffectType.ThunderLightning:
                    ConfigureThunderLightning(main, emission, shape, colorOverLifetime, sizeOverLifetime, psr, _auraLight);
                    break;

                case LegendaryEffectType.GoldenEmperor:
                    ConfigureGoldenEmperor(main, emission, shape, colorOverLifetime, sizeOverLifetime, psr, _auraLight);
                    break;
            }

            _currentPs.Play();
        }

        private void ConfigureInfernoFlame(
            ParticleSystem.MainModule main,
            ParticleSystem.EmissionModule emission,
            ParticleSystem.ShapeModule shape,
            ParticleSystem.ColorOverLifetimeModule col,
            ParticleSystem.SizeOverLifetimeModule size,
            ParticleSystemRenderer psr,
            Light light)
        {
            main.startLifetime = new ParticleSystem.MinMaxCurve(0.6f, 1.2f);
            main.startSpeed = new ParticleSystem.MinMaxCurve(0.4f, 1.0f);
            main.startSize = new ParticleSystem.MinMaxCurve(0.12f, 0.28f);
            main.simulationSpace = ParticleSystemSimulationSpace.Local;
            main.gravityModifier = -0.3f; // rise upwards

            emission.rateOverTime = 40;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale = new Vector3(0.5f, 0.9f, 0.3f);

            col.enabled = true;
            var grad = new Gradient();
            grad.SetKeys(
                new[] { new GradientColorKey(new Color(1f, 0.9f, 0.3f), 0f), new GradientColorKey(new Color(1f, 0.25f, 0.05f), 0.5f), new GradientColorKey(new Color(0.3f, 0.05f, 0.05f), 1f) },
                new[] { new GradientAlphaKey(0.8f, 0f), new GradientAlphaKey(0.9f, 0.3f), new GradientAlphaKey(0f, 1f) }
            );
            col.color = grad;

            light.color = new Color(1f, 0.45f, 0.1f);
            light.intensity = 1.8f;
        }

        private void ConfigureCosmicVoid(
            ParticleSystem.MainModule main,
            ParticleSystem.EmissionModule emission,
            ParticleSystem.ShapeModule shape,
            ParticleSystem.ColorOverLifetimeModule col,
            ParticleSystem.SizeOverLifetimeModule size,
            ParticleSystemRenderer psr,
            Light light)
        {
            main.startLifetime = new ParticleSystem.MinMaxCurve(1.2f, 2.0f);
            main.startSpeed = new ParticleSystem.MinMaxCurve(0.1f, 0.3f);
            main.startSize = new ParticleSystem.MinMaxCurve(0.08f, 0.20f);
            main.simulationSpace = ParticleSystemSimulationSpace.Local;

            emission.rateOverTime = 30;
            shape.shapeType = ParticleSystemShapeType.Sphere;
            shape.radius = 0.6f;

            col.enabled = true;
            var grad = new Gradient();
            grad.SetKeys(
                new[] { new GradientColorKey(new Color(0.2f, 0.8f, 1f), 0f), new GradientColorKey(new Color(0.8f, 0.2f, 1f), 0.5f), new GradientColorKey(new Color(0.1f, 0.05f, 0.4f), 1f) },
                new[] { new GradientAlphaKey(0.9f, 0f), new GradientAlphaKey(0.7f, 0.7f), new GradientAlphaKey(0f, 1f) }
            );
            col.color = grad;

            light.color = new Color(0.6f, 0.2f, 1f);
            light.intensity = 1.4f;
        }

        private void ConfigureThunderLightning(
            ParticleSystem.MainModule main,
            ParticleSystem.EmissionModule emission,
            ParticleSystem.ShapeModule shape,
            ParticleSystem.ColorOverLifetimeModule col,
            ParticleSystem.SizeOverLifetimeModule size,
            ParticleSystemRenderer psr,
            Light light)
        {
            main.startLifetime = new ParticleSystem.MinMaxCurve(0.15f, 0.35f);
            main.startSpeed = new ParticleSystem.MinMaxCurve(1.2f, 2.5f);
            main.startSize = new ParticleSystem.MinMaxCurve(0.06f, 0.16f);
            main.simulationSpace = ParticleSystemSimulationSpace.Local;

            emission.rateOverTime = 50;
            shape.shapeType = ParticleSystemShapeType.Cone;
            shape.angle = 45f;
            shape.radius = 0.4f;

            col.enabled = true;
            var grad = new Gradient();
            grad.SetKeys(
                new[] { new GradientColorKey(new Color(0.9f, 1f, 1f), 0f), new GradientColorKey(new Color(0.2f, 0.9f, 1f), 0.5f), new GradientColorKey(new Color(0.05f, 0.4f, 1f), 1f) },
                new[] { new GradientAlphaKey(1f, 0f), new GradientAlphaKey(0.8f, 0.5f), new GradientAlphaKey(0f, 1f) }
            );
            col.color = grad;

            light.color = new Color(0.3f, 0.9f, 1f);
            light.intensity = 2.0f;
        }

        private void ConfigureGoldenEmperor(
            ParticleSystem.MainModule main,
            ParticleSystem.EmissionModule emission,
            ParticleSystem.ShapeModule shape,
            ParticleSystem.ColorOverLifetimeModule col,
            ParticleSystem.SizeOverLifetimeModule size,
            ParticleSystemRenderer psr,
            Light light)
        {
            main.startLifetime = new ParticleSystem.MinMaxCurve(0.8f, 1.6f);
            main.startSpeed = new ParticleSystem.MinMaxCurve(0.2f, 0.5f);
            main.startSize = new ParticleSystem.MinMaxCurve(0.08f, 0.22f);
            main.simulationSpace = ParticleSystemSimulationSpace.Local;

            emission.rateOverTime = 35;
            shape.shapeType = ParticleSystemShapeType.Sphere;
            shape.radius = 0.55f;

            col.enabled = true;
            var grad = new Gradient();
            grad.SetKeys(
                new[] { new GradientColorKey(new Color(1f, 1f, 0.7f), 0f), new GradientColorKey(new Color(1f, 0.8f, 0.1f), 0.5f), new GradientColorKey(new Color(0.8f, 0.5f, 0.05f), 1f) },
                new[] { new GradientAlphaKey(0.9f, 0f), new GradientAlphaKey(0.8f, 0.6f), new GradientAlphaKey(0f, 1f) }
            );
            col.color = grad;

            light.color = new Color(1f, 0.85f, 0.3f);
            light.intensity = 1.6f;
        }

        public void ClearEffect()
        {
            if (_currentPs != null)
            {
                DestroyImmediate(_currentPs.gameObject);
                _currentPs = null;
            }
            _activeType = LegendaryEffectType.None;
        }
    }
}
