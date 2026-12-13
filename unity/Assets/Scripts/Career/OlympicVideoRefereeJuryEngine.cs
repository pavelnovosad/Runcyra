using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// World Athletics Rule TR7 (Protests and Appeals) & Rule TR8 (Video Referee / Video Review System).
    /// Simulates official 500 fps high-speed camera video review, multi-angle synchronous scrutiny,
    /// 3-member Jury of Appeal deliberations, deposit handling (TR7.3), and official communiqués.
    /// </summary>
    public class OlympicVideoRefereeJuryEngine : MonoBehaviour
    {
        public static OlympicVideoRefereeJuryEngine Instance { get; private set; }

        public enum InfringementType
        {
            FalseStartTR16,             // Rule TR16.8 SIS false-start appeal
            LaneKerbStepTR17,           // Rule TR17.3.1 Inner kerb / lane line step
            RelayBatonExchangeTR24,     // Rule TR24.7 Baton exchange outside takeover zone
            CrossbarDislodgedTR26,      // Rule TR26.1 Body impact vs wind crossbar fall
            ObstructionImpedanceTR17,   // Rule TR17.2 Jostling or obstruction by rival runner
            RaceWalkContactLossTR54     // Rule TR54.7 Race walk contact loss / bent knee
        }

        public enum JuryVerdict
        {
            UpheldAndConfirmedDQ,
            OverturnedAndReinstated,
            AwardReRunSolo,
            DismissedFrivolousDepositForfeited
        }

        [Serializable]
        public struct VideoReviewCameraFeed
        {
            public string cameraLabel;
            public float frameRateFps;
            public bool showsConclusiveExoneration;
            public string forensicAnalysis;
        }

        [Serializable]
        public struct ProtestSubmission
        {
            public string protestId;
            public string athleteName;
            public string discipline;
            public InfringementType infringement;
            public float depositAmountUsd; // Standard $100 / 100 CHF under Rule TR7.3
            public bool isDepositPaid;
            public string protestBasis;
        }

        [Serializable]
        public struct JuryOfAppealDecision
        {
            public string protestId;
            public string athleteName;
            public InfringementType infringement;
            public JuryVerdict verdict;
            public int votesToOverturn;
            public int votesToUphold;
            public bool isDepositRefunded;
            public bool isReinstated;
            public bool isSoloRerunGranted;
            public string officialCommunique;
        }

        [Header("Active Appeals")]
        public JuryOfAppealDecision latestDecision;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        /// <summary>
        /// Evaluates an official World Athletics Rule TR7 protest through multi-camera video review.
        /// Deliberates via a 3-member Jury of Appeal and issues an official binding decision.
        /// </summary>
        public static JuryOfAppealDecision AdjudicateProtest(
            ProtestSubmission submission,
            List<VideoReviewCameraFeed> feeds,
            bool hasExtenuatingCircumstances = false)
        {
            if (!submission.isDepositPaid || submission.depositAmountUsd < 100.0f)
            {
                return new JuryOfAppealDecision
                {
                    protestId = submission.protestId,
                    athleteName = submission.athleteName,
                    infringement = submission.infringement,
                    verdict = JuryVerdict.DismissedFrivolousDepositForfeited,
                    votesToOverturn = 0,
                    votesToUphold = 3,
                    isDepositRefunded = false,
                    isReinstated = false,
                    isSoloRerunGranted = false,
                    officialCommunique = $"APPEAL REJECTED (RULE TR7.3): Deposit not provided or insufficient ($100 required). Protest for {submission.athleteName} dismissed without video review."
                };
            }

            int exoneratingAngleCount = 0;
            int totalAngles = feeds != null ? feeds.Count : 0;

            if (feeds != null)
            {
                foreach (var feed in feeds)
                {
                    if (feed.showsConclusiveExoneration)
                        exoneratingAngleCount++;
                }
            }

            JuryVerdict verdict;
            int votesOverturn = 0;
            int votesUphold = 3;
            bool depositRefund = false;
            bool reinstated = false;
            bool rerun = false;
            string communique;

            // Scenario 1: Obstruction / Jostling by another runner (TR17.2)
            if (submission.infringement == InfringementType.ObstructionImpedanceTR17 && (exoneratingAngleCount > 0 || hasExtenuatingCircumstances))
            {
                verdict = JuryVerdict.AwardReRunSolo;
                votesOverturn = 3;
                votesUphold = 0;
                depositRefund = true;
                rerun = true;
                communique = $"JURY OF APPEAL DECISION (RULE TR17.2 / TR7.5): Protest UPHELD for {submission.athleteName} in {submission.discipline}. High-speed video confirms physical obstruction without fault. Athlete granted solo re-run time-trial. Deposit of ${submission.depositAmountUsd:F0} refunded in full.";
            }
            // Scenario 2: Clear forensic video evidence disproving the infringement
            else if (exoneratingAngleCount >= 2 || (exoneratingAngleCount >= 1 && totalAngles <= 2))
            {
                verdict = JuryVerdict.OverturnedAndReinstated;
                votesOverturn = (exoneratingAngleCount >= 2) ? 3 : 2;
                votesUphold = 3 - votesOverturn;
                depositRefund = true;
                reinstated = true;
                communique = $"JURY OF APPEAL DECISION (RULE TR7.4): Protest UPHELD ({votesOverturn}:{votesUphold}) for {submission.athleteName} ({submission.infringement}). 500 fps video scrub conclusively disproves infringement. Disqualification OVERTURNED and official mark reinstated. Deposit refunded.";
            }
            // Scenario 3: Extenuating circumstances with split jury vote
            else if (hasExtenuatingCircumstances && exoneratingAngleCount == 1)
            {
                verdict = JuryVerdict.OverturnedAndReinstated;
                votesOverturn = 2;
                votesUphold = 1;
                depositRefund = true;
                reinstated = true;
                communique = $"JURY OF APPEAL DECISION (RULE TR7.4): Majority verdict (2:1) UPHELD in favour of {submission.athleteName}. Extenuating circumstances accepted based on synchronized video review. Mark reinstated. Deposit refunded.";
            }
            // Scenario 4: Video confirms the foul or lacks exonerating evidence
            else
            {
                verdict = JuryVerdict.UpheldAndConfirmedDQ;
                votesOverturn = 0;
                votesUphold = 3;
                depositRefund = false;
                reinstated = false;
                communique = $"JURY OF APPEAL DECISION (RULE TR7.4): Protest DISMISSED (0:3 unanimous) for {submission.athleteName}. Video Review System conclusively confirms {submission.infringement}. Disqualification stands. Deposit of ${submission.depositAmountUsd:F0} forfeited to World Athletics Foundation.";
            }

            return new JuryOfAppealDecision
            {
                protestId = submission.protestId,
                athleteName = submission.athleteName,
                infringement = submission.infringement,
                verdict = verdict,
                votesToOverturn = votesOverturn,
                votesToUphold = votesUphold,
                isDepositRefunded = depositRefund,
                isReinstated = reinstated,
                isSoloRerunGranted = rerun,
                officialCommunique = communique
            };
        }
    }
}
