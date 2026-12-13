using System;
using UnityEngine;

namespace RunCyra.Audio
{
    /// <summary>
    /// AAA Multi-Lingual Broadcast TV Commentary & Dynamic Announcer Engine.
    /// Synthesizes contextual broadcast commentary callouts with dynamic emotional intensity curves
    /// (1.0 calm pre-race intro to 5.0 screaming photo-finish exultation) across multiple languages.
    /// </summary>
    public class LiveMultiChannelCommentaryEngine : MonoBehaviour
    {
        public enum CommentaryLanguage
        {
            English,
            Czech,
            German,
            French,
            Spanish
        }

        public enum CommentaryTriggerEvent
        {
            PreRaceIntroduction,
            ExplosiveGunReaction,
            MidwaySpeedTrapLeader,
            WorldRecordPaceWarning,
            DeadHeatPhotoFinish,
            OfficialWorldRecordBroken,
            FalseStartDisqualification
        }

        [System.Serializable]
        public struct CommentaryLinePayload
        {
            public CommentaryTriggerEvent triggerEvent;
            public CommentaryLanguage language;
            public string spokenText;
            public float emotionalIntensity1To5; // 1.0 (calm) to 5.0 (screaming excited)
            public float speechRateMultiplier;   // 1.0x to 1.35x rapid-fire delivery
            public string audioClipResourceKey;
        }

        /// <summary>
        /// Pure static generation of commentary lines and emotional intensities.
        /// </summary>
        public static CommentaryLinePayload GenerateCommentary(
            CommentaryTriggerEvent trigger,
            CommentaryLanguage lang,
            string athleteName,
            float recordedTimeSec = 0f,
            float speedKmh = 0f)
        {
            string text;
            float intensity;
            float rate;

            switch (trigger)
            {
                case CommentaryTriggerEvent.OfficialWorldRecordBroken:
                    text = lang == CommentaryLanguage.Czech
                        ? $"NEUVĚŘITELNÉ! {athleteName} PRÁVĚ PŘEKONÁVÁ SVĚTOVÝ REKORD ČASEM {recordedTimeSec:F2}s!"
                        : $"UNBELIEVABLE! {athleteName} HAS JUST SHATTERED THE WORLD RECORD WITH {recordedTimeSec:F2}s!";
                    intensity = 5.0f;
                    rate = 1.30f;
                    break;

                case CommentaryTriggerEvent.DeadHeatPhotoFinish:
                    text = lang == CommentaryLanguage.Czech
                        ? $"POZOR! To je neuvěřitelně těsný doběh! O zlatu rozhodnou tisíciny sekundy ve fotofiniši!"
                        : $"LOOK AT THIS! It is a dead heat on the line! It will take the photofinish to separate them!";
                    intensity = 4.8f;
                    rate = 1.25f;
                    break;

                case CommentaryTriggerEvent.MidwaySpeedTrapLeader:
                    text = lang == CommentaryLanguage.Czech
                        ? $"{athleteName} jde do čela na šedesátce s maximální rychlostí {speedKmh:F1} km/h!"
                        : $"{athleteName} surging into the lead at the 60m mark clocking {speedKmh:F1} km/h!";
                    intensity = 3.5f;
                    rate = 1.15f;
                    break;

                case CommentaryTriggerEvent.PreRaceIntroduction:
                default:
                    text = lang == CommentaryLanguage.Czech
                        ? $"Vítejte ve finále stovky. V dráze 4 nastupuje {athleteName}."
                        : $"Welcome to the 100m final. In lane 4, here comes {athleteName}.";
                    intensity = 1.5f;
                    rate = 1.0f;
                    break;
            }

            return new CommentaryLinePayload
            {
                triggerEvent = trigger,
                language = lang,
                spokenText = text,
                emotionalIntensity1To5 = intensity,
                speechRateMultiplier = rate,
                audioClipResourceKey = $"Audio_Voice_{lang}_{trigger}"
            };
        }
    }
}
