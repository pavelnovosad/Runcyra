using System;
using System.Collections.Generic;
using System.Globalization;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace RunCyra.Bridge
{
    /// <summary>
    /// Unity ↔ Flutter message bridge.
    ///
    /// Uses flutter_unity_widget protocol:
    ///   Flutter → Unity : unityWidgetController.postMessage(gameObject, method, message)
    ///   Unity → Flutter : UnityMessageManager.Instance.SendMessageToRRT(json)
    ///
    /// All messages are JSON strings. The bridge provides typed helpers
    /// so no other system needs to know JSON format details.
    ///
    /// Message namespaces:
    ///   career.*   – career state changes (meet results, level-up, prestige)
    ///   race.*     – real-time race events (start, split, finish, DQ)
    ///   ui.*       – UI navigation requests (open screen, close overlay)
    ///   audio.*    – audio commands (play, stop, volume)
    ///   analytics.*– telemetry events forwarded from Unity
    ///   system.*   – quality, pause/resume, memory pressure
    /// </summary>
    public class FlutterBridgeController : MonoBehaviour
    {
        public static FlutterBridgeController Instance { get; private set; }

        // ── Event delegates ───────────────────────────────────────────────────────
        // Inbound (Flutter → Unity)
        public static event Action<string>  OnFlutterNavigate;    // screen name
        public static event Action<float>   OnFlutterSetQuality;  // 0/1/2
        public static event Action<bool>    OnFlutterPause;
        public static event Action<string>  OnFlutterEquipItem;   // itemId
        public static event Action<string>  OnFlutterRaceCommand; // "start","cancel"
        public static event Action<string>  OnFlutterRawMessage;  // catch-all

        // Outbound (Unity → Flutter)
        public static event Action<string>  OnSendToFlutter;      // for testing
        
        internal static void TriggerVerifiedRawMessage(string json)
        {
            OnFlutterRawMessage?.Invoke(json);
        }

        public static void TriggerRawMessage(string json)
        {
            if (!FlutterUnityBridge.VerifySignedPayload(json))
            {
                GameLog.Warn("[FlutterBridge] Dropping unverified TriggerRawMessage.");
                return;
            }
            TriggerVerifiedRawMessage(json);
        }

        // ── Internal ──────────────────────────────────────────────────────────────
        private readonly Queue<string> _outboundQueue = new();
        private bool _flutterReady;

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
            DontDestroyOnLoad(gameObject);
        }

        // ── Called by flutter_unity_widget (Unity message handler) ────────────────

        /// <summary>Flutter calls this via postMessage("FlutterBridge", "OnFlutterMessage", jsonPayload).</summary>
        public void OnFlutterMessage(string jsonPayload)
        {
            if (!FlutterUnityBridge.VerifySignedPayload(jsonPayload))
            {
                GameLog.Warn("[FlutterBridge] Dropping unverified inbound message.");
                return;
            }

            try
            {
                var msg = JsonUtility.FromJson<BridgeMessage>(jsonPayload);
                if (string.IsNullOrEmpty(msg.type))
                {
                    GameLog.Warn($"[FlutterBridge] Message without type ignored: {jsonPayload}");
                    return;
                }
                DispatchInbound(msg);
                OnFlutterRawMessage?.Invoke(jsonPayload);
            }
            catch (Exception e)
            {
                GameLog.Warn($"[FlutterBridge] Invalid message: {jsonPayload}\n{e.Message}");
            }
        }

        /// <summary>Called by Flutter to signal the widget is ready to receive messages.</summary>
        public void OnFlutterReady(string _)
        {
            _flutterReady = true;
            GameLog.Log("[FlutterBridge] Flutter widget ready.");
            // Flush queued messages
            while (_outboundQueue.Count > 0)
                SendRaw(_outboundQueue.Dequeue());
        }

        // ── Outbound typed helpers (Unity → Flutter) ──────────────────────────────

        public static void SendRaceStart(string eventName, string[] lanes)
        {
            Send("race.start", new RaceStartData { eventName = eventName, lanes = lanes });
        }

        public static void SendRaceSplit(int lane, float time, string label)
        {
            Send("race.split", new RaceSplitData { lane = lane, time = time, label = label });
        }

        public static void SendRaceFinish(RaceFinishData data)
        {
            Send("race.finish", data);
        }

        public static void SendFalseStart(int lane)
        {
            Send("race.falseStart", new SingleIntData { value = lane });
        }

        public static void SendMeetResult(string meetId, int place, float time, bool isPB, bool isWR)
        {
            Send("career.meetResult", new MeetResultData
                { meetId = meetId, place = place, time = time, isPB = isPB, isWR = isWR });
        }

        public static void SendPrestigeChanged(int newPrestige, int delta)
        {
            Send("career.prestige", new DeltaIntData { newValue = newPrestige, delta = delta });
        }

        public static void SendFanCountChanged(int newCount, int delta)
        {
            Send("career.fans", new DeltaIntData { newValue = newCount, delta = delta });
        }

        public static void SendAchievementUnlocked(string achievementId, string name)
        {
            Send("career.achievement", new AchievementData { achievementId = achievementId, name = name });
        }

        public static void SendPersonalBest(string discipline, float time, float improvement)
        {
            Send("career.pb", new PBData { discipline = discipline, time = time, improvement = improvement });
        }

        public static void SendNavigationRequest(string screen)
        {
            Send("ui.navigate", new StringData { value = screen });
        }

        public static void SendAnalyticsEvent(string eventName, string parametersJson)
        {
            Send("analytics.event", new AnalyticsData { eventName = eventName, parametersJson = parametersJson });
        }

        public static void SendHaptic(string style = "medium")
        {
            Send("haptic.trigger", new StringData { value = style });
        }

        public static int ParseQualityPayload(string payload)
        {
            if (string.IsNullOrEmpty(payload)) return 1; // default to balanced
            var trimmed = payload.Trim().ToLowerInvariant();

            // Direct preset string mapping (from Flutter GraphicsQualityPreset enum)
            if (trimmed.Contains("batterysaver") || trimmed.Contains("battery_saver") || trimmed.Contains("battery"))
                return 0;
            if (trimmed.Contains("balanced") || trimmed.Contains("medium"))
                return 1;
            if (trimmed.Contains("ultra") || trimmed.Contains("high"))
                return 2;

            // JSON payload support e.g. {"preset":"batterySaver"} or {"payload":"0"} or {"qualityIndex":1}
            if (trimmed.StartsWith("{") && trimmed.EndsWith("}"))
            {
                if (trimmed.Contains("batterysaver") || trimmed.Contains("battery")) return 0;
                if (trimmed.Contains("balanced")) return 1;
                if (trimmed.Contains("ultra")) return 2;
                var match = System.Text.RegularExpressions.Regex.Match(trimmed, @"\b(?:qualityIndex|payload|preset|level)\s*[:=]\s*""?(\d+)""?", System.Text.RegularExpressions.RegexOptions.IgnoreCase);
                if (match.Success && int.TryParse(match.Groups[1].Value, out int jsonVal))
                    return Mathf.Clamp(jsonVal, 0, 2);
            }

            // Numeric parse fallback (0, 1, 2)
            if (float.TryParse(payload, NumberStyles.Float, CultureInfo.InvariantCulture, out float num))
            {
                return Mathf.Clamp((int)num, 0, 2);
            }

            return 1;
        }

        public static void ApplyQualitySettings(int level)
        {
            level = Mathf.Clamp(level, 0, 2);
            int targetQualityIndex = 1;
            float targetShadowDist = 40f;
            int targetFps = 60;
            float targetLodBias = 1.0f;

            switch (level)
            {
                case 0: // Battery Saver (30 FPS)
                    // Level 0 or 1 maps to "Very Low" or "Low" (Campus_Mobile URP)
                    targetQualityIndex = 0;
                    targetFps = 30;
                    targetShadowDist = 25f;
                    targetLodBias = 0.6f;
                    break;
                case 1: // Balanced (60 FPS)
                    // Level 2 or 3 maps to "Medium" or "High" (Campus_Balanced URP)
                    targetQualityIndex = Mathf.Clamp(2, 0, QualitySettings.names.Length - 1);
                    targetFps = 60;
                    targetShadowDist = 55f;
                    targetLodBias = 1.0f;
                    break;
                case 2: // Ultra (120 FPS)
                    // Highest quality level ("Ultra" / Campus_High URP)
                    targetQualityIndex = QualitySettings.names.Length - 1;
                    targetFps = 120;
                    targetShadowDist = 110f;
                    targetLodBias = 1.5f;
                    break;
            }

            // Apply the baseline mobile budget first; the bridge's explicit values below take precedence.
            UnityPerformanceBootstrap.ApplyPreset(level);

            if (targetQualityIndex < QualitySettings.names.Length)
            {
                QualitySettings.SetQualityLevel(targetQualityIndex, true);
            }

            Application.targetFrameRate = targetFps;
            QualitySettings.shadowDistance = targetShadowDist;
            QualitySettings.lodBias = targetLodBias;
            QualitySettings.vSyncCount = 0;

            // Synchronize directly with active URP pipeline asset so shadow distance and LOD take effect immediately
            if ((QualitySettings.renderPipeline ?? GraphicsSettings.defaultRenderPipeline) is UniversalRenderPipelineAsset urp)
            {
                urp.shadowDistance = targetShadowDist;
            }

            GameLog.Log($"[FlutterBridge] Applied mobile graphics quality: level={level} ({QualitySettings.names[QualitySettings.GetQualityLevel()]}), targetFps={Application.targetFrameRate}, shadowDist={targetShadowDist}, lodBias={targetLodBias}");
        }

        public static void SendMemoryWarning(int memoryMB)
        {
            Send("system.memory", new SingleIntData { value = memoryMB });
        }

        /// <summary>
        /// Send a pre-serialised JSON body directly to Flutter.
        /// Used by career services that build their own JSON via MiniJSONHelper.
        /// The <paramref name="messageType"/> argument is informational only —
        /// the type field must already be embedded inside <paramref name="jsonBody"/>.
        /// </summary>
        public static void SendToFlutter(string messageType, string jsonBody)
        {
            _ = messageType; // embedded in jsonBody
            if (Instance == null) return;
            if (Instance._flutterReady)
                Instance.SendRaw(jsonBody);
            else
                Instance._outboundQueue.Enqueue(jsonBody);
            OnSendToFlutter?.Invoke(jsonBody);
        }

        // ── Inbound dispatch ──────────────────────────────────────────────────────
        private void DispatchInbound(BridgeMessage msg)
        {
            switch (msg.type)
            {
                case "ui.navigate":
                    OnFlutterNavigate?.Invoke(msg.payload);
                    break;
                case "system.quality":
                    int presetIndex = ParseQualityPayload(msg.payload);
                    ApplyQualitySettings(presetIndex);
                    OnFlutterSetQuality?.Invoke(presetIndex);
                    break;
                case "system.pause":
                    OnFlutterPause?.Invoke(msg.payload == "true");
                    break;
                case "career.equip":
                    OnFlutterEquipItem?.Invoke(msg.payload);
                    break;
                case "race.command":
                    OnFlutterRaceCommand?.Invoke(msg.payload);
                    break;
                case "race.skill":
                    var apa = UnityEngine.Object.FindAnyObjectByType<RunCyra.Athlete.AthleteProceduralAnimation>();
                    if (apa != null)
                    {
                        apa.ActivateSkill(msg.payload);
                    }
                    break;
                case "system.weather":
                    var wr = UnityEngine.Object.FindAnyObjectByType<WeatherRenderer>();
                    if (wr != null)
                        wr.ApplyWeatherJson(msg.payload);
                    break;
                default:
                    GameLog.Log($"[FlutterBridge] Unhandled inbound type: {msg.type}");
                    break;
            }
        }

        // ── Core send ─────────────────────────────────────────────────────────────
        private static void Send(string type, object data)
        {
            // JsonUtility.ToJson requires a [Serializable] class/struct — anonymous types
            // always produce "{}".  We therefore accept only explicit typed objects here.
            // Callers using anonymous new { … } should switch to a proper serialisable class.
            string dataJson = (data != null) ? JsonUtility.ToJson(data) : "{}";
            string json = $"{{\"type\":\"{type}\",\"data\":{dataJson}}}";

            if (Instance == null) return;

            if (Instance._flutterReady)
                Instance.SendRaw(json);
            else
                Instance._outboundQueue.Enqueue(json);

            OnSendToFlutter?.Invoke(json);
        }

        private void SendRaw(string json)
        {
            // flutter_unity_widget_2: NativeAPI.SendMessageToFlutter routes to
            //   iOS  → OnUnityMessage() DllImport("__Internal")
            //   Android → UnityPlayerUtils.onUnityMessage() via JNI
            // This is the ONLY correct method — no reflection, no ExternalCall.
#if (UNITY_IOS || UNITY_ANDROID) && !UNITY_EDITOR
            try
            {
                FlutterUnityIntegration.NativeAPI.SendMessageToFlutter(json);
            }
            catch (Exception e)
            {
                GameLog.Warn($"[FlutterBridge] SendRaw failed: {e.Message}");
            }
#else
            GameLog.Log($"[FlutterBridge] → Flutter (editor): {json}");
#endif
        }

        // ── Data structures ───────────────────────────────────────────────────────
#pragma warning disable 0649
        [Serializable]
        private struct BridgeMessage
        {
            public string type;
            public string payload;
        }
#pragma warning restore 0649

        [Serializable] public class RaceFinishData
        {
            public int    place;
            /// <summary>
            /// Track events: finish time in seconds. Field events (LJ/TJ): distance in metres.
            /// Check isFieldEvent to interpret correctly.
            /// </summary>
            public float  finishTime;
            public string discipline;
            public float  windSpeed;
            public bool   isPB;
            public bool   isWR;
            public float  reactionTime;
            public int    rankingPoints;
            /// <summary>True for Long Jump / Triple Jump. Flutter must use metres for finishTime display.</summary>
            public bool   isFieldEvent;
        }

        [Serializable] private class RaceStartData  { public string eventName; public string[] lanes; }
        [Serializable] private class RaceSplitData  { public int lane; public float time; public string label; }
        [Serializable] private class SingleIntData  { public int value; }
        [Serializable] private class StringData     { public string value; }
        [Serializable] private class DeltaIntData   { public int newValue; public int delta; }
        [Serializable] private class MeetResultData { public string meetId; public int place; public float time; public bool isPB; public bool isWR; }
        [Serializable] private class AchievementData{ public string achievementId; public string name; }
        [Serializable] private class PBData         { public string discipline; public float time; public float improvement; }
        [Serializable] private class AnalyticsData  { public string eventName; public string parametersJson; }
    }
}
