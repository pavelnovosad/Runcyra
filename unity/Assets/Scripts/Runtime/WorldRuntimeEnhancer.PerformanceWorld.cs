using UnityEngine;

public static partial class WorldRuntimeEnhancer
{
    private static void CreateStadiumPerformanceWorld(Transform root)
    {
        CreatePerformanceWarmupLanes(root);
        CreatePerformanceCoachingPods(root);
        CreatePerformanceRecoverySideline(root);
        CreatePerformanceJudgingRail(root);
        CreatePerformancePrepStations(root);
        CreatePerformanceAnalysisRun(root);
        CreatePerformanceCeremonyHolding(root);
        CreatePerformanceHydrationDeck(root);
    }

    private static void CreatePerformanceWarmupLanes(Transform root)
    {
        var warmup = new GameObject("StadiumPerformanceWarmupLanesWorld").transform;
        warmup.SetParent(root, false);
        warmup.localPosition = new Vector3(0f, 0f, -10.8f);

        CreatePrimitive(warmup, PrimitiveType.Cube, "RunStrip", new Vector3(0f, 0.08f, 0f), new Vector3(7.6f, 0.04f, 6.2f), _track);
        for (var i = -2; i <= 2; i++)
        {
            CreatePrimitive(warmup, PrimitiveType.Cube, "LaneMarker", new Vector3(i * 1.5f, 0.11f, 0f), new Vector3(0.05f, 0.02f, 6.0f), _white);
        }

        CreatePrimitive(warmup, PrimitiveType.Cube, "StartPlate", new Vector3(0f, 0.10f, -2.7f), new Vector3(7.4f, 0.02f, 0.12f), _gold);
        CreatePrimitive(warmup, PrimitiveType.Cube, "FinishPlate", new Vector3(0f, 0.10f, 2.7f), new Vector3(7.4f, 0.02f, 0.12f), _cyan);
        CreateHeroAthleteFigure(warmup, "WarmupRunnerA", new Vector3(-2.2f, 0.16f, -1.2f), 1.15f, HeroAthletePose.ForwardStride, _blue, _gold);
        CreateHeroAthleteFigure(warmup, "WarmupRunnerB", new Vector3(2.2f, 0.16f, 1.0f), 1.15f, HeroAthletePose.ForwardStride, _red, _cyan);
    }

    private static void CreatePerformanceCoachingPods(Transform root)
    {
        var pods = new GameObject("StadiumPerformanceCoachingPodsWorld").transform;
        pods.SetParent(root, false);
        pods.localPosition = Vector3.zero;

        CreateCoachPod(pods, "CoachPodNorth", new Vector3(-11.2f, 0f, 8.8f), 112f, _cyan);
        CreateCoachPod(pods, "CoachPodSouth", new Vector3(11.0f, 0f, -7.6f), -66f, _gold);
        CreateCoachPod(pods, "CoachPodWest", new Vector3(-12.8f, 0f, -3.8f), 86f, _blue);
    }

