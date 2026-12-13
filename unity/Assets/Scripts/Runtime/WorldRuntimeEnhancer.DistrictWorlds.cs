using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusDistrictWorlds(Transform root)
    {
        CreateStadiumDistrictWorld(root);
        CreateLabDistrictWorld(root);
        CreateShopDistrictWorld(root);
        CreateMuseumDistrictWorld(root);
        CreateGymDistrictWorld(root);
        CreateRecoveryDistrictWorld(root);
        CreateCoachDistrictWorld(root);
        CreateNutritionDistrictWorld(root);
        CreateTravelDistrictWorld(root);
        CreateMediaDistrictWorld(root);
    }

    private static void CreateStadiumDistrictWorld(Transform root)
    {
        var district = new GameObject("StadiumDistrictWorld").transform;
        district.SetParent(root, false);
        district.localPosition = Vector3.zero;

        CreatePrimitive(district, PrimitiveType.Cube, "StadiumForecourtDeck", new Vector3(0f, 0.18f, -1.6f), new Vector3(24f, 0.10f, 12.8f), _concrete);
        CreatePrimitive(district, PrimitiveType.Cube, "StadiumConcourseBand", new Vector3(0f, 1.0f, 6.2f), new Vector3(20.6f, 1.4f, 2.8f), _dark);
        CreatePrimitive(district, PrimitiveType.Cube, "StadiumNorthHall", new Vector3(0f, 3.2f, 12.6f), new Vector3(18.4f, 4.8f, 3.0f), _dark);
        CreatePrimitive(district, PrimitiveType.Cube, "StadiumNorthGlass", new Vector3(0f, 3.2f, 14.2f), new Vector3(16.8f, 3.5f, 0.12f), _glass);
        CreatePrimitive(district, PrimitiveType.Cube, "StadiumSouthPodium", new Vector3(0f, 1.6f, -11.4f), new Vector3(16.2f, 2.6f, 3.2f), _white);
        CreatePrimitive(district, PrimitiveType.Cube, "StadiumSouthPortal", new Vector3(0f, 4.2f, -13.0f), new Vector3(10.6f, 5.2f, 0.4f), _metal);
        CreatePrimitive(district, PrimitiveType.Cube, "StadiumSouthScreen", new Vector3(0f, 4.2f, -12.72f), new Vector3(8.8f, 2.8f, 0.08f), _cyan);

        CreateDistrictArcade(district, "StadiumArcade", new Vector3(0f, 0f, 8.4f), 8, 2.8f, 4.2f, 0.42f, _white, _gold);
        CreateEntryPortal(district, "StadiumMainPortal", new Vector3(0f, 0f, -8.6f), 11.8f, 7.2f, 3.6f, _red, _gold);
        CreateObservationDeck(district, "StadiumObservationDeck", new Vector3(0f, 0f, 16.1f), 16.8f, 4.4f, 3.4f, _cyan);
        CreateRoofLantern(district, "StadiumRoofLantern", new Vector3(0f, 0f, 9.8f), 14.2f, 7.6f, 4.2f, _glass);
        CreateSponsorColonnade(district, "StadiumSponsorColonnade", new Vector3(0f, 0f, -4.8f), 7, 3.5f, 5.4f, _red, _cyan);
    }

    private static void CreateLabDistrictWorld(Transform root)
    {
        var district = new GameObject("LabDistrictWorld").transform;
        district.SetParent(root, false);
        district.localPosition = new Vector3(-24f, 0f, -12.4f);

        CreatePrimitive(district, PrimitiveType.Cube, "LabBase", new Vector3(0f, 1.2f, 0f), new Vector3(10.4f, 2.4f, 6.4f), _dark);
        CreatePrimitive(district, PrimitiveType.Cube, "LabUpper", new Vector3(0f, 3.6f, -0.2f), new Vector3(8.8f, 2.0f, 5.0f), _white);
        CreatePrimitive(district, PrimitiveType.Cube, "LabScreenWall", new Vector3(0f, 3.6f, 3.0f), new Vector3(7.2f, 2.6f, 0.08f), _cyan);
        CreatePrimitive(district, PrimitiveType.Cube, "LabRearMass", new Vector3(0f, 2.6f, -3.3f), new Vector3(6.6f, 3.2f, 2.2f), _metal);

        CreateCurtainWall(district, "LabCurtainWall", new Vector3(0f, 0f, 3.15f), 6.4f, 2.5f, 4, _glass, _metal);
        CreateTechCanopy(district, "LabTechCanopy", new Vector3(0f, 0f, 4.3f), 8.2f, 4.9f, 2.4f, _cyan);
        CreateObservationDeck(district, "LabDeck", new Vector3(0f, 0f, -4.6f), 8.4f, 2.8f, 2.0f, _gold);
        CreateAntennaCluster(district, "LabAntennaCluster", new Vector3(0f, 0f, -1.4f), 4, 6.4f, _cyan);
        CreateTerraceFurniture(district, "LabFurniture", new Vector3(0f, 0f, -4.4f), 3, _white, _cyan);
    }

    private static void CreateShopDistrictWorld(Transform root)
    {
        var district = new GameObject("ShopDistrictWorld").transform;
        district.SetParent(root, false);
        district.localPosition = new Vector3(24f, 0f, -10.6f);

        CreatePrimitive(district, PrimitiveType.Cube, "ShopBase", new Vector3(0f, 1.1f, 0f), new Vector3(10.8f, 2.2f, 6.8f), _white);
        CreatePrimitive(district, PrimitiveType.Cube, "ShopVolumeA", new Vector3(-1.0f, 3.2f, -1.0f), new Vector3(6.8f, 2.0f, 4.4f), _dark);
        CreatePrimitive(district, PrimitiveType.Cube, "ShopVolumeB", new Vector3(2.4f, 2.4f, 1.8f), new Vector3(3.8f, 1.8f, 2.2f), _gold);
        CreatePrimitive(district, PrimitiveType.Cube, "ShopFeatureWall", new Vector3(0f, 3.0f, 3.2f), new Vector3(8.4f, 3.0f, 0.10f), _glass);

        CreateCurtainWall(district, "ShopCurtainWall", new Vector3(0f, 0f, 3.28f), 7.8f, 2.8f, 5, _glass, _gold);
        CreateEntryPortal(district, "ShopPortal", new Vector3(0f, 0f, 4.1f), 6.2f, 5.4f, 2.4f, _gold, _dark);
        CreateDisplayCanopy(district, "ShopDisplayCanopy", new Vector3(0f, 0f, -4.2f), 9.2f, 4.2f, 2.4f, _red, _gold);
        CreateShowcasePlaza(district, "ShopShowcasePlaza", new Vector3(0f, 0f, 6.0f), 8.2f, 4.8f, _gold, _cyan);
        CreateTerraceFurniture(district, "ShopFurniture", new Vector3(-0.6f, 0f, -3.8f), 4, _dark, _gold);
    }

    private static void CreateMuseumDistrictWorld(Transform root)
    {
        var district = new GameObject("MuseumDistrictWorld").transform;
        district.SetParent(root, false);
        district.localPosition = new Vector3(-24f, 0f, 20.8f);

        CreatePrimitive(district, PrimitiveType.Cube, "MuseumBase", new Vector3(0f, 1.1f, 0f), new Vector3(11.2f, 2.2f, 7.2f), _concrete);
        CreatePrimitive(district, PrimitiveType.Cube, "MuseumVolume", new Vector3(0f, 3.3f, -0.6f), new Vector3(8.6f, 2.2f, 5.2f), _white);
        CreatePrimitive(district, PrimitiveType.Cube, "MuseumRearWall", new Vector3(0f, 2.4f, -3.8f), new Vector3(7.4f, 1.8f, 1.6f), _dark);
        CreatePrimitive(district, PrimitiveType.Cube, "MuseumFrontGlass", new Vector3(0f, 3.1f, 3.4f), new Vector3(8.4f, 2.8f, 0.10f), _glass);

        CreateCurtainWall(district, "MuseumCurtainWall", new Vector3(0f, 0f, 3.5f), 7.8f, 2.8f, 5, _glass, _white);
        CreateEntryPortal(district, "MuseumPortal", new Vector3(0f, 0f, 4.5f), 7.6f, 5.8f, 2.6f, _white, _gold);
        CreateRoofLantern(district, "MuseumLantern", new Vector3(0f, 0f, -0.8f), 6.8f, 5.2f, 3.0f, _gold);
        CreateMemorialAxis(district, "MuseumMemorialAxis", new Vector3(0f, 0f, 7.0f), 8.2f, 4.6f, _gold, _white);
        CreateSponsorColonnade(district, "MuseumColonnade", new Vector3(0f, 0f, -5.2f), 5, 2.6f, 4.2f, _white, _gold);
    }

    private static void CreateGymDistrictWorld(Transform root)
    {
        var district = new GameObject("GymDistrictWorld").transform;
        district.SetParent(root, false);
        district.localPosition = new Vector3(-20.2f, 0f, -24f);

        CreatePrimitive(district, PrimitiveType.Cube, "GymBase", new Vector3(0f, 0.9f, 0f), new Vector3(7.8f, 1.8f, 5.6f), _dark);
        CreatePrimitive(district, PrimitiveType.Cube, "GymHall", new Vector3(0f, 2.7f, -0.4f), new Vector3(6.2f, 1.8f, 4.2f), _red);
        CreatePrimitive(district, PrimitiveType.Cube, "GymGlass", new Vector3(0f, 2.5f, 2.7f), new Vector3(5.4f, 2.0f, 0.08f), _glass);

        CreateEntryPortal(district, "GymPortal", new Vector3(0f, 0f, 3.6f), 5.8f, 4.8f, 2.0f, _red, _gold);
        CreateTrainingYard(district, "GymTrainingYard", new Vector3(0f, 0f, -4.8f), 6.2f, 3.8f, _red, _white);
        CreateRibbedRoof(district, "GymRoof", new Vector3(0f, 0f, -0.2f), 5.6f, 4.2f, 3.8f, _white);
    }

    private static void CreateRecoveryDistrictWorld(Transform root)
    {
        var district = new GameObject("RecoveryDistrictWorld").transform;
        district.SetParent(root, false);
        district.localPosition = new Vector3(22.8f, 0f, -21.8f);

        CreatePrimitive(district, PrimitiveType.Cube, "RecoveryBase", new Vector3(0f, 0.9f, 0f), new Vector3(8.2f, 1.8f, 5.2f), _white);
        CreatePrimitive(district, PrimitiveType.Cube, "RecoveryUpper", new Vector3(0f, 2.5f, -0.4f), new Vector3(6.6f, 1.4f, 3.8f), _glass);
        CreatePrimitive(district, PrimitiveType.Cube, "RecoverySpaWall", new Vector3(0f, 2.1f, 2.4f), new Vector3(5.6f, 1.8f, 0.08f), _glass);

        CreateEntryPortal(district, "RecoveryPortal", new Vector3(0f, 0f, 3.2f), 5.6f, 4.8f, 2.0f, _cyan, _white);
        CreatePoolCourt(district, "RecoveryPoolCourt", new Vector3(0f, 0f, -4.6f), 7.2f, 4.0f, _glass, _cyan);
        CreateRibbedRoof(district, "RecoveryRoof", new Vector3(0f, 0f, -0.4f), 5.8f, 3.8f, 3.6f, _white);
    }

    private static void CreateCoachDistrictWorld(Transform root)
    {
        var district = new GameObject("CoachDistrictWorld").transform;
        district.SetParent(root, false);
        district.localPosition = new Vector3(-22.8f, 0f, -11.2f);

        CreatePrimitive(district, PrimitiveType.Cube, "CoachBase", new Vector3(0f, 0.82f, 0f), new Vector3(6.8f, 1.64f, 4.8f), _concrete);
        CreatePrimitive(district, PrimitiveType.Cube, "CoachStudio", new Vector3(0f, 2.2f, -0.2f), new Vector3(5.2f, 1.2f, 3.4f), _blue);
        CreatePrimitive(district, PrimitiveType.Cube, "CoachWindow", new Vector3(0f, 2.0f, 2.3f), new Vector3(4.2f, 1.4f, 0.08f), _glass);

        CreateEntryPortal(district, "CoachPortal", new Vector3(0f, 0f, 3.0f), 4.8f, 4.2f, 1.8f, _blue, _gold);
        CreateObservationDeck(district, "CoachDeck", new Vector3(0f, 0f, -4.0f), 5.0f, 2.2f, 1.8f, _white);
        CreateAntennaCluster(district, "CoachAntenna", new Vector3(0f, 0f, -1.0f), 3, 4.8f, _blue);
    }

    private static void CreateNutritionDistrictWorld(Transform root)
    {
        var district = new GameObject("NutritionDistrictWorld").transform;
        district.SetParent(root, false);
        district.localPosition = new Vector3(18f, 0f, -10.4f);

        CreatePrimitive(district, PrimitiveType.Cube, "NutritionBase", new Vector3(0f, 0.85f, 0f), new Vector3(6.8f, 1.7f, 4.8f), _white);
        CreatePrimitive(district, PrimitiveType.Cube, "NutritionCafe", new Vector3(0f, 2.1f, -0.2f), new Vector3(5.2f, 1.1f, 3.6f), _grass);
        CreatePrimitive(district, PrimitiveType.Cube, "NutritionWindow", new Vector3(0f, 1.95f, 2.3f), new Vector3(4.4f, 1.3f, 0.08f), _glass);

        CreateEntryPortal(district, "NutritionPortal", new Vector3(0f, 0f, 3.0f), 4.8f, 4.0f, 1.8f, _grass, _gold);
        CreateTerraceFurniture(district, "NutritionFurniture", new Vector3(0f, 0f, -3.6f), 4, _white, _gold);
        CreateDisplayCanopy(district, "NutritionCanopy", new Vector3(0f, 0f, -4.6f), 5.4f, 3.6f, 1.8f, _gold, _grass);
    }

    private static void CreateTravelDistrictWorld(Transform root)
    {
        var district = new GameObject("TravelDistrictWorld").transform;
        district.SetParent(root, false);
        district.localPosition = new Vector3(0f, 0f, 2.8f);

        CreatePrimitive(district, PrimitiveType.Cube, "TravelBase", new Vector3(0f, 0.9f, 0f), new Vector3(8.8f, 1.8f, 5.6f), _dark);
        CreatePrimitive(district, PrimitiveType.Cube, "TravelHall", new Vector3(0f, 2.6f, -0.2f), new Vector3(7.0f, 1.6f, 4.0f), _metal);
        CreatePrimitive(district, PrimitiveType.Cube, "TravelWindow", new Vector3(0f, 2.4f, 2.7f), new Vector3(6.0f, 1.8f, 0.08f), _glass);

        CreateEntryPortal(district, "TravelPortal", new Vector3(0f, 0f, 3.8f), 6.4f, 4.8f, 2.2f, _metal, _cyan);
        CreateTransitPads(district, "TravelPads", new Vector3(0f, 0f, -5.2f), 3, _gold, _white);
        CreateTechCanopy(district, "TravelCanopy", new Vector3(0f, 0f, -4.8f), 7.0f, 4.2f, 2.0f, _cyan);
    }

    private static void CreateMediaDistrictWorld(Transform root)
    {
        var district = new GameObject("MediaDistrictWorld").transform;
        district.SetParent(root, false);
        district.localPosition = new Vector3(-11.8f, 0f, 4.0f);

        CreatePrimitive(district, PrimitiveType.Cube, "MediaBase", new Vector3(0f, 0.84f, 0f), new Vector3(6.6f, 1.68f, 4.8f), _dark);
        CreatePrimitive(district, PrimitiveType.Cube, "MediaHall", new Vector3(0f, 2.4f, -0.2f), new Vector3(5.2f, 1.4f, 3.6f), _blue);
        CreatePrimitive(district, PrimitiveType.Cube, "MediaGlass", new Vector3(0f, 2.2f, 2.4f), new Vector3(4.6f, 1.6f, 0.08f), _glass);

        CreateEntryPortal(district, "MediaPortal", new Vector3(0f, 0f, 3.0f), 4.8f, 4.4f, 1.8f, _blue, _red);
        CreateBroadcastTerrace(district, "MediaTerrace", new Vector3(0f, 0f, -4.0f), 5.4f, 2.6f, _white, _blue);
        CreateAntennaCluster(district, "MediaAntenna", new Vector3(0f, 0f, -0.8f), 4, 5.4f, _red);
    }

    private static void CreateCurtainWall(Transform root, string name, Vector3 localPosition, float width, float height, int columns, Material glass, Material mullion)
    {
        var wall = new GameObject(name).transform;
        wall.SetParent(root, false);
        wall.localPosition = localPosition;

        CreatePrimitive(wall, PrimitiveType.Cube, "GlassPlane", new Vector3(0f, height * 0.5f, 0f), new Vector3(width, height, 0.06f), glass);
        var spacing = width / columns;
        for (var i = 0; i <= columns; i++)
        {
            var x = -width * 0.5f + i * spacing;
            CreatePrimitive(wall, PrimitiveType.Cube, "MullionV", new Vector3(x, height * 0.5f, 0f), new Vector3(0.08f, height, 0.08f), mullion);
        }

        for (var row = 1; row <= 2; row++)
        {
            CreatePrimitive(wall, PrimitiveType.Cube, "MullionH", new Vector3(0f, row * height / 3f, 0f), new Vector3(width, 0.07f, 0.07f), mullion);
        }
    }

    private static void CreateEntryPortal(Transform root, string name, Vector3 localPosition, float width, float height, float depth, Material frame, Material glow)
    {
        var portal = new GameObject(name).transform;
        portal.SetParent(root, false);
        portal.localPosition = localPosition;

        CreatePrimitive(portal, PrimitiveType.Cube, "LeftLeg", new Vector3(-width * 0.5f, height * 0.5f, 0f), new Vector3(0.34f, height, depth), frame);
        CreatePrimitive(portal, PrimitiveType.Cube, "RightLeg", new Vector3(width * 0.5f, height * 0.5f, 0f), new Vector3(0.34f, height, depth), frame);
        CreatePrimitive(portal, PrimitiveType.Cube, "Header", new Vector3(0f, height + 0.20f, 0f), new Vector3(width + 0.34f, 0.38f, depth), frame);
        CreatePrimitive(portal, PrimitiveType.Cube, "GlowBar", new Vector3(0f, height - 0.32f, depth * 0.36f), new Vector3(width * 0.82f, 0.12f, 0.08f), glow);
        CreatePrimitive(portal, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.08f, depth * 0.16f), new Vector3(width * 0.92f, 0.04f, depth * 1.2f), _concrete);
        CreatePointLight(portal, "PortalGlow", new Vector3(0f, height - 0.18f, depth * 0.42f), ResolveAccentColor(glow), 1.15f, 7.5f);
    }

    private static void CreateObservationDeck(Transform root, string name, Vector3 localPosition, float width, float height, float depth, Material accent)
    {
        var deck = new GameObject(name).transform;
        deck.SetParent(root, false);
        deck.localPosition = localPosition;

        CreatePrimitive(deck, PrimitiveType.Cube, "DeckSlab", new Vector3(0f, height, 0f), new Vector3(width, 0.18f, depth), _dark);
        CreatePrimitive(deck, PrimitiveType.Cube, "DeckGlow", new Vector3(0f, height + 0.02f, depth * 0.32f), new Vector3(width * 0.82f, 0.05f, 0.08f), accent);

        for (var side = -1; side <= 1; side += 2)
        {
            CreatePrimitive(deck, PrimitiveType.Cube, "DeckSupport", new Vector3(side * (width * 0.44f), height * 0.5f, 0f), new Vector3(0.22f, height, 0.22f), _metal);
        }
    }

    private static void CreateRoofLantern(Transform root, string name, Vector3 localPosition, float width, float height, float depth, Material lantern)
    {
        var roof = new GameObject(name).transform;
        roof.SetParent(root, false);
        roof.localPosition = localPosition;

        CreatePrimitive(roof, PrimitiveType.Cube, "RoofDisc", new Vector3(0f, height, 0f), new Vector3(width, 0.18f, depth), _dark);
        CreatePrimitive(roof, PrimitiveType.Cube, "Lantern", new Vector3(0f, height + 0.66f, 0f), new Vector3(width * 0.58f, 1.1f, depth * 0.44f), lantern);
        CreatePrimitive(roof, PrimitiveType.Cube, "LanternCap", new Vector3(0f, height + 1.3f, 0f), new Vector3(width * 0.42f, 0.12f, depth * 0.32f), _gold);
    }

    private static void CreateSponsorColonnade(Transform root, string name, Vector3 localPosition, int count, float spacing, float height, Material frame, Material accent)
    {
        var colonnade = new GameObject(name).transform;
        colonnade.SetParent(root, false);
        colonnade.localPosition = localPosition;

        for (var i = 0; i < count; i++)
        {
            var x = (i - (count - 1) * 0.5f) * spacing;
            CreatePrimitive(colonnade, PrimitiveType.Cube, "Column", new Vector3(x, height * 0.5f, 0f), new Vector3(0.18f, height, 0.18f), frame);
            CreatePrimitive(colonnade, PrimitiveType.Cube, "Tally", new Vector3(x, height - 0.4f, 0.22f), new Vector3(0.56f, 0.16f, 0.06f), accent);
        }

        CreatePrimitive(colonnade, PrimitiveType.Cube, "Beam", new Vector3(0f, height + 0.16f, 0f), new Vector3((count - 1) * spacing + 0.8f, 0.18f, 0.18f), accent);
    }

    private static void CreateTechCanopy(Transform root, string name, Vector3 localPosition, float width, float height, float depth, Material accent)
    {
        var canopy = new GameObject(name).transform;
        canopy.SetParent(root, false);
        canopy.localPosition = localPosition;

        CreatePrimitive(canopy, PrimitiveType.Cube, "Deck", new Vector3(0f, height, 0f), new Vector3(width, 0.16f, depth), _dark);
        CreatePrimitive(canopy, PrimitiveType.Cube, "Glow", new Vector3(0f, height - 0.12f, 0f), new Vector3(width * 0.78f, 0.05f, depth * 0.62f), accent);

        for (var side = -1; side <= 1; side += 2)
        {
            for (var i = -1; i <= 1; i++)
            {
                CreatePrimitive(canopy, PrimitiveType.Cube, "Post", new Vector3(i * (width * 0.28f), height * 0.5f, side * (depth * 0.42f)), new Vector3(0.12f, height, 0.12f), _metal);
            }
        }
    }

    private static void CreateDisplayCanopy(Transform root, string name, Vector3 localPosition, float width, float height, float depth, Material frame, Material accent)
    {
        var canopy = new GameObject(name).transform;
        canopy.SetParent(root, false);
        canopy.localPosition = localPosition;

        CreatePrimitive(canopy, PrimitiveType.Cube, "Top", new Vector3(0f, height, 0f), new Vector3(width, 0.16f, depth), frame);
        CreatePrimitive(canopy, PrimitiveType.Cube, "Inset", new Vector3(0f, height - 0.08f, 0f), new Vector3(width * 0.76f, 0.05f, depth * 0.56f), accent);
        CreatePrimitive(canopy, PrimitiveType.Cube, "Rear", new Vector3(0f, height * 0.5f, -depth * 0.48f), new Vector3(width, height, 0.12f), _dark);

        for (var side = -1; side <= 1; side += 2)
        {
            CreatePrimitive(canopy, PrimitiveType.Cube, "Post", new Vector3(side * (width * 0.42f), height * 0.5f, depth * 0.38f), new Vector3(0.14f, height, 0.14f), frame);
        }
    }

    private static void CreateTerraceFurniture(Transform root, string name, Vector3 localPosition, int sets, Material table, Material accent)
    {
        var furniture = new GameObject(name).transform;
        furniture.SetParent(root, false);
        furniture.localPosition = localPosition;

        for (var i = 0; i < sets; i++)
        {
            var x = (i - (sets - 1) * 0.5f) * 1.8f;
            CreatePrimitive(furniture, PrimitiveType.Cylinder, "Table", new Vector3(x, 0.48f, 0f), new Vector3(0.38f, 0.08f, 0.38f), table);
            CreatePrimitive(furniture, PrimitiveType.Cylinder, "TableStem", new Vector3(x, 0.24f, 0f), new Vector3(0.05f, 0.32f, 0.05f), _metal);
            CreatePrimitive(furniture, PrimitiveType.Cube, "ChairA", new Vector3(x - 0.46f, 0.28f, 0.34f), new Vector3(0.32f, 0.26f, 0.32f), accent);
            CreatePrimitive(furniture, PrimitiveType.Cube, "ChairB", new Vector3(x + 0.46f, 0.28f, -0.34f), new Vector3(0.32f, 0.26f, 0.32f), accent);
        }
    }

    private static void CreateAntennaCluster(Transform root, string name, Vector3 localPosition, int count, float height, Material accent)
    {
        var cluster = new GameObject(name).transform;
        cluster.SetParent(root, false);
        cluster.localPosition = localPosition;

        for (var i = 0; i < count; i++)
        {
            var x = (i - (count - 1) * 0.5f) * 0.8f;
            var mastHeight = height + i * 0.6f;
            CreatePrimitive(cluster, PrimitiveType.Cylinder, "Mast", new Vector3(x, mastHeight * 0.5f, 0f), new Vector3(0.06f, mastHeight, 0.06f), _metal);
            CreatePrimitive(cluster, PrimitiveType.Cube, "MastTally", new Vector3(x, mastHeight * 0.84f, 0f), new Vector3(0.62f, 0.12f, 0.12f), accent);
            CreatePrimitive(cluster, PrimitiveType.Sphere, "MastGlow", new Vector3(x, mastHeight + 0.34f, 0f), new Vector3(0.18f, 0.18f, 0.18f), accent);
        }
    }

    private static void CreateShowcasePlaza(Transform root, string name, Vector3 localPosition, float width, float depth, Material accentA, Material accentB)
    {
        var plaza = new GameObject(name).transform;
        plaza.SetParent(root, false);
        plaza.localPosition = localPosition;

        CreatePrimitive(plaza, PrimitiveType.Cube, "PlazaDeck", new Vector3(0f, 0.10f, 0f), new Vector3(width, 0.06f, depth), _concrete);
        CreatePrimitive(plaza, PrimitiveType.Cylinder, "FeatureDisc", new Vector3(0f, 0.14f, 0f), new Vector3(1.4f, 0.04f, 1.4f), accentA);
        CreatePrimitive(plaza, PrimitiveType.Cube, "LightRunA", new Vector3(0f, 0.13f, depth * 0.34f), new Vector3(width * 0.68f, 0.02f, 0.08f), accentA);
        CreatePrimitive(plaza, PrimitiveType.Cube, "LightRunB", new Vector3(0f, 0.13f, -depth * 0.34f), new Vector3(width * 0.68f, 0.02f, 0.08f), accentB);
        CreatePointLight(plaza, "ShowcaseLight", new Vector3(0f, 1.8f, 0f), ResolveAccentColor(accentA), 1.1f, 6.2f);
    }

    private static void CreateMemorialAxis(Transform root, string name, Vector3 localPosition, float width, float depth, Material accentA, Material accentB)
    {
        var axis = new GameObject(name).transform;
        axis.SetParent(root, false);
        axis.localPosition = localPosition;

        CreatePrimitive(axis, PrimitiveType.Cube, "AxisDeck", new Vector3(0f, 0.10f, 0f), new Vector3(width, 0.06f, depth), _concrete);
        CreatePrimitive(axis, PrimitiveType.Cube, "AxisStripe", new Vector3(0f, 0.13f, 0f), new Vector3(width * 0.72f, 0.02f, 0.10f), accentA);
        CreatePrimitive(axis, PrimitiveType.Cylinder, "HeroDisc", new Vector3(0f, 0.22f, 0f), new Vector3(0.92f, 0.08f, 0.92f), accentB);
        CreatePrimitive(axis, PrimitiveType.Cylinder, "HeroStem", new Vector3(0f, 1.0f, 0f), new Vector3(0.08f, 1.6f, 0.08f), _metal);
        CreatePrimitive(axis, PrimitiveType.Sphere, "HeroBeacon", new Vector3(0f, 1.9f, 0f), new Vector3(0.32f, 0.32f, 0.32f), accentA);
    }

    private static void CreateTrainingYard(Transform root, string name, Vector3 localPosition, float width, float depth, Material accentA, Material accentB)
    {
        var yard = new GameObject(name).transform;
        yard.SetParent(root, false);
        yard.localPosition = localPosition;

        CreatePrimitive(yard, PrimitiveType.Cube, "YardDeck", new Vector3(0f, 0.10f, 0f), new Vector3(width, 0.06f, depth), _dark);
        for (var i = 0; i < 3; i++)
        {
            var x = (i - 1) * 1.8f;
            CreatePrimitive(yard, PrimitiveType.Cube, "Sled", new Vector3(x, 0.26f, 0f), new Vector3(0.72f, 0.18f, 1.18f), accentA);
            CreatePrimitive(yard, PrimitiveType.Cube, "SledHandleA", new Vector3(x - 0.22f, 0.62f, -0.44f), new Vector3(0.08f, 0.62f, 0.08f), accentB);
            CreatePrimitive(yard, PrimitiveType.Cube, "SledHandleB", new Vector3(x + 0.22f, 0.62f, -0.44f), new Vector3(0.08f, 0.62f, 0.08f), accentB);
        }
    }

    private static void CreateRibbedRoof(Transform root, string name, Vector3 localPosition, float width, float height, float depth, Material rib)
    {
        var roof = new GameObject(name).transform;
        roof.SetParent(root, false);
        roof.localPosition = localPosition;

        CreatePrimitive(roof, PrimitiveType.Cube, "RoofPlane", new Vector3(0f, height, 0f), new Vector3(width, 0.16f, depth), _dark);
        for (var i = -3; i <= 3; i++)
        {
            CreatePrimitive(roof, PrimitiveType.Cube, "Rib", new Vector3(i * (width * 0.12f), height + 0.18f, 0f), new Vector3(0.12f, 0.42f, depth * 0.88f), rib);
        }
    }

    private static void CreatePoolCourt(Transform root, string name, Vector3 localPosition, float width, float depth, Material water, Material accent)
    {
        var court = new GameObject(name).transform;
        court.SetParent(root, false);
        court.localPosition = localPosition;

        CreatePrimitive(court, PrimitiveType.Cube, "CourtDeck", new Vector3(0f, 0.10f, 0f), new Vector3(width, 0.06f, depth), _concrete);
        CreatePrimitive(court, PrimitiveType.Cube, "Pool", new Vector3(0f, 0.16f, 0f), new Vector3(width * 0.62f, 0.08f, depth * 0.56f), water);
        CreatePrimitive(court, PrimitiveType.Cube, "PoolTrim", new Vector3(0f, 0.19f, 0f), new Vector3(width * 0.70f, 0.02f, depth * 0.64f), accent);
        CreatePointLight(court, "PoolGlow", new Vector3(0f, 1.4f, 0f), ResolveAccentColor(accent), 0.9f, 5.0f);
    }

    private static void CreateTransitPads(Transform root, string name, Vector3 localPosition, int count, Material accentA, Material accentB)
    {
        var pads = new GameObject(name).transform;
        pads.SetParent(root, false);
        pads.localPosition = localPosition;

        for (var i = 0; i < count; i++)
        {
            var x = (i - (count - 1) * 0.5f) * 2.1f;
            CreatePrimitive(pads, PrimitiveType.Cylinder, "PadDisc", new Vector3(x, 0.14f, 0f), new Vector3(0.82f, 0.08f, 0.82f), i % 2 == 0 ? accentA : accentB);
            CreatePrimitive(pads, PrimitiveType.Cylinder, "PadCore", new Vector3(x, 0.22f, 0f), new Vector3(0.42f, 0.05f, 0.42f), _dark);
        }
    }

    private static void CreateBroadcastTerrace(Transform root, string name, Vector3 localPosition, float width, float depth, Material accentA, Material accentB)
    {
        var terrace = new GameObject(name).transform;
        terrace.SetParent(root, false);
        terrace.localPosition = localPosition;

        CreatePrimitive(terrace, PrimitiveType.Cube, "TerraceDeck", new Vector3(0f, 0.10f, 0f), new Vector3(width, 0.06f, depth), _concrete);
        CreatePrimitive(terrace, PrimitiveType.Cube, "DeskA", new Vector3(-1.2f, 0.42f, 0f), new Vector3(1.4f, 0.32f, 0.82f), accentA);
        CreatePrimitive(terrace, PrimitiveType.Cube, "DeskB", new Vector3(1.2f, 0.42f, 0f), new Vector3(1.4f, 0.32f, 0.82f), accentA);
        CreatePrimitive(terrace, PrimitiveType.Cube, "CamRail", new Vector3(0f, 1.1f, -depth * 0.38f), new Vector3(width * 0.72f, 0.08f, 0.08f), accentB);
    }

    private static void CreateDistrictArcade(Transform root, string name, Vector3 localPosition, int count, float spacing, float height, float thickness, Material column, Material beam)
    {
        var arcade = new GameObject(name).transform;
        arcade.SetParent(root, false);
        arcade.localPosition = localPosition;

        for (var i = 0; i < count; i++)
        {
            var x = (i - (count - 1) * 0.5f) * spacing;
            CreatePrimitive(arcade, PrimitiveType.Cube, "Column", new Vector3(x, height * 0.5f, 0f), new Vector3(thickness, height, thickness), column);
        }

        CreatePrimitive(arcade, PrimitiveType.Cube, "Beam", new Vector3(0f, height + 0.16f, 0f), new Vector3((count - 1) * spacing + 1.0f, 0.22f, thickness), beam);
    }
}
