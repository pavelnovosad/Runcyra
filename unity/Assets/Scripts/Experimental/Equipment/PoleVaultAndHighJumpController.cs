using UnityEngine;
using UnityEngine.Events;

public class PoleVaultAndHighJumpController : MonoBehaviour
{
    [Header("Reference na atleta a tyč")]
    public Rigidbody athleteRb;
    public Transform plantBoxSocket; // Dno zasouvací skříňky (Plant Box) pod laťkou
    public Transform[] poleBones;    // Pole_Bone_0 (spodek) až Pole_Bone_7 (horní úchop)

    [Header("Fyzikální parametry tyče (World Athletics)")]
    [Tooltip("Délka tyče v metrech (běžně 4.90 m až 5.20 m)")]
    public float poleLength = 5.00f;

    [Tooltip("Výška horního úchopu ruky na tyči (např. 4.65 m)")]
    public float gripHeight = 4.65f;

    [Tooltip("Maximální ohyb kostí tyče ve stupních na jeden segment při plném zatížení")]
    public float maxBendDegPerBone = 14.5f;

    [Tooltip("Bonusová energie z načasování švihu a přítahu paží (v Joulech, špička ~450 J)")]
    public float gymnastPullWorkJoules = 400f;

    [Header("Laťka a vyhodnocení pokusu")]
    public Rigidbody crossbarRb;
    public float currentBarHeightMeters = 5.85f;
    public Transform crossbarLeftPeg;
    public Transform crossbarRightPeg;

    public UnityEvent<float> onBarCleared = new UnityEvent<float>();   // Platný pokus ("O" v zápisu)
    public UnityEvent<string> onBarKnocked = new UnityEvent<string>();  // Neplatný pokus ("X" - shození laťky nebo podlezení)

    private bool _isPolePlanted = false;
    private float _vaultPhaseTimer = 0f;
    private float _vaultDuration = 1.15f; // Doba od zasunutí tyče po narovnání (~1.15 s)
    private float _currentBendFactor = 0f;
    private bool _attemptActive = false;
    private bool _barFell = false;
    private Vector3 _initialBarPos;

    public bool IsPolePlanted => _isPolePlanted;
    public float CurrentBendFactor => _currentBendFactor;
    public bool AttemptActive => _attemptActive;
    public bool BarFell => _barFell;
    public float VaultDuration { get => _vaultDuration; set => _vaultDuration = value; }

    /// <summary>
    /// Postaví laťku na stojany v zadané výšce (např. 5.85 m u tyče nebo 2.35 m u výšky).
    /// </summary>
    public void SetBarHeight(float heightMeters)
    {
        currentBarHeightMeters = heightMeters;
        if (crossbarRb != null && crossbarLeftPeg != null && crossbarRightPeg != null)
        {
            Vector3 center = (crossbarLeftPeg.position + crossbarRightPeg.position) * 0.5f;
            center.y = heightMeters;
            crossbarRb.isKinematic = true;
            crossbarRb.transform.SetPositionAndRotation(center, Quaternion.identity);
            crossbarRb.isKinematic = false;
            crossbarRb.linearVelocity = Vector3.zero;
            crossbarRb.angularVelocity = Vector3.zero;
            _initialBarPos = center;
        }
        else if (crossbarRb != null)
        {
            Vector3 p = crossbarRb.position;
            p.y = heightMeters;
            crossbarRb.transform.position = p;
            _initialBarPos = p;
        }
        _barFell = false;
    }

    /// <summary>
    /// Zavolej v okamžiku zaražení špičky tyče do skříňky (Plant Box) na konci rozběhu.
    /// </summary>
    /// <param name="takeoffSpeedMs">Rychlost rozběhu v m/s (elitní tyčkaři 9.6 až 10.0 m/s)</param>
    /// <param name="timingQuality01">Přesnost načasování odrazu a záklonu (0.0 až 1.0)</param>
    public void PlantPoleAndTakeOff(float takeoffSpeedMs, float timingQuality01)
    {
        if (athleteRb == null || plantBoxSocket == null) return;

        _isPolePlanted = true;
        _attemptActive = true;
        _vaultPhaseTimer = 0f;

        float mass = athleteRb.mass; // např. 80 kg
        float kineticEnergy = 0.5f * mass * takeoffSpeedMs * takeoffSpeedMs;
        float addedMuscleEnergy = gymnastPullWorkJoules * Mathf.Clamp01(timingQuality01);

        // Účinnost přenosu energie v karbonové tyči (~92 % při ideálním odrazu)
        float efficiency = Mathf.Lerp(0.72f, 0.94f, timingQuality01);
        float totalVerticalEnergy = (kineticEnergy + addedMuscleEnergy) * efficiency;

        // Výsledná vrcholová výška těžiště (těžiště při odrazu je ve výšce ~1.05 m)
        float deltaH = totalVerticalEnergy / (mass * 9.81f);
        float peakCoMHeight = 1.05f + deltaH;

        // Potřebná vertikální rychlost pro katapultáž do vypočtené výšky
        float launchVy = Mathf.Sqrt(2f * 9.81f * Mathf.Max(0.5f, peakCoMHeight - athleteRb.position.y));
        athleteRb.linearVelocity = new Vector3(
            plantBoxSocket.forward.x * 2.1f,
            launchVy,
            plantBoxSocket.forward.z * 2.1f
        );
    }

    public void Update()
    {
        if (_isPolePlanted)
        {
            _vaultPhaseTimer += Time.deltaTime;
            float t = Mathf.Clamp01(_vaultPhaseTimer / _vaultDuration);

            // Sinová křivka průhybu tyče: 0 -> maximální ohyb v t=0.5 -> narovnání a odhoz tyče v t=1.0
            _currentBendFactor = Mathf.Sin(t * Mathf.PI);

            if (t >= 1.0f)
            {
                _isPolePlanted = false;
                _currentBendFactor = 0f;
            }
        }

        // Kontrola, zda laťka nespadla ze stojanů (pokles o více než 8 cm)
        if (_attemptActive && crossbarRb != null && !_barFell)
        {
            if (crossbarRb.position.y < _initialBarPos.y - 0.08f)
            {
                _barFell = true;
                _attemptActive = false;
                onBarKnocked?.Invoke($"NEPLATNÝ POKUS (X): Laťka ve výšce {currentBarHeightMeters:F2} m byla shozena!");
            }
        }
    }

    public void LateUpdate()
    {
        if (poleBones == null || poleBones.Length == 0) return;

        for (int i = 0; i < poleBones.Length; i++)
        {
            if (poleBones[i] == null) continue;

            // Střední segmenty tyče se ohýbají nejvíce (parabolický profil karbonové tyče)
            float normalizedIndex = (float)i / poleBones.Length;
            float parabolicWeight = Mathf.Sin(normalizedIndex * Mathf.PI) * 1.35f;
            float bendAngle = _currentBendFactor * maxBendDegPerBone * parabolicWeight;

            poleBones[i].localRotation = Quaternion.Euler(bendAngle, 0f, 0f);
        }
    }

    /// <summary>
    /// Zavolej při dopadu skokana na duchnu (Landing Mat) po překonání roviny laťky.
    /// </summary>
    public void EvaluateMatLanding()
    {
        if (!_attemptActive) return;
        _attemptActive = false;

        if (!_barFell)
        {
            onBarCleared?.Invoke(currentBarHeightMeters);
        }
    }
}
