using UnityEngine;

public class BiomechanicalInjurySystem : MonoBehaviour
{
    [Header("Reference na systémy pohybu a kariéry")]
    public AthleteBiomechanicsController locomotionController;
    public AthleteCareerAndPeriodization careerPeriodization;

    [Header("3D Modely tejpů a ortéz")]
    [Tooltip("Neoprenová bandáž zadního stehenního svalu (hamstringu) pravé nohy")]
    public GameObject hamstringWrapRight;

    [Tooltip("Kineziologický křížový tejp pravého ramene")]
    public GameObject shoulderKTapeRight;

    [Header("Stav zranění a biomechanická penalizace")]
    public bool hasHamstringStrain = false;
    public bool hasShoulderOverload = false;

    [Tooltip("Penalizace maximální délky kroku při nataženém hamstringu (8 % úbytek délky kroku)")]
    [Range(0.01f, 0.25f)] public float hamstringStridePenalty = 0.08f;

    [Tooltip("Kritická prahová rychlost sprintu, nad kterou hrozí ruptura hamstringu (10.2 m/s = 36.7 km/h)")]
    public float sprintVelocityThreshold = 10.2f;

    private float _originalMaxStrideLength = -1f;

    private void Awake()
    {
        if (locomotionController == null)
            locomotionController = GetComponent<AthleteBiomechanicsController>();

        if (careerPeriodization == null)
            careerPeriodization = GetComponent<AthleteCareerAndPeriodization>();

        ResolveVisualObjectReferences();
    }

    private void Start()
    {
        if (locomotionController != null)
            _originalMaxStrideLength = locomotionController.maxStrideLengthMeters;

        UpdateVisualTapesAndWraps();
    }

    private void Update()
    {
        if (locomotionController == null || hasHamstringStrain) return;

        // Pokud atlet běží maximálním sprintem (>10.2 m/s) pod vysokým zakyselením a únavou
        if (locomotionController.currentSpeedMetersPerSec > sprintVelocityThreshold)
        {
            float fatigue = careerPeriodization != null ? careerPeriodization.acuteFatigue : 50f;
            float risk = EvaluateHamstringStrainRisk(
                locomotionController.currentSpeedMetersPerSec,
                locomotionController.lactateLevel,
                fatigue
            );

            // Pokud riziko překročí 85 %, nastává mikrotrauma / akutní natažení svalu
            if (risk > 0.85f && Random.value < (risk * 0.05f * Time.deltaTime))
            {
                SustainHamstringStrain();
            }
        }
    }

    /// <summary>
    /// Vypočte aktuální biomechanické riziko poranění hamstringu na škále 0.0 až 1.0.
    /// Vychází z rychlosti běhu nad prahem 10.2 m/s, zakyselení (laktátu) a akutní únavy.
    /// </summary>
    public float EvaluateHamstringStrainRisk(float currentSpeed, float lactateLevel, float acuteFatigue)
    {
        if (currentSpeed < sprintVelocityThreshold)
            return 0f;

        float speedExcess = (currentSpeed - sprintVelocityThreshold) / 2.0f; // 0 až 1 pro rychlosti 10.2 až 12.2 m/s
        float fatigueFactor = Mathf.Clamp01(acuteFatigue / 100f);

        float risk = Mathf.Clamp01(speedExcess * 0.40f + lactateLevel * 0.35f + fatigueFactor * 0.25f);
        return risk;
    }

    /// <summary>
    /// Atlet si natáhne zadní stehenní sval (hamstring):
    /// - Zkrátí se délka kroku o 8 % (ztráta odrazové páky)
    /// - Okamžitě se aktivuje 3D neoprenová bandáž Injury_Hamstring_Wrap_R
    /// </summary>
    public void SustainHamstringStrain()
    {
        if (hasHamstringStrain) return;
        hasHamstringStrain = true;

        if (locomotionController != null)
        {
            if (_originalMaxStrideLength <= 0f)
                _originalMaxStrideLength = locomotionController.maxStrideLengthMeters;

            locomotionController.maxStrideLengthMeters *= (1.0f - hamstringStridePenalty);
        }

        UpdateVisualTapesAndWraps();
    }

    /// <summary>
    /// Přetížení rotátorové manžety a úponů pravého ramene (z hodu oštěpem nebo vrhu koulí):
    /// - Penalizace techniky hodu v kariéře
    /// - Aktivace kineziologického tejpu Injury_Shoulder_KTape_R
    /// </summary>
    public void SustainThrowingShoulderOverload()
    {
        if (hasShoulderOverload) return;
        hasShoulderOverload = true;

        if (careerPeriodization != null)
        {
            careerPeriodization.throwingTechnique = Mathf.Max(50f, careerPeriodization.throwingTechnique - 7.5f);
        }

        UpdateVisualTapesAndWraps();
    }

    /// <summary>
    /// Kompletní fyzioterapeutická regenerace:
    /// Zahojí svalové mikrotrhliny, sundá bandáže a vrátí biomechanické parametry do normálu.
    /// </summary>
    public void FullPhysiotherapyHeal()
    {
        if (hasHamstringStrain && locomotionController != null && _originalMaxStrideLength > 0f)
        {
            locomotionController.maxStrideLengthMeters = _originalMaxStrideLength;
        }

        hasHamstringStrain = false;
        hasShoulderOverload = false;

        UpdateVisualTapesAndWraps();
    }

    /// <summary>
    /// Synchronizuje viditelnost 3D tejpů a ortéz podle stavu zranění atleta.
    /// </summary>
    public void UpdateVisualTapesAndWraps()
    {
        ResolveVisualObjectReferences();

        if (hamstringWrapRight != null)
            hamstringWrapRight.SetActive(hasHamstringStrain);

        if (shoulderKTapeRight != null)
            shoulderKTapeRight.SetActive(hasShoulderOverload);
    }

    private void ResolveVisualObjectReferences()
    {
        if (hamstringWrapRight == null)
        {
            Transform found = FindDeepChild(transform, "Injury_Hamstring_Wrap_R") ??
                               FindDeepChild(transform, "Item_Injury_Hamstring_Wrap_R");
            if (found != null) hamstringWrapRight = found.gameObject;
        }

        if (shoulderKTapeRight == null)
        {
            Transform found = FindDeepChild(transform, "Injury_Shoulder_KTape_R") ??
                               FindDeepChild(transform, "Item_Injury_Shoulder_KTape_R");
            if (found != null) shoulderKTapeRight = found.gameObject;
        }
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
