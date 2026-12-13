using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusDestinationWorld(Transform root)
    {
        CreateCampusArrivalHotel(root);
        CreateCampusInnovationCenter(root);
        CreateCampusSkyGardens(root);
        CreateCampusWaterPromenade(root);
        CreateCampusAmphitheater(root);
        CreateCampusSignaturePylons(root);
    }

    private static void CreateStadiumDestinationWorld(Transform root)
    {
        CreateStadiumPremiumSuites(root);
        CreateStadiumSponsorGallery(root);
        CreateStadiumRoofClub(root);
        CreateStadiumCeremonyGarden(root);
        CreateStadiumArrivalCanopy(root);
        CreateStadiumMediaFacade(root);
    }

    private static void CreateCampusArrivalHotel(Transform root)
    {
        var hotel = new GameObject("CampusArrivalHotel").transform;
        hotel.SetParent(root, false);

        CreatePrimitive(hotel, PrimitiveType.Cube, "TowerA", new Vector3(-12f, 11f, 58f), new Vector3(10f, 22f, 7f), _white);
        CreatePrimitive(hotel, PrimitiveType.Cube, "TowerB", new Vector3(2f, 9f, 58f), new Vector3(8f, 18f, 6f), _white);
        CreatePrimitive(hotel, PrimitiveType.Cube, "Podium", new Vector3(-5f, 3.2f, 54f), new Vector3(24f, 6.4f, 11f), _dark);
        CreatePrimitive(hotel, PrimitiveType.Cube, "GlassA", new Vector3(-12f, 11.2f, 61.56f), new Vector3(7.8f, 16.4f, 0.08f), _glass);
        CreatePrimitive(hotel, PrimitiveType.Cube, "GlassB", new Vector3(2f, 9.2f, 61.06f), new Vector3(6.0f, 13.4f, 0.08f), _glass);
        CreatePrimitive(hotel, PrimitiveType.Cube, "HeaderGlow", new Vector3(-5f, 5.8f, 59.64f), new Vector3(18f, 0.14f, 0.08f), _gold);
    }

    private static void CreateCampusInnovationCenter(Transform root)
    {
        var center = new GameObject("CampusInnovationCenter").transform;
        center.SetParent(root, false);

        CreatePrimitive(center, PrimitiveType.Cylinder, "Core", new Vector3(42f, 4.6f, -34f), new Vector3(7f, 9.2f, 7f), _white);
        CreatePrimitive(center, PrimitiveType.Cylinder, "GlassCore", new Vector3(42f, 4.8f, -34f), new Vector3(5.8f, 7.2f, 5.8f), _glass);
        CreatePrimitive(center, PrimitiveType.Cylinder, "Halo", new Vector3(42f, 9.6f, -34f), new Vector3(8.6f, 0.18f, 8.6f), _cyan);
        CreatePrimitive(center, PrimitiveType.Cube, "BridgeA", new Vector3(35f, 4.2f, -34f), new Vector3(8f, 0.16f, 2.4f), _dark);
        CreatePrimitive(center, PrimitiveType.Cube, "BridgeB", new Vector3(49f, 4.2f, -34f), new Vector3(8f, 0.16f, 2.4f), _dark);
    }

    private static void CreateCampusSkyGardens(Transform root)
    {
        var gardens = new GameObject("CampusSkyGardens").transform;
        gardens.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-26f, 6.8f, 42f),
                     new Vector3(26f, 6.8f, 42f),
                 })
        {
            CreatePrimitive(gardens, PrimitiveType.Cube, "Deck", pos, new Vector3(10f, 0.18f, 6f), _white);
            CreatePrimitive(gardens, PrimitiveType.Cube, "Inset", pos + new Vector3(0f, 0.06f, 0f), new Vector3(8f, 0.08f, 4.2f), _grass);
            CreatePrimitive(gardens, PrimitiveType.Cube, "Guard", pos + new Vector3(0f, 0.72f, 2.92f), new Vector3(8.6f, 1.0f, 0.08f), _glass);
            CreatePrimitive(gardens, PrimitiveType.Cube, "Glow", pos + new Vector3(0f, -0.06f, -2.86f), new Vector3(7.2f, 0.04f, 0.08f), pos.x < 0f ? _cyan : _gold);
        }
    }

    private static void CreateCampusWaterPromenade(Transform root)
    {
        var promenade = new GameObject("CampusWaterPromenade").transform;
        promenade.SetParent(root, false);

        CreatePrimitive(promenade, PrimitiveType.Cube, "Canal", new Vector3(0f, 0.02f, 44f), new Vector3(28f, 0.04f, 3.2f), _glass);
        CreatePrimitive(promenade, PrimitiveType.Cube, "WalkA", new Vector3(0f, 0.08f, 41.8f), new Vector3(30f, 0.06f, 1.2f), _concrete);
        CreatePrimitive(promenade, PrimitiveType.Cube, "WalkB", new Vector3(0f, 0.08f, 46.2f), new Vector3(30f, 0.06f, 1.2f), _concrete);

        for (var i = -5; i <= 5; i++)
        {
            var x = i * 2.6f;
            CreatePrimitive(promenade, PrimitiveType.Cylinder, "FountainStem", new Vector3(x, 0.34f, 44f), new Vector3(0.06f, 0.68f, 0.06f), _metal);
            CreatePrimitive(promenade, PrimitiveType.Sphere, "FountainGlow", new Vector3(x, 0.78f, 44f), new Vector3(0.14f, 0.14f, 0.14f), i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateCampusAmphitheater(Transform root)
    {
        var theater = new GameObject("CampusAmphitheater").transform;
        theater.SetParent(root, false);

        CreatePrimitive(theater, PrimitiveType.Cylinder, "Bowl", new Vector3(-44f, 0.08f, -34f), new Vector3(9f, 0.08f, 9f), _concrete);
        for (var i = 0; i < 4; i++)
        {
            CreatePrimitive(theater, PrimitiveType.Cylinder, "Tier", new Vector3(-44f, 0.18f + i * 0.22f, -34f), new Vector3(7.8f - i * 1.1f, 0.10f, 7.8f - i * 1.1f), i % 2 == 0 ? _dark : _white);
        }
        CreatePrimitive(theater, PrimitiveType.Cube, "Stage", new Vector3(-44f, 0.42f, -30.2f), new Vector3(6.4f, 0.18f, 2.6f), _dark);
        CreatePrimitive(theater, PrimitiveType.Cube, "StageGlow", new Vector3(-44f, 0.52f, -28.96f), new Vector3(4.8f, 0.04f, 0.08f), _gold);
    }

    private static void CreateCampusSignaturePylons(Transform root)
    {
        var pylons = new GameObject("CampusSignaturePylons").transform;
        pylons.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-54f, 0f, -12f),
                     new Vector3(-54f, 0f, 18f),
                     new Vector3(54f, 0f, -12f),
                     new Vector3(54f, 0f, 18f),
                 })
        {
            CreatePrimitive(pylons, PrimitiveType.Cube, "Pylon", pos + new Vector3(0f, 11f, 0f), new Vector3(2.4f, 22f, 2.4f), _dark);
            CreatePrimitive(pylons, PrimitiveType.Cube, "PylonGlow", pos + new Vector3(0f, 14f, 1.24f), new Vector3(1.6f, 8.6f, 0.08f), pos.x < 0f ? _cyan : _gold);
            CreatePrimitive(pylons, PrimitiveType.Sphere, "Cap", pos + new Vector3(0f, 23.4f, 0f), new Vector3(0.62f, 0.62f, 0.62f), _white);
        }
    }

    private static void CreateStadiumPremiumSuites(Transform root)
    {
        var suites = new GameObject("StadiumPremiumSuites").transform;
        suites.SetParent(root, false);

        CreatePrimitive(suites, PrimitiveType.Cube, "WestSuite", new Vector3(-16f, 8.4f, 20.6f), new Vector3(9.4f, 4.6f, 4.0f), _white);
        CreatePrimitive(suites, PrimitiveType.Cube, "EastSuite", new Vector3(16f, 8.4f, 20.6f), new Vector3(9.4f, 4.6f, 4.0f), _white);
        CreatePrimitive(suites, PrimitiveType.Cube, "WestGlass", new Vector3(-16f, 8.4f, 22.64f), new Vector3(7.2f, 2.8f, 0.08f), _glass);
        CreatePrimitive(suites, PrimitiveType.Cube, "EastGlass", new Vector3(16f, 8.4f, 22.64f), new Vector3(7.2f, 2.8f, 0.08f), _glass);
        CreatePrimitive(suites, PrimitiveType.Cube, "WestGlow", new Vector3(-16f, 10.2f, 22.74f), new Vector3(6.4f, 0.10f, 0.08f), _cyan);
        CreatePrimitive(suites, PrimitiveType.Cube, "EastGlow", new Vector3(16f, 10.2f, 22.74f), new Vector3(6.4f, 0.10f, 0.08f), _gold);
    }

    private static void CreateStadiumSponsorGallery(Transform root)
    {
        var gallery = new GameObject("StadiumSponsorGallery").transform;
        gallery.SetParent(root, false);

        CreatePrimitive(gallery, PrimitiveType.Cube, "GalleryDeck", new Vector3(0f, 0.08f, -26.2f), new Vector3(14.6f, 0.06f, 4.2f), _concrete);
        for (var i = 0; i < 5; i++)
        {
            var x = -5.6f + i * 2.8f;
            CreatePrimitive(gallery, PrimitiveType.Cube, "Totem", new Vector3(x, 2.6f, -26.2f), new Vector3(1.8f, 5.2f, 0.22f), i % 2 == 0 ? _cyan : _gold);
            CreatePrimitive(gallery, PrimitiveType.Cube, "TotemFrame", new Vector3(x, 2.6f, -26.34f), new Vector3(2.0f, 5.6f, 0.12f), _dark);
        }
    }

    private static void CreateStadiumRoofClub(Transform root)
    {
        var club = new GameObject("StadiumRoofClub").transform;
        club.SetParent(root, false);

        CreatePrimitive(club, PrimitiveType.Cube, "Deck", new Vector3(0f, 11.4f, 18.2f), new Vector3(12f, 0.20f, 5.2f), _white);
        CreatePrimitive(club, PrimitiveType.Cube, "Bar", new Vector3(0f, 12.1f, 16.3f), new Vector3(7.2f, 1.2f, 0.8f), _dark);
        CreatePrimitive(club, PrimitiveType.Cube, "Guard", new Vector3(0f, 12.1f, 20.74f), new Vector3(10.6f, 1.4f, 0.08f), _glass);
        CreatePrimitive(club, PrimitiveType.Cube, "DeckGlow", new Vector3(0f, 11.32f, 20.62f), new Vector3(8.8f, 0.04f, 0.08f), _gold);
    }

    private static void CreateStadiumCeremonyGarden(Transform root)
    {
        var garden = new GameObject("StadiumCeremonyGarden").transform;
        garden.SetParent(root, false);

        CreatePrimitive(garden, PrimitiveType.Cube, "Deck", new Vector3(-20.8f, 0.08f, 18.6f), new Vector3(8.8f, 0.06f, 6.4f), _concrete);
        CreatePrimitive(garden, PrimitiveType.Cylinder, "DiscA", new Vector3(-23.2f, 0.16f, 18.6f), new Vector3(1.2f, 0.08f, 1.2f), _gold);
        CreatePrimitive(garden, PrimitiveType.Cylinder, "DiscB", new Vector3(-18.4f, 0.16f, 18.6f), new Vector3(1.2f, 0.08f, 1.2f), _cyan);
        CreatePrimitive(garden, PrimitiveType.Cube, "Wall", new Vector3(-20.8f, 2.4f, 21.64f), new Vector3(7.0f, 4.0f, 0.14f), _dark);
    }

    private static void CreateStadiumArrivalCanopy(Transform root)
    {
        var canopy = new GameObject("StadiumArrivalCanopy").transform;
        canopy.SetParent(root, false);

        CreatePrimitive(canopy, PrimitiveType.Cube, "Roof", new Vector3(0f, 5.8f, 30.2f), new Vector3(18.0f, 0.18f, 5.4f), _dark);
        CreatePrimitive(canopy, PrimitiveType.Cube, "Glow", new Vector3(0f, 5.66f, 30.2f), new Vector3(14.0f, 0.04f, 4.2f), _cyan);
        foreach (var sx in new[] { -1f, 1f })
        {
            foreach (var sz in new[] { -1f, 1f })
            {
                CreatePrimitive(canopy, PrimitiveType.Cylinder, "Leg", new Vector3(sx * 7.2f, 2.9f, 30.2f + sz * 1.8f), new Vector3(0.18f, 5.8f, 0.18f), _metal);
            }
        }
    }

    private static void CreateStadiumMediaFacade(Transform root)
    {
        var facade = new GameObject("StadiumMediaFacade").transform;
        facade.SetParent(root, false);

        CreatePrimitive(facade, PrimitiveType.Cube, "NorthWall", new Vector3(0f, 8.0f, -31.4f), new Vector3(20.0f, 12.0f, 0.24f), _white);
        CreatePrimitive(facade, PrimitiveType.Cube, "ScreenA", new Vector3(-6.4f, 8.2f, -31.22f), new Vector3(4.8f, 6.8f, 0.08f), _cyan);
        CreatePrimitive(facade, PrimitiveType.Cube, "ScreenB", new Vector3(0f, 8.2f, -31.22f), new Vector3(4.8f, 6.8f, 0.08f), _gold);
        CreatePrimitive(facade, PrimitiveType.Cube, "ScreenC", new Vector3(6.4f, 8.2f, -31.22f), new Vector3(4.8f, 6.8f, 0.08f), _red);
    }
}
