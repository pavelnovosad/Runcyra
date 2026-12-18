using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Post-Race Press Conference & Media Interaction System.
    /// Generates dynamic journalist interview questions based on race performance,
    /// evaluates multi-choice athlete dialogue responses, and applies career state modifiers
    /// (Fan Loyalty, Sponsor Satisfaction, Athlete Morale, Next-Race Focus).
    /// </summary>
    public class PressConferenceDialogService : MonoBehaviour
    {
        public enum ResponseTone
        {
            Humble,
            Bold,
            Tactical
        }

        [System.Serializable]
        public struct DialogOption
        {
            public ResponseTone tone;
            public string text;
            public int fanGain;
            public int moraleDelta;
            public int sponsorSatisfactionDelta;
            public string feedbackQuote;
        }

        [System.Serializable]
        public struct PressInterview
        {
            public string journalistName;
            public string mediaOutlet;          // e.g. "Athletics Weekly", "Diamond League TV", "Global Sports"
            public string questionText;
            public DialogOption optionHumble;
            public DialogOption optionBold;
            public DialogOption optionTactical;
        }

        /// <summary>
        /// Pure static generator of contextual press conference interview.
        /// </summary>
        public static PressInterview GenerateInterview(
            int placing,
            bool isPersonalBest,
            bool isWorldRecord,
            string rivalName = null)
        {
            if (isWorldRecord)
            {
                return new PressInterview
                {
                    journalistName = "Sarah Jenkins",
                    mediaOutlet = "Global Athletics Network",
                    questionText = "An unbelievable, historic performance today! You have officially rewritten history with a new World Record. How does it feel to achieve perfection on the track?",
                    optionHumble = new DialogOption
                    {
                        tone = ResponseTone.Humble,
                        text = "It took thousands of hours of sacrifice by my team. I'm blessed to share this milestone with everyone who believed in me.",
                        fanGain = 500,
                        moraleDelta = +15,
                        sponsorSatisfactionDelta = +10,
                        feedbackQuote = "The media praises your humility and dedication."
                    },
                    optionBold = new DialogOption
                    {
                        tone = ResponseTone.Bold,
                        text = "I came here to make history and prove I'm the fastest in the world. This is just the beginning of my era.",
                        fanGain = 800,
                        moraleDelta = +20,
                        sponsorSatisfactionDelta = +15,
                        feedbackQuote = "Your bold confidence headlines every sports magazine worldwide!"
                    },
                    optionTactical = new DialogOption
                    {
                        tone = ResponseTone.Tactical,
                        text = "The biomechanical execution from block clearance to peak velocity at 60m was strictly according to our plan.",
                        fanGain = 350,
                        moraleDelta = +10,
                        sponsorSatisfactionDelta = +20,
                        feedbackQuote = "Sponsors and tech partners applaud your clinical professionalism."
                    }
                };
            }

            if (placing == 1)
            {
                return new PressInterview
                {
                    journalistName = "Marcus Vance",
                    mediaOutlet = "Track & Field Daily",
                    questionText = !string.IsNullOrEmpty(rivalName)
                        ? $"A sensational victory in a heated clash against {rivalName}! What made the decisive difference in the final meters?"
                        : "Dominant victory today! What was key to executing your strategy so cleanly?",
                    optionHumble = new DialogOption
                    {
                        tone = ResponseTone.Humble,
                        text = "The competition was fierce. I just stayed focused on my breathing and lane discipline.",
                        fanGain = 120,
                        moraleDelta = +10,
                        sponsorSatisfactionDelta = +5,
                        feedbackQuote = "Fans love your grounded, respectful attitude."
                    },
                    optionBold = new DialogOption
                    {
                        tone = ResponseTone.Bold,
                        text = "I knew from the gun that nobody was going to catch me today. The trophy belongs here.",
                        fanGain = 220,
                        moraleDelta = +15,
                        sponsorSatisfactionDelta = +5,
                        feedbackQuote = "Your electric energy drives massive fan engagement on social feeds."
                    },
                    optionTactical = new DialogOption
                    {
                        tone = ResponseTone.Tactical,
                        text = "We conserved energy in the first half and timed our surge right when the pack started to fade.",
                        fanGain = 80,
                        moraleDelta = +8,
                        sponsorSatisfactionDelta = +12,
                        feedbackQuote = "Coaches and analysts praise your masterclass in pacing."
                    }
                };
            }

            // Defeat or lower placing
            return new PressInterview
            {
                journalistName = "Elena Rostova",
                mediaOutlet = "Athletics Insider",
                questionText = $"A tough race today finishing in #{placing}. What lessons do you take away heading into the next meet?",
                optionHumble = new DialogOption
                {
                    tone = ResponseTone.Humble,
                    text = "We fell short today, but failure is the greatest teacher. We go straight back to the drawing board.",
                    fanGain = 40,
                    moraleDelta = +5,
                    sponsorSatisfactionDelta = 0,
                    feedbackQuote = "Fans respect your resilience and honesty."
                },
                optionBold = new DialogOption
                {
                    tone = ResponseTone.Bold,
                    text = "It was just an off day. Watch me bounce back stronger and take the next race by storm.",
                    fanGain = 75,
                    moraleDelta = +10,
                    sponsorSatisfactionDelta = -2,
                    feedbackQuote = "The media is eager to see if you can back up your bold promise."
                },
                optionTactical = new DialogOption
                {
                    tone = ResponseTone.Tactical,
                    text = "Our transition phase was slightly off. We have clear telemetry data on what needs fine-tuning in training.",
                    fanGain = 30,
                    moraleDelta = +5,
                    sponsorSatisfactionDelta = +8,
                    feedbackQuote = "Sponsors appreciate your analytical and mature approach."
                }
            };
        }
    }
}
