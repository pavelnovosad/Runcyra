using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusCrowdLifeWorld(Transform root)
    {
        CreateCampusFanConcourse(root);
        CreateCampusPhotoOpAxis(root);
        CreateCampusHospitalityLane(root);
        CreateCampusParadeAssembly(root);
        CreateCampusCommunityCourts(root);
    }

    private static void CreateStadiumCrowdLifeWorld(Transform root)
    {
        CreateStadiumConcoursePulse(root);
        CreateStadiumCeremonialPlaza(root);
        CreateStadiumHospitalityBalconies(root);
        CreateStadiumFanWalls(root);
        CreateStadiumTunnelParade(root);
    }

    private static void CreateCampusFanConcourse(Transform root)
    {
        var concourse = new GameObject("CampusFanConcourse").transform;
        concourse.SetParent(root, false);

        CreatePrimitive(concourse, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.08f, -29.5f), new Vector3(24f, 0.06f, 4.4f), _concrete);
        CreatePrimitive(concourse, PrimitiveType.Cube, "Ribbon", new Vector3(0f, 0.12f, -29.5f), new Vector3(20f, 0.02f, 0.12f), _cyan);

        for (var i = -4; i <= 4; i++)
        {
            CreateCrowdPod(concourse, $"ConcourseCrowd_{i}", new Vector3(i * 2.2f, 0f, -28.8f + (i % 2 == 0 ? -0.5f : 0.5f)), 5 + Mathf.Abs(i % 3), i % 2 == 0 ? _gold : _blue);
        }
    }

    private static void CreateCampusPhotoOpAxis(Transform root)
    {
        var axis = new GameObject("CampusPhotoOpAxis").transform;
        axis.SetParent(root, false);

        CreatePrimitive(axis, PrimitiveType.Cube, "AxisDeck", new Vector3(-23f, 0.08f, 20f), new Vector3(8f, 0.06f, 12f), _white);
        CreatePrimitive(axis, PrimitiveType.Cube, "Backdrop", new Vector3(-23f, 3.2f, 24.8f), new Vector3(7.0f, 6.0f, 0.14f), _dark);
        CreatePrimitive(axis, PrimitiveType.Cube, "Glow", new Vector3(-23f, 3.1f, 24.92f), new Vector3(5.6f, 0.10f, 0.08f), _gold);
        CreatePrimitive(axis, PrimitiveType.Cylinder, "HeroDisc", new Vector3(-23f, 0.18f, 19.2f), new Vector3(1.8f, 0.08f, 1.8f), _cyan);

        CreateCrowdPod(axis, "PhotoOpCrowdA", new Vector3(-25.4f, 0f, 16.4f), 7, _red);
        CreateCrowdPod(axis, "PhotoOpCrowdB", new Vector3(-20.6f, 0f, 16.8f), 6, _blue);
    }

    private static void CreateCampusHospitalityLane(Transform root)
    {
        var lane = new GameObject("CampusHospitalityLane").transform;
        lane.SetParent(root, false);

        for (var i = 0; i < 4; i++)
        {
            var z = -8f + i * 5.4f;
            CreateHospitalityCabana(lane, new Vector3(31.2f, 0f, z), i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreateCampusParadeAssembly(Transform root)
    {
        var parade = new GameObject("CampusParadeAssembly").transform;
        parade.SetParent(root, false);

        CreatePrimitive(parade, PrimitiveType.Cube, "AssemblyDeck", new Vector3(0f, 0.08f, 36.2f), new Vector3(16f, 0.06f, 3.6f), _dark);
        CreatePrimitive(parade, PrimitiveType.Cube, "AssemblyGlow", new Vector3(0f, 0.11f, 36.2f), new Vector3(12.4f, 0.03f, 0.10f), _gold);

        for (var i = 0; i < 5; i++)
        {
            CreateHeroAthleteFigure(parade, $"ParadeFigure_{i}", new Vector3(-6f + i * 3f, 0f, 36.2f), 1.0f, HeroAthletePose.ForwardStride, i % 2 == 0 ? _blue : _red, i % 2 == 0 ? _gold : _white);
        }
    }

    private static void CreateCampusCommunityCourts(Transform root)
    {
        var courts = new GameObject("CampusCommunityCourts").transform;
        courts.SetParent(root, false);

        CreatePrimitive(courts, PrimitiveType.Cube, "CourtA", new Vector3(22f, 0.05f, 29f), new Vector3(8f, 0.05f, 6f), _dark);
        CreatePrimitive(courts, PrimitiveType.Cube, "CourtALineA", new Vector3(22f, 0.09f, 29f), new Vector3(7.2f, 0.02f, 0.08f), _white);
        CreatePrimitive(courts, PrimitiveType.Cube, "CourtALineB", new Vector3(22f, 0.09f, 26.6f), new Vector3(7.2f, 0.02f, 0.08f), _white);
        CreatePrimitive(courts, PrimitiveType.Cube, "CourtB", new Vector3(-22f, 0.05f, 29f), new Vector3(8f, 0.05f, 6f), _dark);
        CreatePrimitive(courts, PrimitiveType.Cube, "CourtBLineA", new Vector3(-22f, 0.09f, 29f), new Vector3(7.2f, 0.02f, 0.08f), _white);
        CreatePrimitive(courts, PrimitiveType.Cube, "CourtBLineB", new Vector3(-22f, 0.09f, 26.6f), new Vector3(7.2f, 0.02f, 0.08f), _white);
    }

    private static void CreateStadiumConcoursePulse(Transform root)
    {
        var pulse = new GameObject("StadiumConcoursePulse").transform;
        pulse.SetParent(root, false);

        for (var i = 0; i < 12; i++)
        {
            var angle = i * Mathf.PI * 2f / 12f;
            var x = Mathf.Cos(angle) * 18.6f;
            var z = Mathf.Sin(angle) * 18.6f;
            var yaw = -Mathf.Rad2Deg * angle;
            CreatePrimitive(pulse, PrimitiveType.Cube, "PulsePanel", new Vector3(x, 1.2f, z), new Vector3(2.0f, 0.14f, 0.24f), i % 2 == 0 ? _cyan : _gold, Quaternion.Euler(0f, yaw, 0f));
        }
    }

    private static void CreateStadiumCeremonialPlaza(Transform root)
    {
        var plaza = new GameObject("StadiumCeremonialPlaza").transform;
        plaza.SetParent(root, false);

        CreatePrimitive(plaza, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.08f, 14.8f), new Vector3(10f, 0.06f, 4.0f), _concrete);
        CreatePrimitive(plaza, PrimitiveType.Cylinder, "MedalDisc", new Vector3(0f, 0.16f, 14.8f), new Vector3(1.8f, 0.08f, 1.8f), _gold);
        CreatePrimitive(plaza, PrimitiveType.Cube, "BackRibbon", new Vector3(0f, 2.8f, 16.8f), new Vector3(8.2f, 4.2f, 0.14f), _dark);
        CreatePrimitive(plaza, PrimitiveType.Cube, "RibbonGlow", new Vector3(0f, 3.0f, 16.92f), new Vector3(6.4f, 0.10f, 0.08f), _cyan);
    }

    private static void CreateStadiumHospitalityBalconies(Transform root)
    {
        var balconies = new GameObject("StadiumHospitalityBalconies").transform;
        balconies.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-12f, 6.8f, 18.2f),
                     new Vector3(12f, 6.8f, 18.2f),
                 })
        {
            CreatePrimitive(balconies, PrimitiveType.Cube, "BalconyDeck", pos, new Vector3(6.0f, 0.18f, 2.2f), _white);
            CreatePrimitive(balconies, PrimitiveType.Cube, "BalconyRail", pos + new Vector3(0f, 0.6f, 1.0f), new Vector3(5.6f, 1.0f, 0.08f), _glass);
            CreatePrimitive(balconies, PrimitiveType.Cube, "BalconyGlow", pos + new Vector3(0f, -0.08f, 0.9f), new Vector3(4.8f, 0.04f, 0.08f), pos.x < 0f ? _cyan : _gold);
        }
    }

    private static void CreateStadiumFanWalls(Transform root)
    {
        var walls = new GameObject("StadiumFanWalls").transform;
        walls.SetParent(root, false);

        CreateFanWall(walls, new Vector3(-20.8f, 0f, 0f), 90f, _blue, _gold);
        CreateFanWall(walls, new Vector3(20.8f, 0f, 0f), -90f, _red, _cyan);
    }

    private static void CreateStadiumTunnelParade(Transform root)
    {
        var parade = new GameObject("StadiumTunnelParade").transform;
        parade.SetParent(root, false);

        CreatePrimitive(parade, PrimitiveType.Cube, "TunnelAxis", new Vector3(0f, 0.08f, 23.2f), new Vector3(6.4f, 0.06f, 5.2f), _dark);
        for (var i = 0; i < 4; i++)
        {
            var x = -2.4f + i * 1.6f;
            CreatePrimitive(parade, PrimitiveType.Cylinder, "FlagPole", new Vector3(x, 2.0f, 25.2f), new Vector3(0.06f, 4.0f, 0.06f), _metal);
            CreatePrimitive(parade, PrimitiveType.Cube, "Flag", new Vector3(x + 0.46f, 3.3f, 25.2f), new Vector3(0.82f, 0.42f, 0.04f), i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreateHospitalityCabana(Transform parent, Vector3 position, Material accent)
    {
        var cabana = new GameObject("HospitalityCabana").transform;
        cabana.SetParent(parent, false);
        cabana.localPosition = position;

        CreatePrimitive(cabana, PrimitiveType.Cube, "Roof", new Vector3(0f, 2.6f, 0f), new Vector3(4.0f, 0.16f, 2.8f), _dark);
        CreatePrimitive(cabana, PrimitiveType.Cube, "Glow", new Vector3(0f, 2.46f, 0f), new Vector3(3.0f, 0.04f, 1.8f), accent);
        CreatePrimitive(cabana, PrimitiveType.Cube, "BenchA", new Vector3(-0.9f, 0.42f, 0f), new Vector3(1.2f, 0.22f, 0.72f), _white);
        CreatePrimitive(cabana, PrimitiveType.Cube, "BenchB", new Vector3(0.9f, 0.42f, 0f), new Vector3(1.2f, 0.22f, 0.72f), _white);
        foreach (var sx in new[] { -1f, 1f })
        {
            foreach (var sz in new[] { -1f, 1f })
            {
                CreatePrimitive(cabana, PrimitiveType.Cylinder, "Leg", new Vector3(sx * 1.4f, 1.2f, sz * 0.9f), new Vector3(0.10f, 2.4f, 0.10f), _metal);
            }
        }
    }

    private static void CreateFanWall(Transform parent, Vector3 position, float yaw, Material a, Material b)
    {
        var wall = new GameObject("FanWall").transform;
        wall.SetParent(parent, false);
        wall.localPosition = position;
        wall.localRotation = Quaternion.Euler(0f, yaw, 0f);

        CreatePrimitive(wall, PrimitiveType.Cube, "Backdrop", new Vector3(0f, 2.0f, 0f), new Vector3(8.0f, 4.0f, 0.14f), _dark);
        for (var row = 0; row < 3; row++)
        {
            for (var col = 0; col < 5; col++)
            {
                var x = -3.0f + col * 1.5f;
                var y = 0.8f + row * 1.0f;
                CreatePrimitive(wall, PrimitiveType.Cube, "Panel", new Vector3(x, y, 0.08f), new Vector3(1.0f, 0.72f, 0.06f), (row + col) % 2 == 0 ? a : b);
            }
        }
    }
}
