using UnityEngine;

[RequireComponent(typeof(CharacterController))]
public class AthleteBiomechanicsController : MonoBehaviour
{
    [Header("Ovládání rytmu kroků (Střídání Levá / Pravá noha + Odraz / Předklon)")]
    public KeyCode leftLegKey = KeyCode.A;
    public KeyCode rightLegKey = KeyCode.D;
    public KeyCode hurdleOrJumpKey = KeyCode.Space;
    public KeyCode chestDipFinishKey = KeyCode.W; // Cílový předklon hrudníku do fotobuňky

    [Header("Biomechanické parametry atleta")]
    [Tooltip("Maximální kadence kroků za sekundu (světová špička ~4.6 až 4.85 kroků/s)")]
    public float maxStrideFrequencyHz = 4.75f;

    [Tooltip("Maximální délka jednoho kroku v metrech (Usain Bolt až 2.47 m, průměr ~2.25 m)")]
    public float maxStrideLengthMeters = 2.30f;

    [Header("Reference na kosti pro procedurální náklon trupu (Drive Phase & Chest Dip)")]
    public Transform spineBone;
    public Transform chestBone;
    public Animator animator;

    [Header("Živá telemetrie běhu (pro UI budíky)")]
    public float currentSpeedMetersPerSec;      // Aktuální rychlost v m/s (např. 11.8 m/s = 42.5 km/h)
    public float currentStrideFrequencyHz;      // Aktuální frekvence kroků
    public float currentStrideLengthMeters;     // Aktuální délka kroku
    [Range(0f, 1f)] public float rhythmAccuracy = 1.0f; // Jak přesně hráč trefuje rytmus kroku
    [Range(0f, 1f)] public float atpCpReserve = 1.0f;   // Čistá výbušnost (vydrží ~7 s naplno)
    [Range(0f, 1f)] public float lactateLevel = 0.0f;   // Zakyselení svalů (tuhnutí v závěru 400 m)
    public float distanceRunMeters = 0f;

    private CharacterController _cc;
    private bool _expectingLeftLeg = true;
    private float _timeSinceLastStep = 0f;
    private float _verticalVelocity = 0f;
    private bool _isDippingAtFinish = false;
    private float _dipTimer = 0f;

    public bool ExpectingLeftLeg => _expectingLeftLeg;
    public bool IsDippingAtFinish => _isDippingAtFinish;
    public float VerticalVelocity => _verticalVelocity;
    public float DipTimer => _dipTimer;

    private void Awake()
    {
        _cc = GetComponent<CharacterController>();
    }

    public void Update()
    {
        _timeSinceLastStep += Time.deltaTime;

        HandleRhythmicStrideInput();
        UpdatePhysiologyAndSpeed();
        HandleHurdleClearanceAndChestDip();
        MoveAthleteAlongTrack();
    }

    public void LateUpdate()
    {
        ApplyProceduralTorsoLean();
    }

    private void HandleRhythmicStrideInput()
    {
        bool leftPressed = Input.GetKeyDown(leftLegKey);
        bool rightPressed = Input.GetKeyDown(rightLegKey);

        if (leftPressed)
        {
            ProcessStep(true);
        }
        else if (rightPressed)
        {
            ProcessStep(false);
        }
        else
        {
            // Pokud hráč přestal šlapat, frekvence plynule klesá
            currentStrideFrequencyHz = Mathf.MoveTowards(currentStrideFrequencyHz, 0f, Time.deltaTime * 2.5f);
        }
    }

    /// <summary>
    /// Zpracuje došlap levé nebo pravé nohy (vhodné pro Input i pro simulace a testy).
    /// </summary>
    public void ProcessStep(bool isLeft)
    {
        bool correctAlternation = (_expectingLeftLeg && isLeft) || (!_expectingLeftLeg && !isLeft);
        if (!correctAlternation)
        {
            // Zašobrtnutí (dvakrát stejná noha po sobě): penalizace rytmu a rychlosti!
            rhythmAccuracy = Mathf.Max(0.2f, rhythmAccuracy - 0.25f);
            currentStrideFrequencyHz *= 0.85f;
            return;
        }

        // Ideální interval mezi kroky podle aktuální rychlosti (od 0.42 s na startu po 0.21 s v plném sprintu)
        float speedRatio = Mathf.Clamp01(currentSpeedMetersPerSec / 11.5f);
        float idealStepInterval = Mathf.Lerp(0.42f, 1f / maxStrideFrequencyHz, speedRatio);

        // Odchylka hráčova stisku od ideálního biomechanického rytmu
        float timingError = Mathf.Abs(_timeSinceLastStep - idealStepInterval);
        float stepQuality = Mathf.Clamp01(1f - (timingError / 0.18f));

        rhythmAccuracy = Mathf.Lerp(rhythmAccuracy, stepQuality, 0.35f);

        // Nárůst frekvence a délky kroku při dobrém rytmu
        float lactatePenalty = Mathf.Clamp01(1f - Mathf.Max(0f, lactateLevel - 0.65f) * 0.85f);
        float targetFreq = Mathf.Min(maxStrideFrequencyHz, currentStrideFrequencyHz + Mathf.Lerp(0.08f, 0.42f, stepQuality));
        currentStrideFrequencyHz = targetFreq * lactatePenalty;

        currentStrideLengthMeters = Mathf.Lerp(1.15f, maxStrideLengthMeters, speedRatio) * Mathf.Lerp(0.78f, 1.0f, rhythmAccuracy) * lactatePenalty;

        _expectingLeftLeg = !_expectingLeftLeg;
        _timeSinceLastStep = 0f;
    }

