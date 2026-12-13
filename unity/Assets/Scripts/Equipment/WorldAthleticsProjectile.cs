using UnityEngine;

[RequireComponent(typeof(Rigidbody))]
public class WorldAthleticsProjectile : MonoBehaviour
{
    public enum ImplementType { Javelin_800g, Discus_2kg, ShotPut_7260g }

    [Header("Typ atletického náčiní")]
    public ImplementType implementType = ImplementType.Javelin_800g;

    [Header("Aerodynamické parametry (reálné hodnoty World Athletics)")]
    [Tooltip("Hustota vzduchu na stadionu (kg/m3) - u moře 1.225, v Mexiku/nadmořské výšce ~1.0")]
    public float airDensity = 1.225f;

    [Tooltip("Rychlost a směr větru na stadionu v m/s (např. +2.0 m/s do zad nebo protivítr)")]
    public Vector3 stadiumWindVelocity = Vector3.zero;

    [Header("Reference pro Oštěp (Javelin)")]
    [Tooltip("Pozice kovového hrotu oštěpu (1.06 m před těžištěm) pro detekci zapíchnutí")]
    public Transform javelinTipTransform;

    [Tooltip("Vizuální Mesh oštěpu (dítě objektu), který po zapíchnutí do trávy pružně kmitá")]
    public Transform visualMeshTransform;

    private Rigidbody _rb;
    private bool _isInFlight = false;
    private bool _hasLanded = false;

    // Vibrace oštěpu po zapíchnutí do trávníku
    private float _vibrationTimer = 0f;
    private float _vibrationAmplitude = 0f;

    // Reference na rozhodčího pro okamžité vyhodnocení dopadu
    private WorldAthleticsJudge _judge;

    public Rigidbody Rb => _rb;
    public bool IsInFlight => _isInFlight;
    public bool HasLanded => _hasLanded;
    public float VibrationAmplitude => _vibrationAmplitude;
    public WorldAthleticsJudge Judge => _judge;

    private void Awake()
    {
        _rb = GetComponent<Rigidbody>();
        ConfigureOfficialMassAndInertia();
    }

    public void ConfigureOfficialMassAndInertia()
    {
        if (_rb == null) _rb = GetComponent<Rigidbody>();
        if (_rb == null) return;

        _rb.useGravity = true;
        _rb.linearDamping = 0f; // Odpor vzduchu počítáme přesně aerodynamickými rovnicemi!
        _rb.interpolation = RigidbodyInterpolation.Interpolate;
        _rb.collisionDetectionMode = CollisionDetectionMode.ContinuousDynamic;

        switch (implementType)
        {
            case ImplementType.Javelin_800g:
                _rb.mass = 0.800f; // Přesně 800 g (muži)
                _rb.angularDamping = 1.8f;
                break;
            case ImplementType.Discus_2kg:
                _rb.mass = 2.000f; // Přesně 2.0 kg (muži)
                _rb.angularDamping = 0.15f; // Nízký útlum rotace pro gyroskopický efekt
                break;
            case ImplementType.ShotPut_7260g:
                _rb.mass = 7.260f; // Přesně 7.26 kg (muži)
                _rb.angularDamping = 0.5f;
                break;
        }
    }

    /// <summary>
    /// Zavolej v okamžiku vypuštění náčiní z ruky atleta.
    /// </summary>
    /// <param name="releaseSpeed">Rychlost odhodu v m/s (světová špička: Oštěp ~30 m/s, Disk ~25 m/s, Koule ~14.5 m/s)</param>
    /// <param name="releaseAngleDeg">Úhel odhodu (Oštěp ~34-36°, Disk ~35-38°, Koule ~37-41°)</param>
    /// <param name="attackAngleDiffDeg">Rozdíl mezi sklonem náčiní a směrem letu (Angle of Attack při vypuštění)</param>
    /// <param name="forwardHorizontalDir">Směr hodu do výseče</param>
    /// <param name="judge">Rozhodčí měřící pokus</param>
    public void Launch(float releaseSpeed, float releaseAngleDeg, float attackAngleDiffDeg, Vector3 forwardHorizontalDir, WorldAthleticsJudge judge)
    {
        if (_rb == null) ConfigureOfficialMassAndInertia();

        _judge = judge;
        _hasLanded = false;
        _isInFlight = true;

        transform.SetParent(null, true);
        _rb.isKinematic = false;

        forwardHorizontalDir.y = 0f;
        forwardHorizontalDir.Normalize();

        Quaternion velocityRot = Quaternion.AngleAxis(-releaseAngleDeg, Vector3.Cross(forwardHorizontalDir, Vector3.up));
        Vector3 launchVelocity = (velocityRot * forwardHorizontalDir) * releaseSpeed;

        // Natočení samotného oštěpu/disku (úhel přiložení = releaseAngle + attackAngleDiff)
        Quaternion attitudeRot = Quaternion.AngleAxis(-(releaseAngleDeg + attackAngleDiffDeg), Vector3.Cross(forwardHorizontalDir, Vector3.up));
        transform.rotation = Quaternion.LookRotation(attitudeRot * forwardHorizontalDir, Vector3.up);

        _rb.linearVelocity = launchVelocity;

        // Počáteční rotace náčiní:
        if (implementType == ImplementType.Discus_2kg)
        {
            // Disk rotuje kolem své svislé osy (cca 40–50 rad/s = ~7 otáček za sekundu)
            _rb.angularVelocity = transform.up * 44f;
        }
        else if (implementType == ImplementType.Javelin_800g)
        {
            // Oštěp má podélnou rotaci kolem své osy (+Z) z dlaně pro stabilitu
            _rb.angularVelocity = transform.forward * 25f;
        }
    }

