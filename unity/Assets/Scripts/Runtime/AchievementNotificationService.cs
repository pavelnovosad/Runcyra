using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using TMPro;
using UnityEngine.UI;

namespace RunCyra.Career
{
    /// <summary>
    /// Achievement unlock notification system.
    ///
    /// Displays a toast notification when an achievement is unlocked.
    /// Queues notifications so multiple unlocks in quick succession
    /// are shown sequentially, not simultaneously.
    ///
    /// Also forwards unlocks to FlutterBridgeController so the
    /// Flutter layer can show native push notification / badges.
    ///
    /// Achievement categories:
    ///   Race     – PB, WR, podium finishes, clean reactions
    ///   Career   – prestige milestones, fan counts, sponsor tiers
    ///   Training – consistency streaks, max stats
    ///   Rivalry  – beat a specific rival
    ///   Social   – share result, first race, etc.
    /// </summary>
    public class AchievementNotificationService : MonoBehaviour
    {
        public static AchievementNotificationService Instance { get; private set; }

        [Header("UI References")]
        public Canvas          notificationCanvas;
        public RectTransform   toastRoot;    // auto-created if null
        public TMP_Text        titleText;
        public TMP_Text        descText;
        public Image           iconImage;
        public Image           rarityBorder;

        [Header("Animation")]
        public float  slideInDuration  = 0.4f;
        public float  holdDuration     = 3.0f;
        public float  slideOutDuration = 0.35f;
        public float  slideDistance    = 300f;   // pixels

        [Header("Colours by Rarity")]
        public Color  commonColor       = new Color(0.60f, 0.62f, 0.65f);
        public Color  rareColor         = new Color(0.10f, 0.55f, 1.00f);
        public Color  epicColor         = new Color(0.65f, 0.20f, 1.00f);
        public Color  legendaryColor    = new Color(1.00f, 0.84f, 0.00f);

        // ── Predefined achievements ───────────────────────────────────────────────
        public static class AchievementId
        {
            // Race — track
            public const string FirstPodium         = "race.first_podium";
            public const string FirstWin            = "race.first_win";
            public const string FirstPB             = "race.first_pb";
            public const string PerfectReaction     = "race.perfect_reaction";   // <0.135s
            public const string WorldRecord         = "race.world_record";
            public const string SubTen              = "race.sub_10";             // 100m men (<10.0s)
            public const string SubFortyFour        = "race.sub_44";             // 400m men (<44.0s)
            public const string SubTenFifty         = "race.sub_1050";           // 100m women (<10.50s — WR territory)
            public const string SubFortySevenSixty  = "race.sub_4760";           // 400m women (<47.60s — WR territory)
            // Middle distance milestones
            public const string Sub110Secs          = "race.sub_110";            // 800m men (<1:50)
            public const string Sub118Secs          = "race.sub_118";            // 800m women (<1:58 — WR territory)
            public const string Sub220Secs          = "race.sub_220";            // 1500m men (<3:40)
            public const string Sub240Secs          = "race.sub_240";            // 1500m women (<4:00)
            public const string CleanRelay          = "race.clean_relay";
            // Race — field event milestones (Long Jump / Triple Jump)
            public const string LjSixMetres         = "race.lj_6m";             // LJ 6.00m+
            public const string LjSevenMetres       = "race.lj_7m";             // LJ 7.00m+
            public const string LjEightMetres       = "race.lj_8m";             // LJ 8.00m+ (men WR territory)
            public const string LjSevenFifty        = "race.lj_7m50";           // LJ 7.50m+ (women WR territory)
            public const string TjTwelveMetres      = "race.tj_12m";            // TJ 12.00m+
            public const string TjFifteenMetres     = "race.tj_15m";            // TJ 15.00m+
            public const string TjEighteenMetres    = "race.tj_18m";            // TJ 18.00m+  (men WR territory)
            public const string TjFifteenSixty      = "race.tj_15m60";          // TJ 15.60m+ (women WR territory)
            public const string FieldFoulFree       = "race.field_foul_free";   // first no-foul field event session
            public const string FieldWorldRecord    = "race.field_world_record";// break a field WR
            // Career
            public const string FirstSponsor        = "career.first_sponsor";
            public const string Prestige10          = "career.prestige_10";
            public const string Prestige50          = "career.prestige_50";
            public const string Prestige100         = "career.prestige_100";
            public const string Fans1k              = "career.fans_1000";
            public const string Fans10k             = "career.fans_10000";
            public const string DiamondLeagueDebut  = "career.diamond_debut";
            // Training
            public const string Streak7             = "training.streak_7";
            public const string Streak30            = "training.streak_30";
            public const string MaxSpeed            = "training.max_speed";
            // Rival
            public const string FirstRivalWin       = "rival.first_win";
        }

