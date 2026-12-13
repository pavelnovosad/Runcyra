using UnityEngine;
using UnityEngine.Events;

public class WorldAthleticsJudge : MonoBehaviour
{
    public enum ThrowingEvent
    {
        Javelin, // Poloměr oblouku R = 8.00 m
        Discus,  // Poloměr kruhu R = 1.25 m
        ShotPut  // Poloměr kruhu R = 1.0675 m
    }

    [Header("Konfigurace sektoru (World Athletics pravidla)")]
    public ThrowingEvent throwingEvent = ThrowingEvent.Javelin;

    [Tooltip("Střed vrhacího kruhu (u oštěpu bod 8.00 m za odhodovým obloukem, kde se protínají čáry výseče!)")]
    public Transform sectorApexCenter;

    [Tooltip("Směr osy výseče do pole")]
    public Vector3 sectorForwardDirection = Vector3.forward;

    [Tooltip("Oficiální úhel výseče World Athletics je 28.96 stupňů")]
    public float officialSectorAngleDeg = 28.96f;

    [Header("Stav pokusu")]
    public bool athleteSteppedOverFoulLine = false;

    [Header("Události pro UI (Bílý / Červený praporek a výsledková tabule)")]
    public UnityEvent<float> onValidThrowMeasured = new UnityEvent<float>(); // Předá oficiální délku v metrech (např. 89.64f)
    public UnityEvent<string> onFoulThrow = new UnityEvent<string>();         // Předá důvod přešlapu/neplatného pokusu

    /// <summary>
    /// Vrátí oficiální poloměr kruhu/oblouku v metrech podle disciplíny.
    /// </summary>
    public float GetOfficialRadius()
    {
        switch (throwingEvent)
        {
            case ThrowingEvent.Javelin: return 8.000f;
            case ThrowingEvent.Discus:  return 1.250f;
            case ThrowingEvent.ShotPut: return 1.0675f;
            default: return 1.0675f;
        }
    }

    /// <summary>
    /// Zavolej z Trigger Collideru na břevně/oblouku, pokud se ho atlet dotkne botou před dopadem náčiní.
    /// </summary>
    public void ReportFootFoul()
    {
        athleteSteppedOverFoulLine = true;
    }

    /// <summary>
    /// Vyhodnotí první kontakt náčiní s trávníkem a změří oficiální vzdálenost.
    /// </summary>
    public void RegisterLanding(Vector3 firstContactPoint, bool isTipFirstJavelinValid)
    {
        // 1. Kontrola přešlapu na odhodové čáře / břevnu kruhu
        if (athleteSteppedOverFoulLine)
        {
            onFoulThrow?.Invoke("NEPLATNÝ POKUS (Červený praporek): Přešlap odhodové čáry / kruhu!");
            return;
        }

        // 2. U oštěpu kontrola dopadu kovovou špičkou napřed
        if (throwingEvent == ThrowingEvent.Javelin && !isTipFirstJavelinValid)
        {
            onFoulThrow?.Invoke("NEPLATNÝ POKUS (Červený praporek): Oštěp nedopadl špičkou napřed!");
            return;
        }

        // 3. Vektor od vrcholu výseče (středu kruhu) k bodu dopadu v horizontální rovině
        Vector3 apexPos = sectorApexCenter != null ? sectorApexCenter.position : transform.position;
        Vector3 toLanding = firstContactPoint - apexPos;
        toLanding.y = 0f;

        Vector3 forward = sectorForwardDirection;
        forward.y = 0f;
        forward.Normalize();

        // 4. Kontrola, zda bod dopadu leží uvnitř výseče 28.96°
        float angleFromCenterLine = Vector3.Angle(forward, toLanding);
        if (angleFromCenterLine > (officialSectorAngleDeg * 0.5f))
        {
            onFoulThrow?.Invoke($"NEPLATNÝ POKUS (Červený praporek): Dopad mimo výseč ({angleFromCenterLine:F1}°)!");
            return;
        }

        // 5. Oficiální radiální měření: vzdálenost od středu minus poloměr oblouku/kruhu,
        // zaokrouhlená vždy DOLŮ na celé centimetry (Mathf.Floor)
        float rawDistanceFromApex = toLanding.magnitude;
        float netDistance = Mathf.Max(0f, rawDistanceFromApex - GetOfficialRadius());
        float officialDistanceMeters = Mathf.Floor(netDistance * 100f) / 100f;

        Debug.Log($"[World Athletics Judge] PLATNÝ POKUS (Bílý praporek): {officialDistanceMeters:F2} m");
        onValidThrowMeasured?.Invoke(officialDistanceMeters);
    }

    // Vykreslení výseče 28.96° a odhodového oblouku přímo v Unity Scene View pro snadné rozmisťování stadionu
    private void OnDrawGizmos()
    {
        Vector3 apex = sectorApexCenter != null ? sectorApexCenter.position : transform.position;
        Vector3 fwd = sectorForwardDirection;
        fwd.y = 0f;
        if (fwd.sqrMagnitude < 0.001f) fwd = Vector3.forward;
        fwd.Normalize();

        float halfAngle = officialSectorAngleDeg * 0.5f;
        Vector3 leftLine = Quaternion.Euler(0f, -halfAngle, 0f) * fwd;
        Vector3 rightLine = Quaternion.Euler(0f, halfAngle, 0f) * fwd;

        Gizmos.color = Color.white;
        Gizmos.DrawLine(apex + leftLine * GetOfficialRadius(), apex + leftLine * 100f);
        Gizmos.DrawLine(apex + rightLine * GetOfficialRadius(), apex + rightLine * 100f);
    }
}
