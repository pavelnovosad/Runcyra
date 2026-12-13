using UnityEngine;

public class PoleVaultPhysicsController : MonoBehaviour
{
    public enum VaultPhase { ApproachRun, PolePlanted_Bending, PoleUnbending_Catapult, BarClearance_Freefall, LandedOnMat }

    [Header("Fyzikální parametry atleta a karbonové tyče")]
    public Rigidbody athleteRigidbody;
    public float athleteMassKg = 80f;

    [Tooltip("Délka tyče v metrech (standardně 4.90 - 5.20 m)")]
    public float poleLengthMeters = 5.00f;

    [Tooltip("Účinnost přeměny kinetické energie rozběhu + práce paží na výšku (1.15 - 1.25 u elitních tyčkařů)")]
    public float energyConversionEfficiency = 1.22f;

    [Header("Kosti skokanské tyče (PoleBone_0 až PoleBone_7 z Blenderu)")]
    public Transform[] poleBones;

    [Tooltip("Bod v šuplíku (Plant Box) pod laťkou, kam se opře špička tyče")]
    public Transform plantBoxTarget;

    [Header("Stav skoku")]
    public VaultPhase currentPhase = VaultPhase.ApproachRun;
    [Range(0f, 1f)] public float currentPoleBendNormalized = 0f;

    private float _storedElasticEnergyJoules;
    private float _vaultTimer;
    private float _bendDuration = 0.65f;   // Čas prohýbání tyče (~0.65 s)
    private float _unbendDuration = 0.55f; // Čas narovnávání a katapultáže (~0.55 s)
    private Vector3 _takeoffHorizontalVel;

    public float StoredElasticEnergyJoules => _storedElasticEnergyJoules;
    public float VaultTimer { get => _vaultTimer; set => _vaultTimer = value; }
    public float BendDuration { get => _bendDuration; set => _bendDuration = value; }
    public float UnbendDuration { get => _unbendDuration; set => _unbendDuration = value; }

    /// <summary>
    /// Zavolej v okamžiku zaražení špičky tyče do šuplíku (Plant Box) na konci rozběhu.
    /// </summary>
    public void PlantPoleAndTakeOff(float runSpeedMetersPerSec)
    {
        if (currentPhase != VaultPhase.ApproachRun) return;

        currentPhase = VaultPhase.PolePlanted_Bending;
        _vaultTimer = 0f;

        // Kinetická energie rozběhu E_k = 1/2 * m * v^2 + svalová práce paží při přítahu a stojce na tyči
        float kineticEnergy = 0.5f * athleteMassKg * (runSpeedMetersPerSec * runSpeedMetersPerSec);
        _storedElasticEnergyJoules = kineticEnergy * energyConversionEfficiency;

        _takeoffHorizontalVel = transform.forward * (runSpeedMetersPerSec * 0.28f);

        if (athleteRigidbody != null)
        {
            athleteRigidbody.useGravity = false;
            athleteRigidbody.linearVelocity = Vector3.zero;
        }
    }

    public void Update()
    {
        if (currentPhase == VaultPhase.PolePlanted_Bending)
        {
            _vaultTimer += Time.deltaTime;
            float t = Mathf.Clamp01(_vaultTimer / _bendDuration);

            // Plynulý nárůst ohybu tyče (sinusový průběh)
            currentPoleBendNormalized = Mathf.Sin(t * Mathf.PI * 0.5f);
            UpdateProceduralPoleBones(currentPoleBendNormalized);

            // Pohyb skokana vpřed a mírně vzhůru během ohýbání tyče
            transform.position += (_takeoffHorizontalVel + Vector3.up * 3.2f) * Time.deltaTime;

            if (t >= 1f)
            {
                currentPhase = VaultPhase.PoleUnbending_Catapult;
                _vaultTimer = 0f;
            }
        }
        else if (currentPhase == VaultPhase.PoleUnbending_Catapult)
        {
            _vaultTimer += Time.deltaTime;
            float t = Mathf.Clamp01(_vaultTimer / _unbendDuration);

            // Tyč se narovnává a vrací uloženou elastickou energii do vertikálního výstřelu skokana
            currentPoleBendNormalized = Mathf.Cos(t * Mathf.PI * 0.5f);
            UpdateProceduralPoleBones(currentPoleBendNormalized);

            // Výpočet vertikální rychlosti z uložené energie (E = m * g * h)
            float catapultVerticalSpeed = Mathf.Sqrt((2f * _storedElasticEnergyJoules) / athleteMassKg) * 0.62f;
            transform.position += (Vector3.up * catapultVerticalSpeed + _takeoffHorizontalVel * 0.6f) * Time.deltaTime;

            if (t >= 1f)
            {
                ReleasePoleOverCrossbar();
            }
        }
    }

    /// <summary>
    /// Ohýbá řetězec kostí skokanské tyče (PoleBone_0..7). Při plném ohybu (1.0) se tyč prohne o ~105° do tvaru luku.
    /// </summary>
    public void UpdateProceduralPoleBones(float bendFactor)
    {
        if (poleBones == null || poleBones.Length == 0) return;

        // Celkový úhel ohybu karbonové tyče rozdělený mezi 8 kostí (střední kosti se ohýbají nejvíce)
        float totalBendAngleDeg = 105f * bendFactor;
        float anglePerBone = totalBendAngleDeg / poleBones.Length;

        for (int i = 1; i < poleBones.Length; i++)
        {
            if (poleBones[i] != null)
            {
                poleBones[i].localRotation = Quaternion.Euler(anglePerBone, 0f, 0f);
            }
        }
    }

    public void ReleasePoleOverCrossbar()
    {
        currentPhase = VaultPhase.BarClearance_Freefall;
        currentPoleBendNormalized = 0f;
        UpdateProceduralPoleBones(0f);

        if (athleteRigidbody != null)
        {
            athleteRigidbody.useGravity = true;
            // Jemný horizontální impuls pro přelet přes laťku do duchny (doskočiště)
            athleteRigidbody.linearVelocity = _takeoffHorizontalVel * 0.85f + Vector3.up * 1.1f;
        }
    }
}