        // ── Private ───────────────────────────────────────────────────────────────
        private struct Notification
        {
            public string title;
            public string description;
            public string rarity;     // "common","rare","epic","legendary"
        }

        private readonly Queue<Notification>    _queue    = new();
        private          bool                   _showing;

        // Static so achievements persist across scene reloads within the same app session.
        // For cross-session persistence, call LoadUnlockedIds() after the save state is loaded.
        private static readonly HashSet<string> _unlocked = new();

        /// <summary>
        /// Pre-populate unlocked set from persisted data (e.g. inventory entries).
        /// Call once during save-state load so achievements don't re-toast after restart.
        /// </summary>
        public static void LoadUnlockedIds(System.Collections.Generic.IEnumerable<string> ids)
        {
            foreach (var id in ids) _unlocked.Add(id);
        }

        /// <returns>Snapshot of all achievement IDs unlocked this session (for persistence).</returns>
        public static System.Collections.Generic.IReadOnlyCollection<string> GetUnlockedIds()
            => _unlocked;

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;

            if (toastRoot == null) BuildDefaultToast();
        }

        // ── Public API ────────────────────────────────────────────────────────────

        /// <summary>
        /// Raised when an achievement is freshly unlocked with its ID.
        /// CareerController subscribes and persists the ID to WorldGameState.inventory
        /// so the unlock survives app restarts.
        /// </summary>
        public static event System.Action<string> OnAchievementUnlocked;

        /// <summary>Attempt to unlock an achievement. Ignored if already unlocked.</summary>
        public void TryUnlock(string achievementId, string title, string description,
                              string rarity = "common")
        {
            if (_unlocked.Contains(achievementId)) return;
            _unlocked.Add(achievementId);

            _queue.Enqueue(new Notification { title = title, description = description, rarity = rarity });

            // Notify persistence layer (CareerController persists to inventory)
            OnAchievementUnlocked?.Invoke(achievementId);

            // Forward to Flutter — use SendToFlutter so the payload has the flat schema
            // that BridgeRouter and CareerHubScreen expect: {type, id, title, body, rarity}
            var dict = new System.Collections.Generic.Dictionary<string, object>
            {
                ["type"]          = "achievement",
                ["id"]            = achievementId,
                ["title"]         = title,
                ["body"]          = description,
                ["rarity"]        = rarity,
            };
            RunCyra.Bridge.FlutterBridgeController.SendToFlutter(
                "achievement", RunCyra.Core.MiniJSONHelper.Serialize(dict));

            if (!_showing) StartCoroutine(ShowNextCoroutine());
        }

        // Convenience overloads for common achievements
        public void UnlockFirstPB(string discipline, float time)
        {
            string pbLabel  = CareerStatsService.FormatPB(discipline, time);
            TryUnlock(AchievementId.FirstPB, "Personal Best!", $"New {discipline} PB: {pbLabel}", "rare");
        }

        public void UnlockWorldRecord(string discipline, float time)
        {
            string wrLabel  = CareerStatsService.FormatPB(discipline, time);
            TryUnlock(AchievementId.WorldRecord, "WORLD RECORD", $"{discipline}: {wrLabel} — new world record!", "legendary");
        }

        public void UnlockFirstWin()
            => TryUnlock(AchievementId.FirstWin,
                "First Victory!",
                "You crossed the line first. The crowd goes wild.", "rare");

