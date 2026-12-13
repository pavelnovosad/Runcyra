using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion 50-Hectare Arabian Equestrian Desert Oasis & Stud Farm Service.
    /// Manages the champion's private 50-hectare Arabian horse endurance estate & desert sanctuary:
    /// Purebred Arabian bloodline breeding, sunset desert gallop conditioning tracks, hydrotherapy equine spas, and +70% Equestrian Sovereign Prestige.
    /// </summary>
    public class ChampionArabianEquestrianOasisService : MonoBehaviour
    {
        [System.Serializable]
        public struct ArabianOasisState
        {
            public string estateLocationName;    // "Al-Khatim Royal Desert Oasis"
            public int purebredArabianHorsesCount;// 24 champion endurance horses
            public float equestrianPrestigeBonusPct;// +70.0%
            public bool isEquineSpaOperational;
            public string equestrianOasisManifest;
        }

        /// <summary>
        /// Pure static calculation of Arabian equestrian estate operations and prestige.
        /// </summary>
        public static ArabianOasisState EvaluateArabianOasis(
            int trainingDays,
            int careerOlympicGolds)
        {
            int days = Mathf.Clamp(trainingDays, 5, 20);
            float prestige = Mathf.Clamp(35.0f + (days * 1.75f) + (careerOlympicGolds * 4.0f), 35.0f, 70.0f);

            string manifest = $"ARABIAN EQUESTRIAN OASIS: {days} Days Desert Sand Conditioning | 24 Purebred Horses | Equestrian Prestige: +{prestige:F0}%";

            return new ArabianOasisState
            {
                estateLocationName = "Al-Khatim Arabian Oasis & Stud Farm",
                purebredArabianHorsesCount = 24,
                equestrianPrestigeBonusPct = prestige,
                isEquineSpaOperational = true,
                equestrianOasisManifest = manifest
            };
        }
    }
}
