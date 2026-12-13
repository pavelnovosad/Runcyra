using System.Collections.Generic;
using NUnit.Framework;
using RunCyra.Athlete;
using RunCyra.Career;
using UnityEngine;

/// <summary>
/// Testy šatníku: katalog, výhradnost slotů, nákup, setové bonusy a to,
/// že se z oblečení opravdu složí vykreslovací seznam pro rig.
/// </summary>
public class AthleteWardrobeTests
{
    private static WorldGameState NewState(int coins = 50000, int prestige = 99)
    {
        return new WorldGameState
        {
            coins = coins,
            prestige = prestige,
            inventory = new List<WorldInventoryEntry>(),
        };
    }

    [Test]
    public void Catalog_ExposesEveryWardrobeSlot()
    {
        foreach (var slot in AthleteWardrobeCatalog.Slots)
        {
            Assert.IsNotEmpty(AthleteWardrobeService.ItemsForSlot(slot),
                $"slot {slot} nemá žádnou položku");
        }
    }

    [Test]
    public void Catalog_ItemsCarryMeshAndTexture()
    {
        foreach (var item in AthleteWardrobeCatalog.Items)
        {
            Assert.IsNotEmpty(item.meshKey, $"{item.id} nemá mesh");
            Assert.IsNotEmpty(item.textureKey, $"{item.id} nemá texturu");
            Assert.IsTrue(item.IsWardrobe, $"{item.id} nemá slot");
        }
    }

    [Test]
    public void StarterLoadout_IsFreeAndOwnedFromTheStart()
    {
        var state = NewState(coins: 0, prestige: 0);
        foreach (var id in AthleteWardrobeService.StarterLoadout)
        {
            var item = AthleteWardrobeService.Find(id);
            Assert.IsNotNull(item, $"{id} chybí v katalogu");
            Assert.AreEqual(0, item.cost, $"{id} má být zdarma");
            Assert.IsTrue(AthleteWardrobeService.Owns(state, id));
        }
    }

    [Test]
    public void Purchase_HonoursDiscountedPriceFromShop()
    {
        var item = AthleteWardrobeService.Find("singlet_eclipse");
        Assert.IsNotNull(item);

        var state = NewState(coins: item.cost, prestige: 99);
        int discounted = Mathf.RoundToInt(item.cost * 0.75f);   // sleva dne

        var result = AthleteWardrobeService.Purchase(state, item.id, discounted);

        Assert.IsTrue(result.success, result.error);
        Assert.AreEqual(item.cost - discounted, state.coins,
            "sleva se neprojevila na zůstatku");
    }

    [Test]
    public void Purchase_NeverChargesMoreThanCatalogPrice()
    {
        var item = AthleteWardrobeService.Find("singlet_eclipse");
        var state = NewState(coins: 99999, prestige: 99);

        AthleteWardrobeService.Purchase(state, item.id, item.cost * 3);

        Assert.AreEqual(99999 - item.cost, state.coins,
            "nabídnutá vyšší cena nesmí hráče přeplatit");
    }

    [Test]
    public void Purchase_ClampsAbsurdlyLowOffers()
    {
        var item = AthleteWardrobeService.Find("singlet_eclipse");
        var state = NewState(coins: 99999, prestige: 99);

        AthleteWardrobeService.Purchase(state, item.id, 1);

        int floorPrice = (int)System.Math.Ceiling(
            item.cost * AthleteWardrobeService.MinDiscountedShare);
        Assert.AreEqual(99999 - floorPrice, state.coins,
            "podezřele nízká cena se má srazit na spodní hranici");
    }

    [Test]
    public void Purchase_RejectsWhenDiscountedPriceIsStillTooMuch()
    {
        var item = AthleteWardrobeService.Find("singlet_eclipse");
        int discounted = Mathf.RoundToInt(item.cost * 0.75f);
        var state = NewState(coins: discounted - 1, prestige: 99);

        var result = AthleteWardrobeService.Purchase(state, item.id, discounted);

        Assert.IsFalse(result.success);
        Assert.AreEqual(discounted - 1, state.coins, "zamítnutý nákup nesmí brát mince");
    }

    [Test]
    public void Equip_IsExclusivePerSlot()
    {
        var state = NewState();
        AthleteWardrobeService.Purchase(state, "singlet_ember");
        AthleteWardrobeService.Purchase(state, "singlet_voltage");

        Assert.IsTrue(AthleteWardrobeService.Equip(state, "singlet_ember"));
        Assert.IsTrue(AthleteWardrobeService.Equip(state, "singlet_voltage"));

        Assert.IsFalse(AthleteWardrobeService.IsEquipped(state, "singlet_ember"),
            "obléknutím druhého dresu se má první svléknout");
        Assert.IsTrue(AthleteWardrobeService.IsEquipped(state, "singlet_voltage"));

        var worn = AthleteWardrobeService.EquippedBySlot(state);
        Assert.AreEqual("singlet_voltage", worn["Singlet"]);
    }

    [Test]
    public void Purchase_ChecksCoinsPrestigeAndDuplicates()
    {
        var poor = NewState(coins: 10);
        var result = AthleteWardrobeService.Purchase(poor, "singlet_ember");
        Assert.IsFalse(result.success);
        Assert.IsNotEmpty(result.error);

        var junior = NewState(coins: 999999, prestige: 0);
        Assert.IsFalse(AthleteWardrobeService.Purchase(junior, "singlet_aurum").success,
            "legendární kus nesmí jít koupit bez prestiže");

        var rich = NewState();
        var item = AthleteWardrobeService.Find("singlet_ember");
        var first = AthleteWardrobeService.Purchase(rich, "singlet_ember");
        Assert.IsTrue(first.success);
        Assert.AreEqual(50000 - item.cost, rich.coins);
        Assert.IsFalse(AthleteWardrobeService.Purchase(rich, "singlet_ember").success,
            "dvakrát koupit nejde");
    }

