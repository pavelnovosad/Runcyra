using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusInfrastructureWorld(Transform root)
    {
        CreateCampusOuterRoadGrid(root);
        CreateCampusPracticeDomes(root);
        CreateCampusParkingStructure(root);
        CreateCampusServiceBridge(root);
        CreateCampusMetroGateway(root);
        CreateCampusSkylineDistrict(root);
    }

    private static void CreateStadiumInfrastructureWorld(Transform root)
    {
        CreateStadiumOuterRingRoad(root);
        CreateStadiumPracticeCompound(root);
        CreateStadiumLoadingYards(root);
        CreateStadiumPedestrianBridges(root);
        CreateStadiumTransitGateway(root);
        CreateStadiumSupportTowers(root);
    }

    private static void CreateCampusOuterRoadGrid(Transform root)
    {
        var roads = new GameObject("CampusOuterRoadGrid").transform;
        roads.SetParent(root, false);

        CreatePrimitive(roads, PrimitiveType.Cube, "NorthRoad", new Vector3(0f, 0.03f, -45f), new Vector3(96f, 0.05f, 5.4f), _dark);
        CreatePrimitive(roads, PrimitiveType.Cube, "SouthRoad", new Vector3(0f, 0.03f, 48f), new Vector3(96f, 0.05f, 5.4f), _dark);
        CreatePrimitive(roads, PrimitiveType.Cube, "WestRoad", new Vector3(-49f, 0.03f, 0f), new Vector3(5.4f, 0.05f, 86f), _dark);
        CreatePrimitive(roads, PrimitiveType.Cube, "EastRoad", new Vector3(49f, 0.03f, 0f), new Vector3(5.4f, 0.05f, 86f), _dark);

        for (var i = -8; i <= 8; i++)
        {
            CreatePrimitive(roads, PrimitiveType.Cube, "NorthLaneMark", new Vector3(i * 5.2f, 0.08f, -45f), new Vector3(2.2f, 0.02f, 0.12f), _white);
            CreatePrimitive(roads, PrimitiveType.Cube, "SouthLaneMark", new Vector3(i * 5.2f, 0.08f, 48f), new Vector3(2.2f, 0.02f, 0.12f), _white);
        }
    }

    private static void CreateCampusPracticeDomes(Transform root)
    {
        var domes = new GameObject("CampusPracticeDomes").transform;
        domes.SetParent(root, false);

        CreatePracticeDome(domes, new Vector3(-32f, 0f, -34f), new Vector3(11f, 5.2f, 8f), _cyan);
        CreatePracticeDome(domes, new Vector3(32f, 0f, -34f), new Vector3(11f, 5.2f, 8f), _gold);
    }

    private static void CreateCampusParkingStructure(Transform root)
    {
        var structure = new GameObject("CampusParkingStructure").transform;
        structure.SetParent(root, false);

        CreatePrimitive(structure, PrimitiveType.Cube, "Base", new Vector3(-42f, 4.6f, 30f), new Vector3(12f, 9.2f, 16f), _white);
        CreatePrimitive(structure, PrimitiveType.Cube, "Ramp", new Vector3(-35.8f, 2.1f, 35.2f), new Vector3(3.8f, 0.22f, 10.6f), _dark, Quaternion.Euler(18f, 0f, 0f));
        for (var level = 0; level < 3; level++)
        {
            CreatePrimitive(structure, PrimitiveType.Cube, "Slab", new Vector3(-42f, 1.4f + level * 2.6f, 30f), new Vector3(11.2f, 0.14f, 15.2f), _dark);
        }
        CreatePrimitive(structure, PrimitiveType.Cube, "HeaderGlow", new Vector3(-42f, 8.8f, 38.1f), new Vector3(8f, 0.10f, 0.08f), _cyan);
    }

    private static void CreateCampusServiceBridge(Transform root)
    {
        var bridge = new GameObject("CampusServiceBridge").transform;
        bridge.SetParent(root, false);

        CreatePrimitive(bridge, PrimitiveType.Cube, "Span", new Vector3(0f, 7.2f, -38.4f), new Vector3(18f, 0.20f, 3.0f), _white);
        CreatePrimitive(bridge, PrimitiveType.Cube, "Inset", new Vector3(0f, 7.12f, -38.4f), new Vector3(14.6f, 0.06f, 2.2f), _glass);
        CreatePrimitive(bridge, PrimitiveType.Cylinder, "LegA", new Vector3(-6.2f, 3.6f, -38.4f), new Vector3(0.18f, 7.2f, 0.18f), _metal);
        CreatePrimitive(bridge, PrimitiveType.Cylinder, "LegB", new Vector3(6.2f, 3.6f, -38.4f), new Vector3(0.18f, 7.2f, 0.18f), _metal);
    }

    private static void CreateCampusMetroGateway(Transform root)
    {
        var gateway = new GameObject("CampusMetroGateway").transform;
        gateway.SetParent(root, false);

        CreatePrimitive(gateway, PrimitiveType.Cube, "Plaza", new Vector3(37f, 0.08f, 34f), new Vector3(10f, 0.06f, 10f), _concrete);
        CreatePrimitive(gateway, PrimitiveType.Cylinder, "Core", new Vector3(37f, 3.8f, 34f), new Vector3(2.4f, 7.6f, 2.4f), _glass);
        CreatePrimitive(gateway, PrimitiveType.Cylinder, "Cap", new Vector3(37f, 7.9f, 34f), new Vector3(3.2f, 0.18f, 3.2f), _gold);
        CreatePrimitive(gateway, PrimitiveType.Cube, "EntryShaft", new Vector3(37f, 0.7f, 30.8f), new Vector3(2.6f, 1.2f, 4.4f), _dark);
    }

    private static void CreateCampusSkylineDistrict(Transform root)
    {
        var skyline = new GameObject("CampusSkylineDistrict").transform;
        skyline.SetParent(root, false);

        for (var i = 0; i < 6; i++)
        {
            var x = -18f + i * 7.2f;
            var height = 14f + (i % 3) * 4f;
            CreatePrimitive(skyline, PrimitiveType.Cube, "Tower", new Vector3(x, height * 0.5f, -55f), new Vector3(4.4f, height, 4.0f), i % 2 == 0 ? _white : _dark);
            CreatePrimitive(skyline, PrimitiveType.Cube, "TowerGlass", new Vector3(x, height * 0.52f, -52.96f), new Vector3(3.2f, height * 0.72f, 0.08f), _glass);
        }
    }

    private static void CreateStadiumOuterRingRoad(Transform root)
    {
        var road = new GameObject("StadiumOuterRingRoad").transform;
        road.SetParent(root, false);

        CreatePrimitive(road, PrimitiveType.Cylinder, "RingRoad", new Vector3(0f, 0.030f, 42f), new Vector3(150f, 0.012f, 150f), _dark);
        CreatePrimitive(road, PrimitiveType.Cylinder, "RingInset", new Vector3(0f, 0.050f, 42f), new Vector3(131f, 0.010f, 131f), _white);
    }

    private static void CreateStadiumPracticeCompound(Transform root)
    {
        var compound = new GameObject("StadiumPracticeCompound").transform;
        compound.SetParent(root, false);

        CreatePrimitive(compound, PrimitiveType.Cube, "CompoundDeck", new Vector3(0f, 0.08f, -30.6f), new Vector3(14.2f, 0.06f, 5.2f), _concrete);
        CreatePrimitive(compound, PrimitiveType.Cube, "SprintLane", new Vector3(0f, 0.12f, -30.6f), new Vector3(12.0f, 0.03f, 1.4f), _track);
        CreatePrimitive(compound, PrimitiveType.Cube, "HurdleLane", new Vector3(0f, 0.12f, -32.4f), new Vector3(12.0f, 0.03f, 1.4f), _track);
        for (var i = -3; i <= 3; i++)
        {
            CreatePrimitive(compound, PrimitiveType.Cube, "HurdleMark", new Vector3(i * 1.6f, 0.46f, -32.4f), new Vector3(0.12f, 0.72f, 1.0f), _white);
        }
    }

    private static void CreateStadiumLoadingYards(Transform root)
    {
        var yard = new GameObject("StadiumLoadingYards").transform;
        yard.SetParent(root, false);

        CreatePrimitive(yard, PrimitiveType.Cube, "LoadingDeck", new Vector3(-27f, 0.04f, -24f), new Vector3(10f, 0.05f, 12f), _dark);
        CreatePrimitive(yard, PrimitiveType.Cube, "TrailerA", new Vector3(-29.6f, 1.4f, -24f), new Vector3(4.0f, 2.8f, 2.2f), _white);
        CreatePrimitive(yard, PrimitiveType.Cube, "TrailerB", new Vector3(-24.4f, 1.4f, -24f), new Vector3(4.0f, 2.8f, 2.2f), _cyan);
        CreatePrimitive(yard, PrimitiveType.Cube, "DockCanopy", new Vector3(-27f, 3.6f, -18.2f), new Vector3(8.6f, 0.16f, 1.4f), _metal);
    }

    private static void CreateStadiumPedestrianBridges(Transform root)
    {
        var bridges = new GameObject("StadiumPedestrianBridges").transform;
        bridges.SetParent(root, false);

        CreatePrimitive(bridges, PrimitiveType.Cube, "WestBridge", new Vector3(-26.2f, 6.4f, 0f), new Vector3(6.2f, 0.18f, 2.2f), _white);
        CreatePrimitive(bridges, PrimitiveType.Cube, "EastBridge", new Vector3(26.2f, 6.4f, 0f), new Vector3(6.2f, 0.18f, 2.2f), _white);
        CreatePrimitive(bridges, PrimitiveType.Cylinder, "WestSupport", new Vector3(-29.0f, 3.2f, 0f), new Vector3(0.18f, 6.4f, 0.18f), _metal);
        CreatePrimitive(bridges, PrimitiveType.Cylinder, "EastSupport", new Vector3(29.0f, 3.2f, 0f), new Vector3(0.18f, 6.4f, 0.18f), _metal);
    }

    private static void CreateStadiumTransitGateway(Transform root)
    {
        var gateway = new GameObject("StadiumTransitGateway").transform;
        gateway.SetParent(root, false);

        CreatePrimitive(gateway, PrimitiveType.Cube, "Deck", new Vector3(26.8f, 0.08f, 24.4f), new Vector3(9.0f, 0.06f, 8.0f), _concrete);
        CreatePrimitive(gateway, PrimitiveType.Cylinder, "Tube", new Vector3(26.8f, 3.6f, 24.4f), new Vector3(2.2f, 7.2f, 2.2f), _glass);
        CreatePrimitive(gateway, PrimitiveType.Cube, "Hall", new Vector3(26.8f, 1.1f, 20.8f), new Vector3(3.2f, 1.8f, 4.4f), _dark);
        CreatePrimitive(gateway, PrimitiveType.Cube, "HallGlow", new Vector3(26.8f, 1.8f, 18.64f), new Vector3(2.4f, 0.08f, 0.08f), _gold);
    }

    private static void CreateStadiumSupportTowers(Transform root)
    {
        var towers = new GameObject("StadiumSupportTowers").transform;
        towers.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-34f, 0f, -10f),
                     new Vector3(34f, 0f, -10f),
                     new Vector3(-34f, 0f, 12f),
                     new Vector3(34f, 0f, 12f),
                 })
        {
            CreatePrimitive(towers, PrimitiveType.Cube, "Tower", pos + new Vector3(0f, 8f, 0f), new Vector3(3.8f, 16f, 3.8f), _white);
            CreatePrimitive(towers, PrimitiveType.Cube, "TowerGlass", pos + new Vector3(0f, 8.0f, 1.96f), new Vector3(2.8f, 12.0f, 0.08f), _glass);
            CreatePrimitive(towers, PrimitiveType.Cube, "TowerCrown", pos + new Vector3(0f, 16.3f, 0f), new Vector3(4.4f, 0.22f, 4.4f), pos.x < 0f ? _cyan : _gold);
        }
    }

    private static void CreatePracticeDome(Transform parent, Vector3 position, Vector3 scale, Material accent)
    {
        var dome = new GameObject("PracticeDome").transform;
        dome.SetParent(parent, false);
        dome.localPosition = position;

        CreatePrimitive(dome, PrimitiveType.Sphere, "Shell", new Vector3(0f, scale.y * 0.5f, 0f), scale, _white);
        CreatePrimitive(dome, PrimitiveType.Cube, "FacadeCut", new Vector3(0f, scale.y * 0.36f, scale.z * 0.46f), new Vector3(scale.x * 0.72f, scale.y * 0.36f, 0.12f), _glass);
        CreatePrimitive(dome, PrimitiveType.Cube, "CrownBand", new Vector3(0f, scale.y * 0.86f, 0f), new Vector3(scale.x * 0.82f, 0.12f, scale.z * 0.82f), accent);
        CreatePrimitive(dome, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.08f, 0f), new Vector3(scale.x * 1.2f, 0.06f, scale.z * 1.2f), _concrete);
    }
}
