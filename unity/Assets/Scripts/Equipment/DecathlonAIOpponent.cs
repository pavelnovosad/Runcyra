using UnityEngine;

public class DecathlonAIOpponent : MonoBehaviour
{
    public enum AthleteArchetype
    {
        ExplosiveSprinterJumper, // Dominuje na 100 m, 110 m př. a v dálce
        HeavyPowerThrower,       // Masivní postava, dominuje v kouli, disku a oštěpu
        PoleVaultAndHighJumper,  // Technický skokan a rychlý čtvrtkař
        AllRoundLegend           // Vyrovnaný desetibojař světové třídy (styl Šebrle / Eaton)
    }

    [Header("Profil AI soupeře")]
    public string athleteName = "M. EATON";
    public string countryCode = "USA";
    public AthleteArchetype archetype = AthleteArchetype.AllRoundLegend;

    [Tooltip("Celková úroveň schopností AI (0.70 = národní úroveň ~7500 b, 1.00 = světový rekord ~9000+ b)")]
    [Range(0.65f, 1.05f)] public float skillRating = 0.92f;

    [Header("Reference na komponenty postavy")]
    public AthleteBodyCustomizer bodyCustomizer;

    // Stav v aktuální technické disciplíně (3 pokusy)
    public float bestValidMarkInCurrentEvent = 0f;

    private void Start()
    {
        ApplyArchetypePhysique();
    }

    /// <summary>
    /// Automaticky vytvaruje svaly, ramena a výšku AI soupeře podle jeho desetibojařské specializace.
    /// </summary>
    public void ApplyArchetypePhysique()
    {
        if (bodyCustomizer == null) return;

        switch (archetype)
        {
            case AthleteArchetype.ExplosiveSprinterJumper:
                bodyCustomizer.SetMuscularity(65f);
                bodyCustomizer.SetLeanRunner(55f);
                bodyCustomizer.SetBroadShoulders(50f);
                bodyCustomizer.SetHeight(0.99f); // ~183 cm
                break;

            case AthleteArchetype.HeavyPowerThrower:
                bodyCustomizer.SetMuscularity(98f);
                bodyCustomizer.SetLeanRunner(0f);
                bodyCustomizer.SetBroadShoulders(92f);
                bodyCustomizer.SetHeight(1.06f); // ~196 cm, mohutný vrhač
                break;

            case AthleteArchetype.PoleVaultAndHighJumper:
                bodyCustomizer.SetMuscularity(48f);
                bodyCustomizer.SetLeanRunner(75f);
                bodyCustomizer.SetBroadShoulders(40f);
                bodyCustomizer.SetHeight(1.03f); // ~190 cm, šlachovitý skokan
                break;

            case AthleteArchetype.AllRoundLegend:
                bodyCustomizer.SetMuscularity(82f);
                bodyCustomizer.SetLeanRunner(30f);
                bodyCustomizer.SetBroadShoulders(75f);
                bodyCustomizer.SetHeight(1.01f); // ~187 cm
                break;
        }
    }

    /// <summary>
    /// Vypočítá realistický startovní reakční čas AI v blocích (s 2% šancí na ulítlý start pod 0.100 s při vysokém tlaku!).
    /// </summary>
    public float SimulateBlockReactionTime(bool isFinalUnderPressure)
    {
        if (isFinalUnderPressure && Random.value < 0.02f)
        {
            // AI neudrží nervy v blocích a ulije start!
            return Random.Range(0.065f, 0.098f);
        }
        float baseReaction = Mathf.Lerp(0.168f, 0.118f, skillRating);
        return baseReaction + Random.Range(-0.012f, 0.018f);
    }

    /// <summary>
    /// Rozhodne o taktice AI pro 1., 2. nebo 3. pokus ve skoku dalekém, kouli, disku nebo oštěpu.
    /// Vrátí (rychlost/sílu pokusu, přesnost na prkně/oblouku, zda došlo k přešlapu).
    /// </summary>
    public void DecideFieldAttemptTactics(int attemptNumber, out float powerMultiplier, out float boardOffsetCm, out bool isFoul)
    {
        // Pokud je to 3. pokus a AI zatím nemá ANI JEDEN platný pokus (hrozí 0 bodů!), jde na jistotu:
        bool mustPlaySafe = (attemptNumber == 3 && bestValidMarkInCurrentEvent <= 0.01f);

        // Naopak pokud už má platný pokus a jde do 3. pokusu, zariskuje na 103 % síly:
        bool goAllOutRisk = (attemptNumber == 3 && bestValidMarkInCurrentEvent > 0.01f);

        if (mustPlaySafe)
        {
            powerMultiplier = skillRating * Random.Range(0.91f, 0.95f);
            boardOffsetCm = Random.Range(-18f, -6f); // Odraz s bezpečnou rezervou před prknem
            isFoul = false;
        }
        else if (goAllOutRisk)
        {
            powerMultiplier = skillRating * Random.Range(0.98f, 1.04f);
            boardOffsetCm = Random.Range(-5f, 6f); // Těsně na hraně plastelíny (cca 35% šance na přešlap)
            isFoul = boardOffsetCm > 0f;
        }
        else
        {
            powerMultiplier = skillRating * Random.Range(0.95f, 1.00f);
            boardOffsetCm = Random.Range(-10f, 3f);
            isFoul = boardOffsetCm > 0f;
        }
    }
}