        /// <summary>
        /// Unlocks a Long Jump distance milestone achievement if not already held.
        /// <paramref name="distance"/> is the jump distance in metres.
        /// <paramref name="isFemale"/> switches thresholds to women's standards:
        ///   7.50m+ (near women's WR 7.52m) replaces the unreachable 8.00m men's milestone.
        /// </summary>
        public void CheckLongJumpMilestone(float distance, bool isFemale = false)
        {
            if (isFemale)
            {
                if (distance >= 7.50f) TryUnlock(AchievementId.LjSevenFifty,  "7.50 Metres!", "Jump 7.50m or beyond — world-record territory for women!",     "legendary");
                if (distance >= 7.00f) TryUnlock(AchievementId.LjSevenMetres, "7 Metres!",    "Jump 7.00m or beyond in the Long Jump.",                        "epic");
                if (distance >= 6.00f) TryUnlock(AchievementId.LjSixMetres,   "6 Metres!",    "Jump 6.00m or beyond in the Long Jump.",                        "rare");
            }
            else
            {
                if (distance >= 8.00f) TryUnlock(AchievementId.LjEightMetres,  "8 Metres!",   "Jump 8.00m or beyond in the Long Jump — world-record territory!", "legendary");
                if (distance >= 7.00f) TryUnlock(AchievementId.LjSevenMetres,  "7 Metres!",   "Jump 7.00m or beyond in the Long Jump.",                          "epic");
                if (distance >= 6.00f) TryUnlock(AchievementId.LjSixMetres,    "6 Metres!",   "Jump 6.00m or beyond in the Long Jump.",                          "rare");
            }
        }

        /// <summary>
        /// Unlocks a Triple Jump distance milestone achievement if not already held.
        /// <paramref name="distance"/> is the jump distance in metres.
        /// <paramref name="isFemale"/> switches thresholds to women's standards:
        ///   15.60m+ (near women's WR 15.67m) replaces the unreachable 18.00m men's milestone.
        /// </summary>
        public void CheckTripleJumpMilestone(float distance, bool isFemale = false)
        {
            if (isFemale)
            {
                if (distance >= 15.60f) TryUnlock(AchievementId.TjFifteenSixty,  "15.60 Metres!", "Jump 15.60m or beyond — world-record territory for women!",  "legendary");
                if (distance >= 15.00f) TryUnlock(AchievementId.TjFifteenMetres, "15 Metres!",    "Jump 15.00m or beyond in the Triple Jump.",                   "epic");
                if (distance >= 12.00f) TryUnlock(AchievementId.TjTwelveMetres,  "12 Metres!",    "Jump 12.00m or beyond in the Triple Jump.",                   "rare");
            }
            else
            {
                if (distance >= 18.00f) TryUnlock(AchievementId.TjEighteenMetres, "18 Metres!",  "Jump 18.00m or beyond — world-record territory in the Triple Jump!", "legendary");
                if (distance >= 15.00f) TryUnlock(AchievementId.TjFifteenMetres,  "15 Metres!",  "Jump 15.00m or beyond in the Triple Jump.",                          "epic");
                if (distance >= 12.00f) TryUnlock(AchievementId.TjTwelveMetres,   "12 Metres!",  "Jump 12.00m or beyond in the Triple Jump.",                          "rare");
            }
        }

        /// <summary>
        /// Unlocks the foul-free session achievement for field events.
        /// Call after a complete field event session with zero foul attempts.
        /// </summary>
        public void CheckFieldFoulFree()
            => TryUnlock(AchievementId.FieldFoulFree, "Clean Landing Zone",
                "Complete a field event session without a single foul.", "rare");

        public void UnlockFanMilestone(int fans)
        {
            string id   = fans >= 10_000 ? AchievementId.Fans10k : AchievementId.Fans1k;
            string rar  = fans >= 10_000 ? "epic" : "rare";
            TryUnlock(id, $"{fans:N0} Fans!", $"Your fanbase has grown to {fans:N0} supporters.", rar);
        }

        public void UnlockPrestige(int prestige)
        {
            string id  = prestige >= 100 ? AchievementId.Prestige100
                       : prestige >= 50  ? AchievementId.Prestige50
                       : AchievementId.Prestige10;
            string rar = prestige >= 100 ? "legendary" : prestige >= 50 ? "epic" : "rare";
            TryUnlock(id, $"Prestige {prestige}!", $"You've reached prestige level {prestige}.", rar);
        }

