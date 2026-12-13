using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusAthleteVillageWorld(Transform root)
    {
        CreateCampusAthleteVillage(root);
        CreateCampusTeamCompounds(root);
        CreateCampusRecoveryPavilions(root);
        CreateCampusMediaHospitality(root);
        CreateCampusTrainingResidences(root);
        CreateCampusServiceBacklot(root);
    }

    private static void CreateStadiumAthleteVillageWorld(Transform root)
    {
        CreateStadiumWarmupHospitality(root);
        CreateStadiumTeamTents(root);
        CreateStadiumPhysioDeck(root);
        CreateStadiumOfficialsClub(root);
        CreateStadiumMediaTerrace(root);
        CreateStadiumAthleteArrival(root);
    }

    private static void CreateCampusAthleteVillage(Transform root)
    {
        var village = new GameObject("CampusAthleteVillage").transform;
        village.SetParent(root, false);

        CreatePrimitive(village, PrimitiveType.Cube, "VillageDeck", new Vector3(0f, 0.08f, 31.5f), new Vector3(24f, 0.06f, 8f), _concrete);
        CreatePrimitive(village, PrimitiveType.Cube, "VillageAxis", new Vector3(0f, 0.12f, 31.5f), new Vector3(20f, 0.02f, 0.14f), _gold);

        for (var i = -2; i <= 2; i++)
        {
            CreateVillageSuite(village, new Vector3(i * 4.6f, 0f, 31.5f), i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateCampusTeamCompounds(Transform root)
    {
        var compounds = new GameObject("CampusTeamCompounds").transform;
        compounds.SetParent(root, false);

        CreateTeamCompound(compounds, "CompoundWest", new Vector3(-28f, 0f, 4f), _cyan, _white);
        CreateTeamCompound(compounds, "CompoundEast", new Vector3(28f, 0f, 4f), _gold, _white);
    }

    private static void CreateCampusRecoveryPavilions(Transform root)
    {
        var pavilions = new GameObject("CampusRecoveryPavilions").transform;
        pavilions.SetParent(root, false);

        // Left pavilion: Ice bath & Cryo Pod
        var leftPos = new Vector3(-13f, 0f, 25f);
        var leftPav = new GameObject("LeftPavilion").transform;
        leftPav.SetParent(pavilions, false);
        CreatePrimitive(leftPav, PrimitiveType.Cube, "PavilionDeck", leftPos + new Vector3(0f, 0.08f, 0f), new Vector3(6.2f, 0.06f, 4.4f), _white);
        CreatePrimitive(leftPav, PrimitiveType.Cube, "PavilionRoof", leftPos + new Vector3(0f, 3.8f, 0f), new Vector3(6.6f, 0.16f, 4.8f), _dark);
        CreatePrimitive(leftPav, PrimitiveType.Cube, "PavilionGlow", leftPos + new Vector3(0f, 3.66f, 0f), new Vector3(5.2f, 0.04f, 3.4f), _cyan);

        var cryoPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Cryo_Chamber_Capsule")
                      ?? Resources.Load<GameObject>("Models/Environment/MOD_Cryo_Regeneration_Pod");
        if (cryoPrefab != null)
        {
            var cryoInst = UnityEngine.Object.Instantiate(cryoPrefab, leftPav, false);
            cryoInst.name = "CryoRegenerationPod";
            cryoInst.transform.localPosition = leftPos + new Vector3(-1.4f, 0.08f, 0f);
        }

        var icePlungePrefab = Resources.Load<GameObject>("Models/Environment/MOD_Ice_Bath_Cold_Plunge");
        if (icePlungePrefab != null)
        {
            var plungeInst = UnityEngine.Object.Instantiate(icePlungePrefab, leftPav, false);
            plungeInst.name = "OlympicIcePlunge";
            plungeInst.transform.localPosition = leftPos + new Vector3(1.4f, 0.08f, 0f);
        }
        else
        {
            CreatePrimitive(leftPav, PrimitiveType.Cylinder, "IceBathA", leftPos + new Vector3(-1.4f, 0.46f, 0f), new Vector3(0.68f, 0.74f, 0.68f), _glass);
            CreatePrimitive(leftPav, PrimitiveType.Cylinder, "IceBathB", leftPos + new Vector3(1.4f, 0.46f, 0f), new Vector3(0.68f, 0.74f, 0.68f), _glass);
        }

        // Right pavilion: Sauna
        var rightPos = new Vector3(13f, 0f, 25f);
        var rightPav = new GameObject("RightPavilion").transform;
        rightPav.SetParent(pavilions, false);
        CreatePrimitive(rightPav, PrimitiveType.Cube, "PavilionDeck", rightPos + new Vector3(0f, 0.08f, 0f), new Vector3(6.2f, 0.06f, 4.4f), _white);
        CreatePrimitive(rightPav, PrimitiveType.Cube, "PavilionRoof", rightPos + new Vector3(0f, 3.8f, 0f), new Vector3(6.6f, 0.16f, 4.8f), _dark);
        CreatePrimitive(rightPav, PrimitiveType.Cube, "PavilionGlow", rightPos + new Vector3(0f, 3.66f, 0f), new Vector3(5.2f, 0.04f, 3.4f), _gold);
        
        // Build Sauna Cabin
        CreatePrimitive(rightPav, PrimitiveType.Cube, "SaunaCabin", rightPos + new Vector3(0f, 1.1f, 0f), new Vector3(3.2f, 2.0f, 2.4f), _solarPrimary != null ? _solarPrimary : _gold);
        CreatePrimitive(rightPav, PrimitiveType.Cube, "SaunaGlass", rightPos + new Vector3(0f, 1.1f, 1.21f), new Vector3(2.4f, 1.6f, 0.05f), _glass);
        CreatePrimitive(rightPav, PrimitiveType.Cube, "SaunaBench", rightPos + new Vector3(0f, 0.42f, 0f), new Vector3(2.4f, 0.5f, 0.8f), _solarAccent != null ? _solarAccent : _white);

        var controller = pavilions.gameObject.AddComponent<RecoveryZoneInteractionController>();
        controller.leftPavilion = leftPav;
        controller.rightPavilion = rightPav;
    }

    private static void CreateCampusMediaHospitality(Transform root)
    {
        var hospitality = new GameObject("CampusMediaHospitality").transform;
        hospitality.SetParent(root, false);

        CreatePrimitive(hospitality, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.08f, -20.5f), new Vector3(12f, 0.06f, 5f), _concrete);
        CreatePrimitive(hospitality, PrimitiveType.Cube, "Lounge", new Vector3(0f, 2.6f, -20.5f), new Vector3(10.8f, 5.2f, 3.8f), _white);
        CreatePrimitive(hospitality, PrimitiveType.Cube, "Glass", new Vector3(0f, 2.6f, -18.56f), new Vector3(9.4f, 3.6f, 0.08f), _glass);
        CreatePrimitive(hospitality, PrimitiveType.Cube, "Ribbon", new Vector3(0f, 4.7f, -18.44f), new Vector3(8.6f, 0.12f, 0.08f), _cyan);
    }

    private static void CreateCampusTrainingResidences(Transform root)
    {
        var residences = new GameObject("CampusTrainingResidences").transform;
        residences.SetParent(root, false);

        for (var i = -1; i <= 1; i++)
        {
            var x = i * 16f;
            CreatePrimitive(residences, PrimitiveType.Cube, "ResidenceBlock", new Vector3(x, 3.2f, 40f), new Vector3(12f, 6.4f, 6f), _white);
            CreatePrimitive(residences, PrimitiveType.Cube, "ResidenceGlass", new Vector3(x, 3.2f, 36.92f), new Vector3(10f, 4.8f, 0.08f), _glass);
            CreatePrimitive(residences, PrimitiveType.Cube, "ResidenceHeader", new Vector3(x, 6.5f, 36.8f), new Vector3(10.4f, 0.16f, 0.08f), i == 0 ? _gold : _cyan);
        }
    }

    private static void CreateCampusServiceBacklot(Transform root)
    {
        var backlot = new GameObject("CampusServiceBacklot").transform;
        backlot.SetParent(root, false);

        CreatePrimitive(backlot, PrimitiveType.Cube, "ServiceDeck", new Vector3(-26f, 0.06f, 36f), new Vector3(14f, 0.05f, 10f), _dark);
        CreatePrimitive(backlot, PrimitiveType.Cube, "ServiceBayA", new Vector3(-30f, 2.2f, 36f), new Vector3(4.8f, 4.4f, 8f), _white);
        CreatePrimitive(backlot, PrimitiveType.Cube, "ServiceBayB", new Vector3(-23f, 2.2f, 36f), new Vector3(5.2f, 4.4f, 8f), _dark);
        CreatePrimitive(backlot, PrimitiveType.Cube, "ServiceRollerDoor", new Vector3(-23f, 1.8f, 31.92f), new Vector3(3.8f, 3.6f, 0.08f), _metal);
    }

    private static void CreateStadiumWarmupHospitality(Transform root)
    {
        var hospitality = new GameObject("StadiumWarmupHospitality").transform;
        hospitality.SetParent(root, false);

        CreatePrimitive(hospitality, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.08f, -25f), new Vector3(18f, 0.06f, 5f), _concrete);
        CreatePrimitive(hospitality, PrimitiveType.Cube, "Bar", new Vector3(0f, 0.6f, -24.2f), new Vector3(8.4f, 1.2f, 1.2f), _dark);

        var hydrationPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Water_Bottle_Station");
        if (hydrationPrefab != null)
        {
            var hyd = UnityEngine.Object.Instantiate(hydrationPrefab, hospitality, false);
            hyd.name = "WarmupHydrationStation";
            hyd.transform.localPosition = new Vector3(0f, 0.08f, -25.2f);
        }
        else
        {
            CreatePrimitive(hospitality, PrimitiveType.Cube, "BarTop", new Vector3(0f, 1.24f, -24.2f), new Vector3(8.8f, 0.08f, 1.4f), _gold);
        }
    }

    private static void CreateStadiumTeamTents(Transform root)
    {
        var tents = new GameObject("StadiumTeamTents").transform;
        tents.SetParent(root, false);

        for (var i = 0; i < 4; i++)
        {
            var x = -14f + i * 9.2f;
            CreateTeamTent(tents, new Vector3(x, 0f, 22.6f), i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateStadiumPhysioDeck(Transform root)
    {
        var deck = new GameObject("StadiumPhysioDeck").transform;
        deck.SetParent(root, false);

        CreatePrimitive(deck, PrimitiveType.Cube, "DeckBase", new Vector3(-18.6f, 0.08f, 0f), new Vector3(5.8f, 0.06f, 10.6f), _white);

        var physioPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Physio_Massage_Table");
        for (var i = 0; i < 4; i++)
        {
            var z = -3.6f + i * 2.4f;
            if (physioPrefab != null)
            {
                var tableInst = UnityEngine.Object.Instantiate(physioPrefab, deck, false);
                tableInst.name = $"PhysioMassageTable_{i}";
                tableInst.transform.localPosition = new Vector3(-18.6f, 0.08f, z);
                tableInst.transform.localRotation = Quaternion.Euler(0f, 90f, 0f);
            }
            else
            {
                CreatePrimitive(deck, PrimitiveType.Cube, "MassageTable", new Vector3(-18.6f, 0.58f, z), new Vector3(2.2f, 0.22f, 0.86f), _dark);
                CreatePrimitive(deck, PrimitiveType.Cube, "MassagePad", new Vector3(-18.6f, 0.72f, z), new Vector3(2.0f, 0.08f, 0.72f), _cyan);
            }
        }
    }

    private static void CreateStadiumOfficialsClub(Transform root)
    {
        var club = new GameObject("StadiumOfficialsClub").transform;
        club.SetParent(root, false);

        CreatePrimitive(club, PrimitiveType.Cube, "ClubBody", new Vector3(18.8f, 2.8f, -0.4f), new Vector3(6.4f, 5.6f, 7.2f), _white);
        CreatePrimitive(club, PrimitiveType.Cube, "ClubGlass", new Vector3(18.8f, 2.8f, 3.24f), new Vector3(5.0f, 3.8f, 0.08f), _glass);
        CreatePrimitive(club, PrimitiveType.Cube, "ClubHeader", new Vector3(18.8f, 5.8f, 3.34f), new Vector3(5.2f, 0.14f, 0.08f), _gold);
    }

    private static void CreateStadiumMediaTerrace(Transform root)
    {
        var terrace = new GameObject("StadiumMediaTerrace").transform;
        terrace.SetParent(root, false);

        CreatePrimitive(terrace, PrimitiveType.Cube, "TerraceDeck", new Vector3(0f, 5.6f, -21.8f), new Vector3(14f, 0.16f, 3.0f), _dark);
        CreatePrimitive(terrace, PrimitiveType.Cube, "TerraceGlow", new Vector3(0f, 5.5f, -20.34f), new Vector3(12f, 0.04f, 0.08f), _cyan);
        for (var i = -2; i <= 2; i++)
        {
            CreatePrimitive(terrace, PrimitiveType.Cube, "Desk", new Vector3(i * 2.6f, 5.92f, -21.8f), new Vector3(1.4f, 0.24f, 0.84f), _white);
        }
    }

    private static void CreateStadiumAthleteArrival(Transform root)
    {
        var arrival = new GameObject("StadiumAthleteArrival").transform;
        arrival.SetParent(root, false);

        CreatePrimitive(arrival, PrimitiveType.Cube, "ArrivalAxis", new Vector3(0f, 0.05f, 24.4f), new Vector3(8.8f, 0.05f, 8.8f), _concrete);
        CreatePrimitive(arrival, PrimitiveType.Cube, "ArrivalStripe", new Vector3(0f, 0.10f, 24.4f), new Vector3(0.9f, 0.02f, 7.8f), _gold);
        CreatePrimitive(arrival, PrimitiveType.Cube, "ArrivalPortal", new Vector3(0f, 4.0f, 28.4f), new Vector3(8.2f, 7.0f, 0.26f), _dark);
        CreatePrimitive(arrival, PrimitiveType.Cube, "ArrivalPortalGlow", new Vector3(0f, 3.7f, 28.52f), new Vector3(6.4f, 0.10f, 0.08f), _cyan);
    }

    private static void CreateVillageSuite(Transform parent, Vector3 position, Material accent)
    {
        var suite = new GameObject("VillageSuite").transform;
        suite.SetParent(parent, false);
        suite.localPosition = position;

        CreatePrimitive(suite, PrimitiveType.Cube, "Base", new Vector3(0f, 1.4f, 0f), new Vector3(3.8f, 2.8f, 2.6f), _white);
        CreatePrimitive(suite, PrimitiveType.Cube, "Glass", new Vector3(0f, 1.4f, 1.34f), new Vector3(2.8f, 2.0f, 0.08f), _glass);
        CreatePrimitive(suite, PrimitiveType.Cube, "Roof", new Vector3(0f, 2.92f, 0f), new Vector3(4.2f, 0.16f, 3.0f), _dark);
        CreatePrimitive(suite, PrimitiveType.Cube, "Accent", new Vector3(0f, 2.78f, 1.46f), new Vector3(2.8f, 0.08f, 0.08f), accent);
    }

    private static void CreateTeamCompound(Transform parent, string name, Vector3 position, Material accentA, Material accentB)
    {
        var compound = new GameObject(name).transform;
        compound.SetParent(parent, false);
        compound.localPosition = position;

        CreatePrimitive(compound, PrimitiveType.Cube, "CompoundDeck", new Vector3(0f, 0.08f, 0f), new Vector3(8.6f, 0.06f, 10.4f), _concrete);
        CreatePrimitive(compound, PrimitiveType.Cube, "TentA", new Vector3(-2.2f, 1.7f, -1.8f), new Vector3(3.2f, 2.8f, 3.2f), accentA);
        CreatePrimitive(compound, PrimitiveType.Cube, "TentB", new Vector3(2.2f, 1.7f, 1.8f), new Vector3(3.2f, 2.8f, 3.2f), accentB);
        CreatePrimitive(compound, PrimitiveType.Cube, "TentARoof", new Vector3(-2.2f, 3.2f, -1.8f), new Vector3(3.8f, 0.18f, 3.8f), _dark);
        CreatePrimitive(compound, PrimitiveType.Cube, "TentBRoof", new Vector3(2.2f, 3.2f, 1.8f), new Vector3(3.8f, 0.18f, 3.8f), _dark);
        CreatePrimitive(compound, PrimitiveType.Cylinder, "FlagPole", new Vector3(0f, 3.2f, -4.2f), new Vector3(0.08f, 6.2f, 0.08f), _metal);
        CreatePrimitive(compound, PrimitiveType.Cube, "Flag", new Vector3(0.8f, 5.4f, -4.2f), new Vector3(1.4f, 0.72f, 0.06f), accentA);
    }

    private static void CreateTeamTent(Transform parent, Vector3 position, Material accent)
    {
        var tent = new GameObject("TeamTent").transform;
        tent.SetParent(parent, false);
        tent.localPosition = position;

        CreatePrimitive(tent, PrimitiveType.Cube, "Canopy", new Vector3(0f, 2.2f, 0f), new Vector3(5.0f, 0.16f, 3.2f), _dark);
        CreatePrimitive(tent, PrimitiveType.Cube, "Glow", new Vector3(0f, 2.08f, 0f), new Vector3(4.0f, 0.04f, 2.2f), accent);

        foreach (var sx in new[] { -1f, 1f })
        {
            foreach (var sz in new[] { -1f, 1f })
            {
                CreatePrimitive(tent, PrimitiveType.Cylinder, "Leg", new Vector3(sx * 1.8f, 1.0f, sz * 1.0f), new Vector3(0.10f, 2.0f, 0.10f), _metal);
            }
        }

        CreatePrimitive(tent, PrimitiveType.Cube, "Bench", new Vector3(0f, 0.36f, 0f), new Vector3(2.8f, 0.18f, 0.72f), _white);
    }
}
