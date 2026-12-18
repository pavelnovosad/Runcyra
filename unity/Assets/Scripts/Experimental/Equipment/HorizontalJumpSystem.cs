using UnityEngine;
using UnityEngine.Events;

public class HorizontalJumpSystem : MonoBehaviour
{
    public enum JumpDiscipline { LongJump, TripleJump }

    [Header("Disciplína a měření stadionu")]
    public JumpDiscipline discipline = JumpDiscipline.LongJump;

    [Tooltip("Transform na přední hraně bílého odrazového prkna (čára přešlapu, Z = 0)")]
    public Transform foulLineOrigin;

    [Tooltip("Směr rozběhu a skoku do pískového doskočiště")]
    public Vector3 jumpDirection = Vector3.forward;

    [Tooltip("Rychlost větru ve směru skoku v m/s (nad +2.0 m/s nelze uznat jako oficiální rekord)")]
    public float windSpeedMs = 0.8f;

    [Header("Reference na kosti atleta pro přesné měření přešlapu a nejbližší stopy v písku")]
    public Transform leftToeBone;   // Toes.L
    public Transform rightToeBone;  // Toes.R
    public Transform[] bodyContactBones; // Paty (Foot.L/R), hýždě (Hips), dlaně (Hand.L/R), ramena

    [Header("Propojení s vizuálním ušpiněním od písku")]
    public Renderer athleteBodyRenderer;

    public UnityEvent<float, float, bool> onValidJumpMeasured = new UnityEvent<float, float, bool>(); // (vzdálenost_m, vítr_ms, je_rekord_platný_větrem)
    public UnityEvent<string> onFoulJump = new UnityEvent<string>();

    private int _tripleJumpPhase = 0; // 0 = Hop, 1 = Step, 2 = Jump
    private bool _firstTakeoffWasLeftFoot = true;
    private bool _hasFouledOnBoard = false;
    private bool _isInFinalFlight = false;

    public int TripleJumpPhase { get => _tripleJumpPhase; set => _tripleJumpPhase = value; }
    public bool HasFouledOnBoard { get => _hasFouledOnBoard; set => _hasFouledOnBoard = value; }
    public bool IsInFinalFlight { get => _isInFinalFlight; set => _isInFinalFlight = value; }

    /// <summary>
    /// Zavolej v okamžiku odrazu z prkna (u trojskoku 3× za sebou: Hop -> Step -> Jump).
    /// </summary>
    /// <param name="athleteRb">Rigidbody atleta</param>
    /// <param name="horizontalSpeedMs">Rychlost na prkně (elitní dálkaři ~10.6 m/s)</param>
    /// <param name="takeoffAngleDeg">Úhel odrazu (dálka optimálně 20°–22°, trojskok 14°–18°)</param>
    /// <param name="isLeftFoot">True pokud se odráží levou nohou</param>
    public void PerformTakeoff(Rigidbody athleteRb, float horizontalSpeedMs, float takeoffAngleDeg, bool isLeftFoot)
    {
        Vector3 dir = jumpDirection.normalized;
        Transform activeToe = isLeftFoot ? leftToeBone : rightToeBone;

        // 1. Při prvním odrazu zkontroluj přešlap špičky boty za odrazovou čáru (na plastelínu)
        if (_tripleJumpPhase == 0 && activeToe != null && foulLineOrigin != null)
        {
            float toeProjection = Vector3.Dot(activeToe.position - foulLineOrigin.position, dir);
            if (toeProjection > 0.005f) // Přešlap o více než 5 mm do plastelíny
            {
                _hasFouledOnBoard = true;
            }
            _firstTakeoffWasLeftFoot = isLeftFoot;
        }

        // 2. U trojskoku kontrola pravidla World Athletics: L-L-P nebo P-P-L
        if (discipline == JumpDiscipline.TripleJump)
        {
            if (_tripleJumpPhase == 1 && isLeftFoot != _firstTakeoffWasLeftFoot)
            {
                onFoulJump?.Invoke("NEPLATNÝ POKUS: Druhý odraz (Step) v trojskoku musí být ze STEJNÉ nohy jako první (Hop)!");
                return;
            }
            if (_tripleJumpPhase == 2 && isLeftFoot == _firstTakeoffWasLeftFoot)
            {
                onFoulJump?.Invoke("NEPLATNÝ POKUS: Třetí odraz (Jump) v trojskoku musí být z OPAČNÉ nohy!");
                return;
            }
        }

        // 3. Výpočet odrazového vektoru (při přeměně na vertikální odraz klesne horizontální rychlost o ~12 %)
        float rad = takeoffAngleDeg * Mathf.Deg2Rad;
        float effectiveHorizSpeed = horizontalSpeedMs * Mathf.Cos(rad) + (windSpeedMs * 0.12f);
        float verticalSpeed = horizontalSpeedMs * Mathf.Sin(rad);

        if (athleteRb != null)
        {
            athleteRb.linearVelocity = dir * effectiveHorizSpeed + Vector3.up * verticalSpeed;
        }

        if (discipline == JumpDiscipline.LongJump || _tripleJumpPhase == 2)
        {
            _isInFinalFlight = true;
            _tripleJumpPhase = 0;
        }
        else
        {
            _tripleJumpPhase++;
        }
    }

    /// <summary>
    /// Zavolej při dopadu do pískového doskočiště (OnCollisionEnter s pískem).
    /// </summary>
    public void RegisterSandPitLanding()
    {
        if (!_isInFinalFlight) return;
        _isInFinalFlight = false;

        if (_hasFouledOnBoard)
        {
            _hasFouledOnBoard = false;
            onFoulJump?.Invoke("NEPLATNÝ POKUS (Červený praporek): Přešlap na plastelínové liště odrazového prkna!");
            return;
        }

        Vector3 dir = jumpDirection.normalized;
        float closestMarkMeters = float.MaxValue;

        // World Athletics pravidlo: Měří se kolmá vzdálenost od NEJBLIŽŠÍ stopy v písku
        // (pokud skokan po dopadu sáhne rukou dozadu za paty, měří se od ruky!)
        if (bodyContactBones != null && bodyContactBones.Length > 0 && foulLineOrigin != null)
        {
            foreach (Transform bone in bodyContactBones)
            {
                if (bone == null) continue;
                float dist = Vector3.Dot(bone.position - foulLineOrigin.position, dir);
                if (dist < closestMarkMeters)
                    closestMarkMeters = dist;
            }
        }
        else if (foulLineOrigin != null)
        {
            closestMarkMeters = Vector3.Dot(transform.position - foulLineOrigin.position, dir);
        }

        // Zaokrouhlení vždy dolů na celé centimetry (Mathf.Floor)
        float officialDistance = Mathf.Floor(Mathf.Max(0f, closestMarkMeters) * 100f) / 100f;
        bool isWindLegalForRecord = (windSpeedMs <= 2.0f);

        // Automatické nabalení písku na kůži atleta (přes shader parametr z 5. části)
        if (athleteBodyRenderer != null && athleteBodyRenderer.sharedMaterial != null && athleteBodyRenderer.sharedMaterial.HasProperty("_SandAmount"))
        {
            athleteBodyRenderer.material.SetFloat("_SandAmount", 0.85f);
        }

        Debug.Log($"[Skok daleký/trojskok] Výkon: {officialDistance:F2} m (vítr: {windSpeedMs:+0.0;-0.0;0.0} m/s)");
        onValidJumpMeasured?.Invoke(officialDistance, windSpeedMs, isWindLegalForRecord);
    }
}
