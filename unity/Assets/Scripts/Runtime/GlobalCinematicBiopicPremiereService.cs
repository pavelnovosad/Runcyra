using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Global Cinematic Biopic & Cannes Red Carpet Film Premiere Service.
    /// Manages the worldwide theatrical and streaming release of the athlete's official biographical film:
    /// Cannes Film Festival gala screening, 150,000 EC/week box office royalties, and +65% Global Pop-Culture Icon status.
    /// </summary>
    public class GlobalCinematicBiopicPremiereService : MonoBehaviour
    {
        public enum FilmDistributionTier
        {
            IndieSportsDocumentary,
            MajorFestivalFeature,
            GlobalTheatricalBlockbuster
        }

        [System.Serializable]
        public struct BiopicPremiereReport
        {
            public FilmDistributionTier distributionTier;
            public string filmTitle;             // e.g. "BORN TO FLY: THE CYRA CHRONICLES"
            public float weeklyBoxOfficeRoyaltiesEc;// 150,000 EC
            public float popCultureIconKarmaPct; // +65.0%
            public bool isCannesPalmeDorNominated;
            public string filmPremiereManifest;
        }

        /// <summary>
        /// Pure static calculation of biopic movie release, royalties and pop-culture prestige.
        /// </summary>
        public static BiopicPremiereReport ReleaseBiopic(
            string title,
            int careerOlympicGolds,
            bool hasWorldRecord)
        {
            FilmDistributionTier tier;
            float royalties;
            float karma;

            if (careerOlympicGolds >= 4 && hasWorldRecord)
            {
                tier = FilmDistributionTier.GlobalTheatricalBlockbuster;
                royalties = 150000.0f;
                karma = 65.0f;
            }
            else if (careerOlympicGolds >= 2)
            {
                tier = FilmDistributionTier.MajorFestivalFeature;
                royalties = 80000.0f;
                karma = 38.0f;
            }
            else
            {
                tier = FilmDistributionTier.IndieSportsDocumentary;
                royalties = 35000.0f;
                karma = 18.0f;
            }

            string manifest = $"BIOPIC PREMIERE [{title}]: {tier} | Cannes Red Carpet | Royalties: {royalties:N0} EC/week (+{karma:F0}% Pop-Culture Icon Karma)";

            return new BiopicPremiereReport
            {
                distributionTier = tier,
                filmTitle = title,
                weeklyBoxOfficeRoyaltiesEc = royalties,
                popCultureIconKarmaPct = karma,
                isCannesPalmeDorNominated = tier == FilmDistributionTier.GlobalTheatricalBlockbuster,
                filmPremiereManifest = manifest
            };
        }
    }
}