    public void FixedUpdate()
    {
        if (!_isInFlight || _hasLanded || _rb == null)
            return;

        // Relativní rychlost vzduchu vůči náčiní (zohledňuje vítr na stadionu!)
        Vector3 relativeAirVel = _rb.linearVelocity - stadiumWindVelocity;
        float speedSq = relativeAirVel.sqrMagnitude;
        if (speedSq < 0.01f) return;

        float speed = Mathf.Sqrt(speedSq);
        Vector3 flowDir = relativeAirVel / speed; // Směr letu vůči vzduchu

        switch (implementType)
        {
            case ImplementType.Javelin_800g:
                ApplyJavelinAerodynamics(flowDir, speedSq);
                break;
            case ImplementType.Discus_2kg:
                ApplyDiscusAerodynamics(flowDir, speedSq);
                break;
            case ImplementType.ShotPut_7260g:
                ApplyShotPutAerodynamics(flowDir, speedSq);
                break;
        }
    }

    private void ApplyJavelinAerodynamics(Vector3 flowDir, float speedSq)
    {
        // Úhel náběhu (Angle of Attack - alpha) mezi osou oštěpu (transform.forward) a vektorem proudění
        float alphaRad = Vector3.Angle(transform.forward, flowDir) * Mathf.Deg2Rad;
        float sinAlpha = Mathf.Sin(alphaRad);
        float cosAlpha = Mathf.Cos(alphaRad);

        // Efektivní plocha a koeficienty odporu (Cd) a vztlaku (Cl) závodního oštěpu
        float refArea = 0.045f;
        float cd = 0.08f + 1.65f * (sinAlpha * sinAlpha);
        float cl = 1.40f * sinAlpha * cosAlpha;

        float dynamicPressure = 0.5f * airDensity * speedSq * refArea;

        // 1. Odpor vzduchu (Drag) působí proti směru letu
        Vector3 dragForce = -flowDir * (dynamicPressure * cd);

        // 2. Aerodynamický vztlak (Lift) je kolmý na směr proudění v rovině oštěpu
        Vector3 liftDir = Vector3.ProjectOnPlane(transform.forward, flowDir).normalized;
        Vector3 liftForce = liftDir * (dynamicPressure * cl);

        _rb.AddForce(dragForce + liftForce, ForceMode.Force);

        // 3. Klopný moment (Pitching Moment): Tlačí špičku oštěpu postupně do směru tečny dráhy letu,
        // takže na vrcholu balistické křivky oštěp skloní špičku k zemi a zapíchne se!
        Vector3 pitchAxis = Vector3.Cross(transform.forward, flowDir);
        float restoringTorque = 0.32f * dynamicPressure * sinAlpha;
        _rb.AddTorque(pitchAxis * restoringTorque, ForceMode.Force);
    }

