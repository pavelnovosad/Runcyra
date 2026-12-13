using System.Collections.Generic;
using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusEventWorld(Transform root)
    {
        CreateCampusArrivalBoulevards(root);
        CreateCampusFanFestival(root);
        CreateCampusSponsorGardens(root);
        CreateCampusTransitTraffic(root);
        CreateCampusDroneShow(root);
        CreateCampusBroadcastSpines(root);
        CreateCampusMerchVillage(root);
        CreateCampusNightLightFields(root);
    }

    private static void CreateStadiumEventWorld(Transform root)
    {
        CreateStadiumCeremonySpines(root);
        CreateStadiumBroadcastPods(root);
        CreateStadiumCrowdMosaicWorld(root);
        CreateStadiumSponsorEventDecks(root);
        CreateStadiumDroneHalo(root);
        CreateStadiumBackOfHouseTraffic(root);
        CreateStadiumVictoryFlameWorld(root);
        CreateStadiumMarshalingWorld(root);
    }

    private static void CreateCampusArrivalBoulevards(Transform root)
    {
        var boulevard = new GameObject("CampusArrivalBoulevardsWorld").transform;
        boulevard.SetParent(root, false);
        boulevard.localPosition = Vector3.zero;

        CreatePrimitive(boulevard, PrimitiveType.Cube, "NorthSpine", new Vector3(0f, 0.08f, -18.0f), new Vector3(26f, 0.05f, 2.6f), _dark);
        CreatePrimitive(boulevard, PrimitiveType.Cube, "SouthSpine", new Vector3(0f, 0.08f, 18.0f), new Vector3(22f, 0.05f, 2.2f), _dark);
        CreatePrimitive(boulevard, PrimitiveType.Cube, "EastSpine", new Vector3(22f, 0.08f, -2.0f), new Vector3(2.2f, 0.05f, 18.4f), _dark);
        CreatePrimitive(boulevard, PrimitiveType.Cube, "WestSpine", new Vector3(-22f, 0.08f, -2.0f), new Vector3(2.2f, 0.05f, 18.4f), _dark);

        for (var i = -5; i <= 5; i++)
        {
            var x = i * 4.2f;
            CreatePrimitive(boulevard, PrimitiveType.Cube, "NorthLightInset", new Vector3(x, 0.11f, -18.0f), new Vector3(1.6f, 0.02f, 0.10f), i % 2 == 0 ? _cyan : _gold);
            if (i < 5)
            {
                CreateTreeCluster(boulevard, $"NorthTreeCluster_{i}", new Vector3(x + 1.8f, 0f, -20.6f), 3, _gold);
            }
        }

        for (var i = -4; i <= 4; i++)
        {
            var z = i * 3.6f;
            CreatePrimitive(boulevard, PrimitiveType.Cube, "EastLightInset", new Vector3(22f, 0.11f, z), new Vector3(0.10f, 0.02f, 1.4f), i % 2 == 0 ? _gold : _cyan);
            CreatePrimitive(boulevard, PrimitiveType.Cube, "WestLightInset", new Vector3(-22f, 0.11f, z), new Vector3(0.10f, 0.02f, 1.4f), i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreateCampusFanFestival(Transform root)
    {
        var festival = new GameObject("CampusFanFestivalWorld").transform;
        festival.SetParent(root, false);
        festival.localPosition = new Vector3(8f, 0f, 13f);

        CreatePrimitive(festival, PrimitiveType.Cube, "FestivalDeck", new Vector3(0f, 0.10f, 0f), new Vector3(13.4f, 0.06f, 8.2f), _concrete);
        CreatePrimitive(festival, PrimitiveType.Cube, "MainTentRoof", new Vector3(0f, 2.8f, 0f), new Vector3(7.4f, 0.16f, 4.8f), _red);
        CreatePrimitive(festival, PrimitiveType.Cube, "MainTentGlow", new Vector3(0f, 2.66f, 0f), new Vector3(6.0f, 0.08f, 3.8f), _gold);

        for (var side = -1; side <= 1; side += 2)
        {
            for (var i = -2; i <= 2; i++)
            {
                CreatePrimitive(festival, PrimitiveType.Cube, "TentPost", new Vector3(i * 1.5f, 1.4f, side * 1.9f), new Vector3(0.12f, 2.8f, 0.12f), _white);
            }
        }

        for (var i = 0; i < 6; i++)
        {
            var x = -5.2f + i * 2.1f;
            CreateFanStall(festival, $"FanStall_{i}", new Vector3(x, 0f, -2.8f), i % 3 == 0 ? _blue : i % 3 == 1 ? _gold : _cyan);
        }

        CreateMiniStage(festival, "FestivalMiniStage", new Vector3(0f, 0f, 3.0f), _dark, _cyan);
        CreateCrowdPod(festival, "FestivalCrowdA", new Vector3(-3.2f, 0f, 1.4f), 6, _red);
        CreateCrowdPod(festival, "FestivalCrowdB", new Vector3(3.6f, 0f, 1.8f), 7, _blue);
    }

    private static void CreateCampusSponsorGardens(Transform root)
    {
        var gardens = new GameObject("CampusSponsorGardensWorld").transform;
        gardens.SetParent(root, false);
        gardens.localPosition = Vector3.zero;

        CreateGardenParterre(gardens, "GardenA", new Vector3(-9.8f, 0f, 13.2f), 6.0f, 4.2f, _gold, _cyan);
        CreateGardenParterre(gardens, "GardenB", new Vector3(18.6f, 0f, 11.4f), 5.2f, 3.8f, _blue, _gold);
        CreateGardenParterre(gardens, "GardenC", new Vector3(-20.4f, 0f, 8.6f), 5.6f, 4.0f, _white, _red);
        CreateGardenParterre(gardens, "GardenD", new Vector3(12.2f, 0f, -24.2f), 6.8f, 3.8f, _cyan, _white);
    }

    private static void CreateCampusTransitTraffic(Transform root)
    {
        var traffic = new GameObject("CampusTransitTrafficWorld").transform;
        traffic.SetParent(root, false);
        traffic.localPosition = Vector3.zero;

        CreateUtilityVehicle(traffic, "ShuttleA", new Vector3(-26.4f, 0f, -4.8f), Quaternion.Euler(0f, 90f, 0f), _white, _cyan);
        CreateUtilityVehicle(traffic, "ShuttleB", new Vector3(26.4f, 0f, 5.6f), Quaternion.Euler(0f, -90f, 0f), _white, _gold);
        CreateUtilityVehicle(traffic, "ShuttleC", new Vector3(5.2f, 0f, 22.4f), Quaternion.Euler(0f, 180f, 0f), _white, _red);
        CreateUtilityVehicle(traffic, "ShuttleD", new Vector3(-5.2f, 0f, -26.4f), Quaternion.Euler(0f, 0f, 0f), _white, _blue);

        CreateTransitShelter(traffic, "ShelterWest", new Vector3(-27.4f, 0f, -7.4f), Quaternion.Euler(0f, 90f, 0f), _cyan);
        CreateTransitShelter(traffic, "ShelterEast", new Vector3(27.4f, 0f, 8.4f), Quaternion.Euler(0f, -90f, 0f), _gold);
        CreateTransitShelter(traffic, "ShelterSouth", new Vector3(7.0f, 0f, -27.4f), Quaternion.identity, _red);
    }

    private static void CreateCampusDroneShow(Transform root)
    {
        var drones = new GameObject("CampusDroneShowWorld").transform;
        drones.SetParent(root, false);
        drones.localPosition = Vector3.zero;

        for (var i = 0; i < 18; i++)
        {
            var angle = i / 18f * Mathf.PI * 2f;
            var radius = 18f + (i % 3) * 2f;
            var x = Mathf.Cos(angle) * radius;
            var z = Mathf.Sin(angle) * radius * 0.72f;
            var y = 8.8f + Mathf.Sin(i * 0.7f) * 1.2f;
            CreateDroneUnit(drones, $"Drone_{i}", new Vector3(x, y, z), i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateCampusBroadcastSpines(Transform root)
    {
        var broadcast = new GameObject("CampusBroadcastSpinesWorld").transform;
        broadcast.SetParent(root, false);
        broadcast.localPosition = Vector3.zero;

        CreateBroadcastTower(broadcast, "BroadcastTowerA", new Vector3(-6.4f, 0f, -22.8f), 10.4f, _cyan);
        CreateBroadcastTower(broadcast, "BroadcastTowerB", new Vector3(6.4f, 0f, -22.8f), 10.0f, _gold);
        CreateBroadcastTower(broadcast, "BroadcastTowerC", new Vector3(-16.2f, 0f, 18.6f), 9.2f, _blue);
        CreateBroadcastTower(broadcast, "BroadcastTowerD", new Vector3(17.4f, 0f, 16.0f), 9.6f, _red);

        CreatePrimitive(broadcast, PrimitiveType.Cube, "BroadcastRibbonNorth", new Vector3(0f, 7.4f, -20.4f), new Vector3(12.8f, 0.12f, 0.12f), _white);
        CreatePrimitive(broadcast, PrimitiveType.Cube, "BroadcastRibbonSouth", new Vector3(0f, 6.8f, 20.0f), new Vector3(10.6f, 0.12f, 0.12f), _cyan);
    }

    private static void CreateCampusMerchVillage(Transform root)
    {
        var village = new GameObject("CampusMerchVillageWorld").transform;
        village.SetParent(root, false);
        village.localPosition = new Vector3(-2.2f, 0f, -23.4f);

        CreatePrimitive(village, PrimitiveType.Cube, "VillageDeck", new Vector3(0f, 0.10f, 0f), new Vector3(12.4f, 0.06f, 4.8f), _concrete);

        for (var i = 0; i < 5; i++)
        {
            var x = -4.8f + i * 2.4f;
            CreateMerchBooth(village, $"MerchBooth_{i}", new Vector3(x, 0f, 0f), i % 2 == 0 ? _gold : _cyan);
        }

        CreateCrowdPod(village, "VillageCrowd", new Vector3(0f, 0f, 2.0f), 10, _white);
    }

    private static void CreateCampusNightLightFields(Transform root)
    {
        var fields = new GameObject("CampusNightLightFieldsWorld").transform;
        fields.SetParent(root, false);
        fields.localPosition = Vector3.zero;

        for (var i = 0; i < 24; i++)
        {
            var angle = i / 24f * Mathf.PI * 2f;
            var radius = 24f;
            var x = Mathf.Cos(angle) * radius;
            var z = Mathf.Sin(angle) * radius;
            var post = CreatePrimitive(fields, PrimitiveType.Cylinder, "LightPost", new Vector3(x, 2.1f, z), new Vector3(0.08f, 4.2f, 0.08f), _metal);
            CreatePrimitive(post.transform, PrimitiveType.Cube, "Head", new Vector3(0f, 2.2f, 0f), new Vector3(0.68f, 0.12f, 0.24f), i % 2 == 0 ? _gold : _cyan);
            CreatePointLight(post.transform, "Glow", new Vector3(0f, 2.0f, 0f), i % 2 == 0 ? new Color(1f, 0.78f, 0.32f) : new Color(0.22f, 0.82f, 1f), 1.0f, 8f);
        }
    }

    private static void CreateStadiumCeremonySpines(Transform root)
    {
        var ceremony = new GameObject("StadiumCeremonySpinesWorld").transform;
        ceremony.SetParent(root, false);
        ceremony.localPosition = Vector3.zero;

        CreatePrimitive(ceremony, PrimitiveType.Cube, "CeremonyAxis", new Vector3(0f, 0.12f, 11.4f), new Vector3(8.2f, 0.05f, 3.2f), _dark);
        CreatePrimitive(ceremony, PrimitiveType.Cube, "CeremonyGlowA", new Vector3(0f, 0.15f, 11.8f), new Vector3(7.0f, 0.02f, 0.10f), _white);
        CreatePrimitive(ceremony, PrimitiveType.Cube, "CeremonyGlowB", new Vector3(0f, 0.15f, 10.9f), new Vector3(6.2f, 0.02f, 0.10f), _white);

        for (var i = 0; i < 4; i++)
        {
            var x = (i - 1.5f) * 2.2f;
            CreateCeremonyTorch(ceremony, $"CeremonyTorch_{i}", new Vector3(x, 0f, 12.8f), i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreateStadiumBroadcastPods(Transform root)
    {
        var pods = new GameObject("StadiumBroadcastPodsWorld").transform;
        pods.SetParent(root, false);
        pods.localPosition = Vector3.zero;

        CreateCameraPod(pods, "BroadcastPodNorthWest", new Vector3(-11.8f, 0f, 12.8f), 145f, _cyan);
        CreateCameraPod(pods, "BroadcastPodNorthEast", new Vector3(11.8f, 0f, 12.8f), -145f, _gold);
        CreateCameraPod(pods, "BroadcastPodSouthWest", new Vector3(-11.4f, 0f, -12.4f), 32f, _blue);
        CreateCameraPod(pods, "BroadcastPodSouthEast", new Vector3(11.4f, 0f, -12.4f), -32f, _red);
    }

    private static void CreateStadiumCrowdMosaicWorld(Transform root)
    {
        var mosaic = new GameObject("StadiumCrowdMosaicWorld").transform;
        mosaic.SetParent(root, false);
        mosaic.localPosition = Vector3.zero;

        for (var row = 0; row < 5; row++)
        {
            var radiusX = 11.8f + row * 0.7f;
            var radiusZ = 8.6f + row * 0.5f;
            var y = 1.8f + row * 0.54f;
            for (var i = 0; i < 14; i++)
            {
                var angle = Mathf.Lerp(16f, 164f, i / 13f) * Mathf.Deg2Rad;
                var x = Mathf.Cos(angle) * radiusX;
                var z = Mathf.Sin(angle) * radiusZ;
                CreateCrowdBannerSeat(mosaic, $"CrowdMosaic_{row}_{i}", new Vector3(x, y, z), -angle * Mathf.Rad2Deg + 90f, (row + i) % 4);
            }
        }
    }

    private static void CreateStadiumSponsorEventDecks(Transform root)
    {
        var decks = new GameObject("StadiumSponsorEventDecksWorld").transform;
        decks.SetParent(root, false);
        decks.localPosition = Vector3.zero;

        CreateSponsorDeck(decks, "SponsorDeckWest", new Vector3(-13.6f, 0f, 2.0f), 90f, _cyan, _gold);
        CreateSponsorDeck(decks, "SponsorDeckEast", new Vector3(13.6f, 0f, -1.0f), -90f, _gold, _cyan);
        CreateSponsorDeck(decks, "SponsorDeckNorth", new Vector3(0f, 0f, 14.2f), 180f, _white, _red);
    }

    private static void CreateStadiumDroneHalo(Transform root)
    {
        var halo = new GameObject("StadiumDroneHaloWorld").transform;
        halo.SetParent(root, false);
        halo.localPosition = Vector3.zero;

        for (var i = 0; i < 20; i++)
        {
            var angle = i / 20f * Mathf.PI * 2f;
            var x = Mathf.Cos(angle) * 13.8f;
            var z = Mathf.Sin(angle) * 10.2f;
            var y = 9.2f + Mathf.Sin(i * 0.9f) * 0.8f;
            CreateDroneUnit(halo, $"StadiumDrone_{i}", new Vector3(x, y, z), i % 3 == 0 ? _cyan : i % 3 == 1 ? _gold : _white);
        }
    }

    private static void CreateStadiumBackOfHouseTraffic(Transform root)
    {
        var traffic = new GameObject("StadiumBackOfHouseTrafficWorld").transform;
        traffic.SetParent(root, false);
        traffic.localPosition = Vector3.zero;

        CreateUtilityVehicle(traffic, "ServiceVanA", new Vector3(-12.8f, 0f, -17.6f), Quaternion.Euler(0f, 12f, 0f), _white, _red);
        CreateUtilityVehicle(traffic, "ServiceVanB", new Vector3(12.4f, 0f, -17.0f), Quaternion.Euler(0f, -15f, 0f), _white, _blue);
        CreateEquipmentTrailer(traffic, "ServiceTrailerA", new Vector3(-5.0f, 0f, -18.8f), _gold);
        CreateEquipmentTrailer(traffic, "ServiceTrailerB", new Vector3(5.4f, 0f, -18.4f), _cyan);
    }

    private static void CreateStadiumVictoryFlameWorld(Transform root)
    {
        var flame = new GameObject("StadiumVictoryFlameWorld").transform;
        flame.SetParent(root, false);
        flame.localPosition = new Vector3(0f, 0f, 15.2f);

        CreatePrimitive(flame, PrimitiveType.Cylinder, "Bowl", new Vector3(0f, 0.28f, 0f), new Vector3(0.92f, 0.24f, 0.92f), _dark);
        CreatePrimitive(flame, PrimitiveType.Cylinder, "Stem", new Vector3(0f, 1.0f, 0f), new Vector3(0.16f, 1.4f, 0.16f), _metal);
        CreatePrimitive(flame, PrimitiveType.Sphere, "FlameCore", new Vector3(0f, 1.72f, 0f), new Vector3(0.46f, 0.66f, 0.46f), _gold);
        CreatePrimitive(flame, PrimitiveType.Sphere, "FlameOuter", new Vector3(0f, 2.18f, 0f), new Vector3(0.34f, 0.50f, 0.34f), _red);
        CreatePointLight(flame, "FlameGlow", new Vector3(0f, 1.9f, 0f), new Color(1f, 0.62f, 0.22f), 1.6f, 10f);
    }

    private static void CreateStadiumMarshalingWorld(Transform root)
    {
        var marshaling = new GameObject("StadiumMarshalingWorld").transform;
        marshaling.SetParent(root, false);
        marshaling.localPosition = new Vector3(-10.2f, 0f, -10.2f);

        CreatePrimitive(marshaling, PrimitiveType.Cube, "MarshalDeck", new Vector3(0f, 0.10f, 0f), new Vector3(8.6f, 0.06f, 4.6f), _concrete);
        CreatePrimitive(marshaling, PrimitiveType.Cube, "QueueRailA", new Vector3(-2.2f, 0.62f, 0f), new Vector3(0.10f, 1.1f, 3.4f), _metal);
        CreatePrimitive(marshaling, PrimitiveType.Cube, "QueueRailB", new Vector3(0f, 0.62f, 0f), new Vector3(0.10f, 1.1f, 3.4f), _metal);
        CreatePrimitive(marshaling, PrimitiveType.Cube, "QueueRailC", new Vector3(2.2f, 0.62f, 0f), new Vector3(0.10f, 1.1f, 3.4f), _metal);
        CreateCrowdPod(marshaling, "MarshalCrowd", new Vector3(0f, 0f, -0.8f), 8, _white);
    }

    private static void CreateFanStall(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var stall = new GameObject(name).transform;
        stall.SetParent(root, false);
        stall.localPosition = localPosition;

        CreatePrimitive(stall, PrimitiveType.Cube, "Counter", new Vector3(0f, 0.56f, 0f), new Vector3(1.8f, 0.72f, 1.2f), _white);
        CreatePrimitive(stall, PrimitiveType.Cube, "Canopy", new Vector3(0f, 1.56f, 0f), new Vector3(2.0f, 0.14f, 1.4f), accent);
        CreatePrimitive(stall, PrimitiveType.Cube, "Backwall", new Vector3(0f, 1.0f, -0.52f), new Vector3(1.8f, 1.4f, 0.10f), _dark);
        CreatePrimitive(stall, PrimitiveType.Cube, "Header", new Vector3(0f, 1.26f, 0.56f), new Vector3(1.2f, 0.12f, 0.06f), _gold);
    }

    private static void CreateMiniStage(Transform root, string name, Vector3 localPosition, Material stage, Material accent)
    {
        var miniStage = new GameObject(name).transform;
        miniStage.SetParent(root, false);
        miniStage.localPosition = localPosition;

        CreatePrimitive(miniStage, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.28f, 0f), new Vector3(4.2f, 0.46f, 2.4f), stage);
        CreatePrimitive(miniStage, PrimitiveType.Cube, "BackWall", new Vector3(0f, 1.7f, -1.0f), new Vector3(4.4f, 2.6f, 0.12f), _dark);
        CreatePrimitive(miniStage, PrimitiveType.Cube, "GlowBar", new Vector3(0f, 2.2f, -0.92f), new Vector3(3.2f, 0.12f, 0.06f), accent);
        CreatePointLight(miniStage, "StageLightA", new Vector3(-1.6f, 2.5f, 0.4f), new Color(0.22f, 0.82f, 1f), 1.0f, 6f);
        CreatePointLight(miniStage, "StageLightB", new Vector3(1.6f, 2.5f, 0.4f), new Color(1f, 0.78f, 0.28f), 1.0f, 6f);
    }

    private static void CreateCrowdPod(Transform root, string name, Vector3 localPosition, int count, Material accent)
    {
        var pod = new GameObject(name).transform;
        pod.SetParent(root, false);
        pod.localPosition = localPosition;

        for (var i = 0; i < count; i++)
        {
            var row = i / 4;
            var col = i % 4;
            var x = (col - 1.5f) * 0.46f;
            var z = row * 0.42f;
            CreateMiniCrowdFigure(pod, $"Figure_{i}", new Vector3(x, 0f, z), i % 2 == 0 ? accent : _white);
        }
    }

    private static void CreateGardenParterre(Transform root, string name, Vector3 localPosition, float width, float depth, Material accentA, Material accentB)
    {
        var garden = new GameObject(name).transform;
        garden.SetParent(root, false);
        garden.localPosition = localPosition;

        CreatePrimitive(garden, PrimitiveType.Cube, "Base", new Vector3(0f, 0.10f, 0f), new Vector3(width, 0.06f, depth), _concrete);
        CreatePrimitive(garden, PrimitiveType.Cube, "StripeA", new Vector3(0f, 0.13f, 0f), new Vector3(width * 0.72f, 0.02f, 0.10f), accentA);
        CreatePrimitive(garden, PrimitiveType.Cube, "StripeB", new Vector3(0f, 0.13f, depth * 0.24f), new Vector3(width * 0.52f, 0.02f, 0.10f), accentB);
        CreatePlanter(garden, "PlanterA", new Vector3(-width * 0.26f, 0f, -depth * 0.18f), accentA);
        CreatePlanter(garden, "PlanterB", new Vector3(width * 0.26f, 0f, depth * 0.18f), accentB);
    }

    private static void CreateUtilityVehicle(Transform root, string name, Vector3 localPosition, Quaternion rotation, Material body, Material accent)
    {
        var vehicle = new GameObject(name).transform;
        vehicle.SetParent(root, false);
        vehicle.localPosition = localPosition;
        vehicle.localRotation = rotation;

        CreatePrimitive(vehicle, PrimitiveType.Cube, "Base", new Vector3(0f, 0.42f, 0f), new Vector3(2.4f, 0.62f, 1.2f), body);
        CreatePrimitive(vehicle, PrimitiveType.Cube, "Cab", new Vector3(0.48f, 0.86f, 0f), new Vector3(1.1f, 0.62f, 1.0f), accent);
        CreatePrimitive(vehicle, PrimitiveType.Cube, "Windshield", new Vector3(0.76f, 0.92f, 0.0f), new Vector3(0.72f, 0.38f, 0.08f), _glass);
        CreatePrimitive(vehicle, PrimitiveType.Cube, "RoofBar", new Vector3(0f, 1.22f, 0f), new Vector3(1.8f, 0.08f, 0.28f), _gold);
        CreateWheelSet(vehicle, Vector3.zero);
    }

    private static void CreateTransitShelter(Transform root, string name, Vector3 localPosition, Quaternion rotation, Material accent)
    {
        var shelter = new GameObject(name).transform;
        shelter.SetParent(root, false);
        shelter.localPosition = localPosition;
        shelter.localRotation = rotation;

        CreatePrimitive(shelter, PrimitiveType.Cube, "Roof", new Vector3(0f, 2.2f, 0f), new Vector3(2.8f, 0.14f, 1.2f), _dark);
        CreatePrimitive(shelter, PrimitiveType.Cube, "Back", new Vector3(0f, 1.2f, -0.5f), new Vector3(2.6f, 2.0f, 0.08f), _glass);
        CreatePrimitive(shelter, PrimitiveType.Cube, "LegA", new Vector3(-1.1f, 1.1f, 0.42f), new Vector3(0.10f, 2.2f, 0.10f), _metal);
        CreatePrimitive(shelter, PrimitiveType.Cube, "LegB", new Vector3(1.1f, 1.1f, 0.42f), new Vector3(0.10f, 2.2f, 0.10f), _metal);
        CreatePrimitive(shelter, PrimitiveType.Cube, "Sign", new Vector3(0f, 2.46f, 0.0f), new Vector3(1.2f, 0.12f, 0.10f), accent);
    }

    private static void CreateDroneUnit(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var drone = new GameObject(name).transform;
        drone.SetParent(root, false);
        drone.localPosition = localPosition;

        var state = WorldGameStateStore.Load();
        string droneModel = "";
        if (state != null && state.inventory != null)
        {
            foreach (var entry in state.inventory)
            {
                if (entry.quantity > 0 && entry.itemId != null && entry.itemId.StartsWith("item_equipped_"))
                {
                    string equippedId = entry.itemId.Substring("item_equipped_".Length);
                    if (equippedId == "drone_neon") droneModel = "Drone_Neon";
                    else if (equippedId == "drone_steam") droneModel = "Drone_Steam";
                    else if (equippedId == "drone_gold") droneModel = "Drone_Gold";
                }
            }
        }

        GameObject customPrefab = null;
        if (!string.IsNullOrEmpty(droneModel))
        {
            customPrefab = Resources.Load<GameObject>("Models/" + droneModel);
        }

        if (customPrefab != null)
        {
            var inst = UnityEngine.Object.Instantiate(customPrefab, drone, false);
            inst.name = "CustomDroneInstance";
            inst.transform.localPosition = Vector3.zero;
            inst.transform.localRotation = Quaternion.identity;
            inst.transform.localScale = Vector3.one;
        }
        else
        {
            CreatePrimitive(drone, PrimitiveType.Cube, "Body", Vector3.zero, new Vector3(0.24f, 0.10f, 0.24f), _dark);
            CreatePrimitive(drone, PrimitiveType.Cube, "ArmX", Vector3.zero, new Vector3(0.72f, 0.04f, 0.08f), accent);
            CreatePrimitive(drone, PrimitiveType.Cube, "ArmZ", Vector3.zero, new Vector3(0.08f, 0.04f, 0.72f), accent);
            CreatePrimitive(drone, PrimitiveType.Sphere, "PropA", new Vector3(-0.34f, 0.04f, -0.34f), new Vector3(0.10f, 0.02f, 0.10f), _white);
            CreatePrimitive(drone, PrimitiveType.Sphere, "PropB", new Vector3(0.34f, 0.04f, -0.34f), new Vector3(0.10f, 0.02f, 0.10f), _white);
            CreatePrimitive(drone, PrimitiveType.Sphere, "PropC", new Vector3(-0.34f, 0.04f, 0.34f), new Vector3(0.10f, 0.02f, 0.10f), _white);
            CreatePrimitive(drone, PrimitiveType.Sphere, "PropD", new Vector3(0.34f, 0.04f, 0.34f), new Vector3(0.10f, 0.02f, 0.10f), _white);
        }
        CreatePointLight(drone, "DroneLight", new Vector3(0f, 0.08f, 0f), ResolveAccentColor(accent), 0.55f, 3.4f);
    }

    private static void CreateBroadcastTower(Transform root, string name, Vector3 localPosition, float height, Material accent)
    {
        var tower = new GameObject(name).transform;
        tower.SetParent(root, false);
        tower.localPosition = localPosition;

        CreatePrimitive(tower, PrimitiveType.Cylinder, "Stem", new Vector3(0f, height * 0.5f, 0f), new Vector3(0.16f, height, 0.16f), _metal);
        CreatePrimitive(tower, PrimitiveType.Cube, "CrossA", new Vector3(0f, height * 0.72f, 0f), new Vector3(2.4f, 0.12f, 0.12f), accent);
        CreatePrimitive(tower, PrimitiveType.Cube, "CrossB", new Vector3(0f, height * 0.84f, 0f), new Vector3(1.8f, 0.10f, 0.10f), _white);
        CreatePrimitive(tower, PrimitiveType.Sphere, "Beacon", new Vector3(0f, height + 0.42f, 0f), new Vector3(0.30f, 0.30f, 0.30f), accent);
        CreatePointLight(tower, "BeaconLight", new Vector3(0f, height + 0.42f, 0f), ResolveAccentColor(accent), 1.0f, 7f);
    }

    private static void CreateMerchBooth(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var booth = new GameObject(name).transform;
        booth.SetParent(root, false);
        booth.localPosition = localPosition;

        CreatePrimitive(booth, PrimitiveType.Cube, "Counter", new Vector3(0f, 0.56f, 0f), new Vector3(1.8f, 0.72f, 1.0f), _white);
        CreatePrimitive(booth, PrimitiveType.Cube, "Roof", new Vector3(0f, 1.54f, 0f), new Vector3(2.0f, 0.12f, 1.2f), accent);
        CreatePrimitive(booth, PrimitiveType.Cube, "Rack", new Vector3(0f, 1.02f, -0.34f), new Vector3(1.6f, 0.82f, 0.08f), _dark);
        for (var i = 0; i < 3; i++)
        {
            var x = (i - 1) * 0.44f;
            CreatePrimitive(booth, PrimitiveType.Capsule, "Shirt", new Vector3(x, 0.98f, -0.24f), new Vector3(0.18f, 0.26f, 0.10f), i % 2 == 0 ? accent : _gold);
        }
    }

    private static void CreateTreeCluster(Transform root, string name, Vector3 localPosition, int count, Material accent)
    {
        var cluster = new GameObject(name).transform;
        cluster.SetParent(root, false);
        cluster.localPosition = localPosition;

        var sakuraPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Tree_Sakura_CherryBlossom");
        var cedarPrefab  = Resources.Load<GameObject>("Models/Environment/MOD_Tree_Cyber_Cedar");
        var oakPrefab    = Resources.Load<GameObject>("Models/Environment/MOD_Tree_Oak_Deciduous");
        var forestOak    = Resources.Load<GameObject>("Models/Environment/MOD_Tree_Forest_Oak");
        var multiTree    = Resources.Load<GameObject>("Models/Environment/MOD_Tree_Multi_Species");
        var grassPrefab  = Resources.Load<GameObject>("Models/Environment/MOD_Grass_Lush_Tuft");

        var treeOptions = new List<GameObject>();
        if (forestOak != null) treeOptions.Add(forestOak);
        if (multiTree != null) treeOptions.Add(multiTree);
        if (oakPrefab != null) treeOptions.Add(oakPrefab);
        if (sakuraPrefab != null) treeOptions.Add(sakuraPrefab);
        if (cedarPrefab != null) treeOptions.Add(cedarPrefab);

        for (var i = 0; i < count; i++)
        {
            var x = (i - (count - 1) * 0.5f) * 1.8f;
            var z = Mathf.Sin(i * 1.7f) * 0.9f;
            var pos = new Vector3(x, 0f, z);

            if (treeOptions.Count > 0)
            {
                int index = (i + Mathf.Abs((int)(localPosition.x + localPosition.z))) % treeOptions.Count;
                var prefab = treeOptions[index];
                var treeInst = UnityEngine.Object.Instantiate(prefab, cluster, false);
                treeInst.name = $"Tree3D_{i}_{prefab.name}";
                treeInst.transform.localPosition = pos;
                treeInst.transform.localRotation = Quaternion.Euler(0f, (i * 73f + (float)localPosition.x * 11f) % 360f, 0f);
                
                float s = 0.85f + (i % 3) * 0.15f;
                if (prefab == multiTree) s *= 0.5f;
                treeInst.transform.localScale = new Vector3(s, s, s);

                // Auto-configure materials for renderers with URP Lit and alpha cutoff
                ConfigureTreeMaterials(treeInst, prefab);

                // Add lush 3D grass tufts around tree roots
                if (grassPrefab != null)
                {
                    var grassInst = UnityEngine.Object.Instantiate(grassPrefab, cluster, false);
                    grassInst.name = $"GrassTuft_{i}";
                    grassInst.transform.localPosition = pos + new Vector3(0.35f, 0.02f, 0.25f);
                    grassInst.transform.localScale = Vector3.one * 1.2f;
                }
            }
            else
            {
                CreatePrimitive(cluster, PrimitiveType.Cylinder, "Trunk", pos + new Vector3(0f, 0.56f, 0f), new Vector3(0.08f, 1.1f, 0.08f), _dark);
                CreatePrimitive(cluster, PrimitiveType.Sphere, "CrownA", pos + new Vector3(-0.12f, 1.28f, 0f), new Vector3(0.36f, 0.36f, 0.36f), _grass);
                CreatePrimitive(cluster, PrimitiveType.Sphere, "CrownB", pos + new Vector3(0.12f, 1.42f, 0f), new Vector3(0.30f, 0.30f, 0.30f), accent);
            }
        }
    }

    private static void ConfigureTreeMaterials(GameObject treeInst, GameObject prefab)
    {
        var renderers = treeInst.GetComponentsInChildren<Renderer>();
        if (renderers == null || renderers.Length == 0) return;

        var urpShader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");

        foreach (var rend in renderers)
        {
            var mats = rend.sharedMaterials;
            if (mats == null || mats.Length == 0) continue;

            bool modified = false;
            var newMats = new Material[mats.Length];

            for (int m = 0; m < mats.Length; m++)
            {
                var mat = mats[m];
                string matName = (mat != null ? mat.name.ToLowerInvariant() : "");
                
                Texture2D tex = null;
                bool isCutoffFoliage = false;

                if (matName.Contains("sakura") || matName.Contains("blossom"))
                {
                    tex = Resources.Load<Texture2D>("Textures/Sakura_Blossom_Petals_Tex");
                    isCutoffFoliage = true;
                }
                else if (matName.Contains("cedar"))
                {
                    tex = Resources.Load<Texture2D>("Textures/Cyber_Cedar_Foliage_Tex");
                    isCutoffFoliage = true;
                }
                else if (matName.Contains("walnut"))
                {
                    tex = Resources.Load<Texture2D>("Textures/Walnut_L");
                    isCutoffFoliage = true;
                }
                else if (matName.Contains("sonnerat"))
                {
                    tex = Resources.Load<Texture2D>("Textures/Sonnerat");
                    isCutoffFoliage = true;
                }
                else if (matName.Contains("db2x2_l01") || matName.Contains("db2x2_l02") || matName.Contains("leaf") || matName.Contains("leav"))
                {
                    tex = Resources.Load<Texture2D>("Textures/Oak_Leav") ?? Resources.Load<Texture2D>("Textures/DB2X2_L01");
                    isCutoffFoliage = true;
                }
                else if (matName.Contains("bark_0004") || matName.Contains("trank") || matName.Contains("bark___0"))
                {
                    tex = Resources.Load<Texture2D>("Textures/bark_0004") ?? Resources.Load<Texture2D>("Textures/Bark___0");
                }
                else if (matName.Contains("bark___1") || matName.Contains("bark___s"))
                {
                    tex = Resources.Load<Texture2D>("Textures/Bark___1") ?? Resources.Load<Texture2D>("Textures/Bark___S");
                }
                else if (matName.Contains("mossy"))
                {
                    tex = Resources.Load<Texture2D>("Textures/Mossy_Tr");
                }
                else if (matName.Contains("bottom_t"))
                {
                    tex = Resources.Load<Texture2D>("Textures/Bottom_T");
                }
                else if (mat == null || mat.mainTexture == null)
                {
                    tex = Resources.Load<Texture2D>("Textures/Oak_Leav");
                    isCutoffFoliage = true;
                }

                if (tex != null || mat == null || mat.shader == null || mat.shader.name.Contains("Error") || mat.shader.name.Contains("InternalError"))
                {
                    var newMat = new Material(urpShader);
                    if (tex != null)
                    {
                        newMat.mainTexture = tex;
                        newMat.SetTexture("_BaseMap", tex);
                    }
                    else if (mat != null && mat.mainTexture != null)
                    {
                        newMat.mainTexture = mat.mainTexture;
                        newMat.SetTexture("_BaseMap", mat.mainTexture);
                    }

                    if (isCutoffFoliage)
                    {
                        newMat.SetFloat("_AlphaClip", 1f);
                        newMat.SetFloat("_Cutoff", 0.35f);
                        newMat.EnableKeyword("_ALPHATEST_ON");
                        newMat.renderQueue = (int)UnityEngine.Rendering.RenderQueue.AlphaTest;
                    }

                    newMats[m] = newMat;
                    modified = true;
                }
                else
                {
                    newMats[m] = mat;
                }
            }

            if (modified)
            {
                rend.sharedMaterials = newMats;
            }
        }
    }

    private static void CreateCeremonyTorch(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var torch = new GameObject(name).transform;
        torch.SetParent(root, false);
        torch.localPosition = localPosition;

        CreatePrimitive(torch, PrimitiveType.Cylinder, "Stem", new Vector3(0f, 0.9f, 0f), new Vector3(0.08f, 1.8f, 0.08f), _metal);
        CreatePrimitive(torch, PrimitiveType.Cylinder, "Cup", new Vector3(0f, 1.86f, 0f), new Vector3(0.24f, 0.12f, 0.24f), _dark);
        CreatePrimitive(torch, PrimitiveType.Sphere, "Flame", new Vector3(0f, 2.16f, 0f), new Vector3(0.20f, 0.34f, 0.20f), accent);
        CreatePointLight(torch, "FlameGlow", new Vector3(0f, 2.16f, 0f), ResolveAccentColor(accent), 0.9f, 4.5f);
    }

    private static void CreateCameraPod(Transform root, string name, Vector3 localPosition, float yRotation, Material accent)
    {
        var pod = new GameObject(name).transform;
        pod.SetParent(root, false);
        pod.localPosition = localPosition;
        pod.localRotation = Quaternion.Euler(0f, yRotation, 0f);

        CreatePrimitive(pod, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.38f, 0f), new Vector3(1.6f, 0.48f, 1.4f), _dark);
        CreatePrimitive(pod, PrimitiveType.Cube, "Tripod", new Vector3(0f, 1.3f, 0.0f), new Vector3(0.08f, 1.9f, 0.08f), _metal);
        CreatePrimitive(pod, PrimitiveType.Cube, "CamBody", new Vector3(0f, 2.28f, 0.32f), new Vector3(1.0f, 0.34f, 0.62f), accent);
        CreatePrimitive(pod, PrimitiveType.Cube, "Lens", new Vector3(0f, 2.28f, 0.72f), new Vector3(0.30f, 0.22f, 0.32f), _white);
    }

    private static void CreateCrowdBannerSeat(Transform root, string name, Vector3 localPosition, float yRotation, int palette)
    {
        var seat = new GameObject(name).transform;
        seat.SetParent(root, false);
        seat.localPosition = localPosition;
        seat.localRotation = Quaternion.Euler(0f, yRotation, 0f);

        var color = palette switch
        {
            0 => _red,
            1 => _blue,
            2 => _gold,
            _ => _white
        };

        CreatePrimitive(seat, PrimitiveType.Cube, "Seat", new Vector3(0f, 0f, 0f), new Vector3(0.62f, 0.12f, 0.48f), color);
        CreatePrimitive(seat, PrimitiveType.Cube, "Back", new Vector3(0f, 0.28f, -0.18f), new Vector3(0.62f, 0.42f, 0.08f), color);
        CreatePrimitive(seat, PrimitiveType.Cube, "Banner", new Vector3(0f, 0.58f, 0.12f), new Vector3(0.42f, 0.10f, 0.06f), palette % 2 == 0 ? _cyan : _gold);
    }

    private static void CreateSponsorDeck(Transform root, string name, Vector3 localPosition, float yRotation, Material accentA, Material accentB)
    {
        var deck = new GameObject(name).transform;
        deck.SetParent(root, false);
        deck.localPosition = localPosition;
        deck.localRotation = Quaternion.Euler(0f, yRotation, 0f);

        CreatePrimitive(deck, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.24f, 0f), new Vector3(3.6f, 0.32f, 2.0f), _dark);
        CreatePrimitive(deck, PrimitiveType.Cube, "ScreenA", new Vector3(-0.8f, 1.56f, -0.62f), new Vector3(1.0f, 1.8f, 0.08f), accentA);
        CreatePrimitive(deck, PrimitiveType.Cube, "ScreenB", new Vector3(0.8f, 1.56f, -0.62f), new Vector3(1.0f, 1.8f, 0.08f), accentB);
        CreatePrimitive(deck, PrimitiveType.Cube, "Header", new Vector3(0f, 2.64f, -0.62f), new Vector3(2.8f, 0.14f, 0.08f), _white);
    }

    private static void CreateEquipmentTrailer(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var trailer = new GameObject(name).transform;
        trailer.SetParent(root, false);
        trailer.localPosition = localPosition;

        CreatePrimitive(trailer, PrimitiveType.Cube, "Body", new Vector3(0f, 0.52f, 0f), new Vector3(2.0f, 0.86f, 1.1f), accent);
        CreatePrimitive(trailer, PrimitiveType.Cube, "Top", new Vector3(0f, 1.02f, 0f), new Vector3(2.2f, 0.08f, 1.2f), _white);
        CreatePrimitive(trailer, PrimitiveType.Cylinder, "WheelA", new Vector3(-0.6f, 0.10f, -0.42f), new Vector3(0.16f, 0.06f, 0.16f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(trailer, PrimitiveType.Cylinder, "WheelB", new Vector3(0.6f, 0.10f, -0.42f), new Vector3(0.16f, 0.06f, 0.16f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(trailer, PrimitiveType.Cylinder, "WheelC", new Vector3(-0.6f, 0.10f, 0.42f), new Vector3(0.16f, 0.06f, 0.16f), _dark, Quaternion.Euler(90f, 0f, 0f));
        CreatePrimitive(trailer, PrimitiveType.Cylinder, "WheelD", new Vector3(0.6f, 0.10f, 0.42f), new Vector3(0.16f, 0.06f, 0.16f), _dark, Quaternion.Euler(90f, 0f, 0f));
    }

    private static void CreateMiniCrowdFigure(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var figure = new GameObject(name).transform;
        figure.SetParent(root, false);
        figure.localPosition = localPosition;

        CreatePrimitive(figure, PrimitiveType.Capsule, "Body", new Vector3(0f, 0.44f, 0f), new Vector3(0.16f, 0.28f, 0.12f), accent);
        CreatePrimitive(figure, PrimitiveType.Sphere, "Head", new Vector3(0f, 0.84f, 0f), new Vector3(0.12f, 0.12f, 0.12f), _skin);
        CreatePrimitive(figure, PrimitiveType.Cube, "LegA", new Vector3(-0.05f, 0.12f, 0f), new Vector3(0.05f, 0.22f, 0.05f), _dark);
        CreatePrimitive(figure, PrimitiveType.Cube, "LegB", new Vector3(0.05f, 0.12f, 0f), new Vector3(0.05f, 0.22f, 0.05f), _dark);
    }
}
