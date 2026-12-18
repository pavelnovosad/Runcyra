using UnityEngine;

public class ParkFountainsAndDayNightManager : MonoBehaviour
{
    [Header("Denní doba (0.0 = půlnoc, 9.0 = ranní kvalifikace, 18.5 = západ slunce, 21.0 = noční finále)")]
    [Range(0f, 24f)] public float timeOfDayHours = 18.2f;
    public float timeProgressionSpeed = 0.05f; // Rychlost plynutí času

    [Header("Slunce, Měsíc a Osvětlení Parku / Laviček / Stadionu")]
    public Light sunDirectionalLight;
    public Gradient sunColorOverDay;
    public Light[] parkStreetLampLights;       // Bodová světla v lucernách nad lavičkami a cestami
    public Renderer[] parkStreetLampGlasses;   // Skla luceren (Emissive v noci)
    public Light[] stadiumFloodlightTowers;    // Velké reflektorové věže stadionu

    [Header("Tryskající fontánky v parku (Particle Systems + Podvodní LED světla)")]
    public ParticleSystem[] centerGeyserJets;  // Hlavní středové trysky fontán
    public ParticleSystem[] ringArchJets;      // Boční klenuté trysky (8 po obvodu kašny)
    public Light[] fountainUnderwaterLights;   // Podvodní světla ozařující tryskající vodu v noci
    public float maxFountainJetSpeed = 8.5f;

    private bool _nightLightsActive = false;

    public bool NightLightsActive => _nightLightsActive;

    private void Update()
    {
        timeOfDayHours = Mathf.Repeat(timeOfDayHours + Time.deltaTime * timeProgressionSpeed, 24f);

        UpdateSunAndDayNightLighting();
        UpdateFountainWaterJets();
    }

    public void UpdateSunAndDayNightLighting()
    {
        // Úhel slunce na obloze (v 6:00 vychází, ve 12:00 vrcholí, v 18:00 zapadá)
        float sunAngle = ((timeOfDayHours - 6f) / 24f) * 360f;
        if (sunDirectionalLight != null)
        {
            sunDirectionalLight.transform.rotation = Quaternion.Euler(sunAngle, -30f, 0f);
            float dayNormalized = timeOfDayHours / 24f;
            if (sunColorOverDay != null)
                sunDirectionalLight.color = sunColorOverDay.Evaluate(dayNormalized);

            sunDirectionalLight.intensity = Mathf.Clamp01(Mathf.Sin(((timeOfDayHours - 6f) / 12f) * Mathf.PI)) * 1.3f;
        }

        // Automatické sepnutí parkových lamp u laviček, podsvícení fontánek a věží stadionu po 18:15 nebo před 6:30
        bool shouldBeNight = (timeOfDayHours >= 18.25f || timeOfDayHours <= 6.5f);
        if (shouldBeNight != _nightLightsActive)
        {
            _nightLightsActive = shouldBeNight;
            ToggleAllNightLights(_nightLightsActive);
        }
    }

    public void ToggleAllNightLights(bool turnOn)
    {
        _nightLightsActive = turnOn;

        if (parkStreetLampLights != null)
        {
            foreach (Light l in parkStreetLampLights)
                if (l != null) l.enabled = turnOn;
        }

        if (parkStreetLampGlasses != null)
        {
            foreach (Renderer r in parkStreetLampGlasses)
            {
                if (r != null && r.material != null)
                {
                    if (turnOn)
                        r.material.EnableKeyword("_EMISSION");
                    else
                        r.material.DisableKeyword("_EMISSION");
                }
            }
        }

        if (fountainUnderwaterLights != null)
        {
            foreach (Light l in fountainUnderwaterLights)
                if (l != null) l.enabled = turnOn;
        }

        if (stadiumFloodlightTowers != null)
        {
            foreach (Light l in stadiumFloodlightTowers)
                if (l != null) l.enabled = turnOn;
        }
    }

    /// <summary>
    /// Dynamicky moduluje tlak vody v tryskách fontánek, takže vodní sloupec živě pulzuje a stříká.
    /// </summary>
    public void UpdateFountainWaterJets()
    {
        if (centerGeyserJets == null) return;

        // Plynulá choreografie tlaku vody ve fontáně
        float pressureWave = (Mathf.Sin(Time.time * 1.4f) * 0.25f) + 0.75f;
        float jetSpeed = maxFountainJetSpeed * pressureWave;

        foreach (ParticleSystem ps in centerGeyserJets)
        {
            if (ps == null) continue;
            var main = ps.main;
            main.startSpeed = jetSpeed;
        }
    }
}