        // ── Coroutine ─────────────────────────────────────────────────────────────
        private IEnumerator ShowNextCoroutine()
        {
            while (_queue.Count > 0)
            {
                _showing = true;
                var n    = _queue.Dequeue();
                PopulateToast(n);

                // Slide in
                yield return StartCoroutine(SlideToast(slideDistance, 0f, slideInDuration));

                // Hold
                yield return new WaitForSeconds(holdDuration);

                // Slide out
                yield return StartCoroutine(SlideToast(0f, -slideDistance, slideOutDuration));

                yield return new WaitForSeconds(0.15f);
            }
            _showing = false;
        }

        private IEnumerator SlideToast(float fromY, float toY, float duration)
        {
            if (toastRoot == null) yield break;
            float t = 0f;
            while (t < duration)
            {
                t += Time.unscaledDeltaTime;
                float a = Mathf.SmoothStep(0f, 1f, t / duration);
                var ap = toastRoot.anchoredPosition;
                ap.y   = Mathf.Lerp(fromY, toY, a);
                toastRoot.anchoredPosition = ap;
                yield return null;
            }
        }

        // ── Display ───────────────────────────────────────────────────────────────
        private void PopulateToast(Notification n)
        {
            if (titleText)  titleText.text  = n.title.ToUpper();
            if (descText)   descText.text   = n.description;
            if (rarityBorder)
                rarityBorder.color = n.rarity switch
                {
                    "rare"      => rareColor,
                    "epic"      => epicColor,
                    "legendary" => legendaryColor,
                    _           => commonColor,
                };
        }

        // ── Default toast builder ─────────────────────────────────────────────────
        private void BuildDefaultToast()
        {
            if (notificationCanvas == null)
            {
                var cgo = new GameObject("NotificationCanvas");
                cgo.transform.SetParent(transform, false);
                notificationCanvas = cgo.AddComponent<Canvas>();
                notificationCanvas.renderMode = RenderMode.ScreenSpaceOverlay;
                notificationCanvas.sortingOrder = 100;
                cgo.AddComponent<CanvasScaler>().uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
                cgo.AddComponent<GraphicRaycaster>();
            }

            var toastGO  = new GameObject("Toast");
            toastGO.transform.SetParent(notificationCanvas.transform, false);
            toastRoot    = toastGO.AddComponent<RectTransform>();
            toastRoot.anchorMin = toastRoot.anchorMax = new Vector2(0.5f, 1f);
            toastRoot.pivot     = new Vector2(0.5f, 1f);
            toastRoot.sizeDelta = new Vector2(500f, 80f);
            toastRoot.anchoredPosition = new Vector2(0, -slideDistance);

            // Background
            var bg = toastGO.AddComponent<Image>();
            bg.color = RunCyraDesignSystem.BackgroundDeep;

            // Rarity border (left edge)
            var borderGO = new GameObject("RarityBorder");
            borderGO.transform.SetParent(toastRoot, false);
            rarityBorder = borderGO.AddComponent<Image>();
            var borderRT = borderGO.GetComponent<RectTransform>();
            borderRT.anchorMin = Vector2.zero;
            borderRT.anchorMax = new Vector2(0.02f, 1f);
            borderRT.offsetMin = borderRT.offsetMax = Vector2.zero;

            // Title text
            var titleGO  = new GameObject("Title");
            titleGO.transform.SetParent(toastRoot, false);
            titleText    = titleGO.AddComponent<TextMeshProUGUI>();
            titleText.fontSize = 20f;
            titleText.color    = Color.white;
            titleText.fontStyle= FontStyles.Bold;
            var titleRT  = titleGO.GetComponent<RectTransform>();
            titleRT.anchorMin = new Vector2(0.05f, 0.5f);
            titleRT.anchorMax = new Vector2(0.95f, 1f);
            titleRT.offsetMin = titleRT.offsetMax = Vector2.zero;

            // Desc text
            var descGO   = new GameObject("Desc");
            descGO.transform.SetParent(toastRoot, false);
            descText     = descGO.AddComponent<TextMeshProUGUI>();
            descText.fontSize = 14f;
            descText.color    = new Color(0.8f, 0.8f, 0.85f);
            var descRT   = descGO.GetComponent<RectTransform>();
            descRT.anchorMin = new Vector2(0.05f, 0f);
            descRT.anchorMax = new Vector2(0.95f, 0.5f);
            descRT.offsetMin = descRT.offsetMax = Vector2.zero;
        }
    }
}
