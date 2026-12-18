using System.Collections;
using UnityEngine;

public class VictoryCeremonyDirector : MonoBehaviour
{
    [Header("Místa na stupních vítězů (Podium 1 - 2 - 3)")]
    public Transform goldPodiumSpot;    // 1. místo (výška 0.50 m)
    public Transform silverPodiumSpot;  // 2. místo (výška 0.35 m)
    public Transform bronzePodiumSpot;  // 3. místo (výška 0.20 m)

    [Header("Státní vlajky medailistů")]
    public Transform goldFlagTransform;
    public Transform silverFlagTransform;
    public Transform bronzeFlagTransform;
    public float flagMaxRaiseHeight = 5.5f;

    [Header("Trofej a Medaile")]
    public GameObject victoryTrophy;

    [Header("Atmosféra a Hymna")]
    public StadiumGPUCrowdAndAtmosphere crowdAtmosphere;
    public AudioSource nationalAnthemAudioSource;
    public AudioClip anthemAudioClip;
    public float anthemDuration = 45f;

    [Header("Stav ceremoniálu")]
    public bool isCeremonyActive = false;
    public float ceremonyElapsedTimer = 0f;

    private Vector3 _goldFlagStartPos;
    private Vector3 _silverFlagStartPos;
    private Vector3 _bronzeFlagStartPos;

    // Barvy a vlastnosti kovů medailí
    public static readonly Color GoldColor = new Color(1.0f, 0.82f, 0.15f);
    public static readonly Color SilverColor = new Color(0.86f, 0.88f, 0.90f);
    public static readonly Color BronzeColor = new Color(0.80f, 0.50f, 0.22f);

    private void Awake()
    {
        if (goldFlagTransform != null) _goldFlagStartPos = goldFlagTransform.localPosition;
        if (silverFlagTransform != null) _silverFlagStartPos = silverFlagTransform.localPosition;
        if (bronzeFlagTransform != null) _bronzeFlagStartPos = bronzeFlagTransform.localPosition;

        if (crowdAtmosphere == null)
            crowdAtmosphere = FindAnyObjectByType<StadiumGPUCrowdAndAtmosphere>();
    }

    private void Update()
    {
        if (!isCeremonyActive) return;

        ceremonyElapsedTimer += Time.deltaTime;
        float progress = Mathf.Clamp01(ceremonyElapsedTimer / Mathf.Max(1f, anthemDuration));

        // Plynulé stoupání vlajek na stožárech během přehrávání státní hymny
        if (goldFlagTransform != null)
            goldFlagTransform.localPosition = _goldFlagStartPos + Vector3.up * (progress * flagMaxRaiseHeight);

        if (silverFlagTransform != null)
            silverFlagTransform.localPosition = _silverFlagStartPos + Vector3.up * (progress * flagMaxRaiseHeight * 0.92f);

        if (bronzeFlagTransform != null)
            bronzeFlagTransform.localPosition = _bronzeFlagStartPos + Vector3.up * (progress * flagMaxRaiseHeight * 0.85f);

        if (ceremonyElapsedTimer >= anthemDuration && nationalAnthemAudioSource != null && !nationalAnthemAudioSource.isPlaying)
        {
            // Po skončení hymny návrat stadionu k mexické vlně / potlesku
            if (crowdAtmosphere != null)
                crowdAtmosphere.currentState = StadiumGPUCrowdAndAtmosphere.CrowdState.MexicanWave;
        }
    }

    /// <summary>
    /// Zahájí slavnostní medailový ceremoniál pro 3 nejlepší vícebojaře / sprintery.
    /// </summary>
    public void StartCeremony(GameObject goldAthlete, GameObject silverAthlete, GameObject bronzeAthlete)
    {
        isCeremonyActive = true;
        ceremonyElapsedTimer = 0f;

        if (goldAthlete != null) PlaceMedalistOnPodium(goldAthlete, 1);
        if (silverAthlete != null) PlaceMedalistOnPodium(silverAthlete, 2);
        if (bronzeAthlete != null) PlaceMedalistOnPodium(bronzeAthlete, 3);

        if (victoryTrophy != null)
        {
            victoryTrophy.SetActive(true);
            if (goldPodiumSpot != null)
                victoryTrophy.transform.position = goldPodiumSpot.position + goldPodiumSpot.forward * 0.6f;
        }

        // Stadion propuká v bouřlivý jásot s blesky fotoaparátů
        if (crowdAtmosphere != null)
            crowdAtmosphere.currentState = StadiumGPUCrowdAndAtmosphere.CrowdState.WorldRecordFrenzy;

        // Přehrání hymny vítěze
        if (nationalAnthemAudioSource != null && anthemAudioClip != null)
        {
            nationalAnthemAudioSource.clip = anthemAudioClip;
            nationalAnthemAudioSource.Play();
        }
    }

    /// <summary>
    /// Umístí atleta na příslušný stupínek vítězů a nasadí mu olympijskou medaili správného kovu.
    /// </summary>
    public void PlaceMedalistOnPodium(GameObject athlete, int rank)
    {
        if (athlete == null) return;

        Transform targetSpot = null;
        Color metalColor = GoldColor;
        float metallic = 0.95f;
        float roughness = 0.18f;

        switch (rank)
        {
            case 1:
                targetSpot = goldPodiumSpot;
                metalColor = GoldColor;
                metallic = 0.96f;
                roughness = 0.14f;
                break;
            case 2:
                targetSpot = silverPodiumSpot;
                metalColor = SilverColor;
                metallic = 0.92f;
                roughness = 0.22f;
                break;
            case 3:
                targetSpot = bronzePodiumSpot;
                metalColor = BronzeColor;
                metallic = 0.85f;
                roughness = 0.35f;
                break;
        }

        if (targetSpot != null)
        {
            athlete.transform.position = targetSpot.position;
            athlete.transform.rotation = targetSpot.rotation;
        }

        // Vyhledání a aktivace olympijské medaile na krku atleta
        Transform medalTransform = FindDeepChild(athlete.transform, "Accessory_OlympicMedal") ??
                                   FindDeepChild(athlete.transform, "Item_Accessory_OlympicMedal");

        if (medalTransform != null)
        {
            medalTransform.gameObject.SetActive(true);
            Renderer medalRenderer = medalTransform.GetComponent<Renderer>();
            if (medalRenderer != null)
            {
                MaterialPropertyBlock mpb = new MaterialPropertyBlock();
                medalRenderer.GetPropertyBlock(mpb);
                mpb.SetColor("_BaseColor", metalColor);
                mpb.SetColor("_Color", metalColor);
                mpb.SetFloat("_Metallic", metallic);
                mpb.SetFloat("_Smoothness", 1f - roughness);
                medalRenderer.SetPropertyBlock(mpb);
            }
        }
    }

    /// <summary>
    /// Ukončí ceremoniál a skryje trofej.
    /// </summary>
    public void EndCeremony()
    {
        isCeremonyActive = false;
        ceremonyElapsedTimer = 0f;

        if (nationalAnthemAudioSource != null && nationalAnthemAudioSource.isPlaying)
            nationalAnthemAudioSource.Stop();

        if (crowdAtmosphere != null)
            crowdAtmosphere.currentState = StadiumGPUCrowdAndAtmosphere.CrowdState.IdleMurmur;
    }

    private Transform FindDeepChild(Transform parent, string name)
    {
        foreach (Transform child in parent.GetComponentsInChildren<Transform>(true))
        {
            if (child.name.Equals(name, System.StringComparison.OrdinalIgnoreCase))
                return child;
        }
        return null;
    }
}
