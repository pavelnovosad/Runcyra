using System.Collections;
using UnityEngine;

public class LabStormLightningGenerator : MonoBehaviour
{
    [Header("Oblast temných bouřkových mraků nad laboratoří")]
    public Transform stormCloudOrigin;
    public Transform labLightningRodTarget; // Hromosvod na střeše laboratoře
    public float cloudSpawnRadius = 25f;

    [Header("Vykreslování hlavního blesku a bočních větví (HDR Modrobílá Emise)")]
    public LineRenderer mainBoltRenderer;
    public LineRenderer[] branchBoltRenderers;
    public Light skyFlashDirectionalLight;

    [Header("Frekvence bouřky a fyzika hromu (Rychlost zvuku = 343 m/s)")]
    public float minStrikeIntervalSec = 4.5f;
    public float maxStrikeIntervalSec = 12.0f;
    public Transform playerListenerTransform;
    public AudioSource thunderAudioSource;
    public AudioClip[] closeThunderCracks;
    public AudioClip[] distantThunderRumbles;

    private float _nextStrikeTimer;

    public float NextStrikeTimer => _nextStrikeTimer;

    private void Start()
    {
        HideAllBolts();
        _nextStrikeTimer = Random.Range(minStrikeIntervalSec, maxStrikeIntervalSec);
    }

    private void Update()
    {
        _nextStrikeTimer -= Time.deltaTime;
        if (_nextStrikeTimer <= 0f)
        {
            _nextStrikeTimer = Random.Range(minStrikeIntervalSec, maxStrikeIntervalSec);
            StartCoroutine(TriggerRealisticLightningStrikeRoutine());
        }
    }

    public void TriggerLightningStrike()
    {
        StartCoroutine(TriggerRealisticLightningStrikeRoutine());
    }

    public IEnumerator TriggerRealisticLightningStrikeRoutine()
    {
        Vector3 cloudStart = stormCloudOrigin != null
            ? stormCloudOrigin.position + new Vector3(Random.Range(-cloudSpawnRadius, cloudSpawnRadius), 0f, Random.Range(-cloudSpawnRadius, cloudSpawnRadius))
            : transform.position + Vector3.up * 85f;

        Vector3 groundEnd = labLightningRodTarget != null
            ? labLightningRodTarget.position
            : transform.position;

        // 1. Vygeneruj fraktální geometrii hlavního kanálu blesku (32 segmentů)
        GenerateJaggedBoltPath(mainBoltRenderer, cloudStart, groundEnd, segments: 32, jaggedness: 3.8f);

        // 2. Vygeneruj vedlejší větve blesku mířící do vzduchu z hlavního kanálu
        if (branchBoltRenderers != null && mainBoltRenderer != null && mainBoltRenderer.positionCount > 10)
        {
            for (int b = 0; b < branchBoltRenderers.Length; b++)
            {
                if (branchBoltRenderers[b] == null) continue;
                int splitIdx = Random.Range(4, mainBoltRenderer.positionCount - 6);
                Vector3 branchStart = mainBoltRenderer.GetPosition(splitIdx);
                Vector3 branchEnd = branchStart + new Vector3(Random.Range(-14f, 14f), Random.Range(-18f, -8f), Random.Range(-14f, 14f));
                GenerateJaggedBoltPath(branchBoltRenderers[b], branchStart, branchEnd, segments: 12, jaggedness: 1.6f);
            }
        }

        // 3. Realistický vícenásobný záblesk (Return Stroke: 3 extrémně rychlé pulzy během 0.18 s)
        for (int pulse = 0; pulse < 3; pulse++)
        {
            SetBoltsVisible(true, flashIntensity: (pulse == 0) ? 8.5f : 4.2f);
            yield return new WaitForSeconds(Random.Range(0.03f, 0.055f));

            SetBoltsVisible(false, flashIntensity: 0f);
            yield return new WaitForSeconds(Random.Range(0.02f, 0.04f));
        }

        // 4. Fyzikální zpoždění hromu podle vzdálenosti hráče od blesku (rychlost zvuku 343 m/s)
        float distToPlayer = playerListenerTransform != null
            ? Vector3.Distance(groundEnd, playerListenerTransform.position)
            : 120f;

        float speedOfSoundDelaySec = CalculateSpeedOfSoundDelay(distToPlayer);
        yield return new WaitForSeconds(speedOfSoundDelaySec);

        PlayThunderSound(distToPlayer);
    }

    public static float CalculateSpeedOfSoundDelay(float distanceMeters)
    {
        return Mathf.Max(0f, distanceMeters / 343.0f);
    }

    public void GenerateJaggedBoltPath(LineRenderer lr, Vector3 start, Vector3 end, int segments, float jaggedness)
    {
        if (lr == null) return;
        lr.positionCount = segments + 1;

        for (int i = 0; i <= segments; i++)
        {
            float t = i / (float)segments;
            Vector3 basePt = Vector3.Lerp(start, end, t);

            // Na začátku (v mraku) a na konci (na hromosvodu laboratoře) je odchylka nulová
            float envelope = Mathf.Sin(t * Mathf.PI);
            Vector3 offset = Random.insideUnitSphere * (jaggedness * envelope);
            offset.y *= 0.25f;

            lr.SetPosition(i, basePt + offset);
        }
    }

    public void SetBoltsVisible(bool visible, float flashIntensity)
    {
        if (mainBoltRenderer != null) mainBoltRenderer.enabled = visible;
        if (branchBoltRenderers != null)
        {
            foreach (var br in branchBoltRenderers)
                if (br != null) br.enabled = visible;
        }
        if (skyFlashDirectionalLight != null)
        {
            skyFlashDirectionalLight.enabled = visible;
            skyFlashDirectionalLight.intensity = flashIntensity;
        }
    }

    public void HideAllBolts() => SetBoltsVisible(false, 0f);

    public void PlayThunderSound(float distanceMeters)
    {
        if (thunderAudioSource == null) return;
        AudioClip[] pool = (distanceMeters < 180f && closeThunderCracks != null && closeThunderCracks.Length > 0)
            ? closeThunderCracks
            : distantThunderRumbles;

        if (pool != null && pool.Length > 0)
        {
            thunderAudioSource.pitch = Random.Range(0.88f, 1.08f);
            thunderAudioSource.PlayOneShot(pool[Random.Range(0, pool.Length)], 1.0f);
        }
    }
}