    private void ApplyDiscusAerodynamics(Vector3 flowDir, float speedSq)
    {
        // U disku je transform.up kolmice na rovinu disku
        float alphaDeg = 90f - Vector3.Angle(transform.up, -flowDir);
        float alphaRad = alphaDeg * Mathf.Deg2Rad;

        float area = Mathf.PI * 0.11f * 0.11f; // Průměr 22 cm -> A = 0.038 m2
        float sinA = Mathf.Sin(alphaRad);

        // Koeficienty vztlaku a odporu disku (včetně ztráty vztlaku / Stall nad 32°)
        float cl = (Mathf.Abs(alphaDeg) < 32f)
            ? 1.55f * Mathf.Sin(2f * alphaRad)
            : 0.45f * Mathf.Sign(alphaDeg);

        float cd = 0.09f + 1.35f * (sinA * sinA);

        float dynPressure = 0.5f * airDensity * speedSq * area;

        Vector3 dragForce = -flowDir * (dynPressure * cd);
        Vector3 liftDir = Vector3.ProjectOnPlane(transform.up, flowDir).normalized;
        Vector3 liftForce = liftDir * (dynPressure * cl);

        _rb.AddForce(dragForce + liftForce, ForceMode.Force);
    }

    private void ApplyShotPutAerodynamics(Vector3 flowDir, float speedSq)
    {
        // Koule (r = 0.06 m -> A = 0.0113 m2, Cd = 0.47)
        float dragMagnitude = 0.5f * airDensity * speedSq * 0.0113f * 0.47f;
        _rb.AddForce(-flowDir * dragMagnitude, ForceMode.Force);
    }

    private void Update()
    {
        // Efekt rozkmitání těla oštěpu po zapíchnutí špičky do trávníku (22 Hz tlumené kmitání)
        if (_hasLanded && implementType == ImplementType.Javelin_800g && _vibrationAmplitude > 0.001f && visualMeshTransform != null)
        {
            _vibrationTimer += Time.deltaTime * 22f * Mathf.PI * 2f;
            _vibrationAmplitude = Mathf.Lerp(_vibrationAmplitude, 0f, Time.deltaTime * 3.8f);

            float pitchWave = Mathf.Sin(_vibrationTimer) * _vibrationAmplitude;
            visualMeshTransform.localRotation = Quaternion.Euler(pitchWave, 0f, 0f);
        }
    }

    private void OnCollisionEnter(Collision collision)
    {
        if (!_isInFlight || _hasLanded)
            return;

        ContactPoint contact = collision.GetContact(0);
        ProcessLanding(contact.point);
    }

    /// <summary>
    /// Zpracuje dopad náčiní do trávníku (vyvoláno z OnCollisionEnter nebo testovací simulace).
    /// </summary>
    public void ProcessLanding(Vector3 impactPoint)
    {
        if (!_isInFlight || _hasLanded)
            return;

        _hasLanded = true;
        _isInFlight = false;

        if (implementType == ImplementType.Javelin_800g)
        {
            // Pravidlo World Athletics: Oštěp se musí dotknout země kovovou špičkou DŘÍVE než tělem/ocasem!
            // Zároveň má při dopadu sklon špičky dolů (transform.forward.y < -0.08f)
            Vector3 tipPos = javelinTipTransform != null
                ? javelinTipTransform.position
                : transform.position + transform.forward * 1.06f;

            bool tipHitFirst = (transform.forward.y < -0.08f) && (Vector3.Distance(impactPoint, tipPos) < 0.40f);

            if (tipHitFirst)
            {
                // Zapíchnutí špičky do trávníku + spuštění pružného kmitání dříku oštěpu!
                _rb.isKinematic = true;
                transform.position = impactPoint - transform.forward * 0.92f; // Hrot zabořený ~14 cm v trávě
                _vibrationAmplitude = 4.5f; // Stupně rozkmitání po dopadu
                _vibrationTimer = 0f;

                if (_judge != null)
                    _judge.RegisterLanding(impactPoint, isTipFirstJavelinValid: true);
            }
            else
            {
                // Dopad naplocho (neplatný pokus - červený praporek, oštěp sklouzne po trávě)
                _rb.linearDamping = 4.5f;
                _rb.angularDamping = 4.0f;

                if (_judge != null)
                    _judge.RegisterLanding(impactPoint, isTipFirstJavelinValid: false);
            }
        }
        else if (implementType == ImplementType.ShotPut_7260g)
        {
            // Těžká koule udělá v trávníku důlek a téměř se neodráží
            _rb.linearVelocity *= 0.15f;
            _rb.linearDamping = 8.0f;
            _rb.angularDamping = 8.0f;

            if (_judge != null)
                _judge.RegisterLanding(impactPoint, isTipFirstJavelinValid: true);
        }
        else if (implementType == ImplementType.Discus_2kg)
        {
            // Disk se po prvním kontaktu s trávou (který se měří!) ještě chvíli kutálí
            _rb.linearDamping = 2.5f;
            _rb.angularDamping = 3.0f;

            if (_judge != null)
                _judge.RegisterLanding(impactPoint, isTipFirstJavelinValid: true);
        }
    }
}
