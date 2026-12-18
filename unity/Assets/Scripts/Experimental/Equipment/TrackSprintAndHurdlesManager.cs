using UnityEngine;
using UnityEngine.Events;

public class TrackSprintAndHurdlesManager : MonoBehaviour
{
    public enum RaceState { Waiting, OnYourMarks, Set, Running, Finished, Disqualified }

    [Header("Nastavení trati a fotobuňky")]
    public Transform finishLinePlane;  // Rovina cílové čáry (osa Z směřuje do cíle)
    public Transform athleteTorsoBone; // Kost 'UpperChest' nebo 'Chest' pro oficiální cílovou fotobuňku!
    public Rigidbody athleteRb;

    [Header("Parametry sprintu a únavy (100m, 110m př., 400m, 1500m)")]
    public float maxSprintSpeedMs = 11.8f; // Elitní sprinter (Usain Bolt špička ~12.27 m/s)
    public float staminaLactatePool = 100f;
    public float hurdleKnockdownPenaltyMs = 0.85f; // Ztráta rychlosti při zavadění o překážku

    [Header("Události závodu")]
    public UnityEvent<float> onValidReactionTime = new UnityEvent<float>(); // Předá reakční dobu v sekundách (např. 0.134 s)
    public UnityEvent<string> onFalseStartDQ = new UnityEvent<string>();     // Diskvalifikace za ulitý start (< 0.100 s)
    public UnityEvent<float> onFinishPhotoCell = new UnityEvent<float>();   // Oficiální čas z fotobuňky (na tisíciny sekundy)

    public RaceState currentState = RaceState.Waiting;
    private float _gunFireTimestamp = 0f;
    private float _raceElapsedSeconds = 0f;
    private bool _hasLaunchedFromBlocks = false;

    public float GunFireTimestamp { get => _gunFireTimestamp; set => _gunFireTimestamp = value; }
    public float RaceElapsedSeconds { get => _raceElapsedSeconds; set => _raceElapsedSeconds = value; }
    public bool HasLaunchedFromBlocks => _hasLaunchedFromBlocks;

    /// <summary>
    /// 1. Povel "Na místa" -> "Připravte se" -> Výstřel.
    /// </summary>
    public void FireStarterGun()
    {
        _gunFireTimestamp = Time.time;
        _raceElapsedSeconds = 0f;
        _hasLaunchedFromBlocks = false;
        currentState = RaceState.Running;
    }

    /// <summary>
    /// Zavolej v okamžiku, kdy hráč stiskne tlačítko odrazu ze startovních bloků.
    /// </summary>
    public void AthletePushFromBlocks()
    {
        AthletePushFromBlocksWithReaction(Time.time - _gunFireTimestamp);
    }

    /// <summary>
    /// Zpracuje start ze startovních bloků se specifickou reakční dobou (vhodné pro gameplay i unit testy).
    /// </summary>
    public void AthletePushFromBlocksWithReaction(float reactionTime)
    {
        if (currentState == RaceState.Set)
        {
            // Hráč vyrazil ještě před výstřelem pistole!
            currentState = RaceState.Disqualified;
            onFalseStartDQ?.Invoke("DISKVALIFIKACE (DQ - TR16.8): Ulitý start před výstřelem!");
            return;
        }

        if (currentState == RaceState.Running && !_hasLaunchedFromBlocks)
        {
            // Pravidlo World Athletics: Reakce pod 0.100 s (100 ms) je ulitý start!
            if (reactionTime < 0.100f)
            {
                currentState = RaceState.Disqualified;
                onFalseStartDQ?.Invoke($"DISKVALIFIKACE (DQ - TR16.8): Ulitý start! Reakční doba {reactionTime:F3} s (< 0.100 s).");
                return;
            }

            _hasLaunchedFromBlocks = true;
            onValidReactionTime?.Invoke(reactionTime);
        }
    }

    /// <summary>
    /// Zavolej z OnCollisionEnter na překážce (Prop_TrackHurdle_1067mm), pokud o ni atlet zavadí nohou.
    /// </summary>
    public void OnHurdleHit()
    {
        if (athleteRb != null && currentState == RaceState.Running)
        {
            Vector3 v = athleteRb.linearVelocity;
            float speed = v.magnitude;
            if (speed > hurdleKnockdownPenaltyMs)
            {
                athleteRb.linearVelocity = v.normalized * (speed - hurdleKnockdownPenaltyMs);
            }
        }
    }

    public void Update()
    {
        if (currentState != RaceState.Running) return;

        _raceElapsedSeconds = Time.time - _gunFireTimestamp;

        // Kontrola cílové fotobuňky podle hrudní kosti (UpperChest / Chest)
        if (finishLinePlane != null && athleteTorsoBone != null)
        {
            float distToFinish = Vector3.Dot(athleteTorsoBone.position - finishLinePlane.position, finishLinePlane.forward);
            if (distToFinish >= 0f)
            {
                currentState = RaceState.Finished;
                // Oficiální zaokrouhlení času v atletice: vždy NAHORU na nejbližší setinu (nebo tisícinu při fotofiniši)
                float officialTime = Mathf.Ceil(_raceElapsedSeconds * 100f) / 100f;
                Debug.Log($"[Cílová fotobuňka] Čas: {officialTime:F2} s (přesný fotofiniš: {_raceElapsedSeconds:F3} s)");
                onFinishPhotoCell?.Invoke(officialTime);
            }
        }
    }

    /// <summary>
    /// Ruční vyhodnocení cílové fotobuňky s explicitním časem.
    /// </summary>
    public void TriggerFinishWithTime(float elapsedSeconds)
    {
        _raceElapsedSeconds = elapsedSeconds;
        currentState = RaceState.Finished;
        float officialTime = Mathf.Ceil(_raceElapsedSeconds * 100f) / 100f;
        onFinishPhotoCell?.Invoke(officialTime);
    }
}
