using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusLifestyleWorld(Transform root)
    {
        CreateCampusPlayersLounge(root);
        CreateCampusFoodCourt(root);
        CreateCampusParkAxes(root);
        CreateCampusFitnessCorners(root);
        CreateCampusClubHouse(root);
        CreateCampusMediaGarden(root);
        CreateCampusRecoveryGarden(root);
        CreateCampusNightMarket(root);
        CreateCampusReflectionRun(root);
    }

    private static void CreateCampusPlayersLounge(Transform root)
    {
        var lounge = new GameObject("CampusPlayersLoungeWorld").transform;
        lounge.SetParent(root, false);
        lounge.localPosition = new Vector3(8.6f, 0f, -8.8f);

        CreatePrimitive(lounge, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.12f, 0f), new Vector3(9.6f, 0.06f, 6.0f), _concrete);
        CreatePrimitive(lounge, PrimitiveType.Cube, "PergolaTop", new Vector3(0f, 2.8f, -0.4f), new Vector3(8.4f, 0.12f, 4.8f), _dark);

        for (var i = -2; i <= 2; i++)
        {
            CreatePrimitive(lounge, PrimitiveType.Cube, "PergolaPostA", new Vector3(i * 1.8f, 1.4f, -1.9f), new Vector3(0.10f, 2.8f, 0.10f), _metal);
            CreatePrimitive(lounge, PrimitiveType.Cube, "PergolaPostB", new Vector3(i * 1.8f, 1.4f, 1.9f), new Vector3(0.10f, 2.8f, 0.10f), _metal);
        }

        CreateSeatingCluster(lounge, "SeatClusterA", new Vector3(-2.4f, 0f, -0.6f), _blue, _white);
        CreateSeatingCluster(lounge, "SeatClusterB", new Vector3(2.2f, 0f, -0.2f), _red, _gold);
        CreateSeatingCluster(lounge, "SeatClusterC", new Vector3(0f, 0f, 1.6f), _cyan, _white);
        CreatePrimitive(lounge, PrimitiveType.Cube, "LoungeGlowLine", new Vector3(0f, 0.15f, 2.2f), new Vector3(7.8f, 0.02f, 0.10f), _gold);
    }

    private static void CreateCampusFoodCourt(Transform root)
    {
        var foodCourt = new GameObject("CampusFoodCourtWorld").transform;
        foodCourt.SetParent(root, false);
        foodCourt.localPosition = new Vector3(-8.8f, 0f, -13.2f);

        CreatePrimitive(foodCourt, PrimitiveType.Cube, "CourtDeck", new Vector3(0f, 0.10f, 0f), new Vector3(11.8f, 0.06f, 6.6f), _concrete);

        for (var i = 0; i < 5; i++)
        {
            var x = -4.2f + i * 2.1f;
            CreateFoodBooth(foodCourt, $"FoodBooth_{i}", new Vector3(x, 0f, -1.4f), i % 2 == 0 ? _gold : _cyan);
        }

        for (var i = 0; i < 4; i++)
        {
            var x = -3.6f + i * 2.4f;
            CreateCafeTable(foodCourt, $"CafeTable_{i}", new Vector3(x, 0f, 2.0f), i % 2 == 0 ? _white : _gold);
        }

        CreatePrimitive(foodCourt, PrimitiveType.Cube, "CourtBanner", new Vector3(0f, 3.2f, -2.7f), new Vector3(8.6f, 0.18f, 0.08f), _red);
    }

    private static void CreateCampusParkAxes(Transform root)
    {
        var park = new GameObject("CampusParkAxesWorld").transform;
        park.SetParent(root, false);
        park.localPosition = Vector3.zero;

        CreatePrimitive(park, PrimitiveType.Cube, "AxisNorthSouth", new Vector3(0f, 0.09f, 12.2f), new Vector3(2.2f, 0.04f, 13.6f), _dark);
        CreatePrimitive(park, PrimitiveType.Cube, "AxisWestEast", new Vector3(-10.2f, 0.09f, 4.4f), new Vector3(13.6f, 0.04f, 2.0f), _dark);
        CreatePrimitive(park, PrimitiveType.Cube, "AxisGlowA", new Vector3(0f, 0.12f, 12.2f), new Vector3(1.4f, 0.02f, 12.0f), _cyan);
        CreatePrimitive(park, PrimitiveType.Cube, "AxisGlowB", new Vector3(-10.2f, 0.12f, 4.4f), new Vector3(12.0f, 0.02f, 1.2f), _gold);

        for (var i = 0; i < 6; i++)
        {
            var z = 6.2f + i * 2.2f;
            CreateParkBench(park, $"ParkBench_{i}", new Vector3(3.2f, 0f, z), 90f, i % 2 == 0 ? _white : _cyan);
        }

        CreateTreeCluster(park, "ParkTreesA", new Vector3(-15.2f, 0f, 11.8f), 4, _cyan);
        CreateTreeCluster(park, "ParkTreesB", new Vector3(12.2f, 0f, 18.2f), 4, _gold);
        CreateTreeCluster(park, "ParkTreesC", new Vector3(-5.0f, 0f, 20.8f), 5, _white);
    }

    private static void CreateCampusFitnessCorners(Transform root)
    {
        var fitness = new GameObject("CampusFitnessCornersWorld").transform;
        fitness.SetParent(root, false);
        fitness.localPosition = Vector3.zero;

        CreateFitnessStation(fitness, "FitnessCornerWest", new Vector3(-26.0f, 0f, -16.0f), _red);
        CreateFitnessStation(fitness, "FitnessCornerEast", new Vector3(25.0f, 0f, -15.0f), _blue);
        CreateFitnessStation(fitness, "FitnessCornerSouth", new Vector3(10.0f, 0f, 24.0f), _gold);
    }

    private static void CreateCampusClubHouse(Transform root)
    {
        var club = new GameObject("CampusClubHouseWorld").transform;
        club.SetParent(root, false);
        club.localPosition = new Vector3(-4.0f, 0f, -4.2f);

        CreatePrimitive(club, PrimitiveType.Cube, "ClubDeck", new Vector3(0f, 0.12f, 0f), new Vector3(7.4f, 0.06f, 4.6f), _concrete);
        CreatePrimitive(club, PrimitiveType.Cube, "ClubBar", new Vector3(0f, 0.72f, -1.2f), new Vector3(4.2f, 0.86f, 1.2f), _dark);
        CreatePrimitive(club, PrimitiveType.Cube, "ClubBackdrop", new Vector3(0f, 1.8f, -1.8f), new Vector3(4.6f, 1.6f, 0.10f), _blue);
        CreatePrimitive(club, PrimitiveType.Cube, "ClubGlow", new Vector3(0f, 1.8f, -1.72f), new Vector3(3.4f, 0.18f, 0.06f), _gold);
        CreateSeatingCluster(club, "ClubSeatA", new Vector3(-2.0f, 0f, 1.0f), _red, _white);
        CreateSeatingCluster(club, "ClubSeatB", new Vector3(2.0f, 0f, 1.2f), _cyan, _white);
    }

    private static void CreateCampusMediaGarden(Transform root)
    {
        var garden = new GameObject("CampusMediaGardenWorld").transform;
        garden.SetParent(root, false);
        garden.localPosition = new Vector3(-14.8f, 0f, 12.6f);

        CreatePrimitive(garden, PrimitiveType.Cube, "GardenDeck", new Vector3(0f, 0.10f, 0f), new Vector3(7.6f, 0.06f, 4.8f), _concrete);
        CreatePrimitive(garden, PrimitiveType.Cube, "Backdrop", new Vector3(0f, 2.0f, -1.8f), new Vector3(5.8f, 2.8f, 0.08f), _dark);
        CreatePrimitive(garden, PrimitiveType.Cube, "BackdropGlow", new Vector3(0f, 2.0f, -1.72f), new Vector3(4.2f, 0.20f, 0.06f), _cyan);
        CreatePrimitive(garden, PrimitiveType.Cube, "Desk", new Vector3(0f, 0.72f, 0.8f), new Vector3(2.8f, 0.42f, 0.92f), _white);
        CreatePrimitive(garden, PrimitiveType.Cylinder, "MicStand", new Vector3(-1.0f, 1.2f, 0.7f), new Vector3(0.05f, 1.1f, 0.05f), _metal);
        CreatePrimitive(garden, PrimitiveType.Cylinder, "MicStand", new Vector3(1.0f, 1.2f, 0.7f), new Vector3(0.05f, 1.1f, 0.05f), _metal);
    }

    private static void CreateCampusRecoveryGarden(Transform root)
    {
        var garden = new GameObject("CampusRecoveryGardenWorld").transform;
        garden.SetParent(root, false);
        garden.localPosition = new Vector3(19.4f, 0f, -18.0f);

        CreatePrimitive(garden, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.10f, 0f), new Vector3(8.0f, 0.06f, 5.2f), _concrete);
        CreatePrimitive(garden, PrimitiveType.Cube, "WaterAxis", new Vector3(0f, 0.14f, 0f), new Vector3(4.8f, 0.08f, 0.82f), _glass);
        CreatePlanter(garden, "PlanterA", new Vector3(-2.2f, 0f, 1.6f), _cyan);
        CreatePlanter(garden, "PlanterB", new Vector3(2.2f, 0f, -1.6f), _gold);
        CreateParkBench(garden, "BenchA", new Vector3(-2.4f, 0f, -1.8f), 32f, _white);
        CreateParkBench(garden, "BenchB", new Vector3(2.4f, 0f, 1.8f), -148f, _white);
    }

    private static void CreateCampusNightMarket(Transform root)
    {
        var market = new GameObject("CampusNightMarketWorld").transform;
        market.SetParent(root, false);
        market.localPosition = new Vector3(2.8f, 0f, -21.2f);

        CreatePrimitive(market, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.10f, 0f), new Vector3(10.2f, 0.06f, 4.4f), _dark);
        for (var i = 0; i < 4; i++)
        {
            var x = -3.6f + i * 2.4f;
            CreateNightBooth(market, $"NightBooth_{i}", new Vector3(x, 0f, 0f), i % 2 == 0 ? _gold : _cyan);
        }

        CreatePrimitive(market, PrimitiveType.Cube, "StringerA", new Vector3(0f, 3.0f, -1.6f), new Vector3(8.6f, 0.06f, 0.06f), _white);
        CreatePrimitive(market, PrimitiveType.Cube, "StringerB", new Vector3(0f, 3.0f, 1.6f), new Vector3(8.6f, 0.06f, 0.06f), _white);
    }

    private static void CreateCampusReflectionRun(Transform root)
    {
        var reflectionRun = new GameObject("CampusReflectionRunWorld").transform;
        reflectionRun.SetParent(root, false);
        reflectionRun.localPosition = new Vector3(0f, 0f, 1.2f);

        CreatePrimitive(reflectionRun, PrimitiveType.Cube, "Runway", new Vector3(0f, 0.09f, 0f), new Vector3(2.2f, 0.04f, 12.6f), _dark);
        CreatePrimitive(reflectionRun, PrimitiveType.Cube, "CenterGlow", new Vector3(0f, 0.12f, 0f), new Vector3(1.2f, 0.02f, 11.4f), _cyan);
        for (var i = 0; i < 6; i++)
        {
            var z = -5.4f + i * 2.2f;
            CreatePrimitive(reflectionRun, PrimitiveType.Cube, "Marker", new Vector3(0f, 0.13f, z), new Vector3(1.8f, 0.02f, 0.10f), i % 2 == 0 ? _gold : _white);
        }
    }

    private static void CreateSeatingCluster(Transform root, string name, Vector3 localPosition, Material seat, Material accent)
    {
        var cluster = new GameObject(name).transform;
        cluster.SetParent(root, false);
        cluster.localPosition = localPosition;

        CreatePrimitive(cluster, PrimitiveType.Cube, "Sofa", new Vector3(0f, 0.34f, 0f), new Vector3(1.8f, 0.42f, 0.78f), seat);
        CreatePrimitive(cluster, PrimitiveType.Cube, "Back", new Vector3(0f, 0.72f, -0.28f), new Vector3(1.8f, 0.34f, 0.10f), seat);
        CreatePrimitive(cluster, PrimitiveType.Cylinder, "Table", new Vector3(0f, 0.28f, 0.96f), new Vector3(0.36f, 0.08f, 0.36f), accent);
        CreatePrimitive(cluster, PrimitiveType.Cylinder, "TableStem", new Vector3(0f, 0.16f, 0.96f), new Vector3(0.05f, 0.22f, 0.05f), _metal);
    }

    private static void CreateFoodBooth(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var booth = new GameObject(name).transform;
        booth.SetParent(root, false);
        booth.localPosition = localPosition;

        CreatePrimitive(booth, PrimitiveType.Cube, "Counter", new Vector3(0f, 0.56f, 0f), new Vector3(1.8f, 0.72f, 1.0f), _white);
        CreatePrimitive(booth, PrimitiveType.Cube, "Canopy", new Vector3(0f, 1.52f, 0f), new Vector3(2.0f, 0.12f, 1.2f), accent);
        CreatePrimitive(booth, PrimitiveType.Cube, "Rear", new Vector3(0f, 1.0f, -0.42f), new Vector3(1.8f, 1.3f, 0.08f), _dark);
        for (var i = 0; i < 3; i++)
        {
            var x = (i - 1) * 0.38f;
            CreatePrimitive(booth, PrimitiveType.Cylinder, "Bottle", new Vector3(x, 1.0f, -0.28f), new Vector3(0.10f, 0.24f, 0.10f), i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreateCafeTable(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var table = new GameObject(name).transform;
        table.SetParent(root, false);
        table.localPosition = localPosition;

        CreatePrimitive(table, PrimitiveType.Cylinder, "Top", new Vector3(0f, 0.42f, 0f), new Vector3(0.42f, 0.08f, 0.42f), _white);
        CreatePrimitive(table, PrimitiveType.Cylinder, "Stem", new Vector3(0f, 0.18f, 0f), new Vector3(0.06f, 0.32f, 0.06f), _metal);
        CreatePrimitive(table, PrimitiveType.Cube, "ChairA", new Vector3(-0.52f, 0.22f, 0.22f), new Vector3(0.28f, 0.22f, 0.28f), accent);
        CreatePrimitive(table, PrimitiveType.Cube, "ChairB", new Vector3(0.52f, 0.22f, -0.22f), new Vector3(0.28f, 0.22f, 0.28f), accent);
    }

    private static void CreateParkBench(Transform root, string name, Vector3 localPosition, float yRotation, Material accent)
    {
        var benchPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Bench_Modern_Park");
        if (benchPrefab != null)
        {
            var bInst = Object.Instantiate(benchPrefab, root, false);
            bInst.name = name;
            bInst.transform.localPosition = localPosition;
            bInst.transform.localRotation = Quaternion.Euler(0f, yRotation, 0f);
            bInst.transform.localScale = Vector3.one * 1.0f;
        }
        else
        {
            var bench = new GameObject(name).transform;
            bench.SetParent(root, false);
            bench.localPosition = localPosition;
            bench.localRotation = Quaternion.Euler(0f, yRotation, 0f);

            CreatePrimitive(bench, PrimitiveType.Cube, "Seat", new Vector3(0f, 0.28f, 0f), new Vector3(1.4f, 0.14f, 0.42f), accent);
            CreatePrimitive(bench, PrimitiveType.Cube, "Back", new Vector3(0f, 0.62f, -0.16f), new Vector3(1.4f, 0.30f, 0.08f), accent);
            CreatePrimitive(bench, PrimitiveType.Cube, "LegA", new Vector3(-0.52f, 0.14f, 0f), new Vector3(0.08f, 0.28f, 0.08f), _metal);
            CreatePrimitive(bench, PrimitiveType.Cube, "LegB", new Vector3(0.52f, 0.14f, 0f), new Vector3(0.08f, 0.28f, 0.08f), _metal);
        }
    }

    private static void CreateFitnessStation(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var station = new GameObject(name).transform;
        station.SetParent(root, false);
        station.localPosition = localPosition;

        CreatePrimitive(station, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.10f, 0f), new Vector3(5.6f, 0.06f, 3.4f), _concrete);

        var rackPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Squat_Rack_Olympic");
        if (rackPrefab != null)
        {
            var rackInst = Object.Instantiate(rackPrefab, station, false);
            rackInst.name = "OlympicSquatRack";
            rackInst.transform.localPosition = new Vector3(-1.4f, 0.10f, 0f);
            rackInst.transform.localRotation = Quaternion.Euler(0f, 90f, 0f);
        }
        else
        {
            CreatePrimitive(station, PrimitiveType.Cube, "RigA", new Vector3(-1.6f, 1.2f, 0f), new Vector3(0.12f, 2.4f, 0.12f), _metal);
            CreatePrimitive(station, PrimitiveType.Cube, "RigB", new Vector3(1.6f, 1.2f, 0f), new Vector3(0.12f, 2.4f, 0.12f), _metal);
            CreatePrimitive(station, PrimitiveType.Cube, "RigTop", new Vector3(0f, 2.34f, 0f), new Vector3(3.4f, 0.12f, 0.12f), accent);
        }

        var tmPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Treadmill_Woodway_Curved");
        if (tmPrefab != null)
        {
            var tmInst = Object.Instantiate(tmPrefab, station, false);
            tmInst.name = "CurvedRunningTreadmill";
            tmInst.transform.localPosition = new Vector3(1.4f, 0.10f, 0f);
            tmInst.transform.localRotation = Quaternion.Euler(0f, -90f, 0f);
        }
        else
        {
            CreatePrimitive(station, PrimitiveType.Cube, "BarA", new Vector3(0f, 1.8f, -0.8f), new Vector3(2.6f, 0.10f, 0.10f), _white);
            CreatePrimitive(station, PrimitiveType.Cube, "BarB", new Vector3(0f, 1.2f, 0.8f), new Vector3(2.0f, 0.10f, 0.10f), _white);
        }
    }

    private static void CreateNightBooth(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var booth = new GameObject(name).transform;
        booth.SetParent(root, false);
        booth.localPosition = localPosition;

        CreatePrimitive(booth, PrimitiveType.Cube, "Counter", new Vector3(0f, 0.50f, 0f), new Vector3(1.8f, 0.62f, 1.0f), _dark);
        CreatePrimitive(booth, PrimitiveType.Cube, "Roof", new Vector3(0f, 1.44f, 0f), new Vector3(2.0f, 0.12f, 1.2f), accent);
        CreatePrimitive(booth, PrimitiveType.Cube, "GlowBand", new Vector3(0f, 1.14f, 0.46f), new Vector3(1.2f, 0.10f, 0.06f), _gold);
        CreatePointLight(booth, "BoothLight", new Vector3(0f, 1.2f, 0.3f), ResolveAccentColor(accent), 0.8f, 4.0f);
    }
}
