using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusSpectacle(Transform root)
    {
        CreateStadiumMassEnvelope(root);
        CreateDistrictMassPavilions(root);
        CreateGrandArrivalPortal(root);
        CreateChampionPromenade(root);
        CreateStadiumSkyBridge(root);
        CreateDistrictConnectorCanopies(root);
        CreateBeaconForest(root);
        CreateEventRibbonRoof(root);
        CreateForecourtVideoTotems(root);
    }

    private static void CreateStadiumMassEnvelope(Transform root)
    {
        var mass = new GameObject("CampusStadiumMassEnvelope").transform;
        mass.SetParent(root, false);
        mass.localPosition = new Vector3(0f, 0f, -1.2f);

        CreatePrimitive(mass, PrimitiveType.Cube, "StadiumPodium", new Vector3(0f, 1.35f, 0f), new Vector3(28f, 2.7f, 18.8f), _concrete);
        CreatePrimitive(mass, PrimitiveType.Cube, "StadiumOuterWallNorth", new Vector3(0f, 4.6f, 16.4f), new Vector3(26.2f, 5.8f, 1.1f), _dark);
        CreatePrimitive(mass, PrimitiveType.Cube, "StadiumOuterWallSouth", new Vector3(0f, 4.4f, -16.4f), new Vector3(23.4f, 5.2f, 1.1f), _dark);
        CreatePrimitive(mass, PrimitiveType.Cube, "StadiumOuterWallWest", new Vector3(-20.8f, 4.8f, 0f), new Vector3(1.0f, 6.0f, 16.4f), _white);
        CreatePrimitive(mass, PrimitiveType.Cube, "StadiumOuterWallEast", new Vector3(20.8f, 4.8f, 0f), new Vector3(1.0f, 6.0f, 16.4f), _white);
        CreatePrimitive(mass, PrimitiveType.Cube, "StadiumMidRingNorth", new Vector3(0f, 7.3f, 14.9f), new Vector3(20.6f, 0.8f, 1.0f), _metal);
        CreatePrimitive(mass, PrimitiveType.Cube, "StadiumMidRingSouth", new Vector3(0f, 7.1f, -14.9f), new Vector3(18.8f, 0.8f, 1.0f), _metal);
        CreatePrimitive(mass, PrimitiveType.Cube, "StadiumVault", new Vector3(0f, 9.2f, 0f), new Vector3(18.2f, 1.0f, 11.6f), _dark);
        CreatePrimitive(mass, PrimitiveType.Cube, "StadiumCrownNorth", new Vector3(0f, 10.4f, 10.6f), new Vector3(16.4f, 0.24f, 0.22f), _cyan);
        CreatePrimitive(mass, PrimitiveType.Cube, "StadiumCrownSouth", new Vector3(0f, 10.2f, -10.6f), new Vector3(14.2f, 0.24f, 0.22f), _gold);

        for (var i = -4; i <= 4; i++)
        {
            var x = i * 4.8f;
            CreatePrimitive(mass, PrimitiveType.Cube, "StadiumButtressNorth", new Vector3(x, 3.0f, 15.3f), new Vector3(1.3f, 2.6f, 1.5f), i % 2 == 0 ? _metal : _concrete);
            CreatePrimitive(mass, PrimitiveType.Cube, "StadiumButtressSouth", new Vector3(x, 2.8f, -15.3f), new Vector3(1.3f, 2.2f, 1.5f), i % 2 == 0 ? _metal : _concrete);
        }
    }

    private static void CreateDistrictMassPavilions(Transform root)
    {
        CreateDistrictMassPavilion(root, "LabMassPavilion", new Vector3(-24.4f, 0f, -12.4f), new Vector3(11.8f, 6.8f, 7.4f), _cyan, _glass);
        CreateDistrictMassPavilion(root, "ShopMassPavilion", new Vector3(24.4f, 0f, -10.8f), new Vector3(12.4f, 6.2f, 8.0f), _gold, _dark);
        CreateDistrictMassPavilion(root, "MuseumMassPavilion", new Vector3(-24.0f, 0f, 20.8f), new Vector3(12.8f, 7.2f, 8.6f), _white, _gold);
        CreateDistrictMassPavilion(root, "MediaMassPavilion", new Vector3(-12.0f, 0f, 5.2f), new Vector3(8.8f, 5.0f, 5.8f), _blue, _dark);
    }

    private static void CreateDistrictMassPavilion(Transform root, string name, Vector3 center, Vector3 scale, Material accent, Material crown)
    {
        var pavilion = new GameObject(name).transform;
        pavilion.SetParent(root, false);
        pavilion.localPosition = center;

        CreatePrimitive(pavilion, PrimitiveType.Cube, "MassLower", new Vector3(0f, scale.y * 0.34f, 0f), new Vector3(scale.x, scale.y * 0.68f, scale.z), crown);
        CreatePrimitive(pavilion, PrimitiveType.Cube, "MassUpper", new Vector3(0f, scale.y * 0.76f, 0f), new Vector3(scale.x * 0.78f, scale.y * 0.24f, scale.z * 0.72f), accent);
        CreatePrimitive(pavilion, PrimitiveType.Cube, "MassPortal", new Vector3(0f, 2.1f, scale.z * 0.52f), new Vector3(scale.x * 0.34f, 3.8f, 0.9f), _dark);
        CreatePrimitive(pavilion, PrimitiveType.Cube, "MassScreen", new Vector3(0f, scale.y * 0.62f, scale.z * 0.50f), new Vector3(scale.x * 0.52f, scale.y * 0.18f, 0.08f), accent);
        CreatePrimitive(pavilion, PrimitiveType.Cylinder, "MassRoofDisc", new Vector3(0f, scale.y * 0.96f, 0f), new Vector3(scale.x * 0.16f, 0.12f, scale.x * 0.16f), _cyan);

        for (var side = -1; side <= 1; side += 2)
        {
            CreatePrimitive(pavilion, PrimitiveType.Cube, "MassFin", new Vector3(side * (scale.x * 0.54f), scale.y * 0.52f, 0f), new Vector3(0.42f, scale.y * 0.82f, scale.z * 0.84f), accent);
            CreatePointLight(pavilion, "MassLight", new Vector3(side * (scale.x * 0.42f), scale.y * 0.88f, scale.z * 0.26f), ResolveAccentColor(accent), 1.2f, 8.4f);
        }
    }

    private static void CreateGrandArrivalPortal(Transform root)
    {
        var portal = new GameObject("CampusGrandArrivalPortal").transform;
        portal.SetParent(root, false);
        portal.localPosition = new Vector3(0f, 0f, -10.4f);

        CreatePrimitive(portal, PrimitiveType.Cube, "PortalLeft", new Vector3(-7.2f, 4.9f, 0f), new Vector3(0.72f, 9.8f, 0.72f), _metal);
        CreatePrimitive(portal, PrimitiveType.Cube, "PortalRight", new Vector3(7.2f, 4.9f, 0f), new Vector3(0.72f, 9.8f, 0.72f), _metal);
        CreatePrimitive(portal, PrimitiveType.Cube, "PortalHeader", new Vector3(0f, 10.1f, 0f), new Vector3(15.8f, 0.72f, 0.82f), _dark);
        CreatePrimitive(portal, PrimitiveType.Cube, "PortalGlowStrip", new Vector3(0f, 9.8f, 0.44f), new Vector3(13.6f, 0.18f, 0.08f), _cyan);
        CreatePrimitive(portal, PrimitiveType.Cube, "PortalRearBeam", new Vector3(0f, 9.5f, -0.44f), new Vector3(12.8f, 0.14f, 0.08f), _gold);
        CreatePrimitive(portal, PrimitiveType.Cylinder, "PortalCrown", new Vector3(0f, 11.2f, 0f), new Vector3(1.8f, 0.16f, 1.8f), _gold);
        CreatePrimitive(portal, PrimitiveType.Cube, "PortalDeck", new Vector3(0f, 0.14f, 0.2f), new Vector3(12.8f, 0.06f, 2.2f), _concrete);

        for (var side = -1; side <= 1; side += 2)
        {
            CreatePrimitive(portal, PrimitiveType.Cube, "PortalSpine", new Vector3(side * 5.3f, 5.2f, 0f), new Vector3(0.24f, 7.2f, 0.32f), _cyan);
            CreatePointLight(portal, "PortalLight", new Vector3(side * 6.7f, 9.6f, 0.3f), new Color(0.22f, 0.84f, 1f), 1.6f, 12f);
        }

        for (var i = -2; i <= 2; i++)
        {
            var x = i * 2.6f;
            CreatePrimitive(portal, PrimitiveType.Cube, "PortalFloorLight", new Vector3(x, 0.17f, 0.86f), new Vector3(1.45f, 0.03f, 0.12f), i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreateChampionPromenade(Transform root)
    {
        var promenade = new GameObject("ChampionPromenade").transform;
        promenade.SetParent(root, false);
        promenade.localPosition = Vector3.zero;

        CreatePrimitive(promenade, PrimitiveType.Cube, "PromenadeAxis", new Vector3(0f, 0.12f, 1.2f), new Vector3(4.6f, 0.08f, 23.5f), _dark);
        CreatePrimitive(promenade, PrimitiveType.Cube, "PromenadeInset", new Vector3(0f, 0.15f, 1.2f), new Vector3(3.6f, 0.02f, 21.8f), _cyan);

        for (var i = 0; i < 10; i++)
        {
            var z = -9.5f + i * 2.4f;
            var side = i % 2 == 0 ? -1f : 1f;
            CreatePrimitive(promenade, PrimitiveType.Cube, "PromenadePlinth", new Vector3(side * 3.2f, 0.42f, z), new Vector3(1.6f, 0.72f, 1.6f), _concrete);
            CreatePrimitive(promenade, PrimitiveType.Cylinder, "PromenadeDisc", new Vector3(side * 3.2f, 1.12f, z), new Vector3(0.52f, 0.14f, 0.52f), i % 3 == 0 ? _gold : _white);
            CreatePrimitive(promenade, PrimitiveType.Cube, "PromenadeLightBlade", new Vector3(side * 2.2f, 1.8f, z), new Vector3(0.16f, 2.4f, 0.16f), _cyan);
        }

        for (var i = 0; i < 5; i++)
        {
            var z = -8.2f + i * 4.6f;
            CreatePrimitive(promenade, PrimitiveType.Cube, "PromenadeArchLeft", new Vector3(-2.4f, 3.2f, z), new Vector3(0.18f, 6.2f, 0.18f), _metal);
            CreatePrimitive(promenade, PrimitiveType.Cube, "PromenadeArchRight", new Vector3(2.4f, 3.2f, z), new Vector3(0.18f, 6.2f, 0.18f), _metal);
            CreatePrimitive(promenade, PrimitiveType.Cube, "PromenadeArchHead", new Vector3(0f, 6.3f, z), new Vector3(4.8f, 0.18f, 0.24f), i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreateStadiumSkyBridge(Transform root)
    {
        var bridge = new GameObject("StadiumSkyBridge").transform;
        bridge.SetParent(root, false);
        bridge.localPosition = Vector3.zero;

        CreatePrimitive(bridge, PrimitiveType.Cube, "BridgeDeck", new Vector3(0f, 6.8f, -2.4f), new Vector3(20.5f, 0.42f, 2.2f), _dark);
        CreatePrimitive(bridge, PrimitiveType.Cube, "BridgeGlow", new Vector3(0f, 6.92f, -1.52f), new Vector3(17.6f, 0.08f, 0.12f), _cyan);
        CreatePrimitive(bridge, PrimitiveType.Cube, "BridgeRearGlow", new Vector3(0f, 6.92f, -3.28f), new Vector3(14.8f, 0.08f, 0.12f), _gold);

        for (var side = -1; side <= 1; side += 2)
        {
            CreatePrimitive(bridge, PrimitiveType.Cube, "BridgeTower", new Vector3(side * 10.6f, 3.3f, -2.4f), new Vector3(0.64f, 6.6f, 0.64f), _metal);
            CreatePrimitive(bridge, PrimitiveType.Cube, "BridgeTowerCap", new Vector3(side * 10.6f, 6.9f, -2.4f), new Vector3(1.5f, 0.32f, 1.5f), _gold);
            CreatePrimitive(bridge, PrimitiveType.Cube, "BridgeBraceA", new Vector3(side * 8.2f, 5.2f, -2.4f), new Vector3(4.8f, 0.16f, 0.16f), _white, Quaternion.Euler(0f, 0f, side * -22f));
            CreatePrimitive(bridge, PrimitiveType.Cube, "BridgeBraceB", new Vector3(side * 8.2f, 2.2f, -2.4f), new Vector3(4.8f, 0.16f, 0.16f), _white, Quaternion.Euler(0f, 0f, side * 22f));
            CreatePointLight(bridge, "BridgeTowerLight", new Vector3(side * 10.3f, 6.6f, -1.7f), new Color(1f, 0.82f, 0.34f), 1.4f, 10f);
        }

        for (var i = -4; i <= 4; i++)
        {
            CreatePrimitive(bridge, PrimitiveType.Cube, "BridgePanel", new Vector3(i * 2.2f, 7.48f, -2.4f), new Vector3(1.52f, 0.72f, 0.08f), i % 2 == 0 ? _glass : _dark);
        }
    }

    private static void CreateDistrictConnectorCanopies(Transform root)
    {
        CreateConnectorCanopy(root, "LabConnectorCanopy", new Vector3(-12.6f, 0f, -10.4f), 15.0f, 6.4f, 3.4f, _cyan, 18f);
        CreateConnectorCanopy(root, "ShopConnectorCanopy", new Vector3(12.6f, 0f, -8.4f), 15.5f, 6.1f, 3.2f, _gold, -16f);
        CreateConnectorCanopy(root, "MuseumConnectorCanopy", new Vector3(-9.2f, 0f, 11.2f), 13.5f, 5.8f, 2.8f, _white, 12f);
    }

    private static void CreateConnectorCanopy(Transform root, string name, Vector3 center, float length, float height, float width, Material accent, float yRotation)
    {
        var canopy = new GameObject(name).transform;
        canopy.SetParent(root, false);
        canopy.localPosition = center;
        canopy.localRotation = Quaternion.Euler(0f, yRotation, 0f);

        CreatePrimitive(canopy, PrimitiveType.Cube, "CanopyDeck", new Vector3(0f, height, 0f), new Vector3(length, 0.24f, width), _dark);
        CreatePrimitive(canopy, PrimitiveType.Cube, "CanopyGlow", new Vector3(0f, height - 0.16f, 0f), new Vector3(length * 0.88f, 0.06f, width * 0.72f), accent);

        for (var side = -1; side <= 1; side += 2)
        {
            for (var i = -2; i <= 2; i++)
            {
                var x = i * (length * 0.18f);
                CreatePrimitive(canopy, PrimitiveType.Cube, "CanopyPost", new Vector3(x, height * 0.5f, side * (width * 0.44f)), new Vector3(0.18f, height, 0.18f), _metal);
            }
        }

        for (var i = -3; i <= 3; i++)
        {
            var x = i * (length * 0.13f);
            CreatePrimitive(canopy, PrimitiveType.Cube, "CanopyCrossBeam", new Vector3(x, height + 0.36f, 0f), new Vector3(0.12f, 0.58f, width * 0.82f), i % 2 == 0 ? _white : accent);
        }
    }

    private static void CreateBeaconForest(Transform root)
    {
        var beacons = new GameObject("CampusBeaconForest").transform;
        beacons.SetParent(root, false);
        beacons.localPosition = Vector3.zero;

        var positions = new[]
        {
            new Vector3(-28f, 0f, -3f),
            new Vector3(-21f, 0f, 6f),
            new Vector3(-8f, 0f, 18f),
            new Vector3(9f, 0f, 15f),
            new Vector3(22f, 0f, 8f),
            new Vector3(29f, 0f, -4f),
            new Vector3(18f, 0f, -24f),
            new Vector3(-18f, 0f, -26f)
        };

        for (var i = 0; i < positions.Length; i++)
        {
            var beacon = new GameObject($"SpectacleBeacon_{i}").transform;
            beacon.SetParent(beacons, false);
            beacon.localPosition = positions[i];

            var height = 8.5f + (i % 3) * 2.2f;
            var accent = i % 3 == 0 ? _cyan : i % 3 == 1 ? _gold : _red;
            CreatePrimitive(beacon, PrimitiveType.Cylinder, "BeaconStem", new Vector3(0f, height * 0.5f, 0f), new Vector3(0.18f, height, 0.18f), _metal);
            CreatePrimitive(beacon, PrimitiveType.Cube, "BeaconWingA", new Vector3(0f, height * 0.82f, 0f), new Vector3(2.6f, 0.18f, 0.22f), accent);
            CreatePrimitive(beacon, PrimitiveType.Cube, "BeaconWingB", new Vector3(0f, height * 0.72f, 0f), new Vector3(1.8f, 0.14f, 0.14f), _white);
            CreatePrimitive(beacon, PrimitiveType.Sphere, "BeaconCore", new Vector3(0f, height + 0.72f, 0f), new Vector3(0.58f, 0.58f, 0.58f), accent);
            CreatePointLight(beacon, "BeaconHalo", new Vector3(0f, height + 0.72f, 0f), ResolveAccentColor(accent), 1.45f, 10.5f);
        }
    }

    private static void CreateEventRibbonRoof(Transform root)
    {
        var ribbons = new GameObject("CampusEventRibbonRoof").transform;
        ribbons.SetParent(root, false);
        ribbons.localPosition = Vector3.zero;

        for (var i = 0; i < 3; i++)
        {
            var z = -5.8f + i * 6.2f;
            var length = 36f - i * 3.5f;
            var height = 8.8f + i * 1.1f;
            CreatePrimitive(ribbons, PrimitiveType.Cube, "RibbonSpan", new Vector3(0f, height, z), new Vector3(length, 0.12f, 0.22f), i % 2 == 0 ? _cyan : _gold, Quaternion.Euler(0f, 0f, i == 1 ? 5f : -4f));
            CreatePrimitive(ribbons, PrimitiveType.Cube, "RibbonBacker", new Vector3(0f, height - 0.18f, z - 0.22f), new Vector3(length * 0.92f, 0.08f, 0.14f), _dark, Quaternion.Euler(0f, 0f, i == 1 ? 5f : -4f));
        }

        for (var side = -1; side <= 1; side += 2)
        {
            for (var i = 0; i < 3; i++)
            {
                var z = -6.2f + i * 6.2f;
                var x = side * (14f + i * 2.5f);
                var height = 8.8f + i * 1.1f;
                CreatePrimitive(ribbons, PrimitiveType.Cube, "RibbonHanger", new Vector3(x, height * 0.5f, z), new Vector3(0.10f, height, 0.10f), _metal);
            }
        }
    }

    private static void CreateForecourtVideoTotems(Transform root)
    {
        var totems = new GameObject("ForecourtVideoTotems").transform;
        totems.SetParent(root, false);
        totems.localPosition = Vector3.zero;

        for (var side = -1; side <= 1; side += 2)
        {
            var x = side * 11.4f;
            var totem = new GameObject($"VideoTotem_{side}").transform;
            totem.SetParent(totems, false);
            totem.localPosition = new Vector3(x, 0f, -6.8f);

            CreatePrimitive(totem, PrimitiveType.Cube, "TotemBase", new Vector3(0f, 1.4f, 0f), new Vector3(1.4f, 2.8f, 1.4f), _dark);
            CreatePrimitive(totem, PrimitiveType.Cube, "TotemFrame", new Vector3(0f, 4.9f, 0f), new Vector3(2.1f, 4.6f, 0.42f), _metal);
            CreatePrimitive(totem, PrimitiveType.Cube, "TotemScreen", new Vector3(0f, 4.9f, 0.24f), new Vector3(1.68f, 3.6f, 0.08f), side < 0 ? _cyan : _gold);
            CreatePrimitive(totem, PrimitiveType.Cube, "TotemHeader", new Vector3(0f, 7.4f, 0f), new Vector3(1.2f, 0.28f, 0.52f), _white);
            CreatePointLight(totem, "TotemLight", new Vector3(0f, 5.3f, 0.8f), side < 0 ? new Color(0.22f, 0.84f, 1f) : new Color(1f, 0.78f, 0.28f), 1.2f, 7.5f);
        }
    }
}
