using UnityEngine;

public class StadiumSurfaceFootstepAndImpactFX : MonoBehaviour
{
    public enum StadiumSurfaceType { TartanTrack, WoodTakeoffBoard, SandPit, InfieldGrass, ConcreteThrowingCircle }

    [Header("Audio klipy pro jednotlivé povrchy stadionu")]
    public AudioSource audioSource;
    public AudioClip[] tartanSpikeCrunchClips;   // Chroupnutí hřebů treter do tartanu
    public AudioClip[] woodBoardThudClips;       // Ostré klapnutí tretry o dřevěné odrazové prkno
    public AudioClip[] sandSplashClips;          // Dopad do pískového doskočiště
    public AudioClip[] concreteCircleScrapeClips;// Rotace vrhačské boty v betonovém kruhu (disk/koule/kladivo)
    public AudioClip[] heavyImplementTurfThud;   // Zadunění koule/kladiva/oštěpu do trávníku

    [Header("Částicové efekty (Particle Systems)")]
    public ParticleSystem sandBurstParticles;    // Gejzír písku při dopadu do dálky
    public ParticleSystem chalkPuffParticles;    // Obláček magnézia při tlesknutí rukama před hodem
    public ParticleSystem turfDivotParticles;    // Vyražený drn trávy a hlíny při dopadu koule/kladiva

    public StadiumSurfaceType lastDetectedSurface { get; private set; } = StadiumSurfaceType.TartanTrack;

    /// <summary>
    /// Zavolej z Animation Eventu při každém došlapu levé/pravé tretry.
    /// </summary>
    public void OnSpikeFootstep(Transform footTransform)
    {
        if (footTransform == null) return;
        if (Physics.Raycast(footTransform.position + Vector3.up * 0.2f, Vector3.down, out RaycastHit hit, 0.5f))
        {
            if (MatchesSurface(hit.collider, "TakeoffBoard"))
            {
                lastDetectedSurface = StadiumSurfaceType.WoodTakeoffBoard;
                PlayRandomClip(woodBoardThudClips, 1.0f);
            }
            else if (MatchesSurface(hit.collider, "SandPit"))
            {
                lastDetectedSurface = StadiumSurfaceType.SandPit;
                PlayRandomClip(sandSplashClips, 0.9f);
                SpawnParticlesAt(sandBurstParticles, hit.point);
            }
            else if (MatchesSurface(hit.collider, "ThrowingCircle"))
            {
                lastDetectedSurface = StadiumSurfaceType.ConcreteThrowingCircle;
                PlayRandomClip(concreteCircleScrapeClips, 0.75f);
            }
            else if (MatchesSurface(hit.collider, "InfieldGrass"))
            {
                lastDetectedSurface = StadiumSurfaceType.InfieldGrass;
                PlayRandomClip(heavyImplementTurfThud, 0.7f);
            }
            else
            {
                // Výchozí tartanová dráha (crunch ocelových hřebů)
                lastDetectedSurface = StadiumSurfaceType.TartanTrack;
                PlayRandomClip(tartanSpikeCrunchClips, 0.65f);
            }
        }
        else
        {
            lastDetectedSurface = StadiumSurfaceType.TartanTrack;
            PlayRandomClip(tartanSpikeCrunchClips, 0.65f);
        }
    }

    private bool MatchesSurface(Collider col, string tagOrName)
    {
        if (col == null) return false;
        try
        {
            if (col.CompareTag(tagOrName)) return true;
        }
        catch
        {
            // Tag might not be configured in TagManager in some test contexts
        }
        return col.name.IndexOf(tagOrName, System.StringComparison.OrdinalIgnoreCase) >= 0;
    }

    /// <summary>
    /// Zavolej při tlesknutí vrhače/tyčkaře před pokusem (oblak bílého magnézia z dlaní).
    /// </summary>
    public void TriggerChalkHandClapFX(Vector3 handsPosition)
    {
        SpawnParticlesAt(chalkPuffParticles, handsPosition);
    }

    /// <summary>
    /// Zavolej při dopadu koule, kladiva nebo disku do trávníku.
    /// </summary>
    public void TriggerHeavyTurfImpactFX(Vector3 impactPoint)
    {
        PlayRandomClip(heavyImplementTurfThud, 1.0f);
        SpawnParticlesAt(turfDivotParticles, impactPoint);
    }

    private void PlayRandomClip(AudioClip[] clips, float volume)
    {
        if (audioSource == null || clips == null || clips.Length == 0) return;
        AudioClip clip = clips[Random.Range(0, clips.Length)];
        audioSource.pitch = Random.Range(0.94f, 1.06f);
        audioSource.PlayOneShot(clip, volume);
    }

    private void SpawnParticlesAt(ParticleSystem ps, Vector3 pos)
    {
        if (ps == null) return;
        ps.transform.position = pos;
        ps.Play();
    }
}
