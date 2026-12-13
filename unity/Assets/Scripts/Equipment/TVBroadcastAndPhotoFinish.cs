using System.Collections.Generic;
using UnityEngine;

public class TVBroadcastAndPhotoFinish : MonoBehaviour
{
    [Header("Virtuální televizní čáry rekordů (LineRenderery ve scéně)")]
    public LineRenderer worldRecordLine;   // Zelená nebo červená čára WR
    public LineRenderer olympicRecordLine; // Žlutá čára OR
    public LineRenderer personalBestLine;  // Modrá čára PB

    [Header("Sledování 3D paraboly letu náčiní (Flight Telemetry)")]
    public LineRenderer flightArcLineRenderer;
    public float lastReleaseSpeedKmh { get; private set; }
    public float maxFlightApexMeters { get; private set; }

    [Header("Cílová fotobuňka (Photo-Finish Slit Camera)")]
    [Tooltip("Transform na cílové čáře, jehož osa Forward míří ve směru běhu")]
    public Transform finishLinePlane;

    private readonly List<Vector3> _flightPoints = new List<Vector3>();
    private Transform _trackedProjectile;
    private float _startGroundY;

    /// <summary>
    /// Vykreslí obloukové čáry WR, OR a PB přímo do vrhačského sektoru (28.96°) na trávníku.
    /// </summary>
    public void DrawThrowingSectorRecordArcs(Vector3 apexCenter, Vector3 forwardDir, float circleRadius, float wrMeters, float orMeters, float pbMeters)
    {
        DrawSingleSectorArc(worldRecordLine, apexCenter, forwardDir, circleRadius + wrMeters);
        DrawSingleSectorArc(olympicRecordLine, apexCenter, forwardDir, circleRadius + orMeters);
        DrawSingleSectorArc(personalBestLine, apexCenter, forwardDir, circleRadius + pbMeters);
    }

    private void DrawSingleSectorArc(LineRenderer lr, Vector3 apex, Vector3 fwd, float totalRadius)
    {
        if (lr == null) return;

        fwd.y = 0f;
        fwd.Normalize();

        int segments = 24;
        lr.positionCount = segments + 1;
        float halfSector = 28.96f * 0.5f;

        for (int i = 0; i <= segments; i++)
        {
            float angle = Mathf.Lerp(-halfSector, halfSector, i / (float)segments);
            Vector3 dir = Quaternion.Euler(0f, angle, 0f) * fwd;
            // Posun 3 cm nad trávník, aby čára neproblikávala s terénem (Z-fighting)
            lr.SetPosition(i, apex + dir * totalRadius + Vector3.up * 0.03f);
        }
    }

    /// <summary>
    /// Vykreslí rovné čáry rekordů napříč pískovým doskočištěm (dálka, trojskok).
    /// </summary>
    public void DrawJumpPitRecordLines(Vector3 boardPosition, Vector3 jumpDirection, float pitWidth, float wrMeters, float orMeters, float pbMeters)
    {
        DrawSingleJumpLine(worldRecordLine, boardPosition, jumpDirection, pitWidth, wrMeters);
        DrawSingleJumpLine(olympicRecordLine, boardPosition, jumpDirection, pitWidth, orMeters);
        DrawSingleJumpLine(personalBestLine, boardPosition, jumpDirection, pitWidth, pbMeters);
    }

    private void DrawSingleJumpLine(LineRenderer lr, Vector3 boardPos, Vector3 jumpDir, float pitWidth, float distanceMeters)
    {
        if (lr == null) return;
        jumpDir.y = 0f;
        jumpDir.Normalize();

        Vector3 rightDir = Vector3.Cross(Vector3.up, jumpDir).normalized;
        Vector3 centerPos = boardPos + jumpDir * distanceMeters + Vector3.up * 0.02f;

        lr.positionCount = 2;
        lr.SetPosition(0, centerPos - rightDir * (pitWidth * 0.5f));
        lr.SetPosition(1, centerPos + rightDir * (pitWidth * 0.5f));
    }

    /// <summary>
    /// Spustí živé vykreslování televizní paraboly za letícím oštěpem/diskem/koulí.
    /// </summary>
    public void StartTrackingProjectile(Transform projectile, float releaseSpeedMetersPerSec)
    {
        _trackedProjectile = projectile;
        _flightPoints.Clear();
        lastReleaseSpeedKmh = releaseSpeedMetersPerSec * 3.6f; // Převod m/s na km/h pro TV grafiku
        maxFlightApexMeters = 0f;
        _startGroundY = projectile != null ? projectile.position.y - 1.8f : 0f;

        if (flightArcLineRenderer != null)
            flightArcLineRenderer.positionCount = 0;
    }

    public void UpdateFlightTelemetry()
    {
        LateUpdate();
    }

    private void LateUpdate()
    {
        if (_trackedProjectile == null) return;

        Vector3 pos = _trackedProjectile.position;
        float currentHeight = pos.y - _startGroundY;
        if (currentHeight > maxFlightApexMeters)
            maxFlightApexMeters = currentHeight;

        if (_flightPoints.Count == 0 || Vector3.Distance(_flightPoints[_flightPoints.Count - 1], pos) > 0.35f)
        {
            _flightPoints.Add(pos);
            if (flightArcLineRenderer != null)
            {
                flightArcLineRenderer.positionCount = _flightPoints.Count;
                flightArcLineRenderer.SetPosition(_flightPoints.Count - 1, pos);
            }
        }
    }

    public int GetFlightPointsCount() => _flightPoints.Count;

    /// <summary>
    /// Přesná cílová fotobuňka podle Pravidla TR 18.2 World Athletics:
    /// Kontroluje, zda HRUDNÍK atleta (kost Chest) protnul svislou rovinu cíle a dopočítá
    /// sub-framovou interpolaci času na tisíciny sekundy (0.001 s), aby rozlišil i 2 sprintery v jediném snímku!
    /// </summary>
    public bool CheckTorsoCrossedFinishLine(Transform athleteChestBone, Vector3 previousChestPos, float raceTimerNow, out float exactPhotoFinishTimeSec)
    {
        exactPhotoFinishTimeSec = 0f;
        if (finishLinePlane == null || athleteChestBone == null)
            return false;

        Vector3 lineOrigin = finishLinePlane.position;
        Vector3 lineNormal = finishLinePlane.forward;
        lineNormal.y = 0f;
        lineNormal.Normalize();

        float prevDist = Vector3.Dot(previousChestPos - lineOrigin, lineNormal);
        float currDist = Vector3.Dot(athleteChestBone.position - lineOrigin, lineNormal);

        // Pokud v minulém snímku byl hrudník před čárou (prevDist < 0) a nyní je na čáře nebo za ní (currDist >= 0)
        if (prevDist < 0f && currDist >= 0f)
        {
            // Sub-frame lineární interpolace mezi snímky pro přesnost na 0.001 s (tisíciny sekundy)
            float fractionOfFrame = Mathf.Abs(prevDist) / (Mathf.Abs(prevDist) + currDist + 0.00001f);
            float exactTime = (raceTimerNow - Time.deltaTime) + (Time.deltaTime * fractionOfFrame);

            // Oficiální elektronický čas (FAT) na setiny (např. 9.58 s) a fotobuňka na tisíciny (9.584 s)
            exactPhotoFinishTimeSec = Mathf.Ceil(exactTime * 1000f) / 1000f;
            return true;
        }

        return false;
    }
}