    [Test]
    public void ResolveLoadout_FillsEmptySlotsWithStarterGear()
    {
        var state = NewState();
        var worn = AthleteWardrobeService.ResolveLoadout(state);
        Assert.AreEqual(4, worn.Count, "startovní výbava má obsadit čtyři sloty");
        Assert.IsTrue(worn.ContainsKey("Singlet"));
        Assert.IsTrue(worn.ContainsKey("Shoes"));
    }

    [Test]
    public void BuildRenderLoadout_ReturnsMeshTexturePairs()
    {
        var state = NewState();
        AthleteWardrobeService.Purchase(state, "singlet_nebula");
        AthleteWardrobeService.Equip(state, "singlet_nebula");

        var loadout = AthleteWardrobeService.BuildRenderLoadout(state);
        Assert.IsNotEmpty(loadout);
        var singlet = loadout.Find(p => p.Value == "Kit_singlet_nebula");
        Assert.AreEqual("Kit_singlet_racer", singlet.Key,
            "položka musí ukazovat na sdílený mesh a vlastní texturu");
    }

    [Test]
    public void FullKit_PaysSetBonusOnTopOfItemBonuses()
    {
        var withoutSet = new List<string> { "singlet_aurum" };
        var fullSet = new List<string>
        {
            "singlet_aurum", "shorts_aurum", "socks_aurum", "shoe_aurum",
        };

        var partial = EquipmentStatService.Calculate(withoutSet);
        var complete = EquipmentStatService.Calculate(fullSet);

        Assert.Greater(complete.speedMult, partial.speedMult,
            "kompletní set musí dát víc než jeden kus");
        Assert.Greater(complete.enduranceMult, partial.enduranceMult);
    }

    [Test]
    public void SetProgress_ReportsWornPiecesAndCompletion()
    {
        var state = NewState();
        foreach (var id in new[] { "singlet_voltage", "shorts_voltage", "shoe_voltage", "sleeve_voltage" })
        {
            AthleteWardrobeService.Purchase(state, id);
            AthleteWardrobeService.Equip(state, id);
        }

        var progress = AthleteWardrobeService.SetProgress(state);
        var voltage = progress.Find(p => p.id == "voltage");
        Assert.IsNotNull(voltage);
        Assert.AreEqual(4, voltage.worn);
        Assert.IsTrue(voltage.complete);
    }

    [Test]
    public void Cloth_MakesTheHemMoveButKeepsTheShouldersPinned()
    {
        var body = Resources.Load<GameObject>("Models/Athlete/Athlete_Base_Body");
        Assert.IsNotNull(body, "základní tělo atleta musí být v Resources");

        var instance = Object.Instantiate(body);
        try
        {
            var bones = new Dictionary<string, Transform>();
            foreach (var bone in instance.GetComponentsInChildren<Transform>(true))
            {
                bones[bone.name] = bone;
            }

            var loadout = new List<KeyValuePair<string, string>>
            {
                new KeyValuePair<string, string>("Kit_singlet_racer", "Kit_singlet_chalk"),
            };
            // Látka se ve hře staví jen za běhu — v edit módu by Cloth nahradil
            // síť nesimulovanými vrcholy. Pro tenhle test si ji vyžádáme, jinak
            // by nastavení koeficientů nešlo ověřit nikde.
            AthleteGarmentBinder.SimulateClothOutsidePlayMode = true;
            int attached;
            try
            {
                attached = AthleteGarmentBinder.ApplyLoadout(instance.transform, loadout);
            }
            finally
            {
                AthleteGarmentBinder.SimulateClothOutsidePlayMode = false;
            }
            Assert.AreEqual(1, attached, "dres se musí navléknout");

            Cloth cloth = null;
            foreach (var candidate in instance.GetComponentsInChildren<Cloth>(true))
            {
                if (candidate.name.IndexOf("singlet", System.StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    cloth = candidate;
                    break;
                }
            }
            Assert.IsNotNull(cloth, "dres musí mít simulaci látky");

            var vertices = cloth.vertices;
            var coefficients = cloth.coefficients;
            Assert.AreEqual(vertices.Length, coefficients.Length,
                "každý vrchol látky potřebuje svůj koeficient");

            float high = float.MinValue, low = float.MaxValue;
            int topIndex = 0, bottomIndex = 0;
            for (int i = 0; i < vertices.Length; i++)
            {
                if (vertices[i].y > high) { high = vertices[i].y; topIndex = i; }
                if (vertices[i].y < low) { low = vertices[i].y; bottomIndex = i; }
            }

            Assert.Less(coefficients[topIndex].maxDistance, 0.003f,
                "ramínka musí zůstat přišitá ke kostře");
            Assert.Greater(coefficients[bottomIndex].maxDistance, 0.01f,
                "lem se musí smět rozhýbat");
            Assert.Greater(cloth.capsuleColliders.Length, 0,
                "látka potřebuje kolizní kapsle, jinak propadne tělem");
        }
        finally
        {
            Object.DestroyImmediate(instance);
        }
    }

    [Test]
    public void StatBonuses_StayInsideTheGlobalCaps()
    {
        var everything = new List<string>();
        foreach (var item in AthleteWardrobeCatalog.Items) everything.Add(item.id);

        var stats = EquipmentStatService.Calculate(everything);
        Assert.LessOrEqual(stats.speedMult, 1.12f + 0.0001f);
        Assert.LessOrEqual(stats.enduranceMult, 1.10f + 0.0001f);
        Assert.GreaterOrEqual(stats.reactionBonus, -0.025f - 0.0001f);
    }
}
