using UnityEngine;

public class AthleteCareerAndPeriodization : MonoBehaviour
{
    public enum WeeklyTrainingFocus
    {
        HeavyStrengthAndPower,   // Olympijská činka & saně -> Zvyšuje ExplosivePower, Kouli/Disk a 3D Svaly!
        MaxVelocitySprints,      // Létající 30m úseky & bloky -> Zvyšuje TopSpeedCadence (100 m, Dálka)
        GlycolyticSpeedEndurance,// Úseky 3x300 m v laktátu -> Zvyšuje LactateTolerance (400 m, 110 m př.)
        TechnicalJumpsAndThrows, // Technika oštěpu, disku a skoku o tyči -> Zvyšuje Throwing & Vaulting
        AerobicTrackConditioning,// Tempové běhy -> Zvyšuje VO2Max (1500 m) a rychlost regenerace
        PreRaceTapering_Recovery // Fyzioterapie a lehká aktivace -> Snižuje únavu a vystřelí Formu (Peak Form)!
    }

    [Header("6 Klíčových atributů atleta (50 = klubový základ, 100 = světový rekordman)")]
    [Range(50f, 100f)] public float explosivePower = 65f;       // Start z bloků, odraz v dálce/výšce, vrh koulí
    [Range(50f, 100f)] public float topSpeedCadence = 65f;      // Maximální rychlost na 100 m / 200 m / rozběh
    [Range(50f, 100f)] public float lactateTolerance = 60f;     // Odolnost proti vytuhnutí v závěru 400 m a 110 m př.
    [Range(50f, 100f)] public float aerobicVO2Max = 60f;        // Běh na 1500 m a regenerace mezi disciplínami
    [Range(50f, 100f)] public float throwingTechnique = 60f;    // Optimální úhel náběhu oštěpu a rotace disku
    [Range(50f, 100f)] public float vaultAndJumpTech = 60f;     // Přenos energie do karbonové tyče a přechod laťky

    [Header("Banisterův model periodizace sezóny (Fitness - Fatigue = Form)")]
    public int currentSeasonWeek = 1;
    [Range(0f, 100f)] public float chronicFitness = 40f; // Dlouhodobá natrénovanost (CTL)
    [Range(0f, 100f)] public float acuteFatigue = 15f;   // Akutní svalová a nervová únava (ATL)

    [Tooltip("Aktuální sportovní forma (TSB = Fitness - Fatigue). Kladné hodnoty znamenají vyladěnou formu!")]
    public float currentSportingForm => chronicFitness - acuteFatigue;

    [Header("Propojení s 3D postavou a fyzikou pohybu")]
    public AthleteBodyCustomizer bodyCustomizer;
    public AthleteBiomechanicsController locomotionController;

    /// <summary>
    /// Odtrénuje jeden týden v kariéře, zlepší atributy, upraví 3D muskulaturu a přepočte Formu a Únavu.
    /// </summary>
    public void ExecuteWeeklyTraining(WeeklyTrainingFocus focus)
    {
        currentSeasonWeek++;
        float trainingLoad = 0f;

        switch (focus)
        {
            case WeeklyTrainingFocus.HeavyStrengthAndPower:
                explosivePower = Mathf.Min(100f, explosivePower + 1.4f);
                throwingTechnique = Mathf.Min(100f, throwingTechnique + 0.5f);
                trainingLoad = 28f;
                // Posilovna viditelně zvětší 3D objem svalů a šířku ramen!
                if (bodyCustomizer != null)
                {
                    bodyCustomizer.SetMuscularity(Mathf.Min(100f, bodyCustomizer.muscularity + 2.5f));
                    bodyCustomizer.SetBroadShoulders(Mathf.Min(100f, bodyCustomizer.broadShoulders + 1.8f));
                }
                break;

            case WeeklyTrainingFocus.MaxVelocitySprints:
                topSpeedCadence = Mathf.Min(100f, topSpeedCadence + 1.4f);
                explosivePower = Mathf.Min(100f, explosivePower + 0.6f);
                trainingLoad = 24f;
                break;

            case WeeklyTrainingFocus.GlycolyticSpeedEndurance:
                lactateTolerance = Mathf.Min(100f, lactateTolerance + 1.5f);
                topSpeedCadence = Mathf.Min(100f, topSpeedCadence + 0.4f);
                trainingLoad = 30f; // Laktátový trénink je nejnáročnější na nervosvalovou únavu
                break;

            case WeeklyTrainingFocus.TechnicalJumpsAndThrows:
                throwingTechnique = Mathf.Min(100f, throwingTechnique + 1.3f);
                vaultAndJumpTech = Mathf.Min(100f, vaultAndJumpTech + 1.3f);
                trainingLoad = 16f;
                break;

            case WeeklyTrainingFocus.AerobicTrackConditioning:
                aerobicVO2Max = Mathf.Min(100f, aerobicVO2Max + 1.6f);
                trainingLoad = 20f;
                // Vytrvalostní trénink postupně rýsuje a zeštíhluje postavu
                if (bodyCustomizer != null)
                    bodyCustomizer.SetLeanRunner(Mathf.Min(100f, bodyCustomizer.leanRunner + 2.2f));
                break;

            case WeeklyTrainingFocus.PreRaceTapering_Recovery:
                // Ladění formy před velkým závodem (Tapering): Kondice téměř neklesne, ale Únava prudce spadne!
                trainingLoad = 4f;
                acuteFatigue = Mathf.Max(0f, acuteFatigue - 26f);
                break;
        }

        // Aktualizace Kondice (pomalá odezva) a Akutní únavy (rychlá odezva)
        chronicFitness = Mathf.Clamp(chronicFitness * 0.92f + trainingLoad * 0.35f, 0f, 100f);
        if (focus != WeeklyTrainingFocus.PreRaceTapering_Recovery)
        {
            acuteFatigue = Mathf.Clamp(acuteFatigue * 0.72f + trainingLoad * 0.85f, 0f, 100f);
        }

        ApplyAttributesToAthleteController();
    }

    /// <summary>
    /// Přenese natrénované atributy + bonus z aktuální Formy přímo do fyziky běhu atleta.
    /// </summary>
    public void ApplyAttributesToAthleteController()
    {
        if (locomotionController == null) return;

        // Bonus ze sportovní formy (-5 % při těžkém přetrénování až +5 % při ideálním vyladění formy)
        float formMultiplier = 1.0f + Mathf.Clamp(currentSportingForm * 0.0012f, -0.05f, 0.05f);

        locomotionController.maxStrideFrequencyHz = Mathf.Lerp(4.15f, 4.88f, (topSpeedCadence - 50f) / 50f) * formMultiplier;
        locomotionController.maxStrideLengthMeters = Mathf.Lerp(1.98f, 2.45f, (explosivePower - 50f) / 50f) * formMultiplier;
    }
}
