using System;
using System.Collections.Generic;
using UnityEngine;
using RunCyra.Career;

namespace RunCyra.Bridge
{
    /// <summary>
    /// Most mezi obchodem ve Flutteru a šatníkem v Unity.
    ///
    /// Flutter posílá ploché zprávy přes FlutterBridge/OnFlutterMessage:
    ///   {"type":"request_shop_state"}
    ///   {"type":"wardrobe_purchase","itemId":"singlet_ember","cost":2062}
    ///   {"type":"wardrobe_equip","itemId":"singlet_ember"}
    /// a zpět dostane `shop_state` / `shop_result` — formát, který obrazovka
    /// obchodu už umí přečíst.
    ///
    /// Po obléknutí se atlet hned převlékne i ve 3D scéně.
    /// </summary>
    public class WardrobeBridge : MonoBehaviour
    {
        [Serializable]
        private class InboundMessage
        {
            public string type;
            public string itemId;

            /// Cena po slevě, kterou obchod hráči ukázal (0 = bez slevy).
            /// Bez ní by šatník strhl katalogovou cenu a slíbená sleva dne
            /// nebo komplet by se nikdy neprojevily.
            public int cost;
        }

        private void OnEnable()
        {
            FlutterBridgeController.OnFlutterRawMessage += HandleRaw;
        }

        private void OnDisable()
        {
            FlutterBridgeController.OnFlutterRawMessage -= HandleRaw;
        }

        private void HandleRaw(string json)
        {
            if (string.IsNullOrEmpty(json) || json.IndexOf("wardrobe", StringComparison.OrdinalIgnoreCase) < 0
                && json.IndexOf("request_shop_state", StringComparison.OrdinalIgnoreCase) < 0)
            {
                return;
            }

            InboundMessage message;
            try
            {
                message = JsonUtility.FromJson<InboundMessage>(json);
            }
            catch (Exception e)
            {
                GameLog.Warn($"[Wardrobe] nečitelná zpráva: {e.Message}");
                return;
            }
            if (message == null || string.IsNullOrEmpty(message.type)) return;

            var state = WorldGameStateStore.Load();
            string error = "";

            switch (message.type)
            {
                case "request_shop_state":
                    SendState(state, "shop_state", "");
                    return;

                case "wardrobe_purchase":
                {
                    var result = AthleteWardrobeService.Purchase(
                        state, message.itemId, message.cost);
                    error = result.error;
                    if (result.success)
                    {
                        AthleteWardrobeService.Equip(state, message.itemId);
                        WorldGameStateStore.Save(state);
                        RefreshAthlete(state);
                    }
                    break;
                }

                case "wardrobe_equip":
                {
                    bool ok = AthleteWardrobeService.Equip(state, message.itemId);
                    if (ok)
                    {
                        WorldGameStateStore.Save(state);
                        RefreshAthlete(state);
                    }
                    else
                    {
                        error = "Tuhle věc zatím nevlastníš.";
                    }
                    break;
                }

                case "wardrobe_unequip":
                {
                    AthleteWardrobeService.Unequip(state, message.itemId);
                    WorldGameStateStore.Save(state);
                    RefreshAthlete(state);
                    break;
                }

                default:
                    return;
            }

            SendState(state, "shop_result", error);
        }

        /// <summary>Převlékne atleta ve scéně (bez čekání na restart závodu).</summary>
        private static void RefreshAthlete(WorldGameState state)
        {
            var controller = StadiumRaceController.Instance;
            if (controller != null && controller.runnerRoot != null)
            {
                WorldRuntimeEnhancer.RefreshAthleteRig(controller.runnerRoot, state);
            }
        }

        private static void SendState(WorldGameState state, string type, string error)
        {
            var owned = new List<object>();
            var equipped = new List<object>();
            foreach (var item in AthleteWardrobeCatalog.Items)
            {
                if (AthleteWardrobeService.Owns(state, item.id)) owned.Add(item.id);
                if (AthleteWardrobeService.IsEquipped(state, item.id)) equipped.Add(item.id);
            }
            foreach (var id in AthleteWardrobeService.StarterLoadout)
            {
                if (!owned.Contains(id)) owned.Add(id);
            }

            var sets = new List<object>();
            foreach (var progress in AthleteWardrobeService.SetProgress(state))
            {
                sets.Add(new Dictionary<string, object>
                {
                    { "id", progress.id },
                    { "name", progress.displayName },
                    { "worn", progress.worn },
                    { "required", progress.required },
                    { "complete", progress.complete },
                });
            }

            var payload = new Dictionary<string, object>
            {
                { "type", type },
                { "coins", state?.coins ?? 0 },
                { "prestige", state?.prestige ?? 0 },
                { "ownedIds", owned },
                { "equippedIds", equipped },
                { "sets", sets },
                { "error", error ?? "" },
            };
            FlutterBridgeController.SendToFlutter(type, RunCyra.Core.MiniJSONHelper.Serialize(payload));
        }
    }
}
