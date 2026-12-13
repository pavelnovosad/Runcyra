using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Core
{
    /// <summary>
    /// Unity-side push notification scheduling.
    ///
    /// Sends notification requests to Flutter via FlutterBridgeController.
    /// Flutter side uses flutter_local_notifications to schedule them.
    ///
    /// Notification types:
    ///   daily_challenge     — daily challenge refresh reminder (midnight UTC)
    ///   meet_reminder       — upcoming meet in the season calendar
    ///   energy_restored     — energy has recovered to 80+ (offline check)
    ///   fan_milestone       — approaching a fan milestone
    ///   offline_progress    — summary of offline progression gains
    ///   injury_healed       — injury has fully recovered
    ///   sponsor_renewal     — sponsor contract expiring in 1 week
    ///   weekly_challenge    — new weekly challenge available (Monday)
    ///
    /// All scheduling is done by sending a JSON payload to Flutter.
    /// Flutter native handles the actual OS notification registration.
    /// </summary>
    public static class PushNotificationService
    {
        // ── Notification IDs (stable — same ID cancels + replaces) ────────────
        public const string DailyChallenge  = "runcyra_daily_challenge";
        public const string MeetReminder    = "runcyra_meet_reminder";
        public const string EnergyRestored  = "runcyra_energy";
        public const string FanMilestone    = "runcyra_fan_milestone";
        public const string OfflineProgress = "runcyra_offline";
        public const string InjuryHealed    = "runcyra_injury_healed";
        public const string SponsorRenewal  = "runcyra_sponsor";
        public const string WeeklyChallenge = "runcyra_weekly_challenge";
        // Field event specific
        public const string FieldPBNearMiss = "runcyra_field_pb_nearmiss";
        public const string FieldSessionOpen= "runcyra_field_session_open";

        // ── Schedule helpers ──────────────────────────────────────────────────
        /// <summary>Schedule daily challenge reminder for midnight UTC.</summary>
        public static void ScheduleDailyChallenge()
        {
            var now = DateTime.UtcNow;
            var nextMidnight = now.Date.AddDays(1);
            var delaySeconds = (int)(nextMidnight - now).TotalSeconds;

            SendSchedule(new NotificationPayload
            {
                id            = DailyChallenge,
                title         = "Daily Challenges Reset",
                body          = "Three new challenges are ready. Complete them for XP and coins.",
                delaySeconds  = delaySeconds,
                repeatsDaily  = true,
            });
        }

        /// <summary>Schedule a meet reminder N days before the meet.</summary>
        public static void ScheduleMeetReminder(string meetName, DateTime meetDate, int daysBeforeReminder = 1)
        {
            var reminderDate = meetDate - TimeSpan.FromDays(daysBeforeReminder);
            if (reminderDate <= DateTime.UtcNow) return;

            int delaySeconds = (int)(reminderDate - DateTime.UtcNow).TotalSeconds;
            SendSchedule(new NotificationPayload
            {
                id           = MeetReminder,
                title        = $"Meet Tomorrow: {meetName}",
                body         = "Rest up and make sure your equipment is ready.",
                delaySeconds = delaySeconds,
            });
        }

        /// <summary>Schedule notification for when energy recovers (roughly 4h).</summary>
        public static void ScheduleEnergyRecovery(int currentEnergy)
        {
            if (currentEnergy >= 80) return;
            int minutesToRestore = (80 - currentEnergy) * 3;  // ~3 min per point
            SendSchedule(new NotificationPayload
            {
                id           = EnergyRestored,
                title        = "You're Ready to Train",
                body         = "Your energy has recovered. Jump back in and push for a PB.",
                delaySeconds = minutesToRestore * 60,
            });
        }

        /// <summary>Schedule a fan milestone approach notification.</summary>
        public static void ScheduleFanMilestone(int currentFans, int nextMilestone)
        {
            if (nextMilestone <= 0) return;
            int fansNeeded = nextMilestone - currentFans;
            if (fansNeeded > 500) return;  // too far, don't schedule yet

            SendSchedule(new NotificationPayload
            {
                id           = FanMilestone,
                title        = $"Almost at {nextMilestone:N0} fans!",
                body         = $"Just {fansNeeded:N0} more fans to unlock your next milestone reward.",
                delaySeconds = 3600,  // remind in 1 hour
            });
        }

        /// <summary>Schedule offline progression summary for when gains accumulate.</summary>
        public static void ScheduleOfflineProgressSummary(double targetHours)
        {
            int delaySeconds = (int)(targetHours * 3600);
            if (delaySeconds < 3600) return;

            SendSchedule(new NotificationPayload
            {
                id           = OfflineProgress,
                title        = "Your training continued while you were away",
                body         = "Tap to see your offline gains — stats improved and fans grew.",
                delaySeconds = delaySeconds,
            });
        }

        /// <summary>Schedule notification when injury recovery is expected.</summary>
        public static void ScheduleInjuryHealed(float weeksRemaining)
        {
            if (weeksRemaining <= 0) return;
            int delaySeconds = (int)(weeksRemaining * 7 * 24 * 3600);
            SendSchedule(new NotificationPayload
            {
                id           = InjuryHealed,
                title        = "You're back! Injury healed.",
                body         = "Your recovery is complete. Time to get back on the track.",
                delaySeconds = delaySeconds,
            });
        }

        /// <summary>Schedule sponsor renewal reminder.</summary>
        public static void ScheduleSponsorRenewal(string sponsorName, DateTime expiryDate)
        {
            var reminder = expiryDate - TimeSpan.FromDays(7);
            if (reminder <= DateTime.UtcNow) return;
            int delaySeconds = (int)(reminder - DateTime.UtcNow).TotalSeconds;

            SendSchedule(new NotificationPayload
            {
                id           = SponsorRenewal,
                title        = $"{sponsorName} contract ending soon",
                body         = "Your sponsor wants to discuss renewal terms. Don't miss out.",
                delaySeconds = delaySeconds,
            });
        }

        /// <summary>Schedule weekly challenge reminder for next Monday UTC midnight.</summary>
        public static void ScheduleWeeklyChallenge()
        {
            var now          = DateTime.UtcNow;
            int daysUntilMon = ((int)DayOfWeek.Monday - (int)now.DayOfWeek + 7) % 7;
            if (daysUntilMon == 0) daysUntilMon = 7; // already Monday → next Monday
            var nextMonday   = now.Date.AddDays(daysUntilMon);
            int delaySeconds = (int)(nextMonday - now).TotalSeconds;

            SendSchedule(new NotificationPayload
            {
                id           = WeeklyChallenge,
                title        = "New Weekly Challenge",
                body         = "A new weekly challenge is ready. Complete it for big XP and coin rewards.",
                delaySeconds = delaySeconds,
                repeatsDaily = false,
            });
        }

        /// <summary>
        /// Schedules a field event near-miss PB notification.
        /// Call after a Long Jump or Triple Jump session where the player came within
        /// <paramref name="gapMetres"/> metres of their personal best without beating it.
        /// Fires 2 hours after the session to encourage a retry.
        /// </summary>
        public static void ScheduleFieldPBNearMiss(string discipline, float sessionBest,
            float personalBest, float gapMetres)
        {
            if (gapMetres > 0.15f) return;   // only trigger when very close
            string gap = $"{gapMetres * 100f:0}cm";
            SendSchedule(new NotificationPayload
            {
                id           = FieldPBNearMiss,
                title        = $"So close in the {discipline}!",
                body         = $"Your session best of {sessionBest:0.00}m was just {gap} short of your PB. Head back to the runway.",
                delaySeconds = 7200,  // 2 hours
            });
        }

        /// <summary>
        /// Schedules a field session re-engagement notification when the player hasn't
        /// competed in a field event for several days.
        /// Call when offline progression detects no field event race in 3+ days.
        /// </summary>
        public static void ScheduleFieldSessionOpen(string discipline, float personalBest)
        {
            string discN = (discipline ?? string.Empty).ToUpperInvariant();
            bool isMiddleDistance = discN == "800M" || discN == "1500M";

            string pbStr;
            if (personalBest > 0f)
            {
                if (isMiddleDistance)
                {
                    // Format as m:ss.xx for 800m/1500m
                    int m = UnityEngine.Mathf.FloorToInt(personalBest / 60f);
                    float s = personalBest - m * 60f;
                    pbStr = $" Your PB is {m}:{s:00.00}.";
                }
                else
                    pbStr = $" Your PB is {personalBest:0.00}m.";
            }
            else
                pbStr = "";

            string title = isMiddleDistance
                ? $"The {discipline} track is calling"
                : $"The {discipline} runway is calling";
            string body  = isMiddleDistance
                ? $"You haven't raced in a few days.{pbStr} Time to run."
                : $"You haven't competed in a few days.{pbStr} Come back and push for a new mark.";

            SendSchedule(new NotificationPayload
            {
                id           = FieldSessionOpen,
                title        = title,
                body         = body,
                delaySeconds = 86400,  // 24 hours
            });
        }

        /// <summary>Cancel a scheduled notification.</summary>
        public static void Cancel(string notificationId)
        {
            var payload = new Dictionary<string, object>
            {
                ["type"]           = "notification_cancel",
                ["notificationId"] = notificationId,
            };
            Bridge.FlutterBridgeController.SendToFlutter("notification_cancel",
                MiniJSON.Serialize(payload));
        }

        /// <summary>Cancel all RunCyra notifications.</summary>
        public static void CancelAll()
        {
            foreach (var id in new[]
            {
                DailyChallenge, MeetReminder, EnergyRestored, FanMilestone,
                OfflineProgress, InjuryHealed, SponsorRenewal, WeeklyChallenge,
                FieldPBNearMiss, FieldSessionOpen,
            })
                Cancel(id);
        }

        // ── Internal send ──────────────────────────────────────────────────────
        private struct NotificationPayload
        {
            public string id;
            public string title;
            public string body;
            public int    delaySeconds;
            public bool   repeatsDaily;
        }

        private static void SendSchedule(NotificationPayload p)
        {
            var dict = new Dictionary<string, object>
            {
                ["type"]         = "notification_schedule",
                ["id"]           = p.id,
                ["title"]        = p.title,
                ["body"]         = p.body,
                ["delaySeconds"] = p.delaySeconds,
                ["repeatsDaily"] = p.repeatsDaily,
            };
            Bridge.FlutterBridgeController.SendToFlutter("notification_schedule",
                MiniJSON.Serialize(dict));
        }
    }

    // ── Minimal JSON serializer (no dependency on Newtonsoft) ─────────────────
    internal static class MiniJSON
    {
        public static string Serialize(Dictionary<string, object> dict)
        {
            var parts = new List<string>();
            foreach (var kv in dict)
            {
                string val = kv.Value switch
                {
                    string s  => $"\"{Escape(s)}\"",
                    bool   b  => b ? "true" : "false",
                    int    i  => i.ToString(),
                    float  f  => f.ToString("R"),
                    double d  => d.ToString("R"),
                    _         => $"\"{kv.Value}\"",
                };
                parts.Add($"\"{Escape(kv.Key)}\":{val}");
            }
            return "{" + string.Join(",", parts) + "}";
        }

        private static string Escape(string s) =>
            s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\n", "\\n");
    }
}