    private static void CreatePerformanceRecoverySideline(Transform root)
    {
        var sideline = new GameObject("StadiumPerformanceRecoverySidelineWorld").transform;
        sideline.SetParent(root, false);
        sideline.localPosition = new Vector3(12.8f, 0f, 6.8f);

        CreatePrimitive(sideline, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.10f, 0f), new Vector3(5.4f, 0.06f, 3.8f), _concrete);
        CreatePrimitive(sideline, PrimitiveType.Cube, "BedA", new Vector3(-1.2f, 0.34f, 0f), new Vector3(1.6f, 0.18f, 0.62f), _white);
        CreatePrimitive(sideline, PrimitiveType.Cube, "BedB", new Vector3(1.2f, 0.34f, 0f), new Vector3(1.6f, 0.18f, 0.62f), _white);
        CreatePrimitive(sideline, PrimitiveType.Cube, "BackrestA", new Vector3(-1.2f, 0.58f, -0.20f), new Vector3(1.6f, 0.26f, 0.08f), _cyan);
        CreatePrimitive(sideline, PrimitiveType.Cube, "BackrestB", new Vector3(1.2f, 0.58f, -0.20f), new Vector3(1.6f, 0.26f, 0.08f), _gold);
        CreatePrimitive(sideline, PrimitiveType.Cylinder, "IceTank", new Vector3(0f, 0.62f, 1.2f), new Vector3(0.28f, 0.52f, 0.28f), _glass);
    }

    private static void CreatePerformanceJudgingRail(Transform root)
    {
        var judging = new GameObject("StadiumPerformanceJudgingRailWorld").transform;
        judging.SetParent(root, false);
        judging.localPosition = new Vector3(0f, 0f, 9.4f);

        CreatePrimitive(judging, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.10f, 0f), new Vector3(10.2f, 0.06f, 1.8f), _concrete);
        CreatePrimitive(judging, PrimitiveType.Cube, "Rail", new Vector3(0f, 0.94f, -0.6f), new Vector3(9.6f, 0.08f, 0.08f), _metal);

        for (var i = 0; i < 4; i++)
        {
            var x = -3.6f + i * 2.4f;
            CreateJudgeDesk(judging, $"JudgeDesk_{i}", new Vector3(x, 0f, 0f), i % 2 == 0 ? _white : _gold);
        }
    }

    private static void CreatePerformancePrepStations(Transform root)
    {
        var prep = new GameObject("StadiumPerformancePrepStationsWorld").transform;
        prep.SetParent(root, false);
        prep.localPosition = Vector3.zero;

        CreatePrepStation(prep, "PrepWest", new Vector3(-12.2f, 0f, -8.8f), _red);
        CreatePrepStation(prep, "PrepEast", new Vector3(12.0f, 0f, 3.8f), _blue);
        CreatePrepStation(prep, "PrepNorth", new Vector3(0f, 0f, 12.6f), _cyan);
    }

    private static void CreatePerformanceAnalysisRun(Transform root)
    {
        var analysis = new GameObject("StadiumPerformanceAnalysisRunWorld").transform;
        analysis.SetParent(root, false);
        analysis.localPosition = new Vector3(-1.8f, 0f, -2.4f);

        CreatePrimitive(analysis, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.08f, 0f), new Vector3(1.8f, 0.04f, 8.2f), _dark);
        CreatePrimitive(analysis, PrimitiveType.Cube, "CoreGlow", new Vector3(0f, 0.11f, 0f), new Vector3(0.9f, 0.02f, 7.2f), _cyan);
        for (var i = 0; i < 4; i++)
        {
            var z = -3.0f + i * 2.0f;
            CreatePrimitive(analysis, PrimitiveType.Cube, "SplitBand", new Vector3(0f, 0.12f, z), new Vector3(1.6f, 0.02f, 0.08f), i % 2 == 0 ? _gold : _white);
        }
    }

    private static void CreatePerformanceCeremonyHolding(Transform root)
    {
        var holding = new GameObject("StadiumPerformanceCeremonyHoldingWorld").transform;
        holding.SetParent(root, false);
        holding.localPosition = new Vector3(-10.8f, 0f, 11.8f);

        CreatePrimitive(holding, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.10f, 0f), new Vector3(5.2f, 0.06f, 3.0f), _concrete);
        CreatePrimitive(holding, PrimitiveType.Cube, "Backdrop", new Vector3(0f, 1.7f, -1.1f), new Vector3(4.4f, 2.2f, 0.08f), _dark);
        CreatePrimitive(holding, PrimitiveType.Cube, "Header", new Vector3(0f, 2.6f, -1.02f), new Vector3(3.2f, 0.12f, 0.06f), _gold);
        CreateHeroAthleteFigure(holding, "HoldingChampionA", new Vector3(-1.2f, 0.16f, 0.4f), 1.15f, HeroAthletePose.Salute, _gold, _white);
        CreateHeroAthleteFigure(holding, "HoldingChampionB", new Vector3(1.2f, 0.16f, 0.4f), 1.15f, HeroAthletePose.ReadyStand, _cyan, _gold);
    }

    private static void CreatePerformanceHydrationDeck(Transform root)
    {
        var hydration = new GameObject("StadiumPerformanceHydrationDeckWorld").transform;
        hydration.SetParent(root, false);
        hydration.localPosition = new Vector3(8.8f, 0f, -8.6f);

        CreatePrimitive(hydration, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.10f, 0f), new Vector3(4.6f, 0.06f, 3.2f), _concrete);
        CreatePrimitive(hydration, PrimitiveType.Cube, "Counter", new Vector3(0f, 0.62f, -0.8f), new Vector3(3.0f, 0.72f, 0.82f), _white);
        for (var i = 0; i < 5; i++)
        {
            var x = -1.2f + i * 0.6f;
            CreatePrimitive(hydration, PrimitiveType.Cylinder, "Bottle", new Vector3(x, 1.0f, -0.6f), new Vector3(0.10f, 0.28f, 0.10f), i % 2 == 0 ? _cyan : _gold);
        }
        CreatePrimitive(hydration, PrimitiveType.Cylinder, "Tank", new Vector3(1.6f, 0.76f, 0.8f), new Vector3(0.24f, 0.64f, 0.24f), _glass);
    }

    private static void CreateCoachPod(Transform root, string name, Vector3 localPosition, float yRotation, Material accent)
    {
        var pod = new GameObject(name).transform;
        pod.SetParent(root, false);
        pod.localPosition = localPosition;
        pod.localRotation = Quaternion.Euler(0f, yRotation, 0f);

        CreatePrimitive(pod, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.24f, 0f), new Vector3(2.0f, 0.34f, 1.6f), _dark);
        CreatePrimitive(pod, PrimitiveType.Cube, "Chair", new Vector3(0f, 0.62f, -0.2f), new Vector3(0.62f, 0.42f, 0.52f), accent);
        CreatePrimitive(pod, PrimitiveType.Cube, "Desk", new Vector3(0f, 0.86f, 0.4f), new Vector3(1.4f, 0.18f, 0.52f), _white);
        CreatePrimitive(pod, PrimitiveType.Cube, "Screen", new Vector3(0f, 1.26f, 0.62f), new Vector3(1.0f, 0.48f, 0.08f), accent);
    }

    private static void CreateJudgeDesk(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var desk = new GameObject(name).transform;
        desk.SetParent(root, false);
        desk.localPosition = localPosition;

        CreatePrimitive(desk, PrimitiveType.Cube, "Desk", new Vector3(0f, 0.52f, 0f), new Vector3(1.6f, 0.24f, 0.62f), _white);
        CreatePrimitive(desk, PrimitiveType.Cube, "Screen", new Vector3(0f, 0.90f, 0.16f), new Vector3(0.82f, 0.34f, 0.08f), accent);
        CreatePrimitive(desk, PrimitiveType.Cube, "Chair", new Vector3(0f, 0.26f, -0.42f), new Vector3(0.52f, 0.26f, 0.42f), _dark);
    }

    private static void CreatePrepStation(Transform root, string name, Vector3 localPosition, Material accent)
    {
        var station = new GameObject(name).transform;
        station.SetParent(root, false);
        station.localPosition = localPosition;

        CreatePrimitive(station, PrimitiveType.Cube, "Deck", new Vector3(0f, 0.10f, 0f), new Vector3(3.8f, 0.06f, 2.8f), _concrete);
        CreatePrimitive(station, PrimitiveType.Cube, "Bench", new Vector3(0f, 0.34f, -0.6f), new Vector3(2.2f, 0.18f, 0.48f), _white);
        CreatePrimitive(station, PrimitiveType.Cube, "RackA", new Vector3(-1.2f, 0.92f, 0.6f), new Vector3(0.10f, 1.6f, 0.10f), _metal);
        CreatePrimitive(station, PrimitiveType.Cube, "RackB", new Vector3(1.2f, 0.92f, 0.6f), new Vector3(0.10f, 1.6f, 0.10f), _metal);
        CreatePrimitive(station, PrimitiveType.Cube, "RackBar", new Vector3(0f, 1.64f, 0.6f), new Vector3(2.6f, 0.10f, 0.10f), accent);
        CreatePrimitive(station, PrimitiveType.Cube, "Bag", new Vector3(0f, 0.28f, 0.92f), new Vector3(0.72f, 0.32f, 0.42f), accent);
    }
}
