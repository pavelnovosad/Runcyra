using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusMegaVenueWorld(Transform root)
    {
        CreateCampusGrandGatewayArc(root);
        CreateCampusChampionSpine(root);
        CreateCampusSkyScreenField(root);
        CreateCampusTransitHalo(root);
        CreateCampusSolarCrown(root);
        CreateCampusHeroBridge(root);
    }

    private static void CreateStadiumMegaVenueWorld(Transform root)
    {
        CreateStadiumSuperRoofFrame(root);
        CreateStadiumMegaScreens(root);
        CreateStadiumTorchGarden(root);
        CreateStadiumHeroOculus(root);
        CreateStadiumOuterArchRing(root);
        CreateStadiumBroadcastPiers(root);
    }

    private static void CreateCampusGrandGatewayArc(Transform root)
    {
        var gateway = new GameObject("CampusGrandGatewayArc").transform;
        gateway.SetParent(root, false);

        CreatePrimitive(gateway, PrimitiveType.Cube, "LeftPylon", new Vector3(-24f, 14f, 74f), new Vector3(6f, 28f, 5f), _dark);
        CreatePrimitive(gateway, PrimitiveType.Cube, "RightPylon", new Vector3(24f, 14f, 74f), new Vector3(6f, 28f, 5f), _dark);
        CreatePrimitive(gateway, PrimitiveType.Cube, "CrossBeam", new Vector3(0f, 27f, 74f), new Vector3(46f, 2.2f, 4f), _white);
        CreatePrimitive(gateway, PrimitiveType.Cube, "GlowBeam", new Vector3(0f, 26.4f, 76.12f), new Vector3(40f, 0.32f, 0.12f), _cyan);
        CreatePrimitive(gateway, PrimitiveType.Cylinder, "CrownDisc", new Vector3(0f, 31.4f, 74f), new Vector3(6.5f, 0.24f, 6.5f), _gold);
    }

    private static void CreateCampusChampionSpine(Transform root)
    {
        var spine = new GameObject("CampusChampionSpine").transform;
        spine.SetParent(root, false);

        CreatePrimitive(spine, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.18f, 30f), new Vector3(15f, 0.18f, 64f), _concrete);
        CreatePrimitive(spine, PrimitiveType.Cube, "TrackInset", new Vector3(0f, 0.24f, 30f), new Vector3(4.4f, 0.06f, 60f), _dark);
        for (var i = -5; i <= 5; i++)
        {
            var z = 30f + i * 10f;
            CreatePrimitive(spine, PrimitiveType.Cube, $"GlowStripe_{i}", new Vector3(-6.2f, 0.26f, z), new Vector3(2.4f, 0.04f, 6.2f), i % 2 == 0 ? _gold : _cyan);
            CreatePrimitive(spine, PrimitiveType.Cube, $"GlowStripeMirror_{i}", new Vector3(6.2f, 0.26f, z), new Vector3(2.4f, 0.04f, 6.2f), i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateCampusSkyScreenField(Transform root)
    {
        var field = new GameObject("CampusSkyScreenField").transform;
        field.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-52f, 0f, 42f),
                     new Vector3(52f, 0f, 42f),
                     new Vector3(-52f, 0f, -42f),
                     new Vector3(52f, 0f, -42f),
                 })
        {
            CreatePrimitive(field, PrimitiveType.Cylinder, "Mast", pos + new Vector3(0f, 14f, 0f), new Vector3(0.42f, 28f, 0.42f), _metal);
            CreatePrimitive(field, PrimitiveType.Cube, "Screen", pos + new Vector3(0f, 20f, 0f), new Vector3(10f, 6.5f, 0.24f), pos.x < 0f ? _cyan : _gold, Quaternion.Euler(0f, pos.x < 0f ? 18f : -18f, 0f));
            CreatePrimitive(field, PrimitiveType.Cube, "ScreenFrame", pos + new Vector3(0f, 20f, -0.18f), new Vector3(10.8f, 7.2f, 0.12f), _dark, Quaternion.Euler(0f, pos.x < 0f ? 18f : -18f, 0f));
        }
    }

    private static void CreateCampusTransitHalo(Transform root)
    {
        var halo = new GameObject("CampusTransitHalo").transform;
        halo.SetParent(root, false);

        // Realistic bowl floor: a concrete outer apron at ground level and a grass
        // infield INSIDE the track oval — the old neon discs floated above the
        // track and hid it completely (nothing like a real stadium).
        CreatePrimitive(halo, PrimitiveType.Cylinder, "OuterRing", new Vector3(0f, 0.020f, 42f), new Vector3(158f, 0.012f, 158f), _concrete);
        CreatePrimitive(halo, PrimitiveType.Cylinder, "InnerGlow", new Vector3(0f, 0.045f, 42f), new Vector3(120f, 0.012f, 120f), _grass);
        for (var i = 0; i < 6; i++)
        {
            var angle = i * Mathf.PI / 3f;
            var pos = new Vector3(Mathf.Cos(angle) * 58f, 1.8f, Mathf.Sin(angle) * 58f);
            CreatePrimitive(halo, PrimitiveType.Cube, $"Station_{i}", pos, new Vector3(7f, 3f, 3.4f), i % 2 == 0 ? _white : _dark);
            CreatePrimitive(halo, PrimitiveType.Cube, $"StationGlow_{i}", pos + new Vector3(0f, 1.4f, 1.72f), new Vector3(5.8f, 0.18f, 0.08f), i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateCampusSolarCrown(Transform root)
    {
        var crown = new GameObject("CampusSolarCrown").transform;
        crown.SetParent(root, false);

        for (var i = 0; i < 10; i++)
        {
            var angle = i * Mathf.PI * 0.2f;
            var pos = new Vector3(Mathf.Cos(angle) * 68f, 10f, Mathf.Sin(angle) * 68f);
            CreatePrimitive(crown, PrimitiveType.Cube, $"Fin_{i}", pos, new Vector3(2.8f, 16f, 0.7f), _white, Quaternion.Euler(0f, -Mathf.Rad2Deg * angle, 24f));
            CreatePrimitive(crown, PrimitiveType.Cube, $"FinGlow_{i}", pos + new Vector3(0f, 4.2f, 0f), new Vector3(1.8f, 6.4f, 0.08f), i % 2 == 0 ? _gold : _cyan, Quaternion.Euler(0f, -Mathf.Rad2Deg * angle, 24f));
        }
    }

    private static void CreateCampusHeroBridge(Transform root)
    {
        var bridge = new GameObject("CampusHeroBridge").transform;
        bridge.SetParent(root, false);

        CreatePrimitive(bridge, PrimitiveType.Cube, "Deck", new Vector3(0f, 8.6f, -52f), new Vector3(30f, 0.20f, 4.4f), _white);
        CreatePrimitive(bridge, PrimitiveType.Cube, "GuardA", new Vector3(0f, 9.6f, -49.9f), new Vector3(28f, 1.6f, 0.08f), _glass);
        CreatePrimitive(bridge, PrimitiveType.Cube, "GuardB", new Vector3(0f, 9.6f, -54.1f), new Vector3(28f, 1.6f, 0.08f), _glass);
        CreatePrimitive(bridge, PrimitiveType.Cylinder, "SupportA", new Vector3(-12f, 4.4f, -52f), new Vector3(0.38f, 8.8f, 0.38f), _metal);
        CreatePrimitive(bridge, PrimitiveType.Cylinder, "SupportB", new Vector3(12f, 4.4f, -52f), new Vector3(0.38f, 8.8f, 0.38f), _metal);
        CreatePrimitive(bridge, PrimitiveType.Cube, "EdgeGlow", new Vector3(0f, 8.42f, -52f), new Vector3(24f, 0.04f, 3.2f), _gold);
    }

    private static void CreateStadiumSuperRoofFrame(Transform root)
    {
        var roof = new GameObject("StadiumSuperRoofFrame").transform;
        roof.SetParent(root, false);

        CreatePrimitive(roof, PrimitiveType.Cylinder, "Halo", new Vector3(0f, 30f, 42f), new Vector3(140f, 0.30f, 140f), _white);
        CreatePrimitive(roof, PrimitiveType.Cylinder, "GlowHalo", new Vector3(0f, 29.7f, 42f), new Vector3(136f, 0.06f, 136f), _white);
        for (var i = 0; i < 12; i++)
        {
            var angle = i * Mathf.PI / 6f;
            var pos = new Vector3(Mathf.Cos(angle) * 22f, 14f, Mathf.Sin(angle) * 22f);
            CreatePrimitive(roof, PrimitiveType.Cube, $"Rib_{i}", pos, new Vector3(1.4f, 11f, 0.9f), _dark, Quaternion.Euler(0f, -Mathf.Rad2Deg * angle, 20f));
        }
    }

    private static void CreateStadiumMegaScreens(Transform root)
    {
        var screens = new GameObject("StadiumMegaScreens").transform;
        screens.SetParent(root, false);

        foreach (var screen in new[]
                 {
                     (new Vector3(0f, 12f, 33f), 0f, _cyan),
                     (new Vector3(0f, 12f, -33f), 180f, _gold),
                     (new Vector3(33f, 12f, 0f), -90f, _red),
                     (new Vector3(-33f, 12f, 0f), 90f, _blue),
                 })
        {
            CreatePrimitive(screens, PrimitiveType.Cube, "ScreenBody", screen.Item1, new Vector3(12f, 7f, 0.32f), screen.Item3, Quaternion.Euler(0f, screen.Item2, 0f));
            CreatePrimitive(screens, PrimitiveType.Cube, "ScreenFrame", screen.Item1 + new Vector3(0f, 0f, screen.Item2 == 0f ? -0.18f : 0f), new Vector3(13f, 7.8f, 0.12f), _dark, Quaternion.Euler(0f, screen.Item2, 0f));
            CreatePrimitive(screens, PrimitiveType.Cylinder, "ScreenMast", screen.Item1 + new Vector3(0f, -6f, 0f), new Vector3(0.5f, 12f, 0.5f), _metal);
        }
    }

    private static void CreateStadiumTorchGarden(Transform root)
    {
        var garden = new GameObject("StadiumTorchGarden").transform;
        garden.SetParent(root, false);

        for (var i = 0; i < 8; i++)
        {
            var angle = i * Mathf.PI * 0.25f;
            var pos = new Vector3(Mathf.Cos(angle) * 26f, 0f, Mathf.Sin(angle) * 26f);
            CreatePrimitive(garden, PrimitiveType.Cylinder, $"TorchStem_{i}", pos + new Vector3(0f, 3.4f, 0f), new Vector3(0.22f, 6.8f, 0.22f), _metal);
            CreatePrimitive(garden, PrimitiveType.Sphere, $"TorchFlame_{i}", pos + new Vector3(0f, 7.1f, 0f), new Vector3(0.6f, 0.6f, 0.6f), i % 2 == 0 ? _gold : _cyan);
            CreatePointLight(garden, $"TorchLight_{i}", pos + new Vector3(0f, 7.1f, 0f), i % 2 == 0 ? new Color(1f, 0.76f, 0.24f) : new Color(0.16f, 0.85f, 1f), 2.8f, 10f);
        }
    }

    private static void CreateStadiumHeroOculus(Transform root)
    {
        var oculus = new GameObject("StadiumHeroOculus").transform;
        oculus.SetParent(root, false);

        CreatePrimitive(oculus, PrimitiveType.Cylinder, "BaseDisc", new Vector3(0f, 0.125f, 0f), new Vector3(6.6f, 0.01f, 6.6f), _grassLight);   // centre circle mown into the grass, not a stage
        CreatePrimitive(oculus, PrimitiveType.Cylinder, "InnerDisc", new Vector3(0f, 0.24f, 0f), new Vector3(4.8f, 0.06f, 4.8f), _dark);
        CreatePrimitive(oculus, PrimitiveType.Cylinder, "GlowDisc", new Vector3(0f, 0.28f, 0f), new Vector3(3.9f, 0.04f, 3.9f), _cyan);
        CreatePrimitive(oculus, PrimitiveType.Cylinder, "RingA", new Vector3(0f, 4.2f, 0f), new Vector3(5.8f, 0.14f, 5.8f), _gold);
        CreatePrimitive(oculus, PrimitiveType.Cylinder, "RingB", new Vector3(0f, 7.8f, 0f), new Vector3(4.6f, 0.12f, 4.6f), _white);
        for (var i = 0; i < 4; i++)
        {
            var angle = i * Mathf.PI * 0.5f;
            var offset = new Vector3(Mathf.Cos(angle) * 2.4f, 4f, Mathf.Sin(angle) * 2.4f);
            CreatePrimitive(oculus, PrimitiveType.Cylinder, $"Column_{i}", offset, new Vector3(0.24f, 8f, 0.24f), _metal);
        }
    }

    private static void CreateStadiumOuterArchRing(Transform root)
    {
        var archRing = new GameObject("StadiumOuterArchRing").transform;
        archRing.SetParent(root, false);

        for (var i = 0; i < 10; i++)
        {
            var angle = i * Mathf.PI * 0.2f;
            var pos = new Vector3(Mathf.Cos(angle) * 34f, 10f, Mathf.Sin(angle) * 34f);
            CreatePrimitive(archRing, PrimitiveType.Cube, $"Arch_{i}", pos, new Vector3(2f, 16f, 1f), i % 2 == 0 ? _white : _dark, Quaternion.Euler(0f, -Mathf.Rad2Deg * angle, 18f));
            CreatePrimitive(archRing, PrimitiveType.Cube, $"ArchGlow_{i}", pos + new Vector3(0f, 4.4f, 0f), new Vector3(1.1f, 6.6f, 0.08f), i % 2 == 0 ? _cyan : _gold, Quaternion.Euler(0f, -Mathf.Rad2Deg * angle, 18f));
        }
    }

    private static void CreateStadiumBroadcastPiers(Transform root)
    {
        var piers = new GameObject("StadiumBroadcastPiers").transform;
        piers.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-28f, 0f, 24f),
                     new Vector3(28f, 0f, 24f),
                 })
        {
            CreatePrimitive(piers, PrimitiveType.Cube, "Deck", pos + new Vector3(0f, 5.2f, 0f), new Vector3(6.4f, 0.20f, 8.4f), _dark);
            CreatePrimitive(piers, PrimitiveType.Cube, "Canopy", pos + new Vector3(0f, 8.6f, 0f), new Vector3(7f, 0.16f, 9f), _white);
            CreatePrimitive(piers, PrimitiveType.Cube, "Desk", pos + new Vector3(0f, 5.8f, 2.6f), new Vector3(3.4f, 0.8f, 1f), _white);
            CreatePrimitive(piers, PrimitiveType.Cylinder, "LegA", pos + new Vector3(-2.6f, 2.6f, -3.2f), new Vector3(0.2f, 5.2f, 0.2f), _metal);
            CreatePrimitive(piers, PrimitiveType.Cylinder, "LegB", pos + new Vector3(2.6f, 2.6f, -3.2f), new Vector3(0.2f, 5.2f, 0.2f), _metal);
            CreatePrimitive(piers, PrimitiveType.Cylinder, "LegC", pos + new Vector3(-2.6f, 2.6f, 3.2f), new Vector3(0.2f, 5.2f, 0.2f), _metal);
            CreatePrimitive(piers, PrimitiveType.Cylinder, "LegD", pos + new Vector3(2.6f, 2.6f, 3.2f), new Vector3(0.2f, 5.2f, 0.2f), _metal);
            CreatePrimitive(piers, PrimitiveType.Cube, "Accent", pos + new Vector3(0f, 8.44f, 3.86f), new Vector3(5.8f, 0.06f, 0.08f), pos.x < 0f ? _cyan : _gold);
        }
    }
}
