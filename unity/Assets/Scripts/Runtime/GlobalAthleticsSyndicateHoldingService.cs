using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Global Athletics Syndicate Investment Holding Service.
    /// Manages high-finance private equity consortiums (Zurich & Monaco sovereign sports funds):
    /// +40% expansion to team athletic infrastructure, 250,000 EC annual investor dividends, and global corporate backing.
    /// </summary>
    public class GlobalAthleticsSyndicateHoldingService : MonoBehaviour
    {
        public enum SyndicateConsortiumTier
        {
            EuropeanVentureGroup,
            TransatlanticSyndicate,
            GlobalSovereignSportsFund
        }

        [System.Serializable]
        public struct SyndicateHoldingReport
        {
            public SyndicateConsortiumTier tier;
            public float equityValuationEc;      // 5,000,000 EC
            public float annualInvestorDividendEc;// 250,000 EC
            public float teamBudgetExpansionBonusPct;// +40.0%
            public bool isTier1CorporateBackingActive;
            public string syndicatePortfolioSummary;
        }

        /// <summary>
        /// Pure static calculation of investment syndicate holding growth and dividends.
        /// </summary>
        public static SyndicateHoldingReport EvaluateSyndicateHolding(
            int careerOlympicGolds,
            int worldChampionshipMedals)
        {
            int totalMedals = careerOlympicGolds + worldChampionshipMedals;
            SyndicateConsortiumTier tier;
            float val;
            float div;
            float budgetBonus;

            if (totalMedals >= 6)
            {
                tier = SyndicateConsortiumTier.GlobalSovereignSportsFund;
                val = 8500000.0f;
                div = 350000.0f;
                budgetBonus = 48.0f;
            }
            else if (totalMedals >= 3)
            {
                tier = SyndicateConsortiumTier.TransatlanticSyndicate;
                val = 5000000.0f;
                div = 250000.0f;
                budgetBonus = 40.0f;
            }
            else
            {
                tier = SyndicateConsortiumTier.EuropeanVentureGroup;
                val = 2500000.0f;
                div = 120000.0f;
                budgetBonus = 25.0f;
            }

            string summary = $"INVESTMENT SYNDICATE [{tier}]: Equity Valuation {val:N0} EC | Annual Dividend: {div:N0} EC (+{budgetBonus:F0}% Team Budget Boost)";

            return new SyndicateHoldingReport
            {
                tier = tier,
                equityValuationEc = val,
                annualInvestorDividendEc = div,
                teamBudgetExpansionBonusPct = budgetBonus,
                isTier1CorporateBackingActive = true,
                syndicatePortfolioSummary = summary
            };
        }
    }
}
