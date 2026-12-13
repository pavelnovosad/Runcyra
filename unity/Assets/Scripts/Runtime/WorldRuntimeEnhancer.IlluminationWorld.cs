using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusIlluminationWorld(Transform root)
    {
        CreateCampusLEDWalk(root);
        CreateCampusPulseFrames(root);
        CreateCampusHorizonBeams(root);
        CreateCampusShowCanopies(root);
        CreateCampusBrandConstellation(root);
    }

    private static void CreateStadiumIlluminationWorld(Transform root)
    {
        CreateStadiumLEDArcades(root);
        CreateStadiumScoreboardSpines(root);
        CreateStadiumLightCrown(root);
        CreateStadiumRunwayBeacons(root);
        // Floating neon glow rings inside the bowl have no real-world analogue and
        // broke the "looks like a real stadium" goal — disabled for realism.
        // (Method kept for reference / possible stylised mode.)
        // CreateStadiumInteriorGlowRings(root);
    }

    private static void CreateCampusLEDWalk(Transform root)
    {
        var walk = new GameObject("CampusLEDWalk").transform;
        walk.SetParent(root, false);

        for (var i = 0; i < 11; i++)
        {
            var z = -14f + i * 3.6f;
            CreatePrimitive(walk, PrimitiveType.Cube, "LeftStrip", new Vector3(-4.8f, 0.11f, z), new Vector3(0.18f, 0.03f, 1.8f), i % 2 == 0 ? _cyan : _gold);
            CreatePrimitive(walk, PrimitiveType.Cube, "RightStrip", new Vector3(4.8f, 0.11f, z), new Vector3(0.18f, 0.03f, 1.8f), i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreateCampusPulseFrames(Transform root)
    {
        var frames = new GameObject("CampusPulseFrames").transform;
        frames.SetParent(root, false);

        foreach (var z in new[] { -10f, 2f, 14f })
        {
            var frame = new GameObject($"PulseFrame_{z}").transform;
            frame.SetParent(frames, false);
            frame.localPosition = new Vector3(0f, 0f, z);

            CreatePrimitive(frame, PrimitiveType.Cube, "LeftLeg", new Vector3(-7.2f, 3.6f, 0f), new Vector3(0.28f, 7.2f, 0.28f), _white);
            CreatePrimitive(frame, PrimitiveType.Cube, "RightLeg", new Vector3(7.2f, 3.6f, 0f), new Vector3(0.28f, 7.2f, 0.28f), _white);
            CreatePrimitive(frame, PrimitiveType.Cube, "Header", new Vector3(0f, 7.0f, 0f), new Vector3(14.8f, 0.30f, 0.30f), _dark);
            CreatePrimitive(frame, PrimitiveType.Cube, "HeaderGlow", new Vector3(0f, 6.84f, 0.12f), new Vector3(12.6f, 0.08f, 0.08f), z < 0f ? _cyan : _gold);
        }
    }

    private static void CreateCampusHorizonBeams(Transform root)
    {
        var beams = new GameObject("CampusHorizonBeams").transform;
        beams.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-22f, 0f, -22f),
                     new Vector3(22f, 0f, -22f),
                     new Vector3(-22f, 0f, 24f),
                     new Vector3(22f, 0f, 24f),
                 })
        {
            CreatePrimitive(beams, PrimitiveType.Cylinder, "BeamStem", pos + new Vector3(0f, 5.5f, 0f), new Vector3(0.14f, 11f, 0.14f), _metal);
            CreatePrimitive(beams, PrimitiveType.Cylinder, "BeamLight", pos + new Vector3(0f, 8.8f, 0f), new Vector3(0.42f, 6.4f, 0.42f), _glass);
            var light = new GameObject("HorizonLight").AddComponent<Light>();
            light.transform.SetParent(beams, false);
            light.transform.localPosition = pos + new Vector3(0f, 9.8f, 0f);
            light.type = LightType.Spot;
            light.color = pos.z < 0f ? new Color(0.3f, 0.8f, 1f) : new Color(1f, 0.82f, 0.35f);
            light.intensity = 3.2f;
            light.range = 24f;
            light.spotAngle = 36f;
            light.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
        }
    }

    private static void CreateCampusShowCanopies(Transform root)
    {
        var canopies = new GameObject("CampusShowCanopies").transform;
        canopies.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-17f, 0f, 5f),
                     new Vector3(17f, 0f, 5f),
                     new Vector3(-17f, 0f, 19f),
                     new Vector3(17f, 0f, 19f),
                 })
        {
            CreatePrimitive(canopies, PrimitiveType.Cube, "CanopyTop", pos + new Vector3(0f, 4.8f, 0f), new Vector3(5.2f, 0.16f, 3.4f), _dark);
            CreatePrimitive(canopies, PrimitiveType.Cube, "CanopyGlow", pos + new Vector3(0f, 4.66f, 0f), new Vector3(4.0f, 0.04f, 2.4f), pos.x < 0f ? _cyan : _gold);
            for (var sx = -1; sx <= 1; sx += 2)
            {
                for (var sz = -1; sz <= 1; sz += 2)
                {
                    CreatePrimitive(canopies, PrimitiveType.Cylinder, "CanopyLeg", pos + new Vector3(sx * 2.0f, 2.35f, sz * 1.2f), new Vector3(0.12f, 4.7f, 0.12f), _metal);
                }
            }
        }
    }

    private static void CreateCampusBrandConstellation(Transform root)
    {
        var constellation = new GameObject("CampusBrandConstellation").transform;
        constellation.SetParent(root, false);

        for (var i = 0; i < 10; i++)
        {
            var angle = i * Mathf.PI * 2f / 10f;
            var radius = 32f;
            var pos = new Vector3(Mathf.Cos(angle) * radius, 12f + (i % 3), Mathf.Sin(angle) * radius - 2f);
            CreatePrimitive(constellation, PrimitiveType.Sphere, "BrandStar", pos, new Vector3(0.44f, 0.44f, 0.44f), i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateStadiumLEDArcades(Transform root)
    {
        var arcades = new GameObject("StadiumLEDArcades").transform;
        arcades.SetParent(root, false);

        for (var i = 0; i < 8; i++)
        {
            var angle = i * Mathf.PI * 2f / 8f;
            var x = Mathf.Cos(angle) * 21.8f;
            var z = Mathf.Sin(angle) * 21.8f;
            var yaw = -Mathf.Rad2Deg * angle;
            CreatePrimitive(arcades, PrimitiveType.Cube, "ArcadePanel", new Vector3(x, 4.0f, z), new Vector3(3.6f, 4.4f, 0.20f), i % 2 == 0 ? _cyan : _gold, Quaternion.Euler(0f, yaw, 0f));
            CreatePrimitive(arcades, PrimitiveType.Cube, "ArcadeFrame", new Vector3(x, 4.0f, z - 0.02f), new Vector3(4.0f, 4.8f, 0.16f), _dark, Quaternion.Euler(0f, yaw, 0f));
        }
    }

    private static void CreateStadiumScoreboardSpines(Transform root)
    {
        var spines = new GameObject("StadiumScoreboardSpines").transform;
        spines.SetParent(root, false);

        foreach (var pos in new[]
                 {
                     new Vector3(-9f, 0f, -23.2f),
                     new Vector3(9f, 0f, -23.2f),
                 })
        {
            CreatePrimitive(spines, PrimitiveType.Cube, "Spine", pos + new Vector3(0f, 6.6f, 0f), new Vector3(2.0f, 13.2f, 1.2f), _dark);
            // Jumbotron screen showing a sponsor brand (emissive) instead of neon glow.
            var screen = CreatePrimitive(spines, PrimitiveType.Cube, "SpineScreen", pos + new Vector3(0f, 6.8f, 0.68f), new Vector3(1.4f, 8.6f, 0.06f), _dark);
            var brand = LoadBrandMaterial(pos.x < 0f ? 1 : 4);
            if (brand != null) { var sr = screen.GetComponent<Renderer>(); if (sr != null) sr.sharedMaterial = brand; }
            CreatePrimitive(spines, PrimitiveType.Cube, "SpineCap", pos + new Vector3(0f, 13.5f, 0f), new Vector3(2.6f, 0.28f, 1.6f), _dark);
        }
    }

    private static void CreateStadiumLightCrown(Transform root)
    {
        var crown = new GameObject("StadiumLightCrown").transform;
        crown.SetParent(root, false);

        var floodlightPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Stadium_Floodlight_Tower");
        if (floodlightPrefab != null)
        {
            Vector3[] towerPositions = new[]
            {
                new Vector3(-24f, 0f, -24f),
                new Vector3(24f, 0f, -24f),
                new Vector3(-24f, 0f, 26f),
                new Vector3(24f, 0f, 26f)
            };

            for (int t = 0; t < towerPositions.Length; t++)
            {
                var flInst = Object.Instantiate(floodlightPrefab, crown, false);
                flInst.name = $"StadiumFloodlightTower_{t}";
                flInst.transform.localPosition = towerPositions[t];
                float yaw = Mathf.Atan2(-towerPositions[t].x, -towerPositions[t].z) * Mathf.Rad2Deg;
                flInst.transform.localRotation = Quaternion.Euler(0f, yaw, 0f);
                flInst.transform.localScale = Vector3.one * 1.35f;
            }
        }
        else
        {
            for (var i = 0; i < 16; i++)
            {
                var angle = i * Mathf.PI * 2f / 16f;
                var pos = new Vector3(Mathf.Cos(angle) * 23.4f, 13.4f, Mathf.Sin(angle) * 23.4f);
                CreatePrimitive(crown, PrimitiveType.Sphere, "CrownNode", pos, new Vector3(0.30f, 0.30f, 0.30f), i % 2 == 0 ? _cyan : _gold);
                CreatePrimitive(crown, PrimitiveType.Cylinder, "CrownStem", pos - new Vector3(0f, 1.1f, 0f), new Vector3(0.08f, 2.0f, 0.08f), _metal);
            }
        }
    }

    private static void CreateStadiumRunwayBeacons(Transform root)
    {
        var beacons = new GameObject("StadiumRunwayBeacons").transform;
        beacons.SetParent(root, false);

        // Real athletics tracks line the trackside with low white distance/marker
        // posts topped by a small flat marker board — NOT glowing neon orbs. The
        // previous cyan/gold glow spheres read as sci-fi and broke realism; these
        // are slim white posts with a white marker plate, like real lane markers.
        for (var i = 0; i < 9; i++)
        {
            var z = -16f + i * 4f;
            CreatePrimitive(beacons, PrimitiveType.Cylinder, "LeftMarkerPost", new Vector3(-15.2f, 0.30f, z), new Vector3(0.06f, 0.60f, 0.06f), _white);
            CreatePrimitive(beacons, PrimitiveType.Cylinder, "RightMarkerPost", new Vector3(15.2f, 0.30f, z), new Vector3(0.06f, 0.60f, 0.06f), _white);
            CreatePrimitive(beacons, PrimitiveType.Cube, "LeftMarkerPlate", new Vector3(-15.2f, 0.66f, z), new Vector3(0.26f, 0.18f, 0.03f), _white);
            CreatePrimitive(beacons, PrimitiveType.Cube, "RightMarkerPlate", new Vector3(15.2f, 0.66f, z), new Vector3(0.26f, 0.18f, 0.03f), _white);
        }
    }

    private static void CreateStadiumInteriorGlowRings(Transform root)
    {
        var rings = new GameObject("StadiumInteriorGlowRings").transform;
        rings.SetParent(root, false);

        CreatePrimitive(rings, PrimitiveType.Cylinder, "RingA", new Vector3(0f, 3.2f, 0f), new Vector3(18.2f, 0.05f, 18.2f), _cyan);
        CreatePrimitive(rings, PrimitiveType.Cylinder, "RingB", new Vector3(0f, 6.0f, 0f), new Vector3(20.1f, 0.05f, 20.1f), _gold);
        CreatePrimitive(rings, PrimitiveType.Cylinder, "RingC", new Vector3(0f, 8.8f, 0f), new Vector3(21.8f, 0.05f, 21.8f), _white);
    }
}
