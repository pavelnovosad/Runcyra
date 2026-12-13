using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusIconicWorld(Transform root)
    {
        CreateCampusMobilityLoop(root);
        CreateCampusSkyRun(root);
        CreateCampusDistrictCrowns(root);
        CreateCampusMediaMonoliths(root);
        CreateCampusWaterAxis(root);
        CreateCampusBeaconField(root);
    }

    private static void CreateStadiumIconicWorld(Transform root)
    {
        CreateStadiumRoofHalo(root);
        CreateStadiumBroadcastCubes(root);
        CreateStadiumTorchPylons(root);
        CreateStadiumChampionBridge(root);
        CreateStadiumOuterBladeForest(root);
        CreateStadiumSkyRibbon(root);
    }

    private static void CreateCampusMobilityLoop(Transform root)
    {
        var loop = new GameObject("CampusMobilityLoop").transform;
        loop.SetParent(root, false);

        CreatePrimitive(loop, PrimitiveType.Cube, "LoopNorth", new Vector3(0f, 2.4f, -16f), new Vector3(50f, 0.18f, 1.2f), _dark);
        CreatePrimitive(loop, PrimitiveType.Cube, "LoopSouth", new Vector3(0f, 2.4f, 23f), new Vector3(50f, 0.18f, 1.2f), _dark);
        CreatePrimitive(loop, PrimitiveType.Cube, "LoopWest", new Vector3(-25f, 2.4f, 3.5f), new Vector3(1.2f, 0.18f, 38f), _dark);
        CreatePrimitive(loop, PrimitiveType.Cube, "LoopEast", new Vector3(25f, 2.4f, 3.5f), new Vector3(1.2f, 0.18f, 38f), _dark);

        for (var i = -4; i <= 4; i++)
        {
            CreatePrimitive(loop, PrimitiveType.Cube, "NorthGlow", new Vector3(i * 5.4f, 2.31f, -15.42f), new Vector3(2.8f, 0.03f, 0.08f), i % 2 == 0 ? _cyan : _gold);
            CreatePrimitive(loop, PrimitiveType.Cube, "SouthGlow", new Vector3(i * 5.4f, 2.31f, 22.42f), new Vector3(2.8f, 0.03f, 0.08f), i % 2 == 0 ? _cyan : _gold);
        }

        CreateLoopTrain(loop, new Vector3(19f, 2.9f, -16f), _white, _cyan);
        CreateLoopTrain(loop, new Vector3(-21f, 2.9f, 23f), _white, _gold);
    }

    private static void CreateCampusSkyRun(Transform root)
    {
        var skyRun = new GameObject("CampusSkyRun").transform;
        skyRun.SetParent(root, false);

        CreatePrimitive(skyRun, PrimitiveType.Cube, "MainRun", new Vector3(0f, 5.8f, 1.8f), new Vector3(6.4f, 0.18f, 31f), _white);
        CreatePrimitive(skyRun, PrimitiveType.Cube, "MainInset", new Vector3(0f, 5.75f, 1.8f), new Vector3(5.2f, 0.05f, 29.4f), _glass);
        CreatePrimitive(skyRun, PrimitiveType.Cube, "CrossRun", new Vector3(0f, 5.8f, 8.8f), new Vector3(31f, 0.18f, 5.6f), _white);
        CreatePrimitive(skyRun, PrimitiveType.Cube, "CrossInset", new Vector3(0f, 5.75f, 8.8f), new Vector3(29f, 0.05f, 4.6f), _glass);

        foreach (var x in new[] { -12f, 0f, 12f })
        {
            foreach (var z in new[] { -6f, 8.8f, 19f })
            {
                CreatePrimitive(skyRun, PrimitiveType.Cylinder, "Support", new Vector3(x, 2.9f, z), new Vector3(0.18f, 5.8f, 0.18f), _metal);
                CreatePrimitive(skyRun, PrimitiveType.Sphere, "SupportGlow", new Vector3(x, 5.92f, z), new Vector3(0.24f, 0.24f, 0.24f), _cyan);
            }
        }
    }

    private static void CreateCampusDistrictCrowns(Transform root)
    {
        CreateDistrictCrown(root, "StadiumCrown", new Vector3(0f, 9.6f, -2.4f), new Vector3(19f, 0.45f, 19f), _gold, _dark);
        CreateDistrictCrown(root, "LabCrown", new Vector3(-17.5f, 8.2f, -5.4f), new Vector3(7.8f, 0.34f, 7.8f), _cyan, _dark);
        CreateDistrictCrown(root, "ShopCrown", new Vector3(19.8f, 8.4f, -5.8f), new Vector3(8.8f, 0.34f, 8.8f), _gold, _dark);
        CreateDistrictCrown(root, "MuseumCrown", new Vector3(-17.5f, 8.0f, 15.6f), new Vector3(8.4f, 0.34f, 8.4f), _white, _dark);
        CreateDistrictCrown(root, "MediaCrown", new Vector3(17.5f, 8.0f, 15.6f), new Vector3(8.0f, 0.34f, 8.0f), _red, _dark);
    }

    private static void CreateCampusMediaMonoliths(Transform root)
    {
        var monoliths = new GameObject("CampusMediaMonoliths").transform;
        monoliths.SetParent(root, false);

        var positions = new[]
        {
            new Vector3(-28f, 0f, -3f),
            new Vector3(28f, 0f, -3f),
            new Vector3(-28f, 0f, 12f),
            new Vector3(28f, 0f, 12f),
        };

        for (var i = 0; i < positions.Length; i++)
        {
            var tower = new GameObject($"Monolith_{i}").transform;
            tower.SetParent(monoliths, false);
            tower.localPosition = positions[i];

            CreatePrimitive(tower, PrimitiveType.Cube, "Body", new Vector3(0f, 6.4f, 0f), new Vector3(2.8f, 12.8f, 1.1f), _dark);
            CreatePrimitive(tower, PrimitiveType.Cube, "Screen", new Vector3(0f, 6.5f, 0.62f), new Vector3(2.15f, 7.4f, 0.06f), i % 2 == 0 ? _cyan : _gold);
            CreatePrimitive(tower, PrimitiveType.Cube, "Crown", new Vector3(0f, 13.3f, 0f), new Vector3(3.2f, 0.28f, 1.4f), _white);
            CreatePrimitive(tower, PrimitiveType.Sphere, "Beacon", new Vector3(0f, 14.1f, 0f), new Vector3(0.42f, 0.42f, 0.42f), _red);
        }
    }

    private static void CreateCampusWaterAxis(Transform root)
    {
        var axis = new GameObject("CampusWaterAxis").transform;
        axis.SetParent(root, false);

        CreatePrimitive(axis, PrimitiveType.Cube, "Canal", new Vector3(0f, 0.02f, 14.5f), new Vector3(26f, 0.04f, 2.1f), _glass);
        CreatePrimitive(axis, PrimitiveType.Cube, "CanalTrimA", new Vector3(0f, 0.09f, 13.34f), new Vector3(26.8f, 0.05f, 0.12f), _white);
        CreatePrimitive(axis, PrimitiveType.Cube, "CanalTrimB", new Vector3(0f, 0.09f, 15.66f), new Vector3(26.8f, 0.05f, 0.12f), _white);

        foreach (var x in new[] { -10f, -4f, 4f, 10f })
        {
            CreatePrimitive(axis, PrimitiveType.Cylinder, "FountainStem", new Vector3(x, 0.35f, 14.5f), new Vector3(0.09f, 0.7f, 0.09f), _metal);
            CreatePrimitive(axis, PrimitiveType.Sphere, "FountainGlow", new Vector3(x, 0.8f, 14.5f), new Vector3(0.18f, 0.18f, 0.18f), _cyan);
        }
    }

    private static void CreateCampusBeaconField(Transform root)
    {
        var field = new GameObject("CampusBeaconField").transform;
        field.SetParent(root, false);

        for (var row = 0; row < 3; row++)
        {
            for (var col = 0; col < 6; col++)
            {
                var x = -18f + col * 7.2f;
                var z = 26f + row * 3.8f;
                var color = (row + col) % 2 == 0 ? _cyan : _gold;
                CreatePrimitive(field, PrimitiveType.Cylinder, "Beacon", new Vector3(x, 2.1f, z), new Vector3(0.12f, 4.2f, 0.12f), _metal);
                CreatePrimitive(field, PrimitiveType.Sphere, "BeaconCap", new Vector3(x, 4.52f, z), new Vector3(0.32f, 0.32f, 0.32f), color);
                CreatePrimitive(field, PrimitiveType.Cube, "BeaconSeat", new Vector3(x, 0.24f, z), new Vector3(0.8f, 0.16f, 0.8f), _concrete);
            }
        }
    }

    private static void CreateStadiumRoofHalo(Transform root)
    {
        var halo = new GameObject("StadiumRoofHalo").transform;
        halo.SetParent(root, false);

        CreatePrimitive(halo, PrimitiveType.Cylinder, "HaloOuter", new Vector3(0f, 11.8f, 0f), new Vector3(22.6f, 0.22f, 22.6f), _dark);
        CreatePrimitive(halo, PrimitiveType.Cylinder, "HaloInner", new Vector3(0f, 11.86f, 0f), new Vector3(20.4f, 0.05f, 20.4f), _glass);
        CreatePrimitive(halo, PrimitiveType.Cylinder, "HaloGold", new Vector3(0f, 24f, 42f), new Vector3(120f, 0.06f, 120f), _metal);   // roof tension ring — steel, real bowl span

        for (var i = 0; i < 12; i++)
        {
            var angle = i * Mathf.PI * 2f / 12f;
            var pos = new Vector3(Mathf.Cos(angle) * 18.6f, 11.4f, Mathf.Sin(angle) * 18.6f);
            CreatePrimitive(halo, PrimitiveType.Cylinder, "HaloSupport", pos, new Vector3(0.16f, 2.4f, 0.16f), _metal);
        }
    }

    private static void CreateStadiumBroadcastCubes(Transform root)
    {
        var cubes = new GameObject("StadiumBroadcastCubes").transform;
        cubes.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-12.8f, 7.2f, -11.8f),
                     new Vector3(12.8f, 7.2f, -11.8f),
                     new Vector3(-12.8f, 7.2f, 11.8f),
                     new Vector3(12.8f, 7.2f, 11.8f),
                 })
        {
            CreateBroadcastCube(cubes, pos);
        }
    }

    private static void CreateStadiumTorchPylons(Transform root)
    {
        var pylons = new GameObject("StadiumTorchPylons").transform;
        pylons.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-20f, 0f, -15f),
                     new Vector3(20f, 0f, -15f),
                     new Vector3(-20f, 0f, 15f),
                     new Vector3(20f, 0f, 15f),
                 })
        {
            CreatePrimitive(pylons, PrimitiveType.Cylinder, "Pylon", pos + new Vector3(0f, 5.2f, 0f), new Vector3(0.32f, 10.4f, 0.32f), _metal);
            CreatePrimitive(pylons, PrimitiveType.Cylinder, "PylonBowl", pos + new Vector3(0f, 10.8f, 0f), new Vector3(0.95f, 0.22f, 0.95f), _gold);
            CreatePrimitive(pylons, PrimitiveType.Sphere, "FlameGlow", pos + new Vector3(0f, 11.3f, 0f), new Vector3(0.56f, 0.56f, 0.56f), _gold);
            var light = new GameObject("FlameLight").AddComponent<Light>();
            light.transform.SetParent(pylons, false);
            light.transform.localPosition = pos + new Vector3(0f, 11.3f, 0f);
            light.type = LightType.Point;
            light.color = new Color(1f, 0.76f, 0.22f);
            light.intensity = 2.3f;
            light.range = 10f;
        }
    }

    private static void CreateStadiumChampionBridge(Transform root)
    {
        var bridge = new GameObject("StadiumChampionBridge").transform;
        bridge.SetParent(root, false);

        CreatePrimitive(bridge, PrimitiveType.Cube, "Span", new Vector3(0f, 8.1f, -18.8f), new Vector3(14f, 0.22f, 2.2f), _white);
        CreatePrimitive(bridge, PrimitiveType.Cube, "Inset", new Vector3(0f, 8.0f, -18.8f), new Vector3(12.6f, 0.05f, 1.6f), _glass);
        CreatePrimitive(bridge, PrimitiveType.Cylinder, "LegA", new Vector3(-5.6f, 4.0f, -18.8f), new Vector3(0.22f, 8.0f, 0.22f), _metal);
        CreatePrimitive(bridge, PrimitiveType.Cylinder, "LegB", new Vector3(5.6f, 4.0f, -18.8f), new Vector3(0.22f, 8.0f, 0.22f), _metal);
        CreatePrimitive(bridge, PrimitiveType.Cube, "Header", new Vector3(0f, 9.0f, -18.8f), new Vector3(10.2f, 0.32f, 0.32f), _gold);
    }

    private static void CreateStadiumOuterBladeForest(Transform root)
    {
        var forest = new GameObject("StadiumOuterBladeForest").transform;
        forest.SetParent(root, false);

        for (var i = 0; i < 18; i++)
        {
            var angle = i * Mathf.PI * 2f / 18f;
            var radius = 24.8f + (i % 2 == 0 ? 1.1f : -0.6f);
            var x = Mathf.Cos(angle) * radius;
            var z = Mathf.Sin(angle) * radius;
            var height = 7f + (i % 3) * 1.4f;
            var blade = CreatePrimitive(forest, PrimitiveType.Cube, "Blade", new Vector3(x, height * 0.5f, z), new Vector3(0.34f, height, 1.4f), i % 2 == 0 ? _cyan : _gold);
            blade.transform.localRotation = Quaternion.Euler(0f, -Mathf.Rad2Deg * angle, 0f);
        }
    }

    private static void CreateStadiumSkyRibbon(Transform root)
    {
        var ribbon = new GameObject("StadiumSkyRibbon").transform;
        ribbon.SetParent(root, false);

        var markers = new[]
        {
            new Vector3(-14f, 14.4f, -2f),
            new Vector3(-4f, 15.2f, 8f),
            new Vector3(8f, 14.8f, 4f),
            new Vector3(15f, 15.4f, -6f),
        };

        for (var i = 0; i < markers.Length - 1; i++)
        {
            CreateRibbonSegment(ribbon, markers[i], markers[i + 1], i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateLoopTrain(Transform parent, Vector3 localPosition, Material body, Material stripe)
    {
        var train = new GameObject("LoopTrain").transform;
        train.SetParent(parent, false);
        train.localPosition = localPosition;

        CreatePrimitive(train, PrimitiveType.Cube, "Body", Vector3.zero, new Vector3(4.2f, 1.4f, 1.0f), body);
        CreatePrimitive(train, PrimitiveType.Cube, "Cabin", new Vector3(0f, 0.35f, 0f), new Vector3(3.2f, 0.52f, 0.82f), _glass);
        CreatePrimitive(train, PrimitiveType.Cube, "Stripe", new Vector3(0f, -0.18f, 0.52f), new Vector3(4.0f, 0.18f, 0.06f), stripe);
        CreatePrimitive(train, PrimitiveType.Cylinder, "WheelA", new Vector3(-1.4f, -0.72f, 0.38f), new Vector3(0.18f, 0.14f, 0.18f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(train, PrimitiveType.Cylinder, "WheelB", new Vector3(1.4f, -0.72f, 0.38f), new Vector3(0.18f, 0.14f, 0.18f), _dark, Quaternion.Euler(90f, 0f, 0f));
    }

    private static void CreateDistrictCrown(Transform parent, string name, Vector3 position, Vector3 scale, Material accent, Material frame)
    {
        var crown = new GameObject(name).transform;
        crown.SetParent(parent, false);
        crown.localPosition = position;

        CreatePrimitive(crown, PrimitiveType.Cylinder, "Frame", Vector3.zero, scale, frame);
        CreatePrimitive(crown, PrimitiveType.Cylinder, "Accent", new Vector3(0f, 0.08f, 0f), new Vector3(scale.x * 0.84f, scale.y * 0.25f, scale.z * 0.84f), accent);

        for (var i = 0; i < 8; i++)
        {
            var angle = i * Mathf.PI * 2f / 8f;
            var pos = new Vector3(Mathf.Cos(angle) * scale.x * 0.36f, 0.28f, Mathf.Sin(angle) * scale.z * 0.36f);
            CreatePrimitive(crown, PrimitiveType.Cube, "Fin", pos, new Vector3(0.22f, 0.45f, 0.92f), accent, Quaternion.Euler(0f, -Mathf.Rad2Deg * angle, 0f));
        }
    }

    private static void CreateBroadcastCube(Transform parent, Vector3 position)
    {
        var cube = new GameObject("BroadcastCube").transform;
        cube.SetParent(parent, false);
        cube.localPosition = position;

        CreatePrimitive(cube, PrimitiveType.Cube, "Core", Vector3.zero, new Vector3(2.8f, 2.1f, 2.8f), _dark);
        CreatePrimitive(cube, PrimitiveType.Cube, "ScreenFront", new Vector3(0f, 0f, 1.42f), new Vector3(2.2f, 1.5f, 0.08f), _cyan);
        CreatePrimitive(cube, PrimitiveType.Cube, "ScreenBack", new Vector3(0f, 0f, -1.42f), new Vector3(2.2f, 1.5f, 0.08f), _cyan);
        CreatePrimitive(cube, PrimitiveType.Cube, "ScreenLeft", new Vector3(-1.42f, 0f, 0f), new Vector3(0.08f, 1.5f, 2.2f), _gold);
        CreatePrimitive(cube, PrimitiveType.Cube, "ScreenRight", new Vector3(1.42f, 0f, 0f), new Vector3(0.08f, 1.5f, 2.2f), _gold);
        CreatePrimitive(cube, PrimitiveType.Cylinder, "Stem", new Vector3(0f, -2.0f, 0f), new Vector3(0.16f, 4.0f, 0.16f), _metal);
    }

    private static void CreateRibbonSegment(Transform parent, Vector3 from, Vector3 to, Material accent)
    {
        var mid = (from + to) * 0.5f;
        var delta = to - from;
        var length = delta.magnitude;
        var yaw = Mathf.Atan2(delta.x, delta.z) * Mathf.Rad2Deg;
        var pitch = -Mathf.Asin(delta.normalized.y) * Mathf.Rad2Deg;
        CreatePrimitive(parent, PrimitiveType.Cube, "SkyRibbonSegment", mid, new Vector3(1.0f, 0.16f, length), accent, Quaternion.Euler(pitch, yaw, 0f));
    }
}
