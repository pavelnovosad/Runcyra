using UnityEngine;
using UnityEngine.Events;

public class SprintAndHorizontalJumpsManager : MonoBehaviour
{
    [Header("Startovní bloky a pravidlo 0.100 s (World Athletics)")]
    [Tooltip("Minimální fyziologická reakční doba povolená pravidly World Athletics je 0.100 s (100 ms)")]
    public const float MinLegalReactionTimeSec = 0.100f;

    private float _gunFiredTimestamp;
    private bool _gunHasFired = false;
    public float measuredReactionTimeSec { get; private set; }

    [Header("Větroměr na stadionu (limit pro uznání rekordu +2.0 m/s)")]
    public float windReadingMetersPerSec = 0.8f;
    public bool IsWindLegalForRecord => windReadingMetersPerSec <= 2.0f;

    [Header("Skok daleký a Trojskok (Odrazové prkno a pískové doskočiště)")]
    [Tooltip("Pozice přední hrany odrazového prkna (Take-off line, za kterou je plastelína)")]
    public Transform takeoffBoardLine;

    [Tooltip("Směr rozběhu a skoku do pískového doskočiště")]
    public Vector3 jumpRunwayDirection = Vector3.forward;

    [Header("Události pro výsledkovou tabuli")]
    public UnityEvent<float> onLegalSprintStart = new UnityEvent<float>();        // Předá reakční čas (např. 0.134 s)
    public UnityEvent<float> onFalseStartDisqualified = new UnityEvent<float>();  // Předá neplatný reakční čas (< 0.100 s)
    public UnityEvent<float, float> onValidJumpMeasured = new UnityEvent<float, float>();// Předá (délka v metrech, vítr v m/s)
    public UnityEvent<string> onJumpFoul = new UnityEvent<string>();               // Přešlap na plastelíně

    public bool GunHasFired => _gunHasFired;
    public float GunFiredTimestamp => _gunFiredTimestamp;

    /// <summary>
    /// Zavolej při výstřelu startovní pistole ("Set... BANG!").
    /// </summary>
    public void FireStartingGun()
    {
        _gunFiredTimestamp = Time.time;
        _gunHasFired = true;
    }

    /// <summary>
    /// Zavolej v okamžiku, kdy hráč zareaguje a odrazí se ze startovních bloků.
    /// </summary>
    public bool RegisterBlockPushOff()
    {
        return RegisterBlockPushOffWithReaction(Time.time - _gunFiredTimestamp);
    }

    /// <summary>
    /// Zavolej odraz s explicitní reakční dobou (vhodné pro gameplay i unit testy).
    /// </summary>
    public bool RegisterBlockPushOffWithReaction(float reactionSeconds)
    {
        if (!_gunHasFired)
        {
            measuredReactionTimeSec = -0.050f;
            onFalseStartDisqualified?.Invoke(measuredReactionTimeSec);
            Debug.Log("[Start Referee] ULÍTLÝ START! Pohyb před výstřelem pistole!");
            return false;
        }

        // Zaokrouhlení reakční doby na tisíciny sekundy (jak měří Seiko/Omega bloky)
        measuredReactionTimeSec = Mathf.Floor(reactionSeconds * 1000f) / 1000f;

        if (measuredReactionTimeSec < MinLegalReactionTimeSec)
        {
            onFalseStartDisqualified?.Invoke(measuredReactionTimeSec);
            Debug.Log($"[Start Referee] ULÍTLÝ START! Reakce {measuredReactionTimeSec:F3} s je pod limitem 0.100 s!");
            return false;
        }

        onLegalSprintStart?.Invoke(measuredReactionTimeSec);
        Debug.Log($"[Start Referee] Platný start! Reakce v blocích: {measuredReactionTimeSec:F3} s");
        return true;
    }

    /// <summary>
    /// Vyhodnotí odraz a dopad ve skoku dalekém / trojskoku.
    /// Podle pravidel World Athletics se měří KOLMÁ vzdálenost od odrazové čáry k NEJBLIŽŠÍ stopě v písku
    /// (ať už jsou to paty, hýždě, nebo ruka položená za tělem).
    /// </summary>
    /// <param name="athleteToeAtTakeoff">Pozice špičky tretry v okamžiku odrazu z prkna</param>
    /// <param name="sandContactPoints">Všechny body těla (paty, pánev, dlaně), které se dotkly písku</param>
    public void EvaluateHorizontalJump(Vector3 athleteToeAtTakeoff, Vector3[] sandContactPoints)
    {
        if (takeoffBoardLine == null || sandContactPoints == null || sandContactPoints.Length == 0)
            return;

        Vector3 dir = jumpRunwayDirection;
        dir.y = 0f;
        dir.Normalize();

        // 1. Kontrola přešlapu odrazové čáry (špička boty přesáhla hranu prkna do plastelíny)
        float toeOffsetFromLine = Vector3.Dot(athleteToeAtTakeoff - takeoffBoardLine.position, dir);
        if (toeOffsetFromLine > 0.001f)
        {
            float foulCm = toeOffsetFromLine * 100f;
            onJumpFoul?.Invoke($"NEPLATNÝ POKUS (Červený praporek): Přešlap na prkně o {foulCm:F1} cm!");
            return;
        }

        // 2. Najdi nejbližší stopu v písku kolmo k odrazové čáře
        float nearestPerpendicularDistance = float.MaxValue;
        foreach (Vector3 contactPt in sandContactPoints)
        {
            float distAlongRunway = Vector3.Dot(contactPt - takeoffBoardLine.position, dir);
            if (distAlongRunway < nearestPerpendicularDistance)
            {
                nearestPerpendicularDistance = distAlongRunway;
            }
        }

        // Zaokrouhlení vždy DOLŮ na celé centimetry (Mathf.Floor)
        float officialDistanceMeters = Mathf.Floor(Mathf.Max(0f, nearestPerpendicularDistance) * 100f) / 100f;
        string windSuffix = IsWindLegalForRecord ? "" : " (w)";

        Debug.Log($"[Long Jump Judge] PLATNÝ SKOK: {officialDistanceMeters:F2} m (vítr {windReadingMetersPerSec:+0.0;-0.0;0.0} m/s{windSuffix})");
        onValidJumpMeasured?.Invoke(officialDistanceMeters, windReadingMetersPerSec);
    }
}
