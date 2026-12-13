using UnityEngine;

public class RecoveryZoneInteractionController : MonoBehaviour
{
    public Transform leftPavilion;  // Ice Bath Pavilion
    public Transform rightPavilion; // Sauna Pavilion

    private Transform _frostAthlete;
    private Transform _solarAthlete;

    private ParticleSystem _frostParticles;
    private ParticleSystem _solarParticles;

    private AudioSource _frostAudio;
    private AudioSource _solarAudio;

    private void Start()
    {
        SetupInteractions();
    }

    private void SetupInteractions()
    {
        var state = WorldGameStateStore.Load();
        
        bool hasFrost = false;
        bool hasSolar = false;

        if (state.inventory != null)
        {
            foreach (var entry in state.inventory)
            {
                if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                {
                    var id = entry.itemId.Substring("item_equipped_".Length);
                    if (id == "avatar_frost" || id == "spikes_frost") hasFrost = true;
                    if (id == "avatar_solar" || id == "spikes_solar") hasSolar = true;
                }
            }
        }
        if (state.runnerKitKey == "avatar_frost" || state.runnerKitKey == "spikes_frost") hasFrost = true;
        if (state.runnerKitKey == "avatar_solar" || state.runnerKitKey == "spikes_solar") hasSolar = true;

        // Frost Interaction: Sitting in the left Ice Bath (IceBathA at -1.4f, 0.46f, 0f)
        if (hasFrost && leftPavilion != null)
        {
            _frostAthlete = new GameObject("FrostAthleteSitting").transform;
            _frostAthlete.SetParent(leftPavilion, false);
            // Local coordinates relative to LeftPavilion
            _frostAthlete.localPosition = new Vector3(-1.4f, 0.28f, 25.0f - 25.0f); // offset z=0
            _frostAthlete.localScale = new Vector3(0.8f, 0.8f, 0.8f);

            var frostState = new WorldGameState
            {
                runnerGender = state.runnerGender,
                runnerKitKey = "avatar_frost",
                runnerBodyType = state.runnerBodyType,
                runnerSkinToneIndex = state.runnerSkinToneIndex,
                runnerHairStyle = state.runnerHairStyle,
                runnerHeightScale = 0.8f
            };
            WorldRuntimeEnhancer.EnsureRunner(_frostAthlete.parent, _frostAthlete);
            WorldRuntimeEnhancer.ApplyAthleteAppearance(_frostAthlete, frostState);

            _frostParticles = CreateIceFreezingParticles(_frostAthlete);
            
            _frostAudio = _frostAthlete.gameObject.AddComponent<AudioSource>();
            _frostAudio.spatialBlend = 1f;
            _frostAudio.minDistance = 2f;
            _frostAudio.maxDistance = 20f;
            _frostAudio.loop = true;
            _frostAudio.clip = CreateIceCracklingClip();
            _frostAudio.volume = 0.25f;
            _frostAudio.Play();
        }

        // Solar Interaction: Inside Sauna (Right pavilion at x = 13f)
        if (hasSolar && rightPavilion != null)
        {
            _solarAthlete = new GameObject("SolarAthleteSitting").transform;
            _solarAthlete.SetParent(rightPavilion, false);
            // Local coordinates relative to RightPavilion
            _solarAthlete.localPosition = new Vector3(0f, 0.65f, -0.2f);
            _solarAthlete.localScale = new Vector3(0.8f, 0.8f, 0.8f);

            var solarState = new WorldGameState
            {
                runnerGender = state.runnerGender,
                runnerKitKey = "avatar_solar",
                runnerBodyType = state.runnerBodyType,
                runnerSkinToneIndex = state.runnerSkinToneIndex,
                runnerHairStyle = state.runnerHairStyle,
                runnerHeightScale = 0.8f
            };
            WorldRuntimeEnhancer.EnsureRunner(_solarAthlete.parent, _solarAthlete);
            WorldRuntimeEnhancer.ApplyAthleteAppearance(_solarAthlete, solarState);

            _solarParticles = CreateSteamBlastParticles(_solarAthlete);

            _solarAudio = _solarAthlete.gameObject.AddComponent<AudioSource>();
            _solarAudio.spatialBlend = 1f;
            _solarAudio.minDistance = 2f;
            _solarAudio.maxDistance = 20f;
            _solarAudio.loop = true;
            _solarAudio.clip = CreateSteamSizzleClip();
            _solarAudio.volume = 0.25f;
            _solarAudio.Play();
        }
    }

