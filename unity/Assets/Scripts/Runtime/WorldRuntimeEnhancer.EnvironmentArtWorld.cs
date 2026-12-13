using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusEnvironmentArtWorld(Transform root)
    {
        CreateCampusPerimeterBerms(root);
        CreateCampusGatewayGardens(root);
        CreateCampusParkingBands(root);
        CreateCampusOuterForest(root);
        CreateCampusDistantLandmarks(root);
        CreateCampusNightPerimeter(root);

        // Birds soaring over campus
        if (root.GetComponent<RunCyra.Environment.FlockOfBirdsController>() == null)
        {
            root.gameObject.AddComponent<RunCyra.Environment.FlockOfBirdsController>();
        }
    }

    private static void CreateStadiumEnvironmentArtWorld(Transform root)
    {
        CreateStadiumPerimeterPlaza(root);
        CreateStadiumGrandStairs(root);
        CreateStadiumOuterGardens(root);
        CreateStadiumArrivalBoulevard(root);
        CreateStadiumFieldPerimeterGlow(root);
        CreateStadiumBackdropLandmarks(root);

        // Birds soaring in thermals over open stadium bowl
        if (root.GetComponent<RunCyra.Environment.FlockOfBirdsController>() == null)
        {
            root.gameObject.AddComponent<RunCyra.Environment.FlockOfBirdsController>();
        }
    }

    private static void CreateCampusPerimeterBerms(Transform root)
    {
        var berms = new GameObject("CampusPerimeterBerms").transform;
        berms.SetParent(root, false);

        CreatePrimitive(berms, PrimitiveType.Cube, "NorthBerm", new Vector3(0f, 1.6f, -34f), new Vector3(82f, 3.2f, 10f), _grass);
        CreatePrimitive(berms, PrimitiveType.Cube, "SouthBerm", new Vector3(0f, 1.8f, 36f), new Vector3(82f, 3.6f, 12f), _grass);
        CreatePrimitive(berms, PrimitiveType.Cube, "WestBerm", new Vector3(-40f, 1.4f, 1f), new Vector3(12f, 2.8f, 58f), _grass);
        CreatePrimitive(berms, PrimitiveType.Cube, "EastBerm", new Vector3(40f, 1.4f, 1f), new Vector3(12f, 2.8f, 58f), _grass);

        CreatePrimitive(berms, PrimitiveType.Cube, "NorthEdge", new Vector3(0f, 0.5f, -28.4f), new Vector3(72f, 0.12f, 0.38f), _white);
        CreatePrimitive(berms, PrimitiveType.Cube, "SouthEdge", new Vector3(0f, 0.5f, 29.4f), new Vector3(72f, 0.12f, 0.38f), _white);
    }

    private static void CreateCampusGatewayGardens(Transform root)
    {
        var gardens = new GameObject("CampusGatewayGardens").transform;
        gardens.SetParent(root, false);

        var grassBlockPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Grass_Block_Terrain");

        foreach (var side in new[] { -1f, 1f })
        {
            var offset = side * 15.5f;
            CreatePrimitive(gardens, PrimitiveType.Cube, "GardenDeck", new Vector3(offset, 0.08f, -12f), new Vector3(8.4f, 0.06f, 7.2f), _concrete);
            CreatePrimitive(gardens, PrimitiveType.Cube, "GardenInset", new Vector3(offset, 0.13f, -12f), new Vector3(6.8f, 0.08f, 5.8f), _dark);
            
            if (grassBlockPrefab != null)
            {
                var gb = UnityEngine.Object.Instantiate(grassBlockPrefab, gardens, false);
                gb.name = $"GrassBlock_{side}";
                gb.transform.localPosition = new Vector3(offset, 0.15f, -12f);
                gb.transform.localScale = Vector3.one * 0.8f;
            }
            else
            {
                CreatePrimitive(gardens, PrimitiveType.Cylinder, "GardenDisc", new Vector3(offset, 0.16f, -12f), new Vector3(1.7f, 0.04f, 1.7f), side < 0f ? _cyan : _gold);
            }

            // Modern park bench
            var benchPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Bench_Modern_Park");
            if (benchPrefab != null)
            {
                var bInst = Object.Instantiate(benchPrefab, gardens, false);
                bInst.name = $"GardenBench_{side}";
                bInst.transform.localPosition = new Vector3(offset + side * 2.8f, 0.08f, -9.5f);
                bInst.transform.localRotation = Quaternion.Euler(0f, side < 0f ? 45f : -45f, 0f);
            }

            // Modern LED bollard lights
            var bollardPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Bollard_Light_LED");
            if (bollardPrefab != null)
            {
                for (var b = -1; b <= 1; b += 2)
                {
                    var bolInst = Object.Instantiate(bollardPrefab, gardens, false);
                    bolInst.name = $"GardenBollard_{side}_{b}";
                    bolInst.transform.localPosition = new Vector3(offset + b * 3.6f, 0.08f, -15.5f);
                }
            }

            // Manicured boxwood hedges
            var hedgePrefab = Resources.Load<GameObject>("Models/Environment/MOD_Hedge_Manicured_Boxwood");
            if (hedgePrefab != null)
            {
                var hInst = Object.Instantiate(hedgePrefab, gardens, false);
                hInst.name = $"GardenHedge_{side}";
                hInst.transform.localPosition = new Vector3(offset, 0.08f, -16.2f);
                hInst.transform.localScale = new Vector3(1.2f, 0.8f, 0.6f);
            }

            CreatePrimitive(gardens, PrimitiveType.Cylinder, "GardenBeacon", new Vector3(offset, 2.7f, -12f), new Vector3(0.14f, 5.4f, 0.14f), _metal);
            CreatePrimitive(gardens, PrimitiveType.Sphere, "GardenBeaconGlow", new Vector3(offset, 5.6f, -12f), new Vector3(0.34f, 0.34f, 0.34f), side < 0f ? _cyan : _gold);

            CreateTreeCluster(gardens, $"GatewayTreesNear_{side}", new Vector3(offset - 2.6f, 0f, -10.2f), 3, side < 0f ? _cyan : _gold);
            CreateTreeCluster(gardens, $"GatewayTreesFar_{side}", new Vector3(offset + 2.8f, 0f, -13.6f), 3, _white);
        }
    }

    private static void CreateCampusParkingBands(Transform root)
    {
        var parking = new GameObject("CampusParkingBands").transform;
        parking.SetParent(root, false);

        CreatePrimitive(parking, PrimitiveType.Cube, "WestPark", new Vector3(-31f, 0.04f, 20f), new Vector3(10f, 0.05f, 16f), _dark);
        CreatePrimitive(parking, PrimitiveType.Cube, "EastPark", new Vector3(31f, 0.04f, 20f), new Vector3(10f, 0.05f, 16f), _dark);

        for (var row = 0; row < 2; row++)
        {
            for (var slot = 0; slot < 5; slot++)
            {
                var z = 15f + row * 7f;
                var xL = -35f + slot * 2f;
                var xR = 27f + slot * 2f;
                CreatePrimitive(parking, PrimitiveType.Cube, "WestSlot", new Vector3(xL, 0.08f, z), new Vector3(1.4f, 0.02f, 0.08f), _white);
                CreatePrimitive(parking, PrimitiveType.Cube, "EastSlot", new Vector3(xR, 0.08f, z), new Vector3(1.4f, 0.02f, 0.08f), _white);
            }
        }

        CreateParkedVehicle(parking, new Vector3(-33f, 0.28f, 16f), _white);
        CreateParkedVehicle(parking, new Vector3(-29f, 0.28f, 22f), _cyan);
        CreateParkedVehicle(parking, new Vector3(29f, 0.28f, 16f), _gold);
        CreateParkedVehicle(parking, new Vector3(33f, 0.28f, 22f), _red);
    }

    private static void CreateCampusOuterForest(Transform root)
    {
        var forest = new GameObject("CampusOuterForest").transform;
        forest.SetParent(root, false);

        for (var i = 0; i < 12; i++)
        {
            CreateTreeCluster(forest, $"NorthForest_{i}", new Vector3(-34f + i * 6.2f, 0f, -38f), 4, i % 2 == 0 ? _cyan : _white);
            CreateTreeCluster(forest, $"SouthForest_{i}", new Vector3(-34f + i * 6.2f, 0f, 41f), 4, i % 2 == 0 ? _gold : _white);
        }

        for (var i = 0; i < 7; i++)
        {
            CreateTreeCluster(forest, $"WestForest_{i}", new Vector3(-43f, 0f, -26f + i * 9f), 3, _cyan);
            CreateTreeCluster(forest, $"EastForest_{i}", new Vector3(43f, 0f, -26f + i * 9f), 3, _gold);
        }
    }

    private static void CreateCampusDistantLandmarks(Transform root)
    {
        var landmarks = new GameObject("CampusDistantLandmarks").transform;
        landmarks.SetParent(root, false);

        CreatePrimitive(landmarks, PrimitiveType.Cylinder, "ObservationTower", new Vector3(-48f, 9f, -8f), new Vector3(1.4f, 18f, 1.4f), _white);
        CreatePrimitive(landmarks, PrimitiveType.Cylinder, "ObservationCap", new Vector3(-48f, 18.9f, -8f), new Vector3(3.4f, 0.42f, 3.4f), _cyan);
        CreatePrimitive(landmarks, PrimitiveType.Cube, "HotelBar", new Vector3(48f, 7.5f, 12f), new Vector3(10f, 15f, 4.2f), _white);
        CreatePrimitive(landmarks, PrimitiveType.Cube, "HotelGlass", new Vector3(48f, 7.6f, 14.15f), new Vector3(8.4f, 11.8f, 0.08f), _glass);
        CreatePrimitive(landmarks, PrimitiveType.Cube, "MediaNeedle", new Vector3(44f, 11f, -22f), new Vector3(1.1f, 22f, 1.1f), _dark);
        CreatePrimitive(landmarks, PrimitiveType.Sphere, "MediaGlow", new Vector3(44f, 23.2f, -22f), new Vector3(0.75f, 0.75f, 0.75f), _red);
    }

    private static void CreateCampusNightPerimeter(Transform root)
    {
        var perimeter = new GameObject("CampusNightPerimeter").transform;
        perimeter.SetParent(root, false);

        for (var i = 0; i < 16; i++)
        {
            var x = -36f + i * 4.8f;
            CreatePerimeterLight(perimeter, new Vector3(x, 0f, -26.5f), i % 2 == 0 ? _cyan : _gold);
            CreatePerimeterLight(perimeter, new Vector3(x, 0f, 28.5f), i % 2 == 0 ? _cyan : _gold);
        }
    }

    private static void CreateStadiumPerimeterPlaza(Transform root)
    {
        var plaza = new GameObject("StadiumPerimeterPlaza").transform;
        plaza.SetParent(root, false);

        CreatePrimitive(plaza, PrimitiveType.Cylinder, "OuterPlaza", new Vector3(0f, 0.040f, 42f), new Vector3(136f, 0.010f, 136f), _concrete);
        CreatePrimitive(plaza, PrimitiveType.Cylinder, "OuterTrack", new Vector3(0f, 0.055f, 42f), new Vector3(130f, 0.010f, 130f), _track);
        CreatePrimitive(plaza, PrimitiveType.Cylinder, "OuterGlow", new Vector3(0f, 0.043f, 42f), new Vector3(126f, 0.008f, 126f), _grass);

        // Quantum Sprinter Monument on the Grand Plaza
        var monumentPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Monument_Quantum_Sprinter");
        if (monumentPrefab != null)
        {
            var monInst = UnityEngine.Object.Instantiate(monumentPrefab, plaza, false);
            monInst.name = "QuantumSprinterMonument";
            monInst.transform.localPosition = new Vector3(0f, 0.05f, 48f);
            monInst.transform.localRotation = Quaternion.Euler(0f, 180f, 0f);
            monInst.transform.localScale = Vector3.one * 1.35f;
        }
    }

    private static void CreateStadiumGrandStairs(Transform root)
    {
        var stairs = new GameObject("StadiumGrandStairs").transform;
        stairs.SetParent(root, false);

        foreach (var side in new[] { -1f, 1f })
        {
            var baseX = side * 17.5f;
            for (var i = 0; i < 5; i++)
            {
                CreatePrimitive(stairs, PrimitiveType.Cube, "Step", new Vector3(baseX, 0.12f + i * 0.12f, -18.2f + i * 0.42f), new Vector3(5.4f - i * 0.6f, 0.10f, 2.8f), _white);
            }

            CreatePrimitive(stairs, PrimitiveType.Cube, "Rail", new Vector3(baseX, 1.0f, -17.1f), new Vector3(0.22f, 1.8f, 4.2f), side < 0f ? _cyan : _gold);
        }
    }

    private static void CreateStadiumOuterGardens(Transform root)
    {
        var gardens = new GameObject("StadiumOuterGardens").transform;
        gardens.SetParent(root, false);

        var fountainPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Victory_Fountain_Grand");
        if (fountainPrefab != null)
        {
            foreach (var side in new[] { -22f, 22f })
            {
                var fInst = UnityEngine.Object.Instantiate(fountainPrefab, gardens, false);
                fInst.name = $"VictoryFountain_{side}";
                fInst.transform.localPosition = new Vector3(side, 0.05f, -8f);
                fInst.transform.localScale = Vector3.one * 0.85f;

                var rend = fInst.GetComponentInChildren<Renderer>();
                if (rend != null)
                {
                    var mTex = Resources.Load<Texture2D>("Textures/Marble_Fountain_PBR_Tex");
                    if (mTex != null)
                    {
                        var mat = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
                        mat.mainTexture = mTex;
                        mat.SetTexture("_BaseMap", mTex);
                        rend.sharedMaterial = mat;
                    }
                }
            }
        }

        var flowerPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Flower_Bed_Olympic");
        foreach (var pos in new[]
                 {
                     new Vector3(-18f, 0f, -8f),
                     new Vector3(18f, 0f, -8f),
                     new Vector3(-18f, 0f, 9f),
                     new Vector3(18f, 0f, 9f),
                 })
        {
            CreatePrimitive(gardens, PrimitiveType.Cube, "GardenDeck", pos + new Vector3(0f, 0.08f, 0f), new Vector3(5.8f, 0.06f, 4.2f), _concrete);
            if (flowerPrefab != null)
            {
                var flw = UnityEngine.Object.Instantiate(flowerPrefab, gardens, false);
                flw.name = $"FlowerBed_{pos.x}_{pos.z}";
                flw.transform.localPosition = pos + new Vector3(0f, 0.08f, 0f);
            }
            else
            {
                CreatePrimitive(gardens, PrimitiveType.Cylinder, "GardenDisc", pos + new Vector3(0f, 0.14f, 0f), new Vector3(1.25f, 0.05f, 1.25f), _gold);
            }
            CreateTreeCluster(gardens, $"OuterGardenA_{pos.x}_{pos.z}", pos + new Vector3(-1.4f, 0f, -0.8f), 2, _cyan);
            CreateTreeCluster(gardens, $"OuterGardenB_{pos.x}_{pos.z}", pos + new Vector3(1.2f, 0f, 1.0f), 2, _gold);
        }
    }

    private static void CreateStadiumArrivalBoulevard(Transform root)
    {
        var boulevard = new GameObject("StadiumArrivalBoulevard").transform;
        boulevard.SetParent(root, false);

        CreatePrimitive(boulevard, PrimitiveType.Cube, "Axis", new Vector3(0f, 0.05f, -24f), new Vector3(9.6f, 0.05f, 12f), _concrete);
        CreatePrimitive(boulevard, PrimitiveType.Cube, "AxisStripe", new Vector3(0f, 0.10f, -24f), new Vector3(1.0f, 0.02f, 11f), _gold);

        for (var i = 0; i < 6; i++)
        {
            var z = -29f + i * 2f;
            CreatePrimitive(boulevard, PrimitiveType.Cylinder, "AxisLightLeft", new Vector3(-3.4f, 2.2f, z), new Vector3(0.12f, 4.4f, 0.12f), _metal);
            CreatePrimitive(boulevard, PrimitiveType.Cylinder, "AxisLightRight", new Vector3(3.4f, 2.2f, z), new Vector3(0.12f, 4.4f, 0.12f), _metal);
            CreatePrimitive(boulevard, PrimitiveType.Sphere, "AxisGlowLeft", new Vector3(-3.4f, 4.64f, z), new Vector3(0.26f, 0.26f, 0.26f), _cyan);
            CreatePrimitive(boulevard, PrimitiveType.Sphere, "AxisGlowRight", new Vector3(3.4f, 4.64f, z), new Vector3(0.26f, 0.26f, 0.26f), _gold);
        }
    }

    private static void CreateStadiumFieldPerimeterGlow(Transform root)
    {
        var glow = new GameObject("StadiumFieldPerimeterGlow").transform;
        glow.SetParent(root, false);

        // Realism pass: mown grass pitch with authentic regulation field event zones
        CreatePrimitive(glow, PrimitiveType.Cylinder, "FieldGlowOuter", new Vector3(0f, 0.11f, 0f), new Vector3(14.8f, 0.02f, 14.8f), _grass);
        CreatePrimitive(glow, PrimitiveType.Cylinder, "FieldGlowInner", new Vector3(0f, 0.12f, 0f), new Vector3(10.2f, 0.02f, 10.2f), _grassLight);

        // 1. High Jump D-Zone Facility
        var hjPrefab = Resources.Load<GameObject>("Models/Environment/MOD_HighJump_Pit_Olympic");
        if (hjPrefab != null)
        {
            var hjInst = UnityEngine.Object.Instantiate(hjPrefab, glow, false);
            hjInst.name = "HighJumpFacility";
            hjInst.transform.localPosition = new Vector3(-14.5f, 0.12f, 12f);
            hjInst.transform.localRotation = Quaternion.Euler(0f, 45f, 0f);
        }

        // 2. Pole Vault D-Zone Facility
        var pvPrefab = Resources.Load<GameObject>("Models/Environment/MOD_PoleVault_Pit_Olympic");
        if (pvPrefab != null)
        {
            var pvInst = UnityEngine.Object.Instantiate(pvPrefab, glow, false);
            pvInst.name = "PoleVaultFacility";
            pvInst.transform.localPosition = new Vector3(15.0f, 0.12f, -14f);
            pvInst.transform.localRotation = Quaternion.Euler(0f, -45f, 0f);
        }

        // 3. Long Jump & Triple Jump Pit Runway
        var ljPrefab = Resources.Load<GameObject>("Models/Environment/MOD_LongJump_Pit_Runway");
        if (ljPrefab != null)
        {
            var ljInst = UnityEngine.Object.Instantiate(ljPrefab, glow, false);
            ljInst.name = "LongJumpFacility";
            ljInst.transform.localPosition = new Vector3(12.5f, 0.12f, 8f);
            ljInst.transform.localRotation = Quaternion.Euler(0f, 0f, 0f);
        }

        // 4. IAAF Discus & Hammer Safety Cage
        var cagePrefab = Resources.Load<GameObject>("Models/Environment/MOD_Throwing_Safety_Cage_IAAF");
        if (cagePrefab != null)
        {
            var cageInst = UnityEngine.Object.Instantiate(cagePrefab, glow, false);
            cageInst.name = "ThrowingSafetyCage";
            cageInst.transform.localPosition = new Vector3(-8.0f, 0.12f, -18f);
            cageInst.transform.localRotation = Quaternion.Euler(0f, 35f, 0f);
        }

        // 5. Shot Put Ring & Stop Board
        var spPrefab = Resources.Load<GameObject>("Models/Environment/MOD_ShotPut_Ring_StopBoard");
        if (spPrefab != null)
        {
            var spInst = UnityEngine.Object.Instantiate(spPrefab, glow, false);
            spInst.name = "ShotPutRing";
            spInst.transform.localPosition = new Vector3(8.0f, 0.12f, 22f);
            spInst.transform.localRotation = Quaternion.Euler(0f, -25f, 0f);
        }

        // 6. Steeplechase Water Jump Pit
        var stPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Steeplechase_Water_Jump");
        if (stPrefab != null)
        {
            var stInst = UnityEngine.Object.Instantiate(stPrefab, glow, false);
            stInst.name = "SteeplechaseWaterJump";
            stInst.transform.localPosition = new Vector3(-24.5f, 0.12f, 28f);
            stInst.transform.localRotation = Quaternion.Euler(0f, 60f, 0f);
        }

        // 7. Electronic Wind Gauge Anemometer
        var windPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Wind_Gauge_Anemometer");
        if (windPrefab != null)
        {
            var windInst = UnityEngine.Object.Instantiate(windPrefab, glow, false);
            windInst.name = "WindGaugeAnemometer";
            windInst.transform.localPosition = new Vector3(4.8f, 0.12f, 50f);
        }

        // 8. Photo-Finish Laser Timing Gate
        var timingPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Timing_PhotoFinish_LaserGate");
        if (timingPrefab != null)
        {
            var timingInst = UnityEngine.Object.Instantiate(timingPrefab, glow, false);
            timingInst.name = "PhotoFinishTimingGate";
            timingInst.transform.localPosition = new Vector3(5.2f, 0.12f, 100f);
        }
    }

    private static void CreateStadiumBackdropLandmarks(Transform root)
    {
        var backdrop = new GameObject("StadiumBackdropLandmarks").transform;
        backdrop.SetParent(root, false);

        // Futuristic BioLab & Cryo Research Complex
        var bioLabPrefab = Resources.Load<GameObject>("Models/Environment/MOD_BioLab_Research_Complex");
        if (bioLabPrefab != null)
        {
            var bioInst = UnityEngine.Object.Instantiate(bioLabPrefab, backdrop, false);
            bioInst.name = "BioLabResearchComplex";
            bioInst.transform.localPosition = new Vector3(-36f, 0f, -12f);
            bioInst.transform.localRotation = Quaternion.Euler(0f, 90f, 0f);
            bioInst.transform.localScale = Vector3.one * 0.9f;
        }

        CreatePrimitive(backdrop, PrimitiveType.Cube, "EastTower", new Vector3(31f, 10f, -4f), new Vector3(4.2f, 20f, 4.2f), _dark);
        CreatePrimitive(backdrop, PrimitiveType.Sphere, "EastTowerGlow", new Vector3(31f, 20.8f, -4f), new Vector3(0.62f, 0.62f, 0.62f), _red);
        CreatePrimitive(backdrop, PrimitiveType.Cylinder, "NorthNeedle", new Vector3(0f, 11f, -33f), new Vector3(0.72f, 22f, 0.72f), _white);
        CreatePrimitive(backdrop, PrimitiveType.Cylinder, "NorthNeedleDisc", new Vector3(0f, 22.5f, -33f), new Vector3(2.4f, 0.24f, 2.4f), _cyan);
    }

    private static void CreateParkedVehicle(Transform parent, Vector3 position, Material color)
    {
        var vehiclePrefabs = new[]
        {
            Resources.Load<GameObject>("Models/Vehicles/MOD_Vehicle_SUV_Luxury"),
            Resources.Load<GameObject>("Models/Vehicles/MOD_Vehicle_Sedan_Sports"),
            Resources.Load<GameObject>("Models/Vehicles/MOD_Vehicle_Race_Future"),
            Resources.Load<GameObject>("Models/Vehicles/MOD_Vehicle_Delivery_Van")
        };

        int idx = Mathf.Abs((int)(position.x * 3f + position.z * 7f)) % vehiclePrefabs.Length;
        var chosenPrefab = vehiclePrefabs[idx];

        if (chosenPrefab != null)
        {
            var vehicle = Object.Instantiate(chosenPrefab, parent, false);
            vehicle.name = "ParkedVehicle_" + chosenPrefab.name;
            vehicle.transform.localPosition = position;
            vehicle.transform.localRotation = Quaternion.Euler(0f, position.x < 0 ? 90f : -90f, 0f);
            vehicle.transform.localScale = Vector3.one * 1.35f;
        }
        else
        {
            var vehicle = new GameObject("ParkedVehicle").transform;
            vehicle.SetParent(parent, false);
            vehicle.localPosition = position;

            CreatePrimitive(vehicle, PrimitiveType.Cube, "Body", Vector3.zero, new Vector3(1.8f, 0.62f, 3.1f), color);
            CreatePrimitive(vehicle, PrimitiveType.Cube, "Cabin", new Vector3(0f, 0.44f, 0.2f), new Vector3(1.5f, 0.42f, 1.7f), _glass);
            CreatePrimitive(vehicle, PrimitiveType.Cylinder, "WheelA", new Vector3(-0.72f, -0.36f, -1.0f), new Vector3(0.22f, 0.12f, 0.22f), _dark, Quaternion.Euler(90f, 0f, 0f));
            CreatePrimitive(vehicle, PrimitiveType.Cylinder, "WheelB", new Vector3(0.72f, -0.36f, -1.0f), new Vector3(0.22f, 0.12f, 0.22f), _dark, Quaternion.Euler(90f, 0f, 0f));
            CreatePrimitive(vehicle, PrimitiveType.Cylinder, "WheelC", new Vector3(-0.72f, -0.36f, 1.0f), new Vector3(0.22f, 0.12f, 0.22f), _dark, Quaternion.Euler(90f, 0f, 0f));
            CreatePrimitive(vehicle, PrimitiveType.Cylinder, "WheelD", new Vector3(0.72f, -0.36f, 1.0f), new Vector3(0.22f, 0.12f, 0.22f), _dark, Quaternion.Euler(90f, 0f, 0f));
        }
    }

    private static void CreatePerimeterLight(Transform parent, Vector3 position, Material glow)
    {
        var bollardPrefab = Resources.Load<GameObject>("Models/Environment/MOD_Bollard_Light_LED");
        if (bollardPrefab != null)
        {
            var bol = Object.Instantiate(bollardPrefab, parent, false);
            bol.name = "PerimeterBollardLight";
            bol.transform.localPosition = position;
            bol.transform.localScale = Vector3.one * 1.25f;
        }
        else
        {
            CreatePrimitive(parent, PrimitiveType.Cylinder, "PerimeterMast", position + new Vector3(0f, 1.8f, 0f), new Vector3(0.08f, 3.6f, 0.08f), _metal);
            CreatePrimitive(parent, PrimitiveType.Sphere, "PerimeterGlow", position + new Vector3(0f, 3.9f, 0f), new Vector3(0.18f, 0.18f, 0.18f), glow);
        }
    }
}