    public void UpdatePhysiologyAndSpeed()
    {
        // Skutečná biomechanická rovnice rychlosti běhu: Rychlost = Frekvence * Délka kroku
        float targetSpeed = currentStrideFrequencyHz * currentStrideLengthMeters;

        // Bonus z ATP-CP systému v prvních 60 metrech sprintu
        if (atpCpReserve > 0.1f && currentStrideFrequencyHz > 3.0f)
        {
            targetSpeed *= 1.04f;
            atpCpReserve = Mathf.MoveTowards(atpCpReserve, 0f, Time.deltaTime * 0.13f);
        }

        // Tvorba laktátu při vysoké intenzitě bez ATP-CP (kritické na 200 m, 400 m a 1500 m)
        if (currentSpeedMetersPerSec > 7.5f && atpCpReserve <= 0.15f)
        {
            lactateLevel = Mathf.MoveTowards(lactateLevel, 1.0f, Time.deltaTime * 0.025f);
        }

        // Penalizace rychlosti, pokud hráč udělal cílový předklon (Chest Dip) příliš dlouho před cílem
        if (_isDippingAtFinish && _dipTimer > 0.35f)
        {
            targetSpeed *= 0.82f;
        }

        currentSpeedMetersPerSec = Mathf.Lerp(currentSpeedMetersPerSec, targetSpeed, Time.deltaTime * 4.5f);

        if (animator != null)
        {
            animator.SetFloat("RunSpeed", currentSpeedMetersPerSec);
            animator.SetFloat("StrideCadence", currentStrideFrequencyHz);
        }
    }

    private void HandleHurdleClearanceAndChestDip()
    {
        if (_cc != null && _cc.isGrounded)
        {
            _verticalVelocity = -1.5f;

            // Skok přes překážku (110 m př. / 400 m př.): Nízký plavmo přechod přes překážku (ne vysoký skok!)
            if (Input.GetKeyDown(hurdleOrJumpKey))
            {
                TriggerHurdleClearance();
            }
        }
        else
        {
            _verticalVelocity += Physics.gravity.y * Time.deltaTime;
        }

        // Cílový předklon hrudníkem (Chest Dip) do fotobuňky
        if (Input.GetKeyDown(chestDipFinishKey) && !_isDippingAtFinish)
        {
            TriggerChestDip();
        }

        if (_isDippingAtFinish)
        {
            _dipTimer += Time.deltaTime;
            if (_dipTimer > 0.85f) _isDippingAtFinish = false;
        }
    }

    public void TriggerHurdleClearance()
    {
        _verticalVelocity = 4.1f; // Přesně pro přechod překážky 1.067 m s minimální ztrátou horizontální rychlosti
        if (animator != null) animator.SetTrigger("HurdleClearance");
    }

    public void TriggerChestDip()
    {
        if (!_isDippingAtFinish)
        {
            _isDippingAtFinish = true;
            _dipTimer = 0f;
        }
    }

    private void MoveAthleteAlongTrack()
    {
        if (_cc == null) return;
        Vector3 move = transform.forward * currentSpeedMetersPerSec + Vector3.up * _verticalVelocity;
        _cc.Move(move * Time.deltaTime);

        Vector3 horizontalDelta = new Vector3(_cc.velocity.x, 0f, _cc.velocity.z);
        distanceRunMeters += horizontalDelta.magnitude * Time.deltaTime;
    }

    /// <summary>
    /// Řídí realistický sklon trupu sprintera:
    /// 1. Drive Phase (0 až 25 m): Hluboký předklon trupu (42° -> 12°) při akceleraci z bloků.
    /// 2. Max Velocity (30 až 98 m): Vzpřímený sprinterský postoj (~8°).
    /// 3. Finish Line Chest Dip: Prudký předklon hrudníku (+34°) do paprsku cílové fotobuňky!
    /// 4. Laktátové vytuhnutí: Mírný záklon hlavy/ramen při vyčerpání v závěru 400 m.
    /// </summary>
    public void ApplyProceduralTorsoLean()
    {
        if (spineBone == null || chestBone == null) return;

        // 1. Akcelerační náklon v prvních 28 metrech (Drive Phase)
        float drivePhaseFactor = Mathf.Clamp01(1f - (distanceRunMeters / 28f));
        float targetLeanAngle = Mathf.Lerp(7f, 38f, drivePhaseFactor) * Mathf.Clamp01(currentSpeedMetersPerSec / 6f);

        // 2. Cílový předklon do fotobuňky (Chest Dip)
        if (_isDippingAtFinish)
        {
            float dipCurve = Mathf.Sin(Mathf.Clamp01(_dipTimer / 0.45f) * Mathf.PI);
            targetLeanAngle += 32f * dipCurve;
        }

        spineBone.localRotation *= Quaternion.Euler(targetLeanAngle * 0.5f, 0f, 0f);
        chestBone.localRotation *= Quaternion.Euler(targetLeanAngle * 0.5f, 0f, 0f);
    }
}
