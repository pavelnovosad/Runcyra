using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Core
{
    /// <summary>
    /// Lightweight localization / i18n system for RunCyra.
    ///
    /// Architecture:
    ///   – Strings stored in ScriptableObject tables (one per language)
    ///   – Falls back to EN if key not found in current language
    ///   – Runtime language switching without scene reload
    ///   – Pluralization helper (n item / n items)
    ///   – Number/time formatting per locale
    ///   – String interpolation with {0} placeholders
    ///
    /// Supported languages (initial):
    ///   en, cs, de, fr, es, pt, ja, zh, ko, ar, ru
    ///
    /// Key namespaces:
    ///   race.*     – in-race UI strings
    ///   career.*   – career menu strings
    ///   settings.* – settings labels
    ///   error.*    – error messages
    ///   ui.*       – generic UI labels
    ///   event.*    – discipline/event names
    ///
    /// Usage:
    ///   L.Get("race.false_start")
    ///   L.Get("career.fans", fanCount)
    ///   L.Format("race.reaction_time", reactionSeconds.ToString("0.000"))
    /// </summary>
    public static class L
    {
        private static string _lang = "en";
        private static readonly Dictionary<string, Dictionary<string, string>> _tables = new();

        static L() { LoadBuiltinStrings(); }

        // ── Public API ────────────────────────────────────────────────────────────
        public static string Lang   => _lang;

        public static void SetLanguage(string lang)
        {
            _lang = lang;
            if (!_tables.ContainsKey(lang))
            {
                GameLog.Warn($"[L10n] Language '{lang}' not loaded, using EN.");
                _lang = "en";
            }
        }

        /// <summary>Get localized string for key.</summary>
        public static string Get(string key)
        {
            if (_tables.TryGetValue(_lang, out var table) && table.TryGetValue(key, out var val))
                return val;
            if (_tables.TryGetValue("en",  out var en)    && en.TryGetValue(key, out var enVal))
                return enVal;
            return $"[{key}]";
        }

        /// <summary>Get with string.Format interpolation.</summary>
        public static string Format(string key, params object[] args)
        {
            string raw = Get(key);
            try
            {
                return string.Format(raw, args);
            }
            catch (FormatException e)
            {
                // Mismatched placeholders in a translation string — fall back to the raw template,
                // but surface it in dev builds so the broken localisation entry can be fixed.
                GameLog.Warn($"[L10n] Bad format string for key '{key}': {e.Message}");
                return raw;
            }
        }

        /// <summary>Simple pluralization: count == 1 → singular, else plural key.</summary>
        public static string Plural(string singularKey, string pluralKey, int count)
        {
            string s = count == 1 ? Get(singularKey) : Get(pluralKey);
            return string.Format(s, count);
        }

        /// <summary>Format a time in seconds to locale-appropriate string.</summary>
        public static string FormatTime(float seconds)
        {
            if (seconds < 60f) return seconds.ToString("0.00");
            int min  = (int)(seconds / 60f);
            float sec= seconds - min * 60f;
            return $"{min}:{sec:00.00}";
        }

        /// <summary>Format large numbers with locale-appropriate thousands separator.</summary>
        public static string FormatNumber(int n) => n.ToString("N0");

        // ── Builtin EN strings (en) ───────────────────────────────────────────────
        private static void LoadBuiltinStrings()
        {
            var en = new Dictionary<string, string>
            {
                // Race
                ["race.false_start"]         = "FALSE START",
                ["race.disqualified"]        = "DISQUALIFIED",
                ["race.on_your_marks"]       = "ON YOUR MARKS",
                ["race.set"]                 = "SET",
                ["race.go"]                  = "GO!",
                ["race.finish"]              = "FINISH",
                ["race.personal_best"]       = "PERSONAL BEST",
                ["race.world_record"]        = "WORLD RECORD",
                ["race.wind_illegal"]        = "Wind reading illegal (+{0} m/s)",
                ["race.reaction_time"]       = "Reaction: {0}s",
                ["race.split_100m"]          = "100m split: {0}",
                ["race.split_200m"]          = "200m split: {0}",
                ["race.lane"]                = "LANE {0}",
                ["race.place_1"]             = "1ST",
                ["race.place_2"]             = "2ND",
                ["race.place_3"]             = "3RD",
                ["race.place_n"]             = "{0}TH",
                // Field event–specific HUD strings
                ["race.field.approach"]      = "Approach",
                ["race.field.hop"]           = "HOP",
                ["race.field.step"]          = "STEP",
                ["race.field.jump"]          = "JUMP",
                ["race.field.landing"]       = "LANDING",
                ["race.field.foul"]          = "FOUL",
                ["race.field.valid"]         = "VALID",
                ["race.field.attempt"]       = "Attempt {0} of {1}",
                ["race.field.distance"]      = "{0}m",
                ["race.field.wind_legal"]    = "Wind legal",
                ["race.field.wind_illegal"]  = "Wind illegal (+{0} m/s)",
                ["race.field.season_best"]   = "SEASON BEST",
                ["race.field.no_mark"]       = "NM",   // no mark (all fouls)
                // Events — canonical names matching DisciplineProfiles
                ["event.60m"]                = "60m",
                ["event.100m"]               = "100m",
                ["event.200m"]               = "200m",
                ["event.300m"]               = "300m",
                ["event.400m"]               = "400m",
                ["event.800m"]               = "800m",
                ["event.1500m"]              = "1500m",
                ["event.100h"]               = "100m Hurdles",
                ["event.110h"]               = "110m Hurdles",
                ["event.300h"]               = "300m Hurdles",
                ["event.400h"]               = "400m Hurdles",
                ["event.lj"]                 = "Long Jump",
                ["event.tj"]                 = "Triple Jump",
                // Career
                ["career.prestige"]          = "Prestige {0}",
                ["career.fans"]              = "{0} Fans",
                ["career.fans_singular"]     = "{0} Fan",
                ["career.season"]            = "Season {0}",
                ["career.meet_invite"]       = "You have been invited to the {0}",
                ["career.injury_minor"]      = "Minor {0} injury — rest for {1} weeks",
                ["career.injury_major"]      = "Serious {0} injury — out for {1} weeks",
                ["career.new_sponsor"]       = "New sponsor: {0}",
                ["career.sponsor_renewal"]   = "{0} wants to renew your contract",
                ["career.retire_prompt"]     = "Your career has spanned {0} seasons. Consider retiring?",
                ["career.training_complete"] = "Training complete. {0} improved.",
                // Equipment
                ["equip.spikes"]             = "Spikes",
                ["equip.kit"]                = "Racing Kit",
                ["equip.blocks"]             = "Starting Blocks",
                ["equip.compression"]        = "Compression",
                ["equip.nutrition"]          = "Nutrition",
                ["equip.wearable"]           = "Wearable",
                ["equip.equipped"]           = "EQUIPPED",
                ["equip.equip"]              = "EQUIP",
                ["equip.locked"]             = "Locked (Prestige {0})",
                // UI
                ["ui.back"]                  = "BACK",
                ["ui.continue"]              = "CONTINUE",
                ["ui.confirm"]               = "CONFIRM",
                ["ui.cancel"]                = "CANCEL",
                ["ui.save"]                  = "SAVE",
                ["ui.yes"]                   = "YES",
                ["ui.no"]                    = "NO",
                ["ui.loading"]               = "Loading…",
                ["ui.settings"]              = "Settings",
                ["ui.profile"]               = "Athlete Profile",
                ["ui.calendar"]              = "Season Calendar",
                ["ui.race"]                  = "Race",
                ["ui.train"]                 = "Train",
                ["ui.shop"]                  = "Shop",
                // Settings
                ["settings.quality"]         = "Visual Quality",
                ["settings.quality_low"]     = "Low",
                ["settings.quality_medium"]  = "Balanced",
                ["settings.quality_high"]    = "High",
                ["settings.audio"]           = "Audio",
                ["settings.sfx"]             = "Sound Effects",
                ["settings.music"]           = "Music",
                ["settings.language"]        = "Language",
                ["settings.vibration"]       = "Vibration",
                // Errors
                ["error.no_connection"]      = "No internet connection",
                ["error.save_failed"]        = "Failed to save game",
                ["error.generic"]            = "Something went wrong. Please try again.",
            };

            var cs = new Dictionary<string, string>
            {
                ["race.false_start"]         = "FALSTART",
                ["race.disqualified"]        = "DISKVALIFIKACE",
                ["race.on_your_marks"]       = "PŘIPRAVTE SE",
                ["race.set"]                 = "POZOR",
                ["race.go"]                  = "START!",
                ["race.finish"]              = "CÍLOVÁ PÁSKA",
                ["race.personal_best"]       = "OSOBNÍ REKORD",
                ["race.world_record"]        = "SVĚTOVÝ REKORD",
                ["race.lane"]                = "DRÁHA {0}",
                ["race.place_1"]             = "1. MÍSTO",
                ["race.place_2"]             = "2. MÍSTO",
                ["race.place_3"]             = "3. MÍSTO",
                ["race.place_n"]             = "{0}. MÍSTO",
                // Field event — Czech
                ["race.field.approach"]      = "Rozběh",
                ["race.field.hop"]           = "ODSKOK",
                ["race.field.step"]          = "KROK",
                ["race.field.jump"]          = "SKOK",
                ["race.field.landing"]       = "DOSKOK",
                ["race.field.foul"]          = "PŘEŠLAP",
                ["race.field.valid"]         = "PLATNÝ",
                ["race.field.attempt"]       = "Pokus {0} z {1}",
                ["race.field.distance"]      = "{0} m",
                ["race.field.wind_legal"]    = "Vítr v normě",
                ["race.field.wind_illegal"]  = "Vítr mimo normu (+{0} m/s)",
                ["race.field.season_best"]   = "SEZÓNNÍ MAXIMUM",
                ["race.field.no_mark"]       = "NM",
                // Events
                ["event.60m"]                = "60 m",
                ["event.100m"]               = "100 m",
                ["event.200m"]               = "200 m",
                ["event.300m"]               = "300 m",
                ["event.400m"]               = "400 m",
                ["event.800m"]               = "800 m",
                ["event.1500m"]              = "1500 m",
                ["event.100h"]               = "100 m překážky (Ž)",
                ["event.110h"]               = "110 m překážky",
                ["event.300h"]               = "300 m překážky",
                ["event.400h"]               = "400 m překážky",
                ["event.lj"]                 = "Skok daleký",
                ["event.tj"]                 = "Trojskok",
                // UI
                ["ui.back"]                  = "ZPĚT",
                ["ui.continue"]              = "POKRAČOVAT",
                ["ui.loading"]               = "Načítání…",
                ["ui.settings"]              = "Nastavení",
                ["ui.profile"]               = "Profil atleta",
                ["ui.calendar"]              = "Kalendář sezóny",
                ["ui.race"]                  = "Závod",
                ["ui.train"]                 = "Trénink",
                ["ui.shop"]                  = "Obchod",
                // Settings
                ["settings.quality"]         = "Kvalita grafiky",
                ["settings.language"]        = "Jazyk",
                ["settings.vibration"]       = "Vibrace",
                // Career
                ["career.prestige"]          = "Prestiž {0}",
                ["career.fans"]              = "{0} fanoušků",
                ["career.fans_singular"]     = "{0} fanoušek",
                ["career.season"]            = "Sezóna {0}",
                ["career.injury_minor"]      = "Lehké zranění {0} — odpočinek {1} týden",
                ["career.injury_major"]      = "Vážné zranění {0} — pauza {1} týdnů",
                ["race.reaction_time"]       = "Reakce: {0}s",
            };

            var de = new Dictionary<string, string>
            {
                ["race.false_start"]         = "FEHLSTART",
                ["race.disqualified"]        = "DISQUALIFIZIERT",
                ["race.on_your_marks"]       = "AUF DIE PLÄTZE",
                ["race.set"]                 = "FERTIG",
                ["race.go"]                  = "LOS!",
                ["race.finish"]              = "ZIEL",
                ["race.personal_best"]       = "PERSÖNLICHE BESTZEIT",
                ["race.world_record"]        = "WELTREKORD",
                ["race.lane"]                = "BAHN {0}",
                ["race.place_1"]             = "1. PLATZ",
                ["race.place_2"]             = "2. PLATZ",
                ["race.place_3"]             = "3. PLATZ",
                ["race.place_n"]             = "{0}. PLATZ",
                // Field event — German
                ["race.field.approach"]      = "Anlauf",
                ["race.field.hop"]           = "HÜPFER",
                ["race.field.step"]          = "SCHRITT",
                ["race.field.jump"]          = "SPRUNG",
                ["race.field.landing"]       = "LANDUNG",
                ["race.field.foul"]          = "ÜBERTRETEN",
                ["race.field.valid"]         = "GÜLTIG",
                ["race.field.attempt"]       = "Versuch {0} von {1}",
                ["race.field.distance"]      = "{0} m",
                ["race.field.wind_legal"]    = "Wind regelkonform",
                ["race.field.wind_illegal"]  = "Wind ungültig (+{0} m/s)",
                ["race.field.season_best"]   = "SAISONBESTLEISTUNG",
                ["race.field.no_mark"]       = "NM",
                // Events
                ["event.60m"]                = "60 m",
                ["event.100m"]               = "100 m",
                ["event.200m"]               = "200 m",
                ["event.300m"]               = "300 m",
                ["event.400m"]               = "400 m",
                ["event.800m"]               = "800 m",
                ["event.1500m"]              = "1500 m",
                ["event.100h"]               = "100 m Hürden (D)",
                ["event.110h"]               = "110 m Hürden",
                ["event.300h"]               = "300 m Hürden",
                ["event.400h"]               = "400 m Hürden",
                ["event.lj"]                 = "Weitsprung",
                ["event.tj"]                 = "Dreisprung",
                // UI
                ["ui.back"]                  = "ZURÜCK",
                ["ui.continue"]              = "WEITER",
                ["ui.loading"]               = "Laden…",
                ["ui.settings"]              = "Einstellungen",
                ["ui.profile"]               = "Athletenprofil",
                ["ui.calendar"]              = "Saisonkalender",
                ["ui.race"]                  = "Rennen",
                ["ui.train"]                 = "Training",
                ["ui.shop"]                  = "Shop",
                // Settings
                ["settings.language"]        = "Sprache",
                ["settings.quality"]         = "Grafikqualität",
                ["settings.vibration"]       = "Vibration",
                // Career
                ["career.prestige"]          = "Prestige {0}",
                ["career.fans"]              = "{0} Fans",
                ["career.fans_singular"]     = "{0} Fan",
                ["career.season"]            = "Saison {0}",
                ["career.injury_minor"]      = "Leichte {0}-Verletzung — {1} Woche aussetzen",
                ["career.injury_major"]      = "Schwere {0}-Verletzung — {1} Wochen Pause",
                ["race.reaction_time"]       = "Reaktion: {0}s",
            };

            var fr = new Dictionary<string, string>
            {
                ["race.false_start"]        = "FAUX DÉPART",
                ["race.disqualified"]       = "DISQUALIFIÉ",
                ["race.on_your_marks"]      = "À VOS MARQUES",
                ["race.set"]                = "PRÊTS",
                ["race.go"]                 = "PARTEZ !",
                ["race.finish"]             = "ARRIVÉE",
                ["race.personal_best"]      = "RECORD PERSONNEL",
                ["race.world_record"]       = "RECORD DU MONDE",
                ["race.lane"]               = "COULOIR {0}",
                ["race.place_1"]            = "1ER",
                ["race.place_2"]            = "2ÈME",
                ["race.place_3"]            = "3ÈME",
                ["race.place_n"]            = "{0}ÈME",
                ["race.field.approach"]     = "Élan",
                ["race.field.hop"]          = "SAUTILLEMENT",
                ["race.field.step"]         = "PAS",
                ["race.field.jump"]         = "SAUT",
                ["race.field.landing"]      = "RÉCEPTION",
                ["race.field.foul"]         = "FAUTE",
                ["race.field.valid"]        = "VALIDE",
                ["race.field.attempt"]      = "Essai {0} sur {1}",
                ["race.field.season_best"]  = "MEILLEURE PERF SAISON",
                ["race.field.no_mark"]      = "NM",
                ["event.lj"]                = "Saut en longueur",
                ["event.tj"]                = "Triple saut",
                ["event.100m"]              = "100 m",
                ["event.200m"]              = "200 m",
                ["event.400m"]              = "400 m",
                ["ui.back"]                 = "RETOUR",
                ["ui.continue"]             = "CONTINUER",
                ["ui.loading"]              = "Chargement…",
                ["ui.settings"]             = "Paramètres",
                ["settings.language"]       = "Langue",
                ["career.fans"]             = "{0} fans",
                ["career.fans_singular"]    = "{0} fan",
                ["race.field.distance"]     = "{0} m",
                ["race.reaction_time"]      = "Réaction : {0}s",
            };

            var es = new Dictionary<string, string>
            {
                ["race.false_start"]        = "SALIDA FALSA",
                ["race.disqualified"]       = "DESCALIFICADO",
                ["race.on_your_marks"]      = "EN SUS MARCAS",
                ["race.set"]                = "LISTOS",
                ["race.go"]                 = "¡YA!",
                ["race.finish"]             = "META",
                ["race.personal_best"]      = "MARCA PERSONAL",
                ["race.world_record"]       = "RÉCORD MUNDIAL",
                ["race.lane"]               = "CALLE {0}",
                ["race.place_1"]            = "1.°",
                ["race.place_2"]            = "2.°",
                ["race.place_3"]            = "3.°",
                ["race.place_n"]            = "{0}.°",
                ["race.field.approach"]     = "Carrera",
                ["race.field.hop"]          = "SALTO",
                ["race.field.step"]         = "PASO",
                ["race.field.jump"]         = "VUELO",
                ["race.field.landing"]      = "ATERRIZAJE",
                ["race.field.foul"]         = "PISADA",
                ["race.field.valid"]        = "VÁLIDO",
                ["race.field.attempt"]      = "Intento {0} de {1}",
                ["race.field.season_best"]  = "MEJOR DE TEMPORADA",
                ["race.field.no_mark"]      = "NM",
                ["event.lj"]                = "Salto de longitud",
                ["event.tj"]                = "Triple salto",
                ["event.100m"]              = "100 m",
                ["event.200m"]              = "200 m",
                ["event.400m"]              = "400 m",
                ["ui.back"]                 = "VOLVER",
                ["ui.continue"]             = "CONTINUAR",
                ["ui.loading"]              = "Cargando…",
                ["ui.settings"]             = "Ajustes",
                ["settings.language"]       = "Idioma",
                ["career.fans"]             = "{0} fans",
                ["career.fans_singular"]    = "{0} fan",
                ["race.field.distance"]     = "{0} m",
                ["race.reaction_time"]      = "Reacción: {0}s",
            };

            var pt = new Dictionary<string, string>
            {
                ["race.false_start"]        = "FALSA SAÍDA",
                ["race.disqualified"]       = "DESCLASSIFICADO",
                ["race.on_your_marks"]      = "NOS SEUS LUGARES",
                ["race.set"]                = "PRONTOS",
                ["race.go"]                 = "JÁ!",
                ["race.finish"]             = "CHEGADA",
                ["race.personal_best"]      = "RECORDE PESSOAL",
                ["race.world_record"]       = "RECORDE MUNDIAL",
                ["race.lane"]               = "RAIA {0}",
                ["race.field.approach"]     = "Corrida",
                ["race.field.foul"]         = "FALTA",
                ["race.field.valid"]        = "VÁLIDO",
                ["race.field.attempt"]      = "Tentativa {0} de {1}",
                ["race.field.season_best"]  = "MELHOR DA TEMPORADA",
                ["race.field.no_mark"]      = "NM",
                ["event.lj"]                = "Salto em comprimento",
                ["event.tj"]                = "Triplo salto",
                ["ui.back"]                 = "VOLTAR",
                ["ui.continue"]             = "CONTINUAR",
                ["ui.loading"]              = "Carregando…",
                ["settings.language"]       = "Idioma",
                ["career.fans"]             = "{0} fãs",
                ["career.fans_singular"]    = "{0} fã",
                ["race.field.distance"]     = "{0} m",
                ["race.reaction_time"]      = "Reação: {0}s",
            };

            // ── Italian ──────────────────────────────────────────────────────
            var it = new Dictionary<string, string>
            {
                ["race.false_start"]        = "FALSA PARTENZA",
                ["race.disqualified"]       = "SQUALIFICATO",
                ["race.on_your_marks"]      = "AI VOSTRI POSTI",
                ["race.set"]                = "PRONTI",
                ["race.go"]                 = "VIA!",
                ["race.finish"]             = "ARRIVO",
                ["race.personal_best"]      = "PRIMATO PERSONALE",
                ["race.world_record"]       = "RECORD DEL MONDO",
                ["race.lane"]               = "CORSIA {0}",
                ["race.place_1"]            = "1°",
                ["race.place_2"]            = "2°",
                ["race.place_3"]            = "3°",
                ["race.field.approach"]     = "Rincorsa",
                ["race.field.foul"]         = "NULLO",
                ["race.field.valid"]        = "VALIDO",
                ["race.field.hop"]          = "BALZO",
                ["race.field.step"]         = "PASSO",
                ["race.field.jump"]         = "SALTO",
                ["race.field.landing"]      = "ATTERRAGGIO",
                ["race.field.attempt"]      = "Tentativo {0} di {1}",
                ["race.field.season_best"]  = "MIGLIOR STAGIONALE",
                ["race.field.no_mark"]      = "NM",
                ["event.lj"]                = "Salto in lungo",
                ["event.tj"]                = "Salto triplo",
                ["ui.back"]                 = "INDIETRO",
                ["ui.continue"]             = "CONTINUA",
                ["ui.loading"]              = "Caricamento…",
                ["ui.confirm"]              = "CONFERMA",
                ["ui.cancel"]               = "ANNULLA",
                ["settings.language"]       = "Lingua",
                ["settings.sound"]          = "Audio",
                ["settings.quality"]        = "Qualità",
                ["career.season"]           = "Stagione {0}",
                ["career.week"]             = "Settimana {0}",
                ["career.rank_national"]    = "#{0} Nazionale",
                ["career.rank_world"]       = "#{0} Mondiale",
                ["career.energy"]           = "Energia",
                ["career.morale"]           = "Morale",
                ["career.fans"]             = "{0} tifosi",
                ["career.fans_singular"]    = "{0} tifoso",
                ["career.coins"]            = "Monete",
                ["race.field.distance"]     = "{0}m",
                ["race.reaction_time"]      = "Reazione: {0}s",
            };

            // ── Russian ───────────────────────────────────────────────────────
            var ru = new Dictionary<string, string>
            {
                ["race.false_start"]        = "ФАЛЬСТАРТ",
                ["race.disqualified"]       = "ДИСКВАЛИФИЦИРОВАН",
                ["race.on_your_marks"]      = "НА СТАРТ",
                ["race.set"]                = "ВНИМАНИЕ",
                ["race.go"]                 = "МАРШ!",
                ["race.finish"]             = "ФИНИШ",
                ["race.personal_best"]      = "ЛИЧНЫЙ РЕКОРД",
                ["race.world_record"]       = "МИРОВОЙ РЕКОРД",
                ["race.lane"]               = "ДОРОЖКА {0}",
                ["race.place_1"]            = "1-е",
                ["race.place_2"]            = "2-е",
                ["race.place_3"]            = "3-е",
                ["race.field.approach"]     = "Разбег",
                ["race.field.foul"]         = "ЗАСТУП",
                ["race.field.valid"]        = "ЗАЧЁТ",
                ["race.field.hop"]          = "ПРЫЖОК",
                ["race.field.step"]         = "ШАГ",
                ["race.field.jump"]         = "СКАЧОК",
                ["race.field.landing"]      = "ПРИЗЕМЛЕНИЕ",
                ["race.field.attempt"]      = "Попытка {0} из {1}",
                ["race.field.season_best"]  = "ЛУЧШИЙ В СЕЗОНЕ",
                ["race.field.no_mark"]      = "НЗ",
                ["event.lj"]                = "Прыжок в длину",
                ["event.tj"]                = "Тройной прыжок",
                ["ui.back"]                 = "НАЗАД",
                ["ui.continue"]             = "ПРОДОЛЖИТЬ",
                ["ui.loading"]              = "Загрузка…",
                ["ui.confirm"]              = "ПОДТВЕРДИТЬ",
                ["ui.cancel"]               = "ОТМЕНА",
                ["settings.language"]       = "Язык",
                ["settings.sound"]          = "Звук",
                ["settings.quality"]        = "Качество",
                ["career.season"]           = "Сезон {0}",
                ["career.week"]             = "Неделя {0}",
                ["career.rank_national"]    = "#{0} Национальный",
                ["career.rank_world"]       = "#{0} Мировой",
                ["career.energy"]           = "Энергия",
                ["career.morale"]           = "Боевой дух",
                ["career.fans"]             = "{0} болельщиков",
                ["career.fans_singular"]    = "{0} болельщик",
                ["career.coins"]            = "Монеты",
                ["race.field.distance"]     = "{0} м",
                ["race.reaction_time"]      = "Реакция: {0}с",
            };

            _tables["en"] = en;
            _tables["cs"] = cs;
            _tables["de"] = de;
            _tables["fr"] = fr;
            _tables["es"] = es;
            _tables["pt"] = pt;
            _tables["it"] = it;
            _tables["ru"] = ru;
        }

        // Allow runtime injection of additional string tables (from StreamingAssets JSON)
        public static void InjectTable(string lang, Dictionary<string, string> table)
        {
            if (!_tables.ContainsKey(lang)) _tables[lang] = new Dictionary<string, string>();
            foreach (var kv in table) _tables[lang][kv.Key] = kv.Value;
        }
    }
}
