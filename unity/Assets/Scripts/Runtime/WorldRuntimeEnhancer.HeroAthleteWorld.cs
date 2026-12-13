using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateCampusHeroAthleteWorld(Transform root)
    {
        CreateHeroAthletePlaza(root);
        CreateDistrictChampionFigures(root);
        CreateVictoryRelayMonument(root);
        CreateCoachTacticsSculpture(root);
        CreateSprintKineticsInstallation(root);
    }

    private static void CreateStadiumHeroAthleteWorld(Transform root)
    {
        // Keep stadium infield clean and clear of giant capsule obstruction figures
    }

    private static void CreateHeroAthletePlaza(Transform root)
    {
        var plaza = new GameObject("CentralHeroPlazaWorld").transform;
        plaza.SetParent(root, false);
        plaza.localPosition = new Vector3(0f, 0f, -4.6f);

        CreatePrimitive(plaza, PrimitiveType.Cylinder, "HeroDeck", new Vector3(0f, 0.14f, 0f), new Vector3(6.4f, 0.08f, 6.4f), _concrete);
        CreatePrimitive(plaza, PrimitiveType.Cylinder, "HeroDisc", new Vector3(0f, 0.20f, 0f), new Vector3(1.8f, 0.08f, 1.8f), _dark);
        CreateHeroAthleteFigure(plaza, "CentralHero", new Vector3(0f, 0.24f, 0f), 2.8f, HeroAthletePose.VictoryLean, _cyan, _gold);

        for (var i = 0; i < 4; i++)
        {
            var angle = i * 90f * Mathf.Deg2Rad;
            var x = Mathf.Cos(angle) * 2.6f;
            var z = Mathf.Sin(angle) * 2.6f;
            CreatePrimitive(plaza, PrimitiveType.Cylinder, "AccentPlinth", new Vector3(x, 0.28f, z), new Vector3(0.42f, 0.12f, 0.42f), i % 2 == 0 ? _gold : _cyan);

            string theme = "";
            Material primary = _cyan;
            Material accent = _gold;
            HeroAthletePose pose = HeroAthletePose.ReadyStand;
            string statueName = "";

            if (i == 0)
            {
                theme = "solar";
                primary = _solarPrimary != null ? _solarPrimary : _gold;
                accent = _solarAccent != null ? _solarAccent : _white;
                pose = HeroAthletePose.ReadyStand;
                statueName = "SolarStatue";
            }
            else if (i == 1)
            {
                theme = "frost";
                primary = _frostPrimary != null ? _frostPrimary : _cyan;
                accent = _frostAccent != null ? _frostAccent : _white;
                pose = HeroAthletePose.Salute;
                statueName = "FrostStatue";
            }
            else if (i == 2)
            {
                theme = "void";
                primary = _voidPrimary != null ? _voidPrimary : _dark;
                accent = _voidAccent != null ? _voidAccent : _cyan;
                pose = HeroAthletePose.CommandPoint;
                statueName = "VoidStatue";
            }
            else if (i == 3)
            {
                theme = "emerald";
                primary = _emeraldPrimary != null ? _emeraldPrimary : _grass;
                accent = _emeraldAccent != null ? _emeraldAccent : _gold;
                pose = HeroAthletePose.ForwardStride;
                statueName = "EmeraldStatue";
            }

            CreateHeroAthleteFigure(plaza, statueName, new Vector3(x, 0.34f, z), 1.2f, pose, primary, accent);

            var figureTrans = plaza.Find(statueName);
            if (figureTrans != null)
            {
                AddStatueAura(figureTrans, theme);
            }
        }
    }


    private static void CreateDistrictChampionFigures(Transform root)
    {
        CreateHeroAthleteFigure(root, "LabChampionFigure", new Vector3(-24.8f, 0.18f, -6.4f), 2.1f, HeroAthletePose.AnalysisReach, _cyan, _white);
        CreateHeroAthleteFigure(root, "ShopChampionFigure", new Vector3(24.8f, 0.18f, -3.4f), 2.0f, HeroAthletePose.RunwayStand, _gold, _red);
        CreateHeroAthleteFigure(root, "MuseumChampionFigure", new Vector3(-19.0f, 0.18f, 18.8f), 2.2f, HeroAthletePose.Salute, _white, _gold);
        CreateHeroAthleteFigure(root, "TravelChampionFigure", new Vector3(0f, 0.18f, 5.8f), 2.0f, HeroAthletePose.ForwardStride, _blue, _cyan);
    }

    private static void CreateVictoryRelayMonument(Transform root)
    {
        var monument = new GameObject("VictoryRelayMonumentWorld").transform;
        monument.SetParent(root, false);
        monument.localPosition = new Vector3(11.6f, 0f, 17.2f);

        CreatePrimitive(monument, PrimitiveType.Cube, "RelayDeck", new Vector3(0f, 0.14f, 0f), new Vector3(7.6f, 0.08f, 3.8f), _concrete);
        CreateHeroAthleteFigure(monument, "RelayRunnerA", new Vector3(-1.8f, 0.18f, 0f), 1.7f, HeroAthletePose.BatonReceive, _blue, _gold);
        CreateHeroAthleteFigure(monument, "RelayRunnerB", new Vector3(1.8f, 0.18f, 0f), 1.7f, HeroAthletePose.BatonGive, _red, _cyan);
        CreatePrimitive(monument, PrimitiveType.Cylinder, "BatonBeam", new Vector3(0f, 2.1f, 0.2f), new Vector3(0.12f, 1.6f, 0.12f), _gold, Quaternion.Euler(0f, 0f, 68f));
    }

    private static void CreateCoachTacticsSculpture(Transform root)
    {
        var sculpture = new GameObject("CoachTacticsSculptureWorld").transform;
        sculpture.SetParent(root, false);
        sculpture.localPosition = new Vector3(-18.4f, 0f, -7.4f);

        CreatePrimitive(sculpture, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.14f, 0f), new Vector3(5.0f, 0.08f, 3.2f), _concrete);
        CreateHeroAthleteFigure(sculpture, "CoachFigure", new Vector3(-0.9f, 0.18f, 0f), 1.8f, HeroAthletePose.CommandPoint, _blue, _white);
        CreatePrimitive(sculpture, PrimitiveType.Cube, "TacticsScreen", new Vector3(1.4f, 2.1f, -0.6f), new Vector3(2.6f, 1.8f, 0.10f), _cyan);
        CreatePrimitive(sculpture, PrimitiveType.Cube, "TacticsBoardFrame", new Vector3(1.4f, 2.1f, -0.72f), new Vector3(2.9f, 2.1f, 0.08f), _dark);
    }

    private static void CreateSprintKineticsInstallation(Transform root)
    {
        var installation = new GameObject("SprintKineticsInstallationWorld").transform;
        installation.SetParent(root, false);
        installation.localPosition = new Vector3(14.8f, 0f, -18.0f);

        CreatePrimitive(installation, PrimitiveType.Cube, "RunwayDeck", new Vector3(0f, 0.12f, 0f), new Vector3(10.2f, 0.06f, 2.8f), _dark);

        for (var i = 0; i < 4; i++)
        {
            var x = -3.6f + i * 2.4f;
            CreateHeroAthleteFigure(installation, $"KineticsRunner_{i}", new Vector3(x, 0.18f, 0f), 1.45f + i * 0.08f, HeroAthletePose.ForwardStride, i % 2 == 0 ? _cyan : _gold, _white);
        }

        CreatePrimitive(installation, PrimitiveType.Cube, "KineticsRibbon", new Vector3(0f, 2.6f, -0.8f), new Vector3(8.8f, 0.10f, 0.08f), _red);
    }

    private static void CreateLaneHeroFigures(Transform root)
    {
        var heroLanes = new GameObject("StadiumLaneHeroFiguresWorld").transform;
        heroLanes.SetParent(root, false);
        heroLanes.localPosition = Vector3.zero;

        var laneXs = new[] { -3.0f, -1.5f, 0f, 1.5f, 3.0f };
        for (var i = 0; i < laneXs.Length; i++)
        {
            CreateHeroAthleteFigure(heroLanes, $"LaneHero_{i}", new Vector3(laneXs[i], 0.18f, -7.8f), 1.55f, i % 2 == 0 ? HeroAthletePose.BlockSet : HeroAthletePose.ReadyStand, i % 2 == 0 ? _blue : _red, i % 2 == 0 ? _gold : _cyan);
        }
    }

    private static void CreateFinishBurstMonument(Transform root)
    {
        var burst = new GameObject("StadiumFinishBurstMonumentWorld").transform;
        burst.SetParent(root, false);
        burst.localPosition = new Vector3(0f, 0f, 8.8f);

        CreatePrimitive(burst, PrimitiveType.Cylinder, "BurstDisc", new Vector3(0f, 0.16f, 0f), new Vector3(1.4f, 0.06f, 1.4f), _dark);
        CreateHeroAthleteFigure(burst, "FinishHero", new Vector3(0f, 0.20f, 0f), 1.95f, HeroAthletePose.FinishLean, _cyan, _gold);

        for (var i = 0; i < 10; i++)
        {
            var angle = i / 10f * Mathf.PI * 2f;
            var x = Mathf.Cos(angle) * 1.6f;
            var z = Mathf.Sin(angle) * 1.2f;
            CreatePrimitive(burst, PrimitiveType.Cube, "BurstRay", new Vector3(x, 1.8f, z), new Vector3(0.08f, 1.2f, 0.08f), i % 2 == 0 ? _gold : _cyan, Quaternion.Euler(24f, -angle * Mathf.Rad2Deg, 0f));
        }
    }

    private static void CreateHurdleFlightInstallation(Transform root)
    {
        var hurdles = new GameObject("StadiumHurdleFlightInstallationWorld").transform;
        hurdles.SetParent(root, false);
        hurdles.localPosition = new Vector3(-6.4f, 0f, -1.6f);

        CreatePrimitive(hurdles, PrimitiveType.Cube, "FlightDeck", new Vector3(0f, 0.12f, 0f), new Vector3(6.0f, 0.06f, 4.0f), _concrete);
        CreateHeroAthleteFigure(hurdles, "HurdleFigure", new Vector3(0f, 0.18f, 0f), 1.75f, HeroAthletePose.HurdleClearance, _red, _gold);
        CreatePrimitive(hurdles, PrimitiveType.Cube, "DisplayHurdleBar", new Vector3(0f, 1.46f, 0.8f), new Vector3(3.2f, 0.08f, 0.08f), _white);
        CreatePrimitive(hurdles, PrimitiveType.Cube, "DisplayHurdleLegL", new Vector3(-1.6f, 0.76f, 0.8f), new Vector3(0.08f, 1.4f, 0.08f), _metal);
        CreatePrimitive(hurdles, PrimitiveType.Cube, "DisplayHurdleLegR", new Vector3(1.6f, 0.76f, 0.8f), new Vector3(0.08f, 1.4f, 0.08f), _metal);
    }

    private static void CreatePodiumChampionStatues(Transform root)
    {
        var podium = new GameObject("StadiumPodiumChampionStatuesWorld").transform;
        podium.SetParent(root, false);
        podium.localPosition = new Vector3(-7.0f, 0f, 10.4f);

        CreateHeroAthleteFigure(podium, "ChampionGold", new Vector3(0f, 0.36f, 0f), 1.55f, HeroAthletePose.VictoryLean, _gold, _white);
        CreateHeroAthleteFigure(podium, "ChampionSilver", new Vector3(-2.2f, 0.24f, 0.2f), 1.4f, HeroAthletePose.Salute, _white, _cyan);
        CreateHeroAthleteFigure(podium, "ChampionBronze", new Vector3(2.2f, 0.18f, 0.2f), 1.32f, HeroAthletePose.RunwayStand, _red, _gold);
    }

    private static void CreateInfieldGestureSculptures(Transform root)
    {
        var gestures = new GameObject("StadiumInfieldGestureSculpturesWorld").transform;
        gestures.SetParent(root, false);
        gestures.localPosition = Vector3.zero;

        CreateHeroAthleteFigure(gestures, "GestureWest", new Vector3(-10.4f, 0.18f, 4.4f), 1.45f, HeroAthletePose.AnalysisReach, _blue, _cyan);
        CreateHeroAthleteFigure(gestures, "GestureEast", new Vector3(10.2f, 0.18f, 3.8f), 1.45f, HeroAthletePose.CommandPoint, _red, _gold);
    }

    private static void CreateHeroAthleteFigure(Transform root, string name, Vector3 localPosition, float scale, HeroAthletePose pose, Material kitPrimary, Material kitAccent)
    {
        var figure = new GameObject(name).transform;
        figure.SetParent(root, false);
        figure.localPosition = localPosition;
        figure.localScale = Vector3.one * scale;

        CreatePrimitive(figure, PrimitiveType.Cylinder, "Plinth", new Vector3(0f, 0.10f, 0f), new Vector3(0.56f, 0.10f, 0.56f), _dark);

        var rig = new GameObject("Rig").transform;
        rig.SetParent(figure, false);
        rig.localPosition = new Vector3(0f, 0.16f, 0f);

        var torso = CreatePrimitive(rig, PrimitiveType.Capsule, "Torso", new Vector3(0f, 1.24f, 0f), new Vector3(0.28f, 0.78f, 0.22f), kitPrimary).transform;
        CreatePrimitive(torso, PrimitiveType.Cube, "ChestAccent", new Vector3(0f, 0.10f, 0.20f), new Vector3(0.34f, 0.38f, 0.04f), kitAccent);
        CreatePrimitive(torso, PrimitiveType.Cube, "WaistAccent", new Vector3(0f, -0.34f, 0.18f), new Vector3(0.42f, 0.12f, 0.04f), _white);

        var neck = CreatePrimitive(rig, PrimitiveType.Cylinder, "Neck", new Vector3(0f, 1.76f, 0f), new Vector3(0.10f, 0.18f, 0.10f), _skin).transform;
        var head = CreatePrimitive(rig, PrimitiveType.Sphere, "Head", new Vector3(0f, 2.02f, 0.02f), new Vector3(0.34f, 0.38f, 0.34f), _skin).transform;
        CreatePrimitive(head, PrimitiveType.Sphere, "HairCap", new Vector3(0f, 0.14f, -0.04f), new Vector3(0.34f, 0.18f, 0.32f), _dark);
        CreatePrimitive(head, PrimitiveType.Cube, "Visor", new Vector3(0f, 0.10f, 0.24f), new Vector3(0.22f, 0.04f, 0.10f), kitAccent);

        var hips = CreatePrimitive(rig, PrimitiveType.Cylinder, "Hips", new Vector3(0f, 0.76f, 0f), new Vector3(0.30f, 0.16f, 0.24f), _rubber).transform;
        var leftArm = CreateLimbChain(rig, "LeftArm", new Vector3(-0.30f, 1.56f, 0f), 0.46f, 0.38f, _skin);
        var rightArm = CreateLimbChain(rig, "RightArm", new Vector3(0.30f, 1.56f, 0f), 0.46f, 0.38f, _skin);
        var leftLeg = CreateLimbChain(rig, "LeftLeg", new Vector3(-0.14f, 0.72f, 0f), 0.54f, 0.52f, _skin);
        var rightLeg = CreateLimbChain(rig, "RightLeg", new Vector3(0.14f, 0.72f, 0f), 0.54f, 0.52f, _skin);

        CreatePrimitive(rig, PrimitiveType.Cube, "LeftShort", new Vector3(-0.14f, 0.62f, 0f), new Vector3(0.18f, 0.24f, 0.20f), _rubber);
        CreatePrimitive(rig, PrimitiveType.Cube, "RightShort", new Vector3(0.14f, 0.62f, 0f), new Vector3(0.18f, 0.24f, 0.20f), _rubber);
        CreateShoe(rig, "LeftShoe", new Vector3(-0.14f, -0.30f, 0.14f), kitAccent);
        CreateShoe(rig, "RightShoe", new Vector3(0.14f, -0.30f, 0.14f), kitAccent);

        ApplyHeroPose(rig, pose);
    }

    private static Transform CreateLimbChain(Transform root, string name, Vector3 anchor, float upperLength, float lowerLength, Material material)
    {
        var limb = new GameObject(name).transform;
        limb.SetParent(root, false);
        limb.localPosition = anchor;

        var upper = CreatePrimitive(limb, PrimitiveType.Cylinder, "Upper", new Vector3(0f, -upperLength * 0.5f, 0f), new Vector3(0.10f, upperLength, 0.10f), material).transform;
        var joint = CreatePrimitive(limb, PrimitiveType.Sphere, "Joint", new Vector3(0f, -upperLength, 0f), new Vector3(0.11f, 0.11f, 0.11f), material).transform;
        var lower = CreatePrimitive(limb, PrimitiveType.Cylinder, "Lower", new Vector3(0f, -upperLength - lowerLength * 0.5f, 0f), new Vector3(0.09f, lowerLength, 0.09f), material).transform;
        var end = CreatePrimitive(limb, PrimitiveType.Sphere, "End", new Vector3(0f, -upperLength - lowerLength, 0f), new Vector3(0.10f, 0.10f, 0.10f), material).transform;
        return limb;
    }

    private static void CreateShoe(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var shoe = new GameObject(name).transform;
        shoe.SetParent(root, false);
        shoe.localPosition = localPosition;

        CreatePrimitive(shoe, PrimitiveType.Cube, "Body", Vector3.zero, new Vector3(0.20f, 0.10f, 0.42f), _white);
        CreatePrimitive(shoe, PrimitiveType.Cube, "Accent", new Vector3(0f, 0.02f, 0.04f), new Vector3(0.18f, 0.04f, 0.22f), accent);
        CreatePrimitive(shoe, PrimitiveType.Cube, "Plate", new Vector3(0f, -0.06f, 0.12f), new Vector3(0.16f, 0.02f, 0.20f), _metal);
    }

    private static void ApplyHeroPose(Transform rig, HeroAthletePose pose)
    {
        switch (pose)
        {
            case HeroAthletePose.VictoryLean:
                rig.localRotation = Quaternion.Euler(0f, 12f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(-48f, 0f, -28f));
                RotateLimb(rig, "RightArm", new Vector3(-82f, 0f, 18f));
                RotateLimb(rig, "LeftLeg", new Vector3(18f, 0f, 6f));
                RotateLimb(rig, "RightLeg", new Vector3(-10f, 0f, -6f));
                break;
            case HeroAthletePose.AnalysisReach:
                rig.localRotation = Quaternion.Euler(0f, -28f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(-18f, 0f, 44f));
                RotateLimb(rig, "RightArm", new Vector3(-66f, 0f, -12f));
                RotateLimb(rig, "LeftLeg", new Vector3(4f, 0f, 3f));
                RotateLimb(rig, "RightLeg", new Vector3(6f, 0f, -3f));
                break;
            case HeroAthletePose.RunwayStand:
                rig.localRotation = Quaternion.Euler(0f, 24f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(-8f, 0f, 12f));
                RotateLimb(rig, "RightArm", new Vector3(8f, 0f, -14f));
                RotateLimb(rig, "LeftLeg", new Vector3(8f, 0f, 3f));
                RotateLimb(rig, "RightLeg", new Vector3(-6f, 0f, -3f));
                break;
            case HeroAthletePose.Salute:
                rig.localRotation = Quaternion.Euler(0f, -14f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(-28f, 0f, 10f));
                RotateLimb(rig, "RightArm", new Vector3(-98f, 0f, -8f));
                RotateLimb(rig, "LeftLeg", new Vector3(10f, 0f, 4f));
                RotateLimb(rig, "RightLeg", new Vector3(-8f, 0f, -4f));
                break;
            case HeroAthletePose.ForwardStride:
                rig.localRotation = Quaternion.Euler(0f, 0f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(18f, 0f, 24f));
                RotateLimb(rig, "RightArm", new Vector3(-26f, 0f, -22f));
                RotateLimb(rig, "LeftLeg", new Vector3(-18f, 0f, 6f));
                RotateLimb(rig, "RightLeg", new Vector3(22f, 0f, -6f));
                break;
            case HeroAthletePose.BatonReceive:
                rig.localRotation = Quaternion.Euler(0f, 18f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(-72f, 0f, 8f));
                RotateLimb(rig, "RightArm", new Vector3(12f, 0f, -22f));
                RotateLimb(rig, "LeftLeg", new Vector3(-10f, 0f, 6f));
                RotateLimb(rig, "RightLeg", new Vector3(18f, 0f, -6f));
                break;
            case HeroAthletePose.BatonGive:
                rig.localRotation = Quaternion.Euler(0f, -18f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(16f, 0f, 18f));
                RotateLimb(rig, "RightArm", new Vector3(-68f, 0f, -8f));
                RotateLimb(rig, "LeftLeg", new Vector3(16f, 0f, 4f));
                RotateLimb(rig, "RightLeg", new Vector3(-12f, 0f, -4f));
                break;
            case HeroAthletePose.CommandPoint:
                rig.localRotation = Quaternion.Euler(0f, -20f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(-14f, 0f, 10f));
                RotateLimb(rig, "RightArm", new Vector3(-44f, 0f, -62f));
                RotateLimb(rig, "LeftLeg", new Vector3(6f, 0f, 4f));
                RotateLimb(rig, "RightLeg", new Vector3(2f, 0f, -4f));
                break;
            case HeroAthletePose.BlockSet:
                rig.localRotation = Quaternion.Euler(0f, 0f, 0f);
                rig.localPosition += new Vector3(0f, -0.24f, 0.08f);
                RotateLimb(rig, "LeftArm", new Vector3(84f, 0f, 18f));
                RotateLimb(rig, "RightArm", new Vector3(84f, 0f, -18f));
                RotateLimb(rig, "LeftLeg", new Vector3(-62f, 0f, 12f));
                RotateLimb(rig, "RightLeg", new Vector3(-38f, 0f, -12f));
                break;
            case HeroAthletePose.ReadyStand:
                rig.localRotation = Quaternion.Euler(0f, 0f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(8f, 0f, 8f));
                RotateLimb(rig, "RightArm", new Vector3(-6f, 0f, -8f));
                RotateLimb(rig, "LeftLeg", new Vector3(8f, 0f, 3f));
                RotateLimb(rig, "RightLeg", new Vector3(-8f, 0f, -3f));
                break;
            case HeroAthletePose.FinishLean:
                rig.localRotation = Quaternion.Euler(18f, 0f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(22f, 0f, 32f));
                RotateLimb(rig, "RightArm", new Vector3(-30f, 0f, -32f));
                RotateLimb(rig, "LeftLeg", new Vector3(-20f, 0f, 8f));
                RotateLimb(rig, "RightLeg", new Vector3(28f, 0f, -8f));
                break;
            case HeroAthletePose.HurdleClearance:
                rig.localRotation = Quaternion.Euler(0f, 16f, 0f);
                RotateLimb(rig, "LeftArm", new Vector3(-36f, 0f, 10f));
                RotateLimb(rig, "RightArm", new Vector3(28f, 0f, -22f));
                RotateLimb(rig, "LeftLeg", new Vector3(-72f, 0f, 10f));
                RotateLimb(rig, "RightLeg", new Vector3(36f, 0f, -8f));
                break;
        }
    }

    private static void RotateLimb(Transform rig, string limbName, Vector3 euler)
    {
        var limb = rig.Find(limbName);
        if (limb != null)
        {
            limb.localRotation = Quaternion.Euler(euler);
        }
    }

    private static void AddStatueAura(Transform figure, string theme)
    {
        var rig = figure.Find("Rig");
        if (rig == null) return;

        var head = rig.Find("Head");
        var leftArm = rig.Find("LeftArm");
        var rightArm = rig.Find("RightArm");

        var leftHand = leftArm != null ? leftArm.Find("End") : null;
        var rightHand = rightArm != null ? rightArm.Find("End") : null;

        Color auraColor = Color.white;
        float startSize = 0.04f;
        float rate = 8f;

        if (theme == "solar")
        {
            auraColor = new Color(1.0f, 0.35f, 0.05f, 0.8f);
            startSize = 0.06f;
        }
        else if (theme == "frost")
        {
            auraColor = new Color(0.18f, 0.82f, 0.98f, 0.8f);
            startSize = 0.05f;
        }
        else if (theme == "void")
        {
            auraColor = new Color(0.55f, 0.05f, 0.96f, 0.8f);
            startSize = 0.07f;
        }
        else if (theme == "emerald")
        {
            auraColor = new Color(0.05f, 0.96f, 0.38f, 0.8f);
            startSize = 0.06f;
        }

        if (head != null) CreateStatueAuraParticles(head, auraColor, startSize, rate);
        if (leftHand != null) CreateStatueAuraParticles(leftHand, auraColor, startSize * 0.8f, rate * 0.7f);
        if (rightHand != null) CreateStatueAuraParticles(rightHand, auraColor, startSize * 0.8f, rate * 0.7f);
    }

    private static void CreateStatueAuraParticles(Transform joint, Color color, float size, float rate)
    {
        var go = new GameObject("AuraParticles");
        go.transform.SetParent(joint, false);
        go.transform.localPosition = Vector3.zero;

        var ps = go.AddComponent<ParticleSystem>();
        var main = ps.main;
        main.startColor = new ParticleSystem.MinMaxGradient(color, new Color(color.r, color.g, color.b, 0f));
        main.startSize = new ParticleSystem.MinMaxCurve(size * 0.5f, size * 1.5f);
        main.startLifetime = new ParticleSystem.MinMaxCurve(0.8f, 1.4f);
        main.startSpeed = new ParticleSystem.MinMaxCurve(0.05f, 0.15f);
        main.maxParticles = 30;
        main.simulationSpace = ParticleSystemSimulationSpace.World;

        var emission = ps.emission;
        emission.rateOverTime = rate;

        var shape = ps.shape;
        shape.shapeType = ParticleSystemShapeType.Sphere;
        shape.radius = 0.08f;

        var velocity = ps.velocityOverLifetime;
        velocity.enabled = true;
        velocity.y = new ParticleSystem.MinMaxCurve(0.08f, 0.2f);

        var sol = ps.sizeOverLifetime;
        sol.enabled = true;
        AnimationCurve curve = new AnimationCurve();
        curve.AddKey(0f, 1f);
        curve.AddKey(1f, 0f);
        sol.size = new ParticleSystem.MinMaxCurve(1f, curve);

        var psr = go.GetComponent<ParticleSystemRenderer>();
        psr.material = new Material(Shader.Find("Sprites/Default"));

        ps.Play();
    }

    private enum HeroAthletePose
    {
        VictoryLean,
        AnalysisReach,
        RunwayStand,
        Salute,
        ForwardStride,
        BatonReceive,
        BatonGive,
        CommandPoint,
        BlockSet,
        ReadyStand,
        FinishLean,
        HurdleClearance
    }
}