    private ParticleSystem CreateIceFreezingParticles(Transform parent)
    {
        var go = new GameObject("IceFreezingParticles");
        go.transform.SetParent(parent, false);
        go.transform.localPosition = new Vector3(0f, 0.4f, 0f);

        var ps = go.AddComponent<ParticleSystem>();
        var main = ps.main;
        main.startColor = new ParticleSystem.MinMaxGradient(new Color(0.6f, 0.9f, 1.0f, 0.8f), new Color(0.8f, 0.95f, 1.0f, 0.2f));
        main.startSize = new ParticleSystem.MinMaxCurve(0.04f, 0.12f);
        main.startLifetime = new ParticleSystem.MinMaxCurve(1.5f, 2.5f);
        main.startSpeed = new ParticleSystem.MinMaxCurve(0.1f, 0.3f);
        main.maxParticles = 50;
        main.simulationSpace = ParticleSystemSimulationSpace.World;

        var emission = ps.emission;
        emission.rateOverTime = 12f;

        var shape = ps.shape;
        shape.shapeType = ParticleSystemShapeType.Cone;
        shape.radius = 0.3f;
        shape.angle = 15f;

        var velocity = ps.velocityOverLifetime;
        velocity.enabled = true;
        velocity.y = new ParticleSystem.MinMaxCurve(0.1f, 0.4f);

        var sol = ps.sizeOverLifetime;
        sol.enabled = true;
        AnimationCurve curve = new AnimationCurve();
        curve.AddKey(0f, 1f);
        curve.AddKey(0.8f, 0.8f);
        curve.AddKey(1f, 0f);
        sol.size = new ParticleSystem.MinMaxCurve(1f, curve);

        var psr = go.GetComponent<ParticleSystemRenderer>();
        psr.material = new Material(Shader.Find("Sprites/Default"));

        ps.Play();
        return ps;
    }

    private ParticleSystem CreateSteamBlastParticles(Transform parent)
    {
        var go = new GameObject("SteamBlastParticles");
        go.transform.SetParent(parent, false);
        go.transform.localPosition = new Vector3(0f, 0.2f, 0f);

        var ps = go.AddComponent<ParticleSystem>();
        var main = ps.main;
        main.startColor = new ParticleSystem.MinMaxGradient(new Color(0.95f, 0.95f, 0.95f, 0.4f), new Color(1f, 1f, 1f, 0.05f));
        main.startSize = new ParticleSystem.MinMaxCurve(0.2f, 0.4f);
        main.startLifetime = new ParticleSystem.MinMaxCurve(1.8f, 2.8f);
        main.startSpeed = new ParticleSystem.MinMaxCurve(0.4f, 0.8f);
        main.maxParticles = 80;
        main.simulationSpace = ParticleSystemSimulationSpace.World;

        var emission = ps.emission;
        emission.rateOverTime = 25f;

        var shape = ps.shape;
        shape.shapeType = ParticleSystemShapeType.Box;
        shape.scale = new Vector3(1.2f, 0.2f, 1.2f);

        var velocity = ps.velocityOverLifetime;
        velocity.enabled = true;
        velocity.y = new ParticleSystem.MinMaxCurve(0.5f, 1.0f);

        var sol = ps.sizeOverLifetime;
        sol.enabled = true;
        AnimationCurve curve = new AnimationCurve();
        curve.AddKey(0f, 0.4f);
        curve.AddKey(0.5f, 1f);
        curve.AddKey(1f, 1.5f);
        sol.size = new ParticleSystem.MinMaxCurve(1f, curve);

        var psr = go.GetComponent<ParticleSystemRenderer>();
        psr.material = new Material(Shader.Find("Sprites/Default"));

        ps.Play();
        return ps;
    }

    private AudioClip CreateIceCracklingClip()
    {
        int sampleRate = 22050;
        float duration = 2.0f;
        int sampleCount = Mathf.RoundToInt(sampleRate * duration);
        float[] data = new float[sampleCount];

        for (int i = 0; i < sampleCount; i++)
        {
            float t = i / (float)sampleRate;
            float noise = UnityEngine.Random.Range(-1.0f, 1.0f);
            
            float crackle = 0f;
            if (UnityEngine.Random.value < 0.003f)
            {
                crackle = UnityEngine.Random.Range(0.4f, 1.0f);
            }

            float shimmer = Mathf.Sin(t * 800f * Mathf.PI * 2f) * 0.05f * Mathf.Sin(t * 12f * Mathf.PI * 2f);
            data[i] = (noise * 0.02f + shimmer + crackle * 0.8f) * 0.12f;
        }

        AudioClip clip = AudioClip.Create("IceCrackling", sampleCount, 1, sampleRate, false);
        clip.SetData(data, 0);
        return clip;
    }

    private AudioClip CreateSteamSizzleClip()
    {
        int sampleRate = 22050;
        float duration = 1.5f;
        int sampleCount = Mathf.RoundToInt(sampleRate * duration);
        float[] data = new float[sampleCount];

        for (int i = 0; i < sampleCount; i++)
        {
            float t = i / (float)sampleRate;
            float noise = UnityEngine.Random.Range(-1.0f, 1.0f);
            
            float sizzle = Mathf.Sin(t * 4000f * Mathf.PI * 2f) * 0.15f * Mathf.Sin(t * 60f * Mathf.PI * 2f);
            data[i] = (noise * 0.7f + sizzle) * 0.08f;
        }

        AudioClip clip = AudioClip.Create("SteamSizzle", sampleCount, 1, sampleRate, false);
        clip.SetData(data, 0);
        return clip;
    }
}
