using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateStadiumInteriorWorld(Transform root)
    {
        CreateStadiumInnerConcourse(root);
        CreateStadiumVomitories(root);
        CreateStadiumHospitalitySuites(root);
        CreateStadiumMediaRing(root);
        CreateStadiumTunnelComplex(root);
        CreateStadiumWarmupCompound(root);
        CreateStadiumMedicalCompound(root);
        CreateStadiumOfficialsVillage(root);
        CreateStadiumAthleteLounge(root);
        CreateStadiumPodiumGarden(root);
        CreateStadiumFieldEventCampus(root);
        CreateStadiumServiceBackstage(root);
    }

    private static void CreateStadiumInnerConcourse(Transform root)
    {
        var concourse = new GameObject("StadiumInnerConcourseWorld").transform;
        concourse.SetParent(root, false);
        concourse.localPosition = Vector3.zero;

        CreateRingWalkway(concourse, "ConcourseOuterWalk", 15.4f, 11.1f, 1.05f, 0.12f, _concrete);
        CreateRingWalkway(concourse, "ConcourseInnerWalk", 13.5f, 9.7f, 0.82f, 0.10f, _dark);
        CreateRingLightRibbon(concourse, "ConcourseRibbon", 14.3f, 10.4f, 0.09f, _cyan);

        for (var i = 0; i < 16; i++)
        {
            var angle = i / 16f * Mathf.PI * 2f;
            var x = Mathf.Cos(angle) * 14.2f;
            var z = Mathf.Sin(angle) * 10.2f;
            CreatePrimitive(concourse, PrimitiveType.Cube, "ConcourseKiosk", new Vector3(x, 0.8f, z), new Vector3(1.1f, 1.5f, 0.9f), i % 2 == 0 ? _dark : _white, Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f));
            CreatePrimitive(concourse, PrimitiveType.Cube, "ConcourseKioskTop", new Vector3(x, 1.62f, z), new Vector3(1.3f, 0.16f, 1.05f), i % 2 == 0 ? _gold : _cyan, Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f));
        }
    }

    private static void CreateStadiumVomitories(Transform root)
    {
        var vomitories = new GameObject("StadiumVomitoriesWorld").transform;
        vomitories.SetParent(root, false);
        vomitories.localPosition = Vector3.zero;

        for (var i = 0; i < 8; i++)
        {
            var angle = (i / 8f * Mathf.PI * 2f) + Mathf.PI * 0.125f;
            var center = new Vector3(Mathf.Cos(angle) * 13.9f, 0f, Mathf.Sin(angle) * 10.0f);
            CreateVomitory(vomitories, $"Vomitory_{i}", center, -angle * Mathf.Rad2Deg);
        }
    }

    private static void CreateStadiumHospitalitySuites(Transform root)
    {
        var suites = new GameObject("StadiumHospitalitySuitesWorld").transform;
        suites.SetParent(root, false);
        suites.localPosition = Vector3.zero;

        CreateSuiteBlock(suites, "NorthSuiteBlock", new Vector3(0f, 4.5f, 13.4f), 15.6f, 2.8f, 2.2f, _glass, _dark, _gold);
        CreateSuiteBlock(suites, "SouthSuiteBlock", new Vector3(0f, 4.2f, -13.2f), 12.8f, 2.5f, 2.0f, _glass, _dark, _cyan);

        for (var side = -1; side <= 1; side += 2)
        {
            CreateSuiteTower(suites, $"SideSuiteTower_{side}", new Vector3(side * 12.8f, 0f, 0f), 5.0f, 5.4f, 2.6f, side < 0 ? _blue : _red);
        }
    }

    private static void CreateStadiumMediaRing(Transform root)
    {
        var media = new GameObject("StadiumMediaRingWorld").transform;
        media.SetParent(root, false);
        media.localPosition = Vector3.zero;

        for (var i = 0; i < 10; i++)
        {
            var angle = Mathf.Lerp(-70f, 70f, i / 9f) * Mathf.Deg2Rad;
            var center = new Vector3(Mathf.Sin(angle) * 9.8f, 3.9f, 14.4f + Mathf.Cos(angle) * 0.6f);
            CreateBroadcastBox(media, $"BroadcastBox_{i}", center, 180f - angle * Mathf.Rad2Deg);
        }

        CreatePrimitive(media, PrimitiveType.Cube, "MediaHeaderRibbon", new Vector3(0f, 5.2f, 14.6f), new Vector3(12.0f, 0.18f, 0.18f), _gold);
        CreatePrimitive(media, PrimitiveType.Cube, "MediaLowerRibbon", new Vector3(0f, 4.1f, 14.2f), new Vector3(10.5f, 0.10f, 0.08f), _cyan);
    }

    private static void CreateStadiumTunnelComplex(Transform root)
    {
        var tunnel = new GameObject("StadiumTunnelComplexWorld").transform;
        tunnel.SetParent(root, false);
        tunnel.localPosition = new Vector3(0f, 0f, -15.4f);

        CreatePrimitive(tunnel, PrimitiveType.Cube, "TunnelDeck", new Vector3(0f, 0.22f, 0f), new Vector3(8.8f, 0.10f, 8.2f), _concrete);
        CreatePrimitive(tunnel, PrimitiveType.Cube, "TunnelHall", new Vector3(0f, 1.7f, 0f), new Vector3(6.4f, 3.2f, 6.8f), _dark);
        CreatePrimitive(tunnel, PrimitiveType.Cube, "TunnelPortal", new Vector3(0f, 2.1f, 3.8f), new Vector3(4.8f, 4.2f, 0.22f), _metal);
        CreatePrimitive(tunnel, PrimitiveType.Cube, "TunnelGlow", new Vector3(0f, 2.1f, 3.68f), new Vector3(3.6f, 2.6f, 0.08f), _cyan);
        CreatePrimitive(tunnel, PrimitiveType.Cube, "TunnelRearWall", new Vector3(0f, 1.9f, -3.8f), new Vector3(5.8f, 3.4f, 0.16f), _red);

        CreateInteriorBenchSet(tunnel, "TunnelBenches", new Vector3(0f, 0f, -1.9f), 3, _white);
        CreateCeilingBaffleRun(tunnel, "TunnelBaffles", new Vector3(0f, 0f, 0f), 5, 4.8f, _gold);
        CreateDoorPair(tunnel, "TunnelSideDoorsA", new Vector3(-3.4f, 0f, 0.8f), 90f, _white, _cyan);
        CreateDoorPair(tunnel, "TunnelSideDoorsB", new Vector3(3.4f, 0f, 0.8f), -90f, _white, _cyan);
    }

    private static void CreateStadiumWarmupCompound(Transform root)
    {
        var compound = new GameObject("StadiumWarmupCompoundWorld").transform;
        compound.SetParent(root, false);
        compound.localPosition = new Vector3(-17.6f, 0f, -14.6f);

        CreatePrimitive(compound, PrimitiveType.Cube, "WarmupDeck", new Vector3(0f, 0.12f, 0f), new Vector3(9.6f, 0.06f, 6.4f), _concrete);
        CreatePrimitive(compound, PrimitiveType.Cube, "WarmupShelter", new Vector3(0f, 2.2f, -2.2f), new Vector3(7.8f, 0.16f, 2.2f), _dark);
        CreatePrimitive(compound, PrimitiveType.Cube, "WarmupShelterRear", new Vector3(0f, 1.1f, -3.2f), new Vector3(7.8f, 2.0f, 0.16f), _metal);
        CreatePrimitive(compound, PrimitiveType.Cube, "WarmupGlowLine", new Vector3(0f, 0.14f, 1.6f), new Vector3(8.0f, 0.02f, 0.08f), _cyan);

        CreateStretchRack(compound, "StretchRackA", new Vector3(-2.8f, 0f, 1.8f), _red);
        CreateStretchRack(compound, "StretchRackB", new Vector3(0f, 0f, 1.8f), _blue);
        CreateStretchRack(compound, "StretchRackC", new Vector3(2.8f, 0f, 1.8f), _gold);
        CreateWarmupHurdleStack(compound, "HurdleStackA", new Vector3(-3.0f, 0f, -0.8f), _white);
        CreateWarmupHurdleStack(compound, "HurdleStackB", new Vector3(3.0f, 0f, -0.8f), _white);
    }

    private static void CreateStadiumMedicalCompound(Transform root)
    {
        var medical = new GameObject("StadiumMedicalCompoundWorld").transform;
        medical.SetParent(root, false);
        medical.localPosition = new Vector3(16.8f, 0f, -14.4f);

        CreatePrimitive(medical, PrimitiveType.Cube, "MedicalDeck", new Vector3(0f, 0.12f, 0f), new Vector3(8.4f, 0.06f, 5.4f), _concrete);
        CreatePrimitive(medical, PrimitiveType.Cube, "MedicalCabin", new Vector3(0f, 1.5f, -1.0f), new Vector3(6.2f, 2.6f, 3.4f), _white);
        CreatePrimitive(medical, PrimitiveType.Cube, "MedicalWindow", new Vector3(0f, 1.7f, 0.9f), new Vector3(4.8f, 1.5f, 0.08f), _glass);
        CreatePrimitive(medical, PrimitiveType.Cube, "MedicalHeader", new Vector3(0f, 2.9f, 1.0f), new Vector3(5.2f, 0.14f, 0.10f), _cyan);

        CreateMedicalBay(medical, "MedicalBayA", new Vector3(-2.0f, 0f, 1.2f), _cyan);
        CreateMedicalBay(medical, "MedicalBayB", new Vector3(2.0f, 0f, 1.2f), _gold);
        CreateEquipmentTrolley(medical, "MedicalTrolley", new Vector3(0f, 0f, -2.0f), _red);
    }

    private static void CreateStadiumOfficialsVillage(Transform root)
    {
        var village = new GameObject("StadiumOfficialsVillageWorld").transform;
        village.SetParent(root, false);
        village.localPosition = new Vector3(15.0f, 0f, 10.6f);

        CreatePrimitive(village, PrimitiveType.Cube, "OfficialsDeck", new Vector3(0f, 0.12f, 0f), new Vector3(10.8f, 0.06f, 5.2f), _concrete);
        CreatePrimitive(village, PrimitiveType.Cube, "OfficialsCabinA", new Vector3(-2.8f, 1.3f, 0f), new Vector3(2.8f, 2.2f, 2.6f), _dark);
        CreatePrimitive(village, PrimitiveType.Cube, "OfficialsCabinB", new Vector3(2.8f, 1.3f, 0f), new Vector3(2.8f, 2.2f, 2.6f), _white);
        CreatePrimitive(village, PrimitiveType.Cube, "OfficialsLink", new Vector3(0f, 1.7f, 0f), new Vector3(2.0f, 1.2f, 1.4f), _metal);

        CreateSmallOfficeInterior(village, "OfficialsOfficeA", new Vector3(-2.8f, 0f, 0f), _gold);
        CreateSmallOfficeInterior(village, "OfficialsOfficeB", new Vector3(2.8f, 0f, 0f), _cyan);
        CreatePrimitive(village, PrimitiveType.Cube, "OfficialsBanner", new Vector3(0f, 2.8f, 1.4f), new Vector3(4.2f, 0.16f, 0.08f), _gold);
    }

    private static void CreateStadiumAthleteLounge(Transform root)
    {
        var lounge = new GameObject("StadiumAthleteLoungeWorld").transform;
        lounge.SetParent(root, false);
        lounge.localPosition = new Vector3(-14.0f, 0f, 10.8f);

        CreatePrimitive(lounge, PrimitiveType.Cube, "LoungeDeck", new Vector3(0f, 0.12f, 0f), new Vector3(10.4f, 0.06f, 5.6f), _concrete);
        // Concrete-walled lounge structure, not a flat black box (the previous
        // _dark material rendered as an unlit void in the bowl).
        CreatePrimitive(lounge, PrimitiveType.Cube, "LoungeVolume", new Vector3(0f, 1.8f, -0.4f), new Vector3(8.0f, 3.0f, 3.8f), _concrete);
        CreatePrimitive(lounge, PrimitiveType.Cube, "LoungeWindow", new Vector3(0f, 1.9f, 1.8f), new Vector3(6.8f, 1.8f, 0.08f), _glass);
        CreatePrimitive(lounge, PrimitiveType.Cube, "LoungeBand", new Vector3(0f, 2.9f, 1.86f), new Vector3(6.2f, 0.14f, 0.08f), _red);

        CreateLoungeSeatingIsland(lounge, "SeatingIslandA", new Vector3(-2.0f, 0f, -0.8f), _blue);
        CreateLoungeSeatingIsland(lounge, "SeatingIslandB", new Vector3(2.0f, 0f, -0.8f), _gold);
        CreateRefreshBar(lounge, "RefreshBar", new Vector3(0f, 0f, 2.0f), _white, _cyan);
    }

    private static void CreateStadiumPodiumGarden(Transform root)
    {
        var garden = new GameObject("StadiumPodiumGardenWorld").transform;
        garden.SetParent(root, false);
        garden.localPosition = new Vector3(-7.2f, 0f, 13.8f);

        CreatePrimitive(garden, PrimitiveType.Cube, "GardenDeck", new Vector3(0f, 0.10f, 0f), new Vector3(8.4f, 0.06f, 4.6f), _concrete);
        CreatePrimitive(garden, PrimitiveType.Cube, "GardenAxis", new Vector3(0f, 0.13f, 0f), new Vector3(6.8f, 0.02f, 0.10f), _gold);
        CreatePrimitive(garden, PrimitiveType.Cylinder, "GardenDisc", new Vector3(0f, 0.16f, 0f), new Vector3(0.92f, 0.06f, 0.92f), _cyan);

        for (var i = 0; i < 4; i++)
        {
            var x = (i - 1.5f) * 1.9f;
            CreatePlanter(garden, $"GardenPlanter_{i}", new Vector3(x, 0f, i % 2 == 0 ? 1.4f : -1.4f), i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreateStadiumFieldEventCampus(Transform root)
    {
        var campus = new GameObject("StadiumFieldEventCampusWorld").transform;
        campus.SetParent(root, false);
        campus.localPosition = new Vector3(0f, 0f, 0f);

        CreateLongJumpFacility(campus, new Vector3(-7.8f, 0f, 5.2f));
        CreatePoleVaultFacility(campus, new Vector3(-7.4f, 0f, -2.8f));
        CreateThrowingCompound(campus, new Vector3(7.4f, 0f, 3.8f));
        CreateHighJumpCompound(campus, new Vector3(6.8f, 0f, -4.2f));
    }

    private static void CreateStadiumServiceBackstage(Transform root)
    {
        var backstage = new GameObject("StadiumServiceBackstageWorld").transform;
        backstage.SetParent(root, false);
        backstage.localPosition = new Vector3(0f, 0f, -19.0f);

        CreatePrimitive(backstage, PrimitiveType.Cube, "BackstageDeck", new Vector3(0f, 0.10f, 0f), new Vector3(18.0f, 0.06f, 5.4f), _concrete);
        CreatePrimitive(backstage, PrimitiveType.Cube, "BackstageLane", new Vector3(0f, 0.13f, 0f), new Vector3(16.8f, 0.02f, 0.12f), _white);

        for (var i = 0; i < 3; i++)
        {
            var x = (i - 1) * 5.4f;
            CreateServiceContainer(backstage, $"ServiceContainer_{i}", new Vector3(x, 0f, -1.2f), i == 0 ? _blue : i == 1 ? _red : _gold);
        }

        CreateEquipmentCrates(backstage, "BackstageCratesA", new Vector3(-6.0f, 0f, 1.8f), 5);
        CreateEquipmentCrates(backstage, "BackstageCratesB", new Vector3(6.0f, 0f, 1.8f), 5);
    }

    private static void CreateRingWalkway(Transform root, string name, float radiusX, float radiusZ, float width, float height, Material material)
    {
        var ring = new GameObject(name).transform;
        ring.SetParent(root, false);
        ring.localPosition = Vector3.zero;

        for (var i = 0; i < 24; i++)
        {
            var angle = i / 24f * Mathf.PI * 2f;
            var x = Mathf.Cos(angle) * radiusX;
            var z = Mathf.Sin(angle) * radiusZ;
            CreatePrimitive(ring, PrimitiveType.Cube, "WalkSeg", new Vector3(x, height, z), new Vector3(width, height, width * 1.8f), material, Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f));
        }
    }

    private static void CreateRingLightRibbon(Transform root, string name, float radiusX, float radiusZ, float height, Material material)
    {
        var ribbon = new GameObject(name).transform;
        ribbon.SetParent(root, false);
        ribbon.localPosition = Vector3.zero;

        for (var i = 0; i < 32; i++)
        {
            var angle = i / 32f * Mathf.PI * 2f;
            var x = Mathf.Cos(angle) * radiusX;
            var z = Mathf.Sin(angle) * radiusZ;
            CreatePrimitive(ribbon, PrimitiveType.Cube, "RibbonSeg", new Vector3(x, height, z), new Vector3(0.92f, 0.04f, 0.12f), material, Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f));
        }
    }

    private static void CreateVomitory(Transform root, string name, Vector3 center, float yRotation)
    {
        var vomitory = new GameObject(name).transform;
        vomitory.SetParent(root, false);
        vomitory.localPosition = center;
        vomitory.localRotation = Quaternion.Euler(0f, yRotation, 0f);

        CreatePrimitive(vomitory, PrimitiveType.Cube, "Tunnel", new Vector3(0f, 0.92f, 0f), new Vector3(2.2f, 1.8f, 2.8f), _dark);
        CreatePrimitive(vomitory, PrimitiveType.Cube, "Opening", new Vector3(0f, 1.0f, 1.34f), new Vector3(1.6f, 1.6f, 0.08f), _gold);
        CreatePrimitive(vomitory, PrimitiveType.Cube, "Lintel", new Vector3(0f, 1.86f, 1.26f), new Vector3(1.8f, 0.12f, 0.08f), _cyan);
    }

    private static void CreateSuiteBlock(Transform root, string name, Vector3 center, float width, float height, float depth, Material glass, Material body, Material accent)
    {
        var suite = new GameObject(name).transform;
        suite.SetParent(root, false);
        suite.localPosition = center;

        CreatePrimitive(suite, PrimitiveType.Cube, "Body", new Vector3(0f, 0f, 0f), new Vector3(width, height, depth), body);
        CreatePrimitive(suite, PrimitiveType.Cube, "GlassBand", new Vector3(0f, 0f, depth * 0.52f), new Vector3(width * 0.86f, height * 0.62f, 0.08f), glass);
        CreatePrimitive(suite, PrimitiveType.Cube, "Header", new Vector3(0f, height * 0.36f, depth * 0.50f), new Vector3(width * 0.78f, 0.12f, 0.08f), accent);
        CreatePrimitive(suite, PrimitiveType.Cube, "Footer", new Vector3(0f, -height * 0.36f, depth * 0.50f), new Vector3(width * 0.78f, 0.10f, 0.08f), accent);
    }

    private static void CreateSuiteTower(Transform root, string name, Vector3 localPosition, float width, float height, float depth, Material accent)
    {
        var tower = new GameObject(name).transform;
        tower.SetParent(root, false);
        tower.localPosition = localPosition;

        CreatePrimitive(tower, PrimitiveType.Cube, "Core", new Vector3(0f, height * 0.5f, 0f), new Vector3(width, height, depth), _dark);
        CreatePrimitive(tower, PrimitiveType.Cube, "Window", new Vector3(0f, height * 0.58f, depth * 0.52f), new Vector3(width * 0.72f, height * 0.48f, 0.08f), _glass);
        CreatePrimitive(tower, PrimitiveType.Cylinder, "Crown", new Vector3(0f, height + 0.42f, 0f), new Vector3(width * 0.22f, 0.12f, width * 0.22f), accent);
    }

    private static void CreateBroadcastBox(Transform root, string name, Vector3 center, float yRotation)
    {
        var box = new GameObject(name).transform;
        box.SetParent(root, false);
        box.localPosition = center;
        box.localRotation = Quaternion.Euler(0f, yRotation, 0f);

        CreatePrimitive(box, PrimitiveType.Cube, "Desk", new Vector3(0f, -0.28f, 0f), new Vector3(1.8f, 0.24f, 0.72f), _dark);
        CreatePrimitive(box, PrimitiveType.Cube, "Screen", new Vector3(0f, 0.24f, 0.2f), new Vector3(1.5f, 0.72f, 0.08f), _cyan);
        CreatePrimitive(box, PrimitiveType.Cube, "Canopy", new Vector3(0f, 0.82f, 0f), new Vector3(2.0f, 0.08f, 0.9f), _metal);
        CreatePrimitive(box, PrimitiveType.Cube, "SupportA", new Vector3(-0.8f, 0.26f, -0.24f), new Vector3(0.08f, 0.92f, 0.08f), _white);
        CreatePrimitive(box, PrimitiveType.Cube, "SupportB", new Vector3(0.8f, 0.26f, -0.24f), new Vector3(0.08f, 0.92f, 0.08f), _white);
    }

    private static void CreateInteriorBenchSet(Transform root, string name, Vector3 localPosition, int count, Material seat)
    {
        var benches = new GameObject(name).transform;
        benches.SetParent(root, false);
        benches.localPosition = localPosition;

        for (var i = 0; i < count; i++)
        {
            var x = (i - (count - 1) * 0.5f) * 1.8f;
            CreatePrimitive(benches, PrimitiveType.Cube, "Seat", new Vector3(x, 0.34f, 0f), new Vector3(1.0f, 0.18f, 0.48f), seat);
            CreatePrimitive(benches, PrimitiveType.Cube, "Back", new Vector3(x, 0.74f, -0.18f), new Vector3(1.0f, 0.62f, 0.10f), seat);
        }
    }

    private static void CreateCeilingBaffleRun(Transform root, string name, Vector3 localPosition, int count, float spacing, Material accent)
    {
        var baffles = new GameObject(name).transform;
        baffles.SetParent(root, false);
        baffles.localPosition = localPosition;

        for (var i = 0; i < count; i++)
        {
            var z = (i - (count - 1) * 0.5f) * spacing * 0.34f;
            CreatePrimitive(baffles, PrimitiveType.Cube, "Baffle", new Vector3(0f, 3.05f, z), new Vector3(4.4f, 0.14f, 0.14f), accent);
        }
    }

    private static void CreateDoorPair(Transform root, string name, Vector3 localPosition, float yRotation, Material frame, Material accent)
    {
        var doors = new GameObject(name).transform;
        doors.SetParent(root, false);
        doors.localPosition = localPosition;
        doors.localRotation = Quaternion.Euler(0f, yRotation, 0f);

        CreatePrimitive(doors, PrimitiveType.Cube, "Frame", new Vector3(0f, 1.2f, 0f), new Vector3(1.8f, 2.4f, 0.16f), frame);
        CreatePrimitive(doors, PrimitiveType.Cube, "DoorL", new Vector3(-0.44f, 0.92f, 0.10f), new Vector3(0.72f, 1.6f, 0.05f), accent);
        CreatePrimitive(doors, PrimitiveType.Cube, "DoorR", new Vector3(0.44f, 0.92f, 0.10f), new Vector3(0.72f, 1.6f, 0.05f), accent);
    }

    private static void CreateStretchRack(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var rack = new GameObject(name).transform;
        rack.SetParent(root, false);
        rack.localPosition = localPosition;

        CreatePrimitive(rack, PrimitiveType.Cube, "UprightL", new Vector3(-0.44f, 0.82f, 0f), new Vector3(0.08f, 1.64f, 0.08f), _metal);
        CreatePrimitive(rack, PrimitiveType.Cube, "UprightR", new Vector3(0.44f, 0.82f, 0f), new Vector3(0.08f, 1.64f, 0.08f), _metal);
        CreatePrimitive(rack, PrimitiveType.Cube, "Crossbar", new Vector3(0f, 1.62f, 0f), new Vector3(1.0f, 0.08f, 0.08f), accent);
        CreatePrimitive(rack, PrimitiveType.Cube, "Mat", new Vector3(0f, 0.08f, 0f), new Vector3(1.4f, 0.05f, 0.8f), accent);
    }

    private static void CreateWarmupHurdleStack(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var stack = new GameObject(name).transform;
        stack.SetParent(root, false);
        stack.localPosition = localPosition;

        for (var i = 0; i < 3; i++)
        {
            var y = 0.22f + i * 0.22f;
            CreatePrimitive(stack, PrimitiveType.Cube, "HurdleBar", new Vector3(0f, y + 0.4f, 0f), new Vector3(1.8f, 0.06f, 0.06f), accent);
            CreatePrimitive(stack, PrimitiveType.Cube, "LegL", new Vector3(-0.82f, y + 0.18f, 0f), new Vector3(0.06f, 0.36f, 0.06f), _metal);
            CreatePrimitive(stack, PrimitiveType.Cube, "LegR", new Vector3(0.82f, y + 0.18f, 0f), new Vector3(0.06f, 0.36f, 0.06f), _metal);
        }
    }

    private static void CreateMedicalBay(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var bay = new GameObject(name).transform;
        bay.SetParent(root, false);
        bay.localPosition = localPosition;

        CreatePrimitive(bay, PrimitiveType.Cube, "Bed", new Vector3(0f, 0.36f, 0f), new Vector3(1.8f, 0.18f, 0.72f), _white);
        CreatePrimitive(bay, PrimitiveType.Cube, "Headrest", new Vector3(0f, 0.62f, -0.26f), new Vector3(1.8f, 0.32f, 0.08f), accent);
        CreatePrimitive(bay, PrimitiveType.Cube, "Monitor", new Vector3(0.84f, 1.12f, 0f), new Vector3(0.42f, 0.32f, 0.10f), _cyan);
        CreatePrimitive(bay, PrimitiveType.Cube, "Stand", new Vector3(0.84f, 0.58f, 0f), new Vector3(0.06f, 1.0f, 0.06f), _metal);
    }

    private static void CreateEquipmentTrolley(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var trolley = new GameObject(name).transform;
        trolley.SetParent(root, false);
        trolley.localPosition = localPosition;

        CreatePrimitive(trolley, PrimitiveType.Cube, "Base", new Vector3(0f, 0.42f, 0f), new Vector3(1.1f, 0.62f, 0.72f), accent);
        CreatePrimitive(trolley, PrimitiveType.Cube, "Shelf", new Vector3(0f, 0.86f, 0f), new Vector3(1.0f, 0.12f, 0.62f), _white);
        CreatePrimitive(trolley, PrimitiveType.Cylinder, "WheelA", new Vector3(-0.42f, 0.08f, -0.22f), new Vector3(0.12f, 0.04f, 0.12f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(trolley, PrimitiveType.Cylinder, "WheelB", new Vector3(0.42f, 0.08f, -0.22f), new Vector3(0.12f, 0.04f, 0.12f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(trolley, PrimitiveType.Cylinder, "WheelC", new Vector3(-0.42f, 0.08f, 0.22f), new Vector3(0.12f, 0.04f, 0.12f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(trolley, PrimitiveType.Cylinder, "WheelD", new Vector3(0.42f, 0.08f, 0.22f), new Vector3(0.12f, 0.04f, 0.12f), _dark, Quaternion.Euler(90f, 0f, 0f));
    }

    private static void CreateSmallOfficeInterior(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var office = new GameObject(name).transform;
        office.SetParent(root, false);
        office.localPosition = localPosition;

        CreatePrimitive(office, PrimitiveType.Cube, "Desk", new Vector3(0f, 0.52f, 0.42f), new Vector3(1.8f, 0.18f, 0.72f), _white);
        CreatePrimitive(office, PrimitiveType.Cube, "Monitor", new Vector3(0f, 0.94f, 0.14f), new Vector3(0.78f, 0.42f, 0.08f), accent);
        CreatePrimitive(office, PrimitiveType.Cube, "CabinetL", new Vector3(-0.92f, 0.7f, -0.54f), new Vector3(0.42f, 1.4f, 0.42f), _metal);
        CreatePrimitive(office, PrimitiveType.Cube, "CabinetR", new Vector3(0.92f, 0.7f, -0.54f), new Vector3(0.42f, 1.4f, 0.42f), _metal);
    }

    private static void CreateLoungeSeatingIsland(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var island = new GameObject(name).transform;
        island.SetParent(root, false);
        island.localPosition = localPosition;

        CreatePrimitive(island, PrimitiveType.Cube, "Sofa", new Vector3(0f, 0.42f, 0f), new Vector3(2.2f, 0.46f, 0.92f), accent);
        CreatePrimitive(island, PrimitiveType.Cube, "Back", new Vector3(0f, 0.82f, -0.34f), new Vector3(2.2f, 0.42f, 0.12f), accent);
        CreatePrimitive(island, PrimitiveType.Cylinder, "Table", new Vector3(0f, 0.34f, 1.0f), new Vector3(0.44f, 0.08f, 0.44f), _white);
    }

    private static void CreateRefreshBar(Transform root, string name, Vector3 localPosition, Material counter, Material accent)
    {
        var bar = new GameObject(name).transform;
        bar.SetParent(root, false);
        bar.localPosition = localPosition;

        CreatePrimitive(bar, PrimitiveType.Cube, "Counter", new Vector3(0f, 0.62f, 0f), new Vector3(3.6f, 0.72f, 0.92f), counter);
        CreatePrimitive(bar, PrimitiveType.Cube, "Backbar", new Vector3(0f, 1.4f, -0.34f), new Vector3(3.2f, 1.0f, 0.16f), _dark);
        CreatePrimitive(bar, PrimitiveType.Cube, "BarGlow", new Vector3(0f, 0.62f, 0.48f), new Vector3(3.0f, 0.12f, 0.06f), accent);

        for (var i = 0; i < 4; i++)
        {
            var x = (i - 1.5f) * 0.8f;
            CreatePrimitive(bar, PrimitiveType.Cylinder, "Bottle", new Vector3(x, 1.46f, -0.22f), new Vector3(0.12f, 0.34f, 0.12f), i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreatePlanter(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var planter = new GameObject(name).transform;
        planter.SetParent(root, false);
        planter.localPosition = localPosition;

        CreatePrimitive(planter, PrimitiveType.Cube, "Base", new Vector3(0f, 0.22f, 0f), new Vector3(0.92f, 0.42f, 0.92f), _dark);
        CreatePrimitive(planter, PrimitiveType.Cylinder, "Stem", new Vector3(0f, 0.72f, 0f), new Vector3(0.08f, 0.74f, 0.08f), _metal);
        CreatePrimitive(planter, PrimitiveType.Sphere, "CrownA", new Vector3(-0.16f, 1.2f, 0f), new Vector3(0.34f, 0.34f, 0.34f), accent);
        CreatePrimitive(planter, PrimitiveType.Sphere, "CrownB", new Vector3(0.16f, 1.28f, 0f), new Vector3(0.30f, 0.30f, 0.30f), _grass);
        CreatePrimitive(planter, PrimitiveType.Sphere, "CrownC", new Vector3(0f, 1.42f, 0.12f), new Vector3(0.28f, 0.28f, 0.28f), accent);
    }

    private static void CreateLongJumpFacility(Transform root, Vector3 localPosition)
    {
        var facility = new GameObject("LongJumpFacilityWorld").transform;
        facility.SetParent(root, false);
        facility.localPosition = localPosition;

        CreatePrimitive(facility, PrimitiveType.Cube, "Runway", new Vector3(0f, 0.08f, -1.8f), new Vector3(2.4f, 0.04f, 10.2f), _track);
        CreatePrimitive(facility, PrimitiveType.Cube, "Board", new Vector3(0f, 0.12f, 1.8f), new Vector3(2.2f, 0.04f, 0.18f), _white);
        CreatePrimitive(facility, PrimitiveType.Cube, "Pit", new Vector3(0f, 0.12f, 5.8f), new Vector3(3.8f, 0.12f, 4.0f), _sand);
        CreatePrimitive(facility, PrimitiveType.Cube, "MeasLineA", new Vector3(-1.7f, 0.14f, 5.8f), new Vector3(0.04f, 0.02f, 4.0f), _white);
        CreatePrimitive(facility, PrimitiveType.Cube, "MeasLineB", new Vector3(1.7f, 0.14f, 5.8f), new Vector3(0.04f, 0.02f, 4.0f), _white);
    }

    private static void CreatePoleVaultFacility(Transform root, Vector3 localPosition)
    {
        var facility = new GameObject("PoleVaultFacilityWorld").transform;
        facility.SetParent(root, false);
        facility.localPosition = localPosition;

        CreatePrimitive(facility, PrimitiveType.Cube, "Runway", new Vector3(0f, 0.08f, -1.4f), new Vector3(2.2f, 0.04f, 10.6f), _track);
        CreatePrimitive(facility, PrimitiveType.Cube, "PlantBox", new Vector3(0f, 0.10f, 3.4f), new Vector3(0.42f, 0.06f, 0.32f), _metal);
        CreatePrimitive(facility, PrimitiveType.Cube, "Mat", new Vector3(0f, 0.34f, 6.2f), new Vector3(4.2f, 0.54f, 3.6f), _blue);
        CreatePrimitive(facility, PrimitiveType.Cube, "StandL", new Vector3(-1.6f, 1.8f, 4.6f), new Vector3(0.10f, 3.2f, 0.10f), _metal);
        CreatePrimitive(facility, PrimitiveType.Cube, "StandR", new Vector3(1.6f, 1.8f, 4.6f), new Vector3(0.10f, 3.2f, 0.10f), _metal);
        CreatePrimitive(facility, PrimitiveType.Cube, "Bar", new Vector3(0f, 3.4f, 4.6f), new Vector3(3.2f, 0.06f, 0.06f), _white);
    }

    private static void CreateThrowingCompound(Transform root, Vector3 localPosition)
    {
        var facility = new GameObject("ThrowingCompoundWorld").transform;
        facility.SetParent(root, false);
        facility.localPosition = localPosition;

        CreatePrimitive(facility, PrimitiveType.Cylinder, "Circle", new Vector3(0f, 0.10f, 0f), new Vector3(1.4f, 0.06f, 1.4f), _concrete);
        CreatePrimitive(facility, PrimitiveType.Cube, "SectorL", new Vector3(-1.8f, 0.12f, 5.0f), new Vector3(0.04f, 0.02f, 8.4f), _white, Quaternion.Euler(0f, -22f, 0f));
        CreatePrimitive(facility, PrimitiveType.Cube, "SectorR", new Vector3(1.8f, 0.12f, 5.0f), new Vector3(0.04f, 0.02f, 8.4f), _white, Quaternion.Euler(0f, 22f, 0f));
        CreatePrimitive(facility, PrimitiveType.Cube, "CageL", new Vector3(-1.2f, 2.2f, 0.6f), new Vector3(0.08f, 4.0f, 0.08f), _metal);
        CreatePrimitive(facility, PrimitiveType.Cube, "CageR", new Vector3(1.2f, 2.2f, 0.6f), new Vector3(0.08f, 4.0f, 0.08f), _metal);
        CreatePrimitive(facility, PrimitiveType.Cube, "CageTop", new Vector3(0f, 4.2f, 0.6f), new Vector3(2.6f, 0.08f, 0.08f), _metal);
    }

    private static void CreateHighJumpCompound(Transform root, Vector3 localPosition)
    {
        var facility = new GameObject("HighJumpCompoundWorld").transform;
        facility.SetParent(root, false);
        facility.localPosition = localPosition;

        CreatePrimitive(facility, PrimitiveType.Cube, "Approach", new Vector3(0f, 0.08f, -1.8f), new Vector3(3.2f, 0.04f, 6.0f), _track);
        CreatePrimitive(facility, PrimitiveType.Cube, "Mat", new Vector3(0f, 0.34f, 2.6f), new Vector3(4.6f, 0.54f, 3.0f), _blue);
        CreatePrimitive(facility, PrimitiveType.Cube, "StandL", new Vector3(-1.6f, 1.8f, 0.9f), new Vector3(0.10f, 3.2f, 0.10f), _metal);
        CreatePrimitive(facility, PrimitiveType.Cube, "StandR", new Vector3(1.6f, 1.8f, 0.9f), new Vector3(0.10f, 3.2f, 0.10f), _metal);
        CreatePrimitive(facility, PrimitiveType.Cube, "Bar", new Vector3(0f, 3.4f, 0.9f), new Vector3(3.2f, 0.06f, 0.06f), _white);
    }

    private static void CreateServiceContainer(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var container = new GameObject(name).transform;
        container.SetParent(root, false);
        container.localPosition = localPosition;

        CreatePrimitive(container, PrimitiveType.Cube, "Body", new Vector3(0f, 1.2f, 0f), new Vector3(4.2f, 2.4f, 2.2f), accent);
        CreatePrimitive(container, PrimitiveType.Cube, "Roof", new Vector3(0f, 2.5f, 0f), new Vector3(4.4f, 0.12f, 2.4f), _white);
        CreatePrimitive(container, PrimitiveType.Cube, "Door", new Vector3(-1.4f, 1.1f, 1.12f), new Vector3(0.8f, 1.8f, 0.06f), _dark);
        CreatePrimitive(container, PrimitiveType.Cube, "Window", new Vector3(0.8f, 1.3f, 1.12f), new Vector3(1.4f, 1.0f, 0.06f), _glass);
    }

    private static void CreateEquipmentCrates(Transform root, string name, Vector3 localPosition, int count)
    {
        var crates = new GameObject(name).transform;
        crates.SetParent(root, false);
        crates.localPosition = localPosition;

        for (var i = 0; i < count; i++)
        {
            var x = (i % 3) * 0.8f;
            var z = (i / 3) * 0.8f;
            CreatePrimitive(crates, PrimitiveType.Cube, "Crate", new Vector3(x, 0.28f, z), new Vector3(0.62f, 0.56f, 0.62f), i % 2 == 0 ? _dark : _metal);
            CreatePrimitive(crates, PrimitiveType.Cube, "CrateBand", new Vector3(x, 0.44f, z), new Vector3(0.66f, 0.08f, 0.08f), _gold);
        }
    }
}
